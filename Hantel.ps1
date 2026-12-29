# Hantel-Helfer fuer "How They Built the Pyramids"
# F7 = an/aus, F8 = beenden. Klickt nur, wenn das Spiel im Vordergrund ist und die Leiste sichtbar ist.
param(
    [int]$Vorlauf = 40,          # so viele ms nach dem gelesenen Bild soll die Nadel in der Mitte sein. Klick zu spaet: erhoehen. Zu frueh: senken.
    [double]$Genau = 0.5,        # erlaubte Abweichung in Breiten der weissen Zone. Kleiner = sicherer, aber langsamer
    [switch]$NurAnzeigen,        # liest nur mit und klickt nie
    [int]$Sekunden = 0,          # nach so vielen Sekunden beenden (0 = nie)
    [string]$Log = "$PSScriptRoot\Hantel-Log.csv",   # Messwerte zum Nachjustieren, bei jedem Start neu
    [string]$TestBild = "",      # wertet ein gespeichertes Bild aus und beendet sich
    [switch]$NurLaden            # laedt nur den Code (fuer Tests)
)
$ErrorActionPreference = "Stop"

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Threading;

// Sagt voraus, wann die Nadel die Mitte der Zone erreicht, auch ueber die Umkehr am Rand hinweg.
public class Predictor
{
    const double Lo = 0.0205, Hi = 0.9795;      // Umkehrpunkte der Nadel (gemessen)
    double[] ts = new double[8], us = new double[8];
    int n = 0, dir = 0;
    double lastT = -1, lastP, zone = -1, width;
    public double Speed;                        // Anteil der Leiste pro ms, mit Vorzeichen
    public double Zone { get { return zone; } }

    public void Reset() { Restart(); zone = -1; Speed = 0; }
    void Restart() { n = 0; dir = 0; lastT = -1; }

    // Liefert die ms bis zur Mitte, oder -1, wenn noch keine Aussage moeglich ist
    public double Next(double t, double p, double z, double w)
    {
        bool covered = Math.Abs(p - z) < w / 2 + 0.02;                   // Nadel verfaelscht die Zone
        if (zone < 0) { zone = z; width = w; }
        else if (Math.Abs(z - zone) > 0.03 || (!covered && Math.Abs(w - width) > 0.02)) { Restart(); zone = z; width = w; }
        else if (!covered) { zone = z; width = w; }

        if (lastT >= 0 && t - lastT > 60) Restart();                     // Luecke: neu messen
        if (lastT < 0) { lastT = t; lastP = p; Add(t, p); return -1; }
        double d = p - lastP;
        if (t - lastT < 8) return -1;                                    // noch dasselbe Bild
        int nd = d > 0 ? 1 : -1;
        if (dir != 0 && nd != dir)
        {
            double wall = dir > 0 ? Hi : Lo;
            if (n > 1) n--;                                              // Punkt direkt am Rand ist mehrdeutig
            for (int i = 0; i < n; i++) us[i] = 2 * wall - us[i];        // alte Punkte an der Wand spiegeln
        }
        dir = nd; lastT = t; lastP = p;
        Add(t, p);
        if (n < 3) return -1;
        double mt = 0, mu = 0, a = 0, b = 0;
        for (int i = 0; i < n; i++) { mt += ts[i] / n; mu += us[i] / n; }
        for (int i = 0; i < n; i++) { a += (ts[i] - mt) * (us[i] - mu); b += (ts[i] - mt) * (ts[i] - mt); }
        double v = a / b;
        if (Math.Sign(v) != dir || Math.Abs(v) < 0.0003 || Math.Abs(v) > 0.006) return -1;
        Speed = v;
        double now = mu + v * (t - mt), way = (zone - now) * dir;
        if (way < 0) { double edge = dir > 0 ? Hi : Lo; way = (edge - now) * dir + Math.Abs(edge - zone); }
        return way / Math.Abs(v);
    }

    void Add(double t, double u)
    {
        if (n == 8) { for (int i = 0; i < 7; i++) { ts[i] = ts[i + 1]; us[i] = us[i + 1]; } n = 7; }
        ts[n] = t; us[n] = u; n++;
    }

    // Lohnt sich ein Klick in diesem Bild? Nur, wenn die Nadel im passenden Spielbild nah genug an der Mitte ist.
    public bool ShouldClick(double ms, int lead, double precision)
    {
        return ms >= 0 && Math.Abs(ms - lead) * Math.Abs(Speed) <= precision * width;
    }
}

public static class Hantel
{
    public const double ClickPhase = 5;         // ms nach dem Bildwechsel: hier zaehlt der Klick immer im selben Spielbild

    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
    [DllImport("user32.dll")] static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm.dll")] static extern uint timeEndPeriod(uint ms);

    // Lage der Leiste, gemessen an einem Bild mit 1456 x 819 Pixeln (unten mittig verankert)
    public static Rectangle Bar(int w, int h)
    {
        double s = h / 819.0;
        return new Rectangle((int)Math.Round(w / 2.0 + (449 - 728) * s), (int)Math.Round(641 * s),
                             (int)Math.Round(558 * s), (int)Math.Round(40 * s));
    }

    static int[] Pixels(Bitmap b)
    {
        BitmapData d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
        int[] p = new int[b.Width * b.Height];
        Marshal.Copy(d.Scan0, p, 0, p.Length);
        b.UnlockBits(d);
        return p;
    }

    static bool Bright(int c) { return ((c >> 16) & 255) > 215 && ((c >> 8) & 255) > 205 && (c & 255) > 150; }
    static bool Dark(int c) { return ((c >> 16) & 255) < 110 && ((c >> 8) & 255) < 100 && (c & 255) < 90; }

    static void LongestRun(int[] p, int w, int y, out int start, out int len)
    {
        start = 0; len = 0; int s = -1;
        for (int x = 0; x <= w; x++)
        {
            bool on = x < w && Bright(p[y * w + x]);
            if (on && s < 0) s = x;
            if (!on && s >= 0) { if (x - s > len) { len = x - s; start = s; } s = -1; }
        }
    }

    // Positionen als Anteil der Leistenbreite (0 = links, 1 = rechts)
    public static bool Analyze(Bitmap b, out double needle, out double zone, out double zoneWidth)
    {
        needle = zone = zoneWidth = -1;
        int w = b.Width, h = b.Height;
        int[] p = Pixels(b);
        int top = (int)(h * 0.09), mid = h / 2, dark = 0, s, n;
        for (int x = 0; x < w; x++) if (Dark(p[top * w + x])) dark++;
        if (dark < w * 0.8) return false;                      // Leiste nicht sichtbar
        LongestRun(p, w, top, out s, out n);                   // ueber der Farbzone ist nur die Nadel hell
        if (n < 2 || n > w * 0.04) return false;
        needle = (s + n / 2.0) / w;
        LongestRun(p, w, mid, out s, out n);
        if (n < w * 0.018) return false;                       // nur die Nadel, keine helle Zone
        zone = (s + n / 2.0) / w; zoneWidth = (double)n / w;
        return true;
    }

    public static void Test(string file)
    {
        using (Bitmap full = new Bitmap(file))
        using (Bitmap b = full.Clone(Bar(full.Width, full.Height), PixelFormat.Format32bppRgb))
        {
            double a, z, zw;
            bool ok = Analyze(b, out a, out z, out zw);
            Console.WriteLine("Bild {0}x{1} erkannt={2} Nadel={3:F3} Zone={4:F3} Breite={5:F3}", full.Width, full.Height, ok, a, z, zw);
        }
    }

    static IntPtr lastWindow; static bool lastIsGame;
    static bool IsGame(IntPtr h)
    {
        if (h == IntPtr.Zero) return false;
        if (h == lastWindow) return lastIsGame;
        uint pid; GetWindowThreadProcessId(h, out pid);
        bool g = false;
        try { using (Process q = Process.GetProcessById((int)pid)) g = q.ProcessName == "Pyramid"; } catch { }
        lastWindow = h; lastIsGame = g;
        return g;
    }

    static bool Pressed(int key, ref bool was)
    {
        bool now = (GetAsyncKeyState(key) & 0x8000) != 0;
        bool hit = now && !was; was = now; return hit;
    }

    public static void Run(int lead, bool readOnly, int seconds, string logFile, double precision)
    {
        SetProcessDPIAware();
        timeBeginPeriod(1);
        Stopwatch sw = Stopwatch.StartNew();
        bool active = readOnly, k7 = false, k8 = false;
        double pauseUntil = 0, lastPrint = -1000;
        int frames = 0, seen = 0, clicks = 0;
        Bitmap bmp = null; Graphics g = null;
        Predictor pred = new Predictor();
        System.Text.StringBuilder log = new System.Text.StringBuilder();
        System.Globalization.CultureInfo inv = System.Globalization.CultureInfo.InvariantCulture;
        System.IO.File.WriteAllText(logFile, "ms,nadel,zone,breite,tempo,maus,klick\r\n");
        try
        {
            while (seconds <= 0 || sw.Elapsed.TotalSeconds < seconds)
            {
                if (Pressed(0x77, ref k8)) break;
                if (Pressed(0x76, ref k7) && !readOnly)
                {
                    active = !active; pred.Reset();
                    Console.WriteLine(active ? "AN" : "AUS");
                    Console.Beep(active ? 900 : 500, 120);
                }
                IntPtr win = GetForegroundWindow();
                if (!active || !IsGame(win)) { pred.Reset(); Thread.Sleep(20); continue; }

                RECT r; POINT o = new POINT();
                GetClientRect(win, out r); ClientToScreen(win, ref o);
                if (r.R < 200 || r.B < 200) { Thread.Sleep(50); continue; }
                Rectangle bar = Bar(r.R, r.B);
                if (bmp == null || bmp.Width != bar.Width || bmp.Height != bar.Height)
                {
                    if (g != null) g.Dispose();
                    if (bmp != null) bmp.Dispose();
                    bmp = new Bitmap(bar.Width, bar.Height, PixelFormat.Format32bppRgb);
                    g = Graphics.FromImage(bmp);
                }
                g.CopyFromScreen(o.X + bar.X, o.Y + bar.Y, 0, 0, bmp.Size);      // wartet auf den Bildwechsel
                double t = sw.Elapsed.TotalMilliseconds, pos, zone, width;
                frames++;
                if (!Analyze(bmp, out pos, out zone, out width)) { pred.Reset(); Thread.Sleep(5); continue; }
                seen++;
                double ms = pred.Next(t, pos, zone, width);
                if (readOnly && t - lastPrint > 250)
                {
                    lastPrint = t;
                    Console.WriteLine("Nadel={0:F3} Zone={1:F3} Breite={2:F3} Tempo={3:F2}/s", pos, zone, width, pred.Speed * 1000);
                }
                log.AppendFormat(inv, "{0:F1},{1:F4},{2:F4},{3:F4},{4:F3},{5},0\r\n", t, pos, zone, width, pred.Speed * 1000, (GetAsyncKeyState(1) & 0x8000) != 0 ? 1 : 0);
                if (readOnly || t < pauseUntil || !pred.ShouldClick(ms, lead, t - pauseUntil > 2500 ? precision * 1.6 : precision)) continue;   // nach langem Warten etwas grosszuegiger

                while (sw.Elapsed.TotalMilliseconds < t + ClickPhase) Thread.SpinWait(50);
                if (GetForegroundWindow() != win) continue;
                mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
                Thread.Sleep(25);
                mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
                clicks++;
                log.AppendFormat(inv, "{0:F1},{1:F4},{2:F4},{3:F4},{4:F3},1,1\r\n", t + ClickPhase, pos, zone, width, pred.Speed * 1000);
                System.IO.File.AppendAllText(logFile, log.ToString()); log.Clear();
                pauseUntil = sw.Elapsed.TotalMilliseconds + 250;
            }
        }
        finally
        {
            timeEndPeriod(1);
            System.IO.File.AppendAllText(logFile, log.ToString());
            if (g != null) g.Dispose();
            if (bmp != null) bmp.Dispose();
            Console.WriteLine("Beendet. Bilder={0}, Leiste erkannt={1}, Klicks={2}", frames, seen, clicks);
        }
    }
}
'@

if ($NurLaden) { return }
if ($TestBild) { [Hantel]::Test($TestBild); return }
Write-Host "Hantel-Helfer: F7 = an/aus, F8 = beenden. Vorlauf: $Vorlauf ms"
[Hantel]::Run($Vorlauf, [bool]$NurAnzeigen, $Sekunden, $Log, $Genau)
