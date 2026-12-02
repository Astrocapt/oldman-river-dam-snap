@echo off
setlocal EnableExtensions
REM =====================================================================
REM  Oldman River Dam - masked velocity, everything in one run:
REM   1. frac_pairs_used = fraction of the 285 pairs with coherence >= 0.3 (pairs SBAS kept)
REM      mean_coherence  = mean coherence of the 285 pairs        (from Stage_D ifg_Flt)
REM   2. velocity_masked = velocity where frac_pairs_used >= FRACMIN and
REM                        temporal_coherence >= TCOHMIN, empty (NaN) elsewhere
REM   3. terrain correction: 5 m, nearest neighbour, UTM 12N and WGS84
REM   4. whole area + dam box (_DAM, extent of the paper's dam figure)
REM  Output bands (ArcGIS Band_1 ... Band_6):
REM   1 velocity_masked  2 velocity  3 velocity_uncertainty
REM   4 temporal_coherence  5 frac_pairs_used  6 mean_coherence
REM  To try other thresholds, change FRACMIN / TCOHMIN and also OUTNAME (e.g. masked_f05) so runs do not overwrite each other.
REM =====================================================================
set "FRACMIN=0.7"
set "TCOHMIN=0.5"
set "OUTNAME=masked"
set "START=GUTM"
set "ONLY=0"
set "TAG=ref"
set "HERE=%~dp0"
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx60G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
set "CACHE=8G"
set "QN=4"
set "SBASOUT=F:\Students\Glory\Desending data\Stage_F\Oldman_IW2_FULL_SBAS_%TAG%.dim"
set "IFGIN=F:\Students\Glory\Desending data\Stage_D\Oldman_IW2_FULL_ifg_Flt.dim"
set "OUTBASE=F:\Students\Glory\Desending data\Stage_G\Oldman_IW2_FULL_SBAS_%TAG%_TC_%OUTNAME%"
set "LOGS=%HERE%logs"
if not exist "%LOGS%" mkdir "%LOGS%"
set "SUMMARY=%LOGS%\SUMMARY.txt"
>>"%SUMMARY%" echo ==== started %date% %time% - START=%START% TAG=%TAG% FRACMIN=%FRACMIN% TCOHMIN=%TCOHMIN% ====
if not exist "%GPT%" (
  echo ERROR: gpt.exe was not found at %GPT%
  goto :fail
)
if not exist "%SBASOUT%" (
  echo ERROR: the SBAS result was not found: %SBASOUT%
  goto :fail
)
if not exist "%IFGIN%" (
  echo ERROR: the interferogram product was not found: %IFGIN%
  goto :fail
)
tasklist /FI "IMAGENAME eq gpt.exe" 2>nul | find /I "gpt.exe" >nul
if not errorlevel 1 (
  echo ERROR: another gpt.exe is running. Stop it first, then start this file again.
  goto :fail
)
goto :%START%

:GUTM
set "EXTRA=-PsbasOut="%SBASOUT%" -PifgIn="%IFGIN%" -PfracMin=%FRACMIN% -PtcohMin=%TCOHMIN% -PtcOut="%OUTBASE%_UTM12N_5m""
call :run MASKED_UTM_%TAG% "G_MASKED_UTM12N_5m.xml" "%OUTBASE%_UTM12N_5m.tif"
if errorlevel 1 goto :fail
if not exist "%OUTBASE%_UTM12N_5m_DAM.tif" (
  echo ERROR: the dam subset was not written: %OUTBASE%_UTM12N_5m_DAM.tif
  goto :fail
)
if "%ONLY%"=="1" goto :done

:GWGS
set "EXTRA=-PsbasOut="%SBASOUT%" -PifgIn="%IFGIN%" -PfracMin=%FRACMIN% -PtcohMin=%TCOHMIN% -PtcOut="%OUTBASE%_WGS84_5m""
call :run MASKED_WGS_%TAG% "G_MASKED_WGS84_5m.xml" "%OUTBASE%_WGS84_5m.tif"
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
