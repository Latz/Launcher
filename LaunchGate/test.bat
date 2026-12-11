@echo off
g++ -std=c++20 -O0 -o tests\test_logic.exe tests\test_logic.cpp -ld2d1 -ldwrite -lshcore -lshell32 -luser32 -lgdi32 -lole32 -luuid -lshlwapi
if errorlevel 1 exit /b 1
tests\test_logic.exe
