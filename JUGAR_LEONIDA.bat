@echo off
title LEONIDA CITY - San Andreas (Godot 4)
set GODOT=C:\Users\Admin\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\godot.exe
cd /d "%~dp0"
if not exist ".godot\global_script_class_cache.cfg" "%GODOT%" --headless --path . --import
start "" "%GODOT%" --rendering-driver opengl3 --path .
