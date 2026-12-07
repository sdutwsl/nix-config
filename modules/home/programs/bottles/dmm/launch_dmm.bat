@echo off
if not exist "%APPDATA%\dmmgameplayer5" mkdir "%APPDATA%\dmmgameplayer5"
cd /d "C:\Program Files\DMMGamePlayer"
"C:\Program Files\DMMGamePlayer\DMMGamePlayer.exe" %* >> "%APPDATA%\dmmgameplayer5\stdout.log" 2>&1
