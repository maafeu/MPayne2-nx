@echo off
rem MPayne2-nx: builds the Switch NRO from your own Max Payne 2 disc (BUILD.md says what to install first).
rem Drag your .iso, or the folder of the extracted disc, onto this file, or run:
rem   build_nro.bat "D:\Games\Max Payne 2.iso"
rem Options go after the disc: -Jobs 4 (fewer files at a time, for less memory), -Out D:\sd, -NoGameFiles
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_nro.ps1" %*
set RC=%ERRORLEVEL%
echo.
pause
exit /b %RC%
