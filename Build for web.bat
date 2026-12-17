@echo off
rem Builds Wordstead for phones and browsers into build\web.
rem Needs the standard (not .NET) Godot 4.4.1 and its web export templates.
rem Put the files in build\web into a GitHub release (zipped) to update the game on Vapor.
setlocal
set GODOT=%USERPROFILE%\Downloads\Godot_v4.4.1-stable_win64\Godot_v4.4.1-stable_win64_console.exe
cd /d "%~dp0"
if exist build\web rmdir /s /q build\web
mkdir build\web
"%GODOT%" --headless --path . --export-release "Web" build/web/index.html
if errorlevel 1 goto failed
copy /y web\manifest.webmanifest build\web\ >nul
copy /y web\icon-*.png build\web\ >nul
echo.
echo Done: build\web
goto end
:failed
echo.
echo The export failed. Is Godot at %GODOT%?
:end
pause
