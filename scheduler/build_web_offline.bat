@echo off
cd /d "%~dp0"
call flutter pub get
call dart run build_runner build --delete-conflicting-outputs
call flutter build web --release --no-web-resources-cdn
echo.
echo Done. The offline website is in build\web (host that whole folder).
pause
