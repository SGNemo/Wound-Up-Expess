<#
Startet das Spiel aus dem Quellcode, ohne Export und ohne installiertes Godot.
Aufruf über SPIELEN.cmd oder NEU-ANFANGEN.cmd im Hauptordner.

Beim ersten Mal lädt das Skript das offizielle Godot nach build\godot. Nach einem
git pull bereitet es geänderte Dateien selbst neu auf.

  -Neu       legt den Spielstand beiseite und fängt von vorn an
  -Warten    wartet, bis das Spiel zu ist, und gibt dessen Rückgabewert weiter
  -Schraeglage  fährt gleich die Schräglage, auch neben dem laufenden Spiel
  -Demos     startet die vier Demos (eigenes Godot-Projekt im Ordner demos)
  -Argumente eigene Startparameter, mit Leerzeichen getrennt, siehe app/launch_options.gd
#>
param(
    [switch]$Neu,
    [switch]$Warten,
    [switch]$Schraeglage,
    [switch]$Demos,
    [string]$Argumente = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # sonst lädt Windows PowerShell sehr langsam

$version = '4.8-stable'
$pruefsumme = '77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a'

$wurzel = Split-Path -Parent $PSScriptRoot
$projekt = if ($Demos) { Join-Path $wurzel 'demos' } else { $wurzel }
$ordner = Join-Path $wurzel "build\godot\$version"
$godot = Join-Path $ordner "Godot_v${version}_win64.exe"
$konsole = Join-Path $ordner "Godot_v${version}_win64_console.exe"

function Hole-Godot {
    Write-Host 'Lade Godot 4.8, nur beim ersten Mal (etwa 70 MB) ...'
    New-Item -ItemType Directory -Force $ordner | Out-Null
    $zip = Join-Path $ordner 'godot.zip'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -OutFile $zip "https://github.com/godotengine/godot/releases/download/$version/Godot_v${version}_win64.exe.zip"
    if ((Get-FileHash -Algorithm SHA512 -LiteralPath $zip).Hash -ne $pruefsumme) {
        Remove-Item -LiteralPath $zip
        throw 'Der Godot-Download ist beschädigt. Bitte noch einmal starten.'
    }
    Expand-Archive -LiteralPath $zip -DestinationPath $ordner -Force
    Remove-Item -LiteralPath $zip
}

# Pfad und Änderungszeit aller Projektdateien. Anders als letztes Mal heißt: neu aufbereiten.
function Lies-Stand {
    $dateien = @(Get-ChildItem -LiteralPath $projekt -File)
    $namen = if ($Demos) { 'bilder', 'figuren', 'fonts', 'modelle', 'sounds', 'textures' } else { 'app', 'core', 'modules', 'schraeglage', 'tests', 'tools' }
    foreach ($name in $namen) {
        $dateien += Get-ChildItem -LiteralPath (Join-Path $projekt $name) -File -Recurse
    }
    # Diese Dateien schreibt Godot beim Aufbereiten selbst.
    $dateien = $dateien | Where-Object { $_.Extension -notin '.uid', '.import' } | Sort-Object FullName
    ($dateien | ForEach-Object { "$($_.FullName)|$($_.LastWriteTimeUtc.Ticks)" }) -join "`n"
}

# Ohne Fokus gibt Windows 11 einem Programm zeitweise nur noch einen Takt von rund 16 ms. Godots
# Bildbegrenzung schläft in diesem Takt, die Bilder kommen dann mal nach 16, mal nach 31 ms, und das
# Spiel ruckelt. Hier sagen wir Windows, dass der feine Takt für das Spiel immer gilt. Ältere
# Windows kennen den Schalter nicht, dort bleibt alles beim Alten.
function Halte-Takt($spiel) {
    try {
        $kernel = Add-Type -PassThru -Namespace WoundUp -Name Takt -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true)]
public static extern bool SetProcessInformation(System.IntPtr process, int infoClass, uint[] info, int size);
'@
        # ProcessPowerThrottling = 4. Version 1, Schalter IGNORE_TIMER_RESOLUTION (4) selbst festlegen: aus (0).
        if ($kernel::SetProcessInformation($spiel.Handle, 4, [uint32[]](1, 4, 0), 12)) { Write-Host 'Gleichmäßiger Takt: an' }
        else { Write-Host 'Gleichmäßiger Takt: geht auf diesem Windows nicht' }
    } catch {
        Write-Host "Gleichmäßiger Takt: $($_.Exception.Message)"  # das Spiel läuft auch ohne
    }
}

try {
    if (-not ((Test-Path -LiteralPath $godot) -and (Test-Path -LiteralPath $konsole))) { Hole-Godot }

    # Zwei Spiele zugleich würden sich den Spielstand gegenseitig überschreiben. Schräglage und Demos fassen ihn nicht an.
    if (-not ($Schraeglage -or $Demos) -and (Get-Process | Where-Object { $_.Path -eq $godot })) {
        throw 'Das Spiel läuft schon, vielleicht als kleines Fenster oder minimiert. Bitte erst schließen.'
    }

    $merker = Join-Path $ordner $(if ($Demos) { 'aufbereitet-demos.txt' } else { 'aufbereitet.txt' })
    $stand = Lies-Stand
    $alt = if (Test-Path -LiteralPath $merker) { [IO.File]::ReadAllText($merker) } else { '' }
    if ($stand -ne $alt -or -not (Test-Path -LiteralPath (Join-Path $projekt '.godot'))) {
        Write-Host 'Bereite geänderte Dateien auf ...'
        & $konsole --headless --path $projekt --import | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Aufbereiten fehlgeschlagen (Fehler $LASTEXITCODE)." }
        [IO.File]::WriteAllText($merker, $stand)
    }

    if ($Neu) { $Argumente += ' --neu' }
    $liste = @('--path', "`"$projekt`"")
    if ($Schraeglage) { $liste += '--audio-driver', 'WASAPI', 'res://schraeglage/main.tscn' }
    if ($Argumente.Trim()) { $liste += '--', $Argumente.Trim() }
    Write-Host 'Los geht''s!'
    $spiel = Start-Process -FilePath $godot -ArgumentList $liste -WorkingDirectory $projekt -PassThru
    $null = $spiel.Handle  # sonst fehlt nachher der Rückgabewert
    Halte-Takt $spiel
    if ($Warten) {
        $spiel.WaitForExit()
        exit $spiel.ExitCode
    }
} catch {
    Write-Host ''
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
