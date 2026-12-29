# pyramide-hantel

Kleines Windows-Skript für das Hanteltraining in „How They Built the Pyramids“. Es liest die Leiste am Bildschirm aus und klickt, wenn die Nadel in der weißen Zone ist.

## Benutzung

1. `Hantel-Helfer.bat` doppelklicken und das Fenster offen lassen.
2. Im Spiel das Hanteln mit E starten.
3. **F7** schaltet an und aus, **F8** beendet das Skript.

Geklickt wird nur, wenn das Spiel im Vordergrund und die Leiste sichtbar ist. Die Leertaste zum Einrasten drückst du selbst.

## Einstellungen

| Option | Standard | Bedeutung |
| --- | --- | --- |
| `-Vorlauf` | 40 | So viele Millisekunden nach dem gelesenen Bild soll die Nadel in der Mitte sein. Klicks zu spät: erhöhen. Zu früh: senken. |
| `-Genau` | 0.5 | Erlaubte Abweichung in Breiten der weißen Zone. Kleiner ist sicherer, aber langsamer. |
| `-NurAnzeigen` | aus | Liest nur mit und klickt nie. |

Beispiel: `Hantel-Helfer.bat -Vorlauf 43`

Messwerte und Klicks landen in `Hantel-Log.csv` neben dem Skript.

## Grenzen

- Die Position der Leiste ist für 16:9 ausgelegt.
- Im exklusiven Vollbild kann das Auslesen scheitern, dann hilft „Randloses Fenster“.
- Eingestellt und gemessen bei 60 Bildern pro Sekunde.
- Bei hohen Kombos wird die Nadel schneller und die Zone schmaler. Einzelne Fehlklicks sind möglich.