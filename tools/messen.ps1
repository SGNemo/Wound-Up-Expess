<#
Misst den Release-Export: Startzeit, CPU, RAM, GPU, Ruckler. Läuft mit Windows PowerShell 5.1 und PowerShell 7,
unabhängig von der Windows-Sprache.

  .\tools\messen.ps1 -Ablauf vergleich
      klein, beide Renderer, je 2 Minuten, dazu je ein Screenshot
  .\tools\messen.ps1 -Ablauf zustaende -Renderer gl_compatibility
      gross, klein, minimiert, je 10 Minuten
  .\tools\messen.ps1 -Zustand klein -Renderer forward_plus -Dauer 60
      Einzelmessung, nur Ausgabe auf der Konsole

vergleich und zustaende schreiben ihre Tabellen in docs/messung-paket-1.md.
Währenddessen den PC in Ruhe lassen und das Spielfenster nicht anfassen.
#>
param(
    [ValidateSet('einzeln', 'vergleich', 'zustaende')][string]$Ablauf = 'einzeln',
    [ValidateSet('gross', 'klein', 'minimiert')][string]$Zustand = 'klein',
    [ValidateSet('gl_compatibility', 'forward_plus')][string]$Renderer = 'gl_compatibility',
    [int]$Dauer = 0,
    [int]$Aufwaermen = 15,
    [string]$Exe = ''
)
$ErrorActionPreference = 'Stop'
$wurzel = Split-Path -Parent $PSScriptRoot
if (-not $Exe) { $Exe = Join-Path $wurzel 'build\windows\wound-up-express.exe' }
if (-not (Test-Path $Exe)) { throw "Release-Export fehlt: $Exe" }
$Exe = (Resolve-Path $Exe).Path
$bericht = Join-Path $wurzel 'docs\messung-paket-1.md'
$bildordner = Join-Path $wurzel 'docs\messung'
$logordner = Join-Path $wurzel 'build\messung'
New-Item -ItemType Directory -Force $bildordner, $logordner | Out-Null

# GPU über die Windows-Schnittstelle PDH. PdhAddEnglishCounter nimmt englische Namen
# auf jeder Windows-Sprache an, anders als Get-Counter.
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public class GpuZaehler : IDisposable {
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)]
    static extern uint PdhOpenQuery(string source, IntPtr user, out IntPtr query);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)]
    static extern uint PdhAddEnglishCounter(IntPtr query, string path, IntPtr user, out IntPtr counter);
    [DllImport("pdh.dll")]
    static extern uint PdhCollectQueryData(IntPtr query);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)]
    static extern uint PdhGetFormattedCounterArray(IntPtr counter, uint format, ref uint size, ref uint count, IntPtr buffer);
    [DllImport("pdh.dll")]
    static extern uint PdhCloseQuery(IntPtr query);

    [StructLayout(LayoutKind.Sequential)]
    struct Item { public IntPtr Name; public uint Status; public double Value; }

    const uint FormatDouble = 0x200, MoreData = 0x800007D2;
    IntPtr query, counter;

    public GpuZaehler(int pid) {
        Check(PdhOpenQuery(null, IntPtr.Zero, out query), "PdhOpenQuery");
        Check(PdhAddEnglishCounter(query, "\\GPU Engine(pid_" + pid + "_*)\\Utilization Percentage", IntPtr.Zero, out counter), "PdhAddEnglishCounter");
        PdhCollectQueryData(query);
    }

    static void Check(uint status, string what) {
        if (status != 0) throw new Exception(what + " 0x" + status.ToString("X8"));
    }

    // Mittel seit dem letzten Aufruf. Wie im Task-Manager zählt die am stärksten
    // belastete Engine-Art. -1, wenn Windows keinen Wert liefert.
    public double Lesen() {
        if (PdhCollectQueryData(query) != 0) return -1;
        uint size = 0, count = 0;
        if (PdhGetFormattedCounterArray(counter, FormatDouble, ref size, ref count, IntPtr.Zero) != MoreData) return -1;
        IntPtr buffer = Marshal.AllocHGlobal((int)size);
        try {
            if (PdhGetFormattedCounterArray(counter, FormatDouble, ref size, ref count, buffer) != 0) return -1;
            var sums = new Dictionary<string, double>();
            int valid = 0;
            for (int i = 0; i < count; i++) {
                var item = (Item)Marshal.PtrToStructure(new IntPtr(buffer.ToInt64() + i * Marshal.SizeOf(typeof(Item))), typeof(Item));
                if (item.Status > 1) continue;
                valid++;
                string name = Marshal.PtrToStringUni(item.Name);
                int luid = name.IndexOf("luid_"), eng = name.IndexOf("_eng_");
                int type = name.IndexOf("engtype_");
                string key = (luid >= 0 && eng > luid ? name.Substring(luid, eng - luid) : "") + (type >= 0 ? name.Substring(type) : name);
                double old; sums.TryGetValue(key, out old);
                sums[key] = old + item.Value;
            }
            if (valid == 0) return -1;
            double max = 0;
            foreach (double v in sums.Values) max = Math.Max(max, v);
            return max;
        } finally { Marshal.FreeHGlobal(buffer); }
    }

    public void Dispose() { PdhCloseQuery(query); }
}
'@

$kerne = [int](Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors

function Zahl($wert, [string]$format = '0.00') {
    if ($null -eq $wert) { return 'offen' }
    return ([double]$wert).ToString($format, [Globalization.CultureInfo]::GetCultureInfo('de-DE'))
}

# Privater Arbeitssatz wie in der Task-Manager-Spalte "Arbeitsspeicher".
# CIM-Klassen und ihre Felder heißen auf jeder Windows-Sprache gleich.
function PrivaterSpeicher([int]$id) {
    $p = Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess=$id" -ErrorAction SilentlyContinue
    if ($p) { return $p.WorkingSetPrivate / 1MB }
    return $null
}

function Starten([string[]]$parameter, [string]$log) {
    if (Test-Path $log) { Remove-Item $log }
    $alle = @('--rendering-method', $script:laufRenderer, '--log-file', "`"$log`"", '--') + $parameter
    return Start-Process -FilePath $Exe -ArgumentList $alle -PassThru
}

function Beenden($prozess, [int]$sekunden) {
    if (-not $prozess.WaitForExit($sekunden * 1000)) {
        $prozess.Kill()
        throw 'Das Spiel hat sich nicht selbst beendet.'
    }
}

function LogPruefen([string]$log, [string]$renderer) {
    $zeilen = @(Get-Content $log -Encoding UTF8)
    $fehler = @($zeilen | Where-Object { $_ -match 'ERROR:|WARNING:' })
    if ($fehler.Count) { Write-Warning ("Meldungen im Log ${log}:`n" + ($fehler -join "`n")) }
    $kopf = $zeilen | Where-Object { $_ -match '^renderer=' } | Select-Object -First 1
    if ($kopf -notmatch "^renderer=$renderer ") { throw "Falscher Renderer aktiv: $kopf" }
    return @{ Zeilen = $zeilen; Fehler = $fehler.Count; Kopf = $kopf }
}

# Zahlen aus einer Zeile wie "start ladebild=0.6 bereit=4.1". Fehlt sie, ist das Ergebnis leer.
function Werte($zeilen, [string]$name) {
    $werte = @{}
    $zeile = $zeilen | Where-Object { $_ -match "^$name " } | Select-Object -Last 1
    foreach ($m in [regex]::Matches("$zeile", '(\w+)=([\d.]+)')) {
        $werte[$m.Groups[1].Value] = [double]::Parse($m.Groups[2].Value, [Globalization.CultureInfo]::InvariantCulture)
    }
    return $werte
}

function Messen([string]$zustand, [string]$renderer, [int]$dauer) {
    $script:laufRenderer = $renderer
    $log = Join-Path $logordner "$zustand-$renderer.log"
    Write-Host "Messe $zustand / $renderer, $dauer s nach $Aufwaermen s Aufwärmen ..."
    $prozess = Starten @("--zustand=$zustand", '--fahrt', "--dauer=$($Aufwaermen + $dauer + 5)") $log
    $null = $prozess.Handle
    Start-Sleep -Seconds $Aufwaermen
    if ($prozess.HasExited) { throw "Das Spiel ist abgestürzt, siehe $log" }

    $gpu = $null
    try { $gpu = New-Object GpuZaehler $prozess.Id } catch { Write-Warning "GPU nicht messbar: $_" }
    $ram = @(); $satz = @(); $gpuWerte = @()
    $prozess.Refresh()
    $cpuVorher = $prozess.TotalProcessorTime.TotalMilliseconds
    $uhr = [Diagnostics.Stopwatch]::StartNew()
    while ($uhr.Elapsed.TotalSeconds -lt $dauer) {
        Start-Sleep -Milliseconds ([Math]::Max(1, [Math]::Min(5000, $dauer * 1000 - $uhr.ElapsedMilliseconds)))
        $prozess.Refresh()
        if ($prozess.HasExited) { throw "Das Spiel endete während der Messung, siehe $log" }
        $satz += $prozess.WorkingSet64 / 1MB
        $wert = PrivaterSpeicher $prozess.Id
        if ($null -ne $wert) { $ram += $wert }
        if ($gpu) { $wert = $gpu.Lesen(); if ($wert -ge 0) { $gpuWerte += $wert } }
    }
    $prozess.Refresh()
    $cpuZeit = $prozess.TotalProcessorTime.TotalMilliseconds - $cpuVorher
    $cpu = 100.0 * $cpuZeit / $uhr.ElapsedMilliseconds / $kerne
    if ($gpu) { $gpu.Dispose() }
    Beenden $prozess 60

    $ergebnis = LogPruefen $log $renderer
    $zustaende = @($ergebnis.Zeilen | Where-Object { $_ -match '^zustand=' })
    if ($zustaende[-1] -notmatch "^zustand=$zustand ") { throw "Falscher Zustand am Ende: $($zustaende[-1])" }
    $ende = $ergebnis.Zeilen | Where-Object { $_ -match '^ende ' } | Select-Object -Last 1
    $bilder = $null
    if ($ende -match 'sekunden=([\d.]+) .*bilder=(\d+)') {
        $bilder = [int]$Matches[2] / [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)
    }
    $start = Werte $ergebnis.Zeilen 'start'
    $ruckler = Werte $ergebnis.Zeilen 'ruckler'
    $r = [pscustomobject]@{
        Zustand = $zustand; Renderer = $renderer; Dauer = $dauer; CPU = $cpu
        RAM = $(if ($ram.Count) { ($ram | Measure-Object -Average).Average })
        RAMmax = $(if ($ram.Count) { ($ram | Measure-Object -Maximum).Maximum })
        Arbeitssatz = ($satz | Measure-Object -Average).Average
        GPU = $(if ($gpuWerte.Count) { ($gpuWerte | Measure-Object -Average).Average })
        FPS = $bilder; Ladebild = $start['ladebild']; Bereit = $start['bereit']; Pause = $start['pause']
        Median = $ruckler['median']; P99 = $ruckler['p99']; Max = $ruckler['max']; Ueber50 = $ruckler['ueber50']
        Meldungen = $ergebnis.Fehler; Kopf = $ergebnis.Kopf
    }
    Write-Host ('  CPU {0} %  RAM {1} MB  GPU {2} %  {3} Bilder/s' -f (Zahl $r.CPU), (Zahl $r.RAM '0'), (Zahl $r.GPU), (Zahl $r.FPS '0.0'))
    Write-Host ('  Spielbereit nach {0} s, längste Pause {1} s  Bildabstand {2} ms, längster {3} ms, {4} über 50 ms' -f (Zahl $r.Bereit '0.0'), (Zahl $r.Pause '0.0'), (Zahl $r.Median '0.0'), (Zahl $r.Max '0.0'), (Zahl $r.Ueber50 '0'))
    return $r
}

# Eigener kurzer Lauf, damit das Speichern des Bilds keine Messung stört.
function Screenshot([string]$zustand, [string]$renderer) {
    $script:laufRenderer = $renderer
    $bild = Join-Path $bildordner "$zustand-$renderer.png"
    $log = Join-Path $logordner "bild-$zustand-$renderer.log"
    Beenden (Starten @("--zustand=$zustand", '--fahrt', '--dauer=6', "`"--screenshot=$bild`"") $log) 60
    $null = LogPruefen $log $renderer
    if (-not (Test-Path $bild)) { throw "Screenshot fehlt: $bild" }
    Write-Host "  Bild: $bild"
}

function Tabelle($ergebnisse) {
    $zeilen = @('| Zustand | Renderer | Dauer | CPU gesamt | RAM Mittel / Max | Arbeitssatz | GPU | Bilder/s | Fehler/Warnungen |',
        '|---|---|---|---|---|---|---|---|---|')
    foreach ($r in $ergebnisse) {
        $zeilen += '| {0} | {1} | {2} s | {3} % | {4} / {5} MB | {6} MB | {7} % | {8} | {9} |' -f $r.Zustand, $r.Renderer, $r.Dauer,
            (Zahl $r.CPU), (Zahl $r.RAM '0'), (Zahl $r.RAMmax '0'), (Zahl $r.Arbeitssatz '0'), (Zahl $r.GPU), (Zahl $r.FPS '0.0'), $r.Meldungen
    }
    $zeilen += @('', '| Zustand | Renderer | Ladebild steht | Spielbereit | Längste Pause beim Laden | Bildabstand Median / 99 % / längster | Über 50 ms |',
        '|---|---|---|---|---|---|---|')
    foreach ($r in $ergebnisse) {
        # Minimiert läuft das Spiel absichtlich nur wenige Male je Sekunde.
        $takt = if ($r.Zustand -eq 'minimiert') { '– | –' } else {
            '{0} / {1} / {2} ms | {3}' -f (Zahl $r.Median '0.0'), (Zahl $r.P99 '0.0'), (Zahl $r.Max '0.0'), (Zahl $r.Ueber50 '0') }
        $zeilen += '| {0} | {1} | {2} s | {3} s | {4} s | {5} |' -f $r.Zustand, $r.Renderer, (Zahl $r.Ladebild '0.0'), (Zahl $r.Bereit '0.0'), (Zahl $r.Pause '0.0'), $takt
    }
    return $zeilen
}

function PcDaten($ergebnisse) {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $os = Get-CimInstance Win32_OperatingSystem
    $gpus = @(Get-CimInstance Win32_VideoController | ForEach-Object {
            '{0} (Treiber {1}, {2}x{3} bei {4} Hz)' -f $_.Name, $_.DriverVersion, $_.CurrentHorizontalResolution, $_.CurrentVerticalResolution, $_.CurrentRefreshRate })
    return @(
        "- Gemessen: $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
        "- CPU: $($cpu.Name.Trim()), $kerne logische Prozessoren",
        "- RAM: $(Zahl ((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB) '0.0') GB",
        "- Grafik: $($gpus -join '; ')",
        "- Windows: $($os.Caption) $($os.Version)",
        "- Vom Spiel gemeldet: $(@($ergebnisse | ForEach-Object { $_.Kopf } | Select-Object -Unique) -join '; ')")
}

# Ersetzt den Text zwischen den Marken im Bericht.
function Eintragen([string]$marke, [string[]]$zeilen) {
    $text = [IO.File]::ReadAllText($bericht)
    $anfang = "<!-- $marke -->"; $schluss = "<!-- /$marke -->"
    $a = $text.IndexOf($anfang); $s = $text.IndexOf($schluss)
    if ($a -lt 0 -or $s -lt $a) { throw "Marke $marke fehlt in $bericht" }
    $neu = $text.Substring(0, $a + $anfang.Length) + "`n" + ($zeilen -join "`n") + "`n" + $text.Substring($s)
    [IO.File]::WriteAllText($bericht, $neu, (New-Object Text.UTF8Encoding $false))
}

switch ($Ablauf) {
    'einzeln' {
        if (-not $Dauer) { $Dauer = 60 }
        Messen $Zustand $Renderer $Dauer | Format-List
    }
    'vergleich' {
        if (-not $Dauer) { $Dauer = 120 }
        $ergebnisse = foreach ($r in 'gl_compatibility', 'forward_plus') {
            Messen 'klein' $r $Dauer
            Screenshot 'klein' $r
        }
        $bilder = @('', '| Compatibility | Forward+ |', '|---|---|',
            '| ![Compatibility](messung/klein-gl_compatibility.png) | ![Forward+](messung/klein-forward_plus.png) |')
        Eintragen 'vergleich' ((Tabelle $ergebnisse) + $bilder)
        Eintragen 'pc' (PcDaten $ergebnisse)
    }
    'zustaende' {
        if (-not $Dauer) { $Dauer = 600 }
        $ergebnisse = foreach ($z in 'gross', 'klein', 'minimiert') { Messen $z $Renderer $Dauer }
        Screenshot 'gross' $Renderer
        Eintragen 'zustaende' ((Tabelle $ergebnisse) + @('', "![Gross](messung/gross-$Renderer.png)"))
        Eintragen 'pc' (PcDaten $ergebnisse)
    }
}
