$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$versionLine = Get-Content (Join-Path $projectRoot 'pubspec.yaml') |
    Where-Object { $_ -match '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+[0-9]+)?\s*$' } |
    Select-Object -First 1
if (-not $versionLine) {
    throw 'No se pudo encontrar una versión válida en pubspec.yaml.'
}
$null = $versionLine -match '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)'
$version = $Matches[1]

$flutter = Get-Command flutter.bat -ErrorAction SilentlyContinue
if ($flutter) {
    $flutterPath = $flutter.Source
} elseif (Test-Path 'C:\flutter\bin\flutter.bat') {
    $flutterPath = 'C:\flutter\bin\flutter.bat'
} else {
    throw 'No se encontró Flutter. Añade Flutter al PATH o instálalo en C:\flutter.'
}

Push-Location $projectRoot
try {
    & $flutterPath build apk --debug
    if ($LASTEXITCODE -ne 0) {
        throw "La compilación de Flutter falló con código $LASTEXITCODE."
    }
    $outputDir = Join-Path $projectRoot 'build/app/outputs/flutter-apk'
    $source = Join-Path $outputDir 'app-debug.apk'
    $destination = Join-Path $outputDir "hypercheckmate_V$version.apk"
    Copy-Item -LiteralPath $source -Destination $destination -Force
    Write-Host "APK generado: $destination"
} finally {
    Pop-Location
}
