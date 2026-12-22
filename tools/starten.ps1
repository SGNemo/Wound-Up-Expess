<#
Startet das Spiel aus dem Quellcode, ohne Export und ohne installiertes Godot.
Aufruf über SPIELEN.cmd oder NEU-ANFANGEN.cmd im Hauptordner.

Beim ersten Mal lädt das Skript das offizielle Godot nach build\godot. Nach einem
git pull bereitet es geänderte Dateien selbst neu auf.

  -Neu       legt den Spielstand beiseite und fängt von vorn an
  -Warten    wartet, bis das Spiel zu ist, und gibt dessen Rückgabewert weiter
  -Projekt   startet statt des Spiels einen Prototyp, Pfad ab dem Hauptordner
  -Argumente eigene Startparameter, mit Leerzeichen getrennt, siehe app/launch_options.gd
#>
param(
    [switch]$Neu,
    [switch]$Warten,
    [string]$Projekt = '',
    [string]$Argumente = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # sonst lädt Windows PowerShell sehr langsam

$version = '4.8-stable'
$pruefsumme = '77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a'

$wurzel = Split-Path -Parent $PSScriptRoot
$start = if ($Projekt) { Join-Path $wurzel $Projekt } else { $wurzel }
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
    $dateien = @(Get-ChildItem -LiteralPath $start -File)
    if (-not $Projekt) {
        foreach ($name in 'app', 'core', 'modules', 'tests', 'tools') {
            $dateien += Get-ChildItem -LiteralPath (Join-Path $wurzel $name) -File -Recurse
        }
    }
    # Diese Dateien schreibt Godot beim Aufbereiten selbst.
    $dateien = $dateien | Where-Object { $_.Extension -notin '.uid', '.import' } | Sort-Object FullName
    ($dateien | ForEach-Object { "$($_.FullName)|$($_.LastWriteTimeUtc.Ticks)" }) -join "`n"
}

try {
    if (-not ((Test-Path -LiteralPath $godot) -and (Test-Path -LiteralPath $konsole))) { Hole-Godot }

    # Zwei Spiele zugleich würden sich den Spielstand gegenseitig überschreiben.
    if (-not $Projekt -and (Get-Process | Where-Object { $_.Path -eq $godot })) {
        throw 'Das Spiel läuft schon, vielleicht als kleines Fenster oder minimiert. Bitte erst schließen.'
    }

    $merker = Join-Path $ordner $(if ($Projekt) { "aufbereitet-$(Split-Path -Leaf $Projekt).txt" } else { 'aufbereitet.txt' })
    $stand = Lies-Stand
    $alt = if (Test-Path -LiteralPath $merker) { [IO.File]::ReadAllText($merker) } else { '' }
    if ($stand -ne $alt -or -not (Test-Path -LiteralPath (Join-Path $start '.godot'))) {
        Write-Host 'Bereite geänderte Dateien auf ...'
        & $konsole --headless --path $start --import | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Aufbereiten fehlgeschlagen (Fehler $LASTEXITCODE)." }
        [IO.File]::WriteAllText($merker, $stand)
    }

    if ($Neu) { $Argumente += ' --neu' }
    $liste = @('--path', "`"$start`"")
    if ($Argumente.Trim()) { $liste += '--', $Argumente.Trim() }
    Write-Host 'Los geht''s!'
    $spiel = Start-Process -FilePath $godot -ArgumentList $liste -WorkingDirectory $start -PassThru -Wait:$Warten
    if ($Warten) { exit $spiel.ExitCode }
} catch {
    Write-Host ''
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
