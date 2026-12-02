@echo off
setlocal EnableExtensions
REM =====================================================================
REM  Oldman River Dam - Stage A: Apply Orbit File + TOPSAR-Split (IW2, VV, bursts 1-2), every scene
REM  Stage A of this study was run in SNAP Desktop with these settings. This file and
REM  StageA_Orbit_Split.xml do the same step with gpt, one scene at a time.
REM  Keep this file in the SAME folder as StageA_Orbit_Split.xml.
REM  Every gpt message is saved in the logs folder next to this file.
REM =====================================================================
set "HERE=%~dp0"
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx16G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
set "SAFE_DIR=F:\path\to\Sentinel-1_SAFE_zips"
set "OUT_DIR=F:\Students\Glory\Desending data\Stage_A"
set "LOGS=%HERE%logs"
if not exist "%GPT%" (
  echo ERROR: gpt.exe was not found at %GPT%
  pause
  exit /b 1
)
if not exist "%HERE%StageA_Orbit_Split.xml" (
  echo ERROR: StageA_Orbit_Split.xml must be in the same folder as this file.
  pause
  exit /b 1
)
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%LOGS%" mkdir "%LOGS%"
echo Started:  %date% %time%
for %%F in ("%SAFE_DIR%\S1*_IW_SLC_*.zip") do (
  if exist "%OUT_DIR%\%%~nF_Orb.dim" (
    echo %%~nF already done - skipped
  ) else (
    echo %%~nF
    "%GPT%" "%HERE%StageA_Orbit_Split.xml" -Pinput="%%~fF" -Poutput="%OUT_DIR%\%%~nF_Orb.dim" -c 8G > "%LOGS%\%%~nF.log" 2>&1
    if errorlevel 1 (echo    FAILED - see logs\%%~nF.log) else (echo    OK)
  )
)
echo Finished: %date% %time%
pause
