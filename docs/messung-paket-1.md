# Messung Paket 1

**Stand:** Der Renderer-Vergleich auf dem Ziel-PC ist gemessen. Die drei Zustände je 10 Minuten sind noch offen.

## Messen

Export bauen (siehe `CLAUDE.md`), dann in PowerShell im Projektordner:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\messen.ps1 -Ablauf vergleich
powershell -ExecutionPolicy Bypass -File .\tools\messen.ps1 -Ablauf zustaende -Renderer gl_compatibility
```

Der erste Befehl dauert rund 5 Minuten, der zweite rund 31. Mit `-Renderer forward_plus` misst der zweite den anderen Renderer. Das Skript trägt Tabellen (auch Startzeit und Ruckler), PC-Daten und Screenshots selbst in diese Datei ein. PC währenddessen in Ruhe lassen.

## PC-Daten
<!-- pc -->
- Gemessen: 2026-12-22 12:53
- CPU: AMD Ryzen 5 7600X 6-Core Processor, 12 logische Prozessoren
- RAM: 31,1 GB
- Grafik: AMD Radeon RX 9070 (Treiber 32.0.32031.5009, 2560x1440 bei 143 Hz); AMD Radeon(TM) Graphics (Treiber 32.0.21045.35002, 1920x1080 bei 144 Hz)
- Windows: Microsoft Windows 11 Pro 10.0.26300
- Vom Spiel gemeldet: renderer=gl_compatibility treiber=opengl3 grafik=AMD Radeon RX 9070; renderer=forward_plus treiber=vulkan grafik=AMD Radeon RX 9070
<!-- /pc -->

## Renderer-Vergleich: klein, je 2 Minuten
<!-- vergleich -->
| Zustand | Renderer | Dauer | CPU gesamt | RAM Mittel / Max | Arbeitssatz | GPU | Bilder/s | Fehler/Warnungen |
|---|---|---|---|---|---|---|---|---|
| klein | gl_compatibility | 120 s | 0,40 % | 170 / 188 MB | 254 MB | 0,77 % | 14,7 | 0 |
| klein | forward_plus | 120 s | 0,33 % | 731 / 731 MB | 849 MB | 0,99 % | 14,9 | 0 |

| Compatibility | Forward+ |
|---|---|
| ![Compatibility](messung/klein-gl_compatibility.png) | ![Forward+](messung/klein-forward_plus.png) |
<!-- /vergleich -->

Gemessen mit 15 FPS. Danach wurde das kleine Fenster auf 30 FPS angehoben, weil der Zug auf dem Ziel-PC sichtbar stotterte. Der Verbrauch mit 30 FPS ist noch offen und wird mit den drei Zuständen gemessen.

**Renderer-Wahl: Compatibility.** Forward+ belegt 731 MB und verfehlt damit das RAM-Ziel von 500 MB, Compatibility kommt mit 170 MB aus und braucht etwas weniger GPU. Bei der CPU liegt Forward+ knapp vorn (0,33 % gegen 0,40 %), beide weit unter dem Ziel von 5 %. Das Blech sieht in Compatibility nicht deutlich schlechter aus: Der Lack wirkt kräftiger, nur das Messing ist dunkler.

## Drei Zustände, je 10 Minuten
<!-- zustaende -->
offen
<!-- /zustaende -->

| Ziel | CPU | RAM | Ergebnis |
|---|---|---|---|
| klein | unter 5 % | unter 500 MB | offen |
| minimiert | unter 1 % | unter 500 MB | offen |
| gross | nur messen | nur messen | offen |

## So wird gemessen

- **CPU**: verbrauchte Prozessorzeit geteilt durch Messdauer und Zahl der logischen Prozessoren. Das entspricht der Spalte „CPU“ im Task-Manager unter „Details“. Der Reiter „Prozesse“ rechnet je nach Windows-Version den Turbotakt ein und kann höher liegen.
- **RAM**: privater Arbeitssatz, wie im Task-Manager. „Arbeitssatz“ enthält zusätzlich geteilte Bibliotheken.
- **GPU**: Auslastung der am stärksten belasteten Engine-Art durch das Spiel, Mittel über die Messdauer.
- **Bilder/s**: vom Spiel selbst gezählt, über den ganzen Lauf mit Aufwärmzeit.
- Vor jeder Messung laufen 15 Sekunden Aufwärmzeit. Screenshots entstehen in einem eigenen Lauf.

## Probelauf auf einem Windows-Rechner von GitHub (zählt nicht als Messung)

Prüft nur, dass Export, Fensterwechsel und Messskript unter Windows funktionieren. Der Rechner hat **keine Grafikkarte**: Der Prozessor rechnet jedes Bild selbst, darum sagen CPU und GPU bei „klein“ und „gross“ nichts über einen normalen PC. Messdauer nur 20 Sekunden.

Windows Server 2025 (10.0.26100, englisch), AMD EPYC 9V45, 4 logische Prozessoren, 16 GB RAM, 2026-12-22.

| Zustand | Renderer | CPU gesamt | RAM Mittel | GPU | Bilder/s |
|---|---|---|---|---|---|
| klein | Compatibility | 24,64 % | 114 MB | 19,63 % | 15,0 |
| klein | Forward+ | 72,83 % | 358 MB | 76,44 % | 13,4 |
| gross | Compatibility | 96,74 % | 157 MB | 99,98 % | 15,8 |
| klein (zweiter Lauf) | Compatibility | 24,35 % | 112 MB | 19,78 % | 15,0 |
| minimiert | Compatibility | 0,74 % | 64 MB | 0,00 % | 0,0 |

Einzige Meldungen im Log: Godot wechselte mangels Grafiktreiber auf Ersatztreiber (ANGLE, Direct3D 12).

Vorschaubilder, unter Linux ebenfalls ohne Grafikkarte gerendert. Die Treppchen bei Forward+ kommen vermutlich vom Software-Renderer:

| Compatibility | Forward+ |
|---|---|
| ![Compatibility](messung/vorschau-klein-gl_compatibility.png) | ![Forward+](messung/vorschau-klein-forward_plus.png) |

![Gross, Compatibility](messung/vorschau-gross-gl_compatibility.png)
