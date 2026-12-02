@echo off
setlocal
REM ===== Oldman River Dam - Step B1: Back-Geocoding of 144 dates (written to disk) =====
REM Keep this file in the SAME folder as Oldman_B1_BackGeocoding_144dates.xml
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx60G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
if not exist "%GPT%" (
  echo ERROR: gpt.exe was not found at %GPT%
  pause
  exit /b 1
)
if not exist "%~dp0Oldman_B1_BackGeocoding_144dates.xml" (
  echo ERROR: Oldman_B1_BackGeocoding_144dates.xml must be in the same folder as this file.
  pause
  exit /b 1
)
if not exist "" mkdir ""
echo Started:  %date% %time%
"%GPT%" "%~dp0Oldman_B1_BackGeocoding_144dates.xml" -c 20G
set "RC=%errorlevel%"
echo.
echo Finished: %date% %time%
if "%RC%"=="0" (echo RESULT: SUCCESS) else (echo RESULT: FAILED - read the Error line above, exit code %RC%)
pause
