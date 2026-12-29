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
| `-Vorlauf` | 31 | So viele Millisekunden früher wird geklickt. Klicks zu spät: erhöhen. Zu früh: senken. |
| `-Frueh` | 0 | Zielpunkt vor der Mitte, in Breiten der weißen Zone. 0 ist die Mitte, 0.5 der vordere Rand. |
| `-RechtsSpaeter` | 5 | Läuft die Nadel nach rechts, wird so viele Millisekunden später geklickt. |
| `-NurLinksAb` | 0.035 | Ist die weiße Zone schmaler (Anteil der Leiste), wird nur geklickt, wenn die Nadel nach links läuft. 0 schaltet das ab. |
| `-NurAnzeigen` | aus | Liest nur mit und klickt nie. |

Beispiel: `Hantel-Helfer.bat -Vorlauf 28`

Messwerte und Klicks landen in `Hantel-Log.csv` neben dem Skript.

## Grenzen

- Die Position der Leiste ist für 16:9 ausgelegt.
- Im exklusiven Vollbild kann das Auslesen scheitern, dann hilft „Randloses Fenster“.
- Bei hohen Kombos wird die Nadel schneller und die Zone schmaler. Einzelne Fehlklicks sind möglich.