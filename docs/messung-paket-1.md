# Messung Paket 1

**Stand: Die Messungen auf dem Ziel-PC sind offen.** Entwickelt wurde in einem Linux-Container ohne Grafikkarte, von dort aus ist kein Windows-PC erreichbar. Hier stehen darum keine geschätzten Zahlen.

## Messen

Export bauen (siehe `CLAUDE.md`), dann in PowerShell im Projektordner:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\messen.ps1 -Ablauf vergleich
powershell -ExecutionPolicy Bypass -File .\tools\messen.ps1 -Ablauf zustaende -Renderer gl_compatibility
```

Der erste Befehl dauert rund 5 Minuten, der zweite rund 31. Mit `-Renderer forward_plus` misst der zweite den anderen Renderer. Das Skript trägt Tabellen, PC-Daten und Screenshots selbst in diese Datei ein. PC währenddessen in Ruhe lassen.

## PC-Daten
<!-- pc -->
offen
<!-- /pc -->

## Renderer-Vergleich: klein, je 2 Minuten
<!-- vergleich -->
offen
<!-- /vergleich -->

**Renderer-Wahl: offen.** Voreingestellt ist vorläufig Compatibility, ohne Messwert dahinter. Nach dem Vergleich in `project.godot` unter `renderer/rendering_method` festlegen.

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
