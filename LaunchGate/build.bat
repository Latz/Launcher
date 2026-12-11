@echo off
g++ -std=c++20 -Os -s -mwindows -static -ffunction-sections -fdata-sections -Wl,--gc-sections -o LaunchGate.exe src\main.cpp -ld2d1 -ldwrite -lshcore -lshell32 -luser32 -lgdi32 -lole32 -luuid -lshlwapi
if errorlevel 1 exit /b 1
for %%F in (LaunchGate.exe) do echo LaunchGate.exe: %%~zF Bytes
