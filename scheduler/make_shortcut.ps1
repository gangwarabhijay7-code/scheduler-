# Builds the Windows app, installs it, and puts a Scheduler icon on your Desktop and Start menu.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

flutter config --enable-windows-desktop
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter build windows --release
if ($LASTEXITCODE) { throw 'Build failed. Fix the error above, then run this again.' }

# Copy the finished app somewhere permanent, so the shortcut keeps working even if you move this folder
$src = Join-Path $PSScriptRoot 'build\windows\x64\runner\Release'
$dest = Join-Path $env:LOCALAPPDATA 'Programs\Scheduler'
robocopy $src $dest /MIR /NFL /NDL /NJH /NJS | Out-Null
$exe = Join-Path $dest 'scheduler.exe'
if (-not (Test-Path $exe)) { throw "Could not find $exe" }

$shell = New-Object -ComObject WScript.Shell
foreach ($folder in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'))) {
    $lnk = $shell.CreateShortcut((Join-Path $folder 'Scheduler.lnk'))
    $lnk.TargetPath = $exe
    $lnk.WorkingDirectory = $dest
    $lnk.IconLocation = "$exe,0"
    $lnk.Description = 'Scheduler'
    $lnk.Save()
}
Write-Host "`nDone. Double-click the Scheduler icon on your Desktop." -ForegroundColor Green
