@echo off
setlocal EnableExtensions
REM =====================================================================
REM  Oldman River Dam - terrain correction again, sharper, 3 bands only (velocity, uncertainty, temporal coherence):
REM    5 m pixels, NEAREST_NEIGHBOUR resampling (no averaging of neighbours)
REM    GUTM : WGS 84 / UTM zone 12N (EPSG:32612)  -> for GIS, measuring in metres
REM    GWGS : WGS84 latitude/longitude             -> for the Google Earth KMZ
REM  Input is the SBAS result of the run named by TAG (ref = the run you already have).
REM  Each run also writes a dam-only subset (_DAM), the extent of the paper's dam figure:
REM    113.906 W to 113.895 W, 49.562 N to 49.569 N
REM  The earlier 15 m results are not touched.
REM  To run only one of them, set START to GUTM or GWGS and ONLY to 1.
REM =====================================================================
set "START=GUTM"
set "ONLY=0"
set "TAG=ref"
set "HERE=%~dp0"
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx60G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
set "CACHE=8G"
set "QN=4"
set "SBASOUT=F:\Students\Glory\Desending data\Stage_F\Oldman_IW2_FULL_SBAS_%TAG%.dim"
set "OUTBASE=F:\Students\Glory\Desending data\Stage_G\Oldman_IW2_FULL_SBAS_%TAG%_TC"
set "LOGS=%HERE%logs"
if not exist "%LOGS%" mkdir "%LOGS%"
set "SUMMARY=%LOGS%\SUMMARY.txt"
>>"%SUMMARY%" echo ==== started %date% %time% - START=%START% TAG=%TAG% ====
if not exist "%GPT%" (
  echo ERROR: gpt.exe was not found at %GPT%
  goto :fail
)
if not exist "%SBASOUT%" (
  echo ERROR: the SBAS result was not found: %SBASOUT%
  goto :fail
)
tasklist /FI "IMAGENAME eq gpt.exe" 2>nul | find /I "gpt.exe" >nul
if not errorlevel 1 (
  echo ERROR: another gpt.exe is running. Stop it first, then start this file again.
  goto :fail
)
goto :%START%

:GUTM
set "EXTRA=-PsbasOut="%SBASOUT%" -PtcOut="%OUTBASE%_UTM12N_5m""
call :run GUTM_%TAG% "G_TC_UTM12N_5m_3bands.xml" "%OUTBASE%_UTM12N_5m.tif"
if errorlevel 1 goto :fail
if not exist "%OUTBASE%_UTM12N_5m_DAM.tif" (
  echo ERROR: the dam subset was not written: %OUTBASE%_UTM12N_5m_DAM.tif
  goto :fail
)
if "%ONLY%"=="1" goto :done

:GWGS
set "EXTRA=-PsbasOut="%SBASOUT%" -PtcOut="%OUTBASE%_WGS84_5m""
call :run GWGS_%TAG% "G_TC_WGS84_5m_3bands.xml" "%OUTBASE%_WGS84_5m.tif"
if errorlevel 1 goto :fail
if not exist "%OUTBASE%_WGS84_5m_DAM.tif" (
  echo ERROR: the dam subset was not written: %OUTBASE%_WGS84_5m_DAM.tif
  goto :fail
)

:done
echo.
echo ==================================================
echo  RESULT: SUCCESS %date% %time%
echo  UTM 12N : %OUTBASE%_UTM12N_5m.dim and .tif, dam subset: %OUTBASE%_UTM12N_5m_DAM.dim and .tif
echo  WGS84   : %OUTBASE%_WGS84_5m.dim and .tif, dam subset: %OUTBASE%_WGS84_5m_DAM.dim and .tif  (WGS84 for the KMZ)
echo ==================================================
>>"%SUMMARY%" echo ==== RESULT: SUCCESS %date% %time% ====
pause
exit /b 0

:run
echo.
echo ==================================================
echo  STEP %~1   started %date% %time%   log: logs\%~1.log
echo ==================================================
>>"%SUMMARY%" echo STEP %~1 started %date% %time%
"%GPT%" "%HERE%%~2" -c %CACHE% -q %QN% -x %EXTRA% > "%LOGS%\%~1.log" 2>&1
set "RC=%errorlevel%"
type "%LOGS%\%~1.log"
if not "%RC%"=="0" (
  >>"%SUMMARY%" echo STEP %~1 FAILED - gpt exit code %RC%
  echo STEP %~1 FAILED - gpt exit code %RC%. Send me logs\%~1.log
  exit /b 1
)
if not "%~3"=="" if not exist "%~3" (
  >>"%SUMMARY%" echo STEP %~1 - output missing: %~3
  echo STEP %~1 - gpt ended but the output was not found: %~3
  exit /b 1
)
>>"%SUMMARY%" echo STEP %~1 OK %date% %time%
echo STEP %~1 OK
exit /b 0

:fail
>>"%SUMMARY%" echo ==== CHAIN STOPPED %date% %time% ====
echo.
echo The chain stopped. Send me the logs folder.
pause
exit /b 1
