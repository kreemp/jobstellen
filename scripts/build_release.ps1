# Builds dist\Jobstellen.apk and dist\JobstellenSetup.exe. Stops on first error.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\build_release.ps1
# Needs flutter on PATH (or FLUTTER_ROOT set) and Inno Setup 6; set $env:ISCC
# to the full path of ISCC.exe if it is not in a standard location.
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    if ($env:FLUTTER_ROOT -and (Test-Path (Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat'))) {
        $env:PATH = "$(Join-Path $env:FLUTTER_ROOT 'bin');$env:PATH"
    }
    else {
        throw 'flutter not found: add the Flutter SDK bin folder to PATH or set FLUTTER_ROOT.'
    }
}

# ISCC.exe: $env:ISCC, then the per-user and the machine-wide Inno Setup 6
# install folders, then PATH.
function Find-Iscc {
    if ($env:ISCC) {
        if (Test-Path $env:ISCC) { return $env:ISCC }
        throw "ISCC.exe not found at `$env:ISCC = '$env:ISCC'."
    }
    $candidates = @()
    if ($env:LOCALAPPDATA) {
        $candidates += Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'
    }
    if (${env:ProgramFiles(x86)}) {
        $candidates += Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'
    }
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    $cmd = Get-Command 'ISCC.exe' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw 'Inno Setup 6 (ISCC.exe) not found. Install it or set $env:ISCC to the full path of ISCC.exe.'
}
$iscc = Find-Iscc

# Single version source: pubspec.yaml. lib/app/config.dart must match it.
$pubspec = Get-Content (Join-Path $root 'pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)') {
    throw 'No x.y.z version in pubspec.yaml'
}
$version = $Matches[1]
$config = Get-Content (Join-Path $root 'lib\app\config.dart') -Raw
if ($config -notmatch "appVersion\s*=\s*'([^']+)'") {
    throw 'No appVersion in lib\app\config.dart'
}
if ($Matches[1] -ne $version) {
    throw "Version mismatch: pubspec.yaml has $version, lib\app\config.dart has $($Matches[1])."
}
Write-Host "Version $version"

function Invoke-Step([string]$name, [scriptblock]$body) {
    Write-Host "==> $name" -ForegroundColor Cyan
    & $body
    if ($LASTEXITCODE -ne 0) { throw "Step failed: $name (exit $LASTEXITCODE)" }
}

# Tests run from the real project path: under the temporary drive the l10n
# generator rewrites lib/l10n while test files compile, which made whole test
# files fail to load.
Set-Location $root
Invoke-Step 'flutter pub get' { flutter pub get }
Invoke-Step 'flutter test' { flutter test }

# Gradle/Kotlin and the Windows CMake build choke on the non-ASCII project
# path, so when needed the PARENT folder is mapped to a temporary drive letter
# (subst) and everything is built from <drive>:\<project folder>. Mapping the
# project folder itself does not work: a path ending in "\" breaks the quoting
# of the CMake custom build command.
$drive = $null
$work = $root
if ($root -match '[^\x00-\x7F]') {
    foreach ($letter in 'J', 'K', 'L', 'M') {
        if (-not (Test-Path "${letter}:\")) { $drive = "${letter}:"; break }
    }
    if (-not $drive) { throw 'No free drive letter for subst.' }
    subst $drive (Split-Path -Parent $root)
    if ($LASTEXITCODE -ne 0) { throw 'subst failed' }
    $work = "$drive\$(Split-Path -Leaf $root)"
}

try {
    Set-Location $work
    Invoke-Step 'flutter pub get' { flutter pub get }
    Invoke-Step 'flutter build apk --release' { flutter build apk --release }
    Invoke-Step 'flutter build windows --release' { flutter build windows --release }
    Invoke-Step 'ISCC' { & $iscc "/DAppVersion=$version" 'installer\jobstellen.iss' }

    $dist = Join-Path $work 'dist'
    New-Item -ItemType Directory -Force $dist | Out-Null
    Copy-Item 'build\app\outputs\flutter-apk\app-release.apk' (Join-Path $dist 'Jobstellen.apk') -Force
    # ISCC already writes JobstellenSetup.exe into dist\ (OutputDir).
    if (-not (Test-Path (Join-Path $dist 'JobstellenSetup.exe'))) {
        throw 'dist\JobstellenSetup.exe is missing'
    }
    Write-Host '==> Done' -ForegroundColor Green
    Get-ChildItem $dist | Select-Object Name, @{n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }
}
finally {
    Set-Location $root
    if ($drive) {
        subst $drive /d | Out-Null
        # The build ran from the temporary drive, so .dart_tool (package
        # config, native-assets hook caches) now points at a drive that no
        # longer exists and a plain `flutter test` from the real folder would
        # crash. Rebuild it from the real project path.
        Write-Host '==> Restoring .dart_tool for the real project path' -ForegroundColor Cyan
        try {
            Remove-Item (Join-Path $root '.dart_tool') -Recurse -Force -ErrorAction Stop
            flutter pub get | Out-Null
            if ($LASTEXITCODE -ne 0) { Write-Warning 'flutter pub get failed; run it manually.' }
        }
        catch {
            Write-Warning "Could not restore .dart_tool: $($_.Exception.Message). Run 'flutter clean; flutter pub get' manually."
        }
    }
}
