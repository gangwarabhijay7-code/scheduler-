# Builds the Microsoft Store package (.msix). Run via make_store_package.bat
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if ((Get-Content pubspec.yaml -Raw) -match 'PUT_[A-Z_]+_HERE') {
    throw 'Open pubspec.yaml and replace the three PUT_..._HERE lines under msix_config with your Partner Center values. See store\MICROSOFT_STORE.md.'
}

flutter config --enable-windows-desktop
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart run msix:create --store
if ($LASTEXITCODE) { throw 'Packaging failed. Fix the error above, then run this again.' }

$pkg = Get-ChildItem build -Recurse -Filter *.msix | Select-Object -First 1
if (-not $pkg) { throw 'No .msix file was produced.' }
Write-Host "`nDone. Upload this file in Partner Center:`n$($pkg.FullName)" -ForegroundColor Green
