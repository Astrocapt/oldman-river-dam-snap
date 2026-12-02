@echo off
setlocal EnableExtensions
REM =====================================================================
REM  Oldman River Dam - S48: temporal subsampling to 48 dates (every 3rd date, incl. 21May2017)
REM  so that Phase Linking works (SNAP v1 recommends <= ~50 epochs).
REM   C48   BandSelect 48 dates from Stage_C 144-date stack + Phase Linking (EVD, 21x7, KS)
REM   D1    Multi-Reference InSAR, 93 pairs (each date with the next two: 36-84 days)
REM   D2    Goldstein filter
REM   E1/E2 SNAPHU export + unwrap (F:\snp\s48)
REM   REF   reference every unwrapped pair to the stable area (Python)
REM   F     SNAPHU import + SBAS (coherence >= 0.3, reference date 21May2017)
REM   GUTM/GWGS  mask (pairs used >= FRACMIN, temporal coherence >= TCOHMIN),
REM              terrain correction 5 m nearest neighbour, whole area + dam box
REM  Nothing from the 144-date run is overwritten (new Stage_*48 folders).
REM  To resume after a failure, set START to the name of the failed step.
REM =====================================================================
set "START=C48"
set "FRACMIN=0.7"
set "TCOHMIN=0.5"
set "HERE=%~dp0"
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx60G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
set "CACHE=8G"
set "QN=4"
set "B=F:\Students\Glory\Desending data"
set "SNPROOT=F:\snp\s48"
set "REFDIR=F:\snp\s48_referenced"
set "QCDIR=F:\snp\s48_referenced_QC"
set "SBASOUT=%B%\Stage_F48\Oldman_IW2_S48_SBAS_ref.dim"
set "IFGIN=%B%\Stage_D48\Oldman_IW2_S48_ifg_Flt.dim"
set "OUTBASE=%B%\Stage_G48\Oldman_IW2_S48_SBAS_ref_TC_masked"
set "LOGS=%HERE%logs"
if not exist "%LOGS%" mkdir "%LOGS%"
set "SUMMARY=%LOGS%\SUMMARY.txt"
>>"%SUMMARY%" echo ==== started %date% %time% - START=%START% FRACMIN=%FRACMIN% TCOHMIN=%TCOHMIN% ====
if not exist "%GPT%" (
  echo ERROR: gpt.exe was not found at %GPT%
  goto :fail
)
if not exist "%B%\Stage_C\Oldman_IW2_FULL_Stack_Deb_Sub.dim" (
  echo ERROR: the 144-date stack was not found: %B%\Stage_C\Oldman_IW2_FULL_Stack_Deb_Sub.dim
  goto :fail
)
tasklist /FI "IMAGENAME eq gpt.exe" 2>nul | find /I "gpt.exe" >nul
if not errorlevel 1 (
  echo ERROR: another gpt.exe is running. Stop it first, then start this file again.
  goto :fail
)
for %%F in (Stage_C48 Stage_D48 Stage_E48 Stage_F48 Stage_G48) do if not exist "%B%\%%F" mkdir "%B%\%%F"
set "EXTRA="
goto :%START%

:C48
set "EXTRA="
call :run C48 "C48_BandSelect_PhaseLinking.xml" "%B%\Stage_C48\Oldman_IW2_S48_Stack_PL.dim"
if errorlevel 1 goto :fail

:D1
set "CACHE=16G"
set "QN=8"
set "EXTRA="
call :run D1_S48 "D1_S48_Interferograms.xml" "%B%\Stage_D48\Oldman_IW2_S48_ifg.dim"
if errorlevel 1 goto :fail

:D2
set "CACHE=16G"
set "QN=8"
set "EXTRA="
call :run D2_S48 "D2_S48_Goldstein.xml" "%IFGIN%"
if errorlevel 1 goto :fail
set "CACHE=8G"
set "QN=4"

:E1
if exist "%SNPROOT%" rmdir /s /q "%SNPROOT%"
mkdir "%SNPROOT%"
set "EXTRA="
call :run E1_S48 "E1_S48_SnaphuExport.xml" ""
if errorlevel 1 goto :fail

:E2
call :findsnp "%SNPROOT%" SNP
if errorlevel 1 goto :fail
set "SNAPHUEXE="
for /r "F:\snaphu_bin" %%X in (snaphu.exe) do if exist "%%X" set "SNAPHUEXE=%%X"
if not defined SNAPHUEXE (
  echo ERROR: snaphu.exe was not found inside F:\snaphu_bin
  goto :fail
)
set "EXTRA=-PsnaphuDir=%SNP% -PsnaphuExe=%SNAPHUEXE%"
call :run E2_S48 "E2_S48_SnaphuUnwrap.xml" "%B%\Stage_E48\Oldman_IW2_S48_unw_NOT_USED.dim"
if errorlevel 1 goto :fail
call :checkunw "%SNP%" 93
if errorlevel 1 goto :fail

:REF
echo.
echo ==================================================
echo  STEP REF_S48   started %date% %time%   log: logs\REF_S48.log
echo ==================================================
call :findpy
if not defined PY (
  echo ERROR: Python 3 was not found on this PC.
  >>"%SUMMARY%" echo STEP REF_S48 FAILED - Python 3 not found
  goto :fail
)
>>"%SUMMARY%" echo STEP REF_S48 started %date% %time% - Python: %PY%
%PY% "%HERE%oldman_reference_unwrapped.py" --snp-root "%SNPROOT%" --out "%REFDIR%" --qc "%QCDIR%" --check-graph "%HERE%F_S48_SnaphuImport_SBAS.xml" > "%LOGS%\REF_S48.log" 2>&1
set "RC=%errorlevel%"
type "%LOGS%\REF_S48.log"
if not "%RC%"=="0" (
  >>"%SUMMARY%" echo STEP REF_S48 FAILED - exit code %RC%
  echo STEP REF_S48 FAILED. Send me logs\REF_S48.log
  goto :fail
)
>>"%SUMMARY%" echo STEP REF_S48 OK %date% %time%

:F
set "EXTRA=-PsnaphuDir=%REFDIR% -PsbasOut="%SBASOUT%""
call :run F_S48 "F_S48_SnaphuImport_SBAS.xml" "%SBASOUT%"
if errorlevel 1 goto :fail

:GUTM
set "EXTRA=-PsbasOut="%SBASOUT%" -PifgIn="%IFGIN%" -PfracMin=%FRACMIN% -PtcohMin=%TCOHMIN% -PtcOut="%OUTBASE%_UTM12N_5m""
call :run GUTM_S48 "G48_MASKED_UTM12N_5m.xml" "%OUTBASE%_UTM12N_5m.tif"
if errorlevel 1 goto :fail
if not exist "%OUTBASE%_UTM12N_5m_DAM.tif" (
  echo ERROR: the dam subset was not written: %OUTBASE%_UTM12N_5m_DAM.tif
  goto :fail
)

:GWGS
set "EXTRA=-PsbasOut="%SBASOUT%" -PifgIn="%IFGIN%" -PfracMin=%FRACMIN% -PtcohMin=%TCOHMIN% -PtcOut="%OUTBASE%_WGS84_5m""
call :run GWGS_S48 "G48_MASKED_WGS84_5m.xml" "%OUTBASE%_WGS84_5m.tif"
if errorlevel 1 goto :fail
if not exist "%OUTBASE%_WGS84_5m_DAM.tif" (
  echo ERROR: the dam subset was not written: %OUTBASE%_WGS84_5m_DAM.tif
  goto :fail
)

echo.
echo ==================================================
echo  RESULT: SUCCESS - all steps finished %date% %time%
echo  UTM 12N : %OUTBASE%_UTM12N_5m.tif and _DAM.tif
echo  WGS84   : %OUTBASE%_WGS84_5m.tif and _DAM.tif  (WGS84 for the KMZ)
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

:findsnp
set "%~2="
for /d %%S in ("%~1\*") do set "%~2=%%~fS"
if not defined %~2 (
  echo ERROR: no SNAPHU sub-folder inside %~1
  exit /b 1
)
exit /b 0

:checkunw
set /a NUNW=0
for %%U in ("%~1\UnwPhase*.img") do set /a NUNW+=1
echo Unwrapped files: %NUNW% of %~2
>>"%SUMMARY%" echo unwrapped %NUNW% of %~2
if %NUNW% LSS %~2 (
  echo ERROR: SNAPHU did not unwrap every pair. Open the snaphu-log file in %~1
  exit /b 1
)
exit /b 0

:findpy
REM Tries the Python launcher, then "python", then the usual Anaconda/Miniconda/Python folders.
REM The Microsoft Store placeholder "python" fails the test and is skipped.
set "PY="
call :trypy py -3
if defined PY exit /b 0
call :trypy python
if defined PY exit /b 0
for %%P in ("%USERPROFILE%\anaconda3" "%USERPROFILE%\Anaconda3" "%USERPROFILE%\miniconda3" "%LOCALAPPDATA%\anaconda3" "%LOCALAPPDATA%\miniconda3" "C:\ProgramData\anaconda3" "C:\ProgramData\Anaconda3" "C:\ProgramData\miniconda3") do if not defined PY if exist "%%~P\python.exe" call :trypy "%%~P\python.exe"
if defined PY exit /b 0
for /d %%D in ("%LOCALAPPDATA%\Programs\Python\Python3*") do if not defined PY if exist "%%~D\python.exe" call :trypy "%%~D\python.exe"
exit /b 0

:trypy
%* -c "import sys; sys.exit(0 if sys.version_info[0] == 3 else 1)" >nul 2>&1
if not errorlevel 1 set "PY=%*"
exit /b 0

:fail
>>"%SUMMARY%" echo ==== CHAIN STOPPED %date% %time% ====
echo.
echo RESULT: FAILED - the chain stopped. See the message above and logs\SUMMARY.txt
pause
exit /b 1
