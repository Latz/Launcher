@echo off
set /p V=<VERSION
windres --include-dir assets --include-dir ..\core -DVER_STR=%V% -DVER_NUM=%V:.=,%,0 assets\app.rc -O coff -o assets\app.res
if errorlevel 1 exit /b 1
g++ -std=c++20 -Os -s -mwindows -static -ffunction-sections -fdata-sections -Wl,--gc-sections -o LaunchGate.exe src\main.cpp assets\app.res -ld2d1 -ldwrite -lshcore -lshell32 -luser32 -lgdi32 -lole32 -luuid -lshlwapi
if errorlevel 1 exit /b 1
for %%F in (LaunchGate.exe) do echo LaunchGate.exe: %%~zF Bytes
