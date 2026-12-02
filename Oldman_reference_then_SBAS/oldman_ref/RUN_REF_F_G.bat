@echo off
setlocal EnableExtensions
REM =====================================================================
REM  Oldman River Dam - reference the 285 unwrapped pairs to a stable area,
REM  then SBAS again (step F, coherence threshold 0.3) and terrain correction (G).
REM  Nothing from the earlier run is deleted or overwritten:
REM    unwrapped originals stay in  F:\snp\full
REM    referenced copies go to      F:\snp\referenced
REM    quality-check files go to    F:\snp\referenced_QC
REM    new results get "_ref" in their names in Stage_F and Stage_G
REM  To resume after a failure, set START to REF, F or G.
REM =====================================================================
set "START=REF"
set "HERE=%~dp0"
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx60G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
set "CACHE=8G"
set "QN=4"
set "REFDIR=F:\snp\referenced"
set "QCDIR=F:\snp\referenced_QC"
set "LOGS=%HERE%logs"
if not exist "%LOGS%" mkdir "%LOGS%"
set "SUMMARY=%LOGS%\SUMMARY.txt"
>>"%SUMMARY%" echo ==== started %date% %time% - START=%START% ====
if not exist "%GPT%" (
  echo ERROR: gpt.exe was not found at %GPT%
  goto :fail
)
tasklist /FI "IMAGENAME eq gpt.exe" 2>nul | find /I "gpt.exe" >nul
if not errorlevel 1 (
  echo ERROR: another gpt.exe is running. Stop it first, then start this file again.
  goto :fail
)
set "EXTRA="
goto :%START%

:REF
echo.
echo ==================================================
echo  STEP REF   started %date% %time%   log: logs\REF.log
echo ==================================================
call :findpy
if not defined PY (
  echo ERROR: Python 3 was not found on this PC.
  >>"%SUMMARY%" echo STEP REF FAILED - Python 3 not found
  goto :fail
)
echo Using Python: %PY%
>>"%SUMMARY%" echo STEP REF started %date% %time% - Python: %PY%
%PY% "%HERE%oldman_reference_unwrapped.py" --snp-root "F:\snp\full" --out "%REFDIR%" --qc "%QCDIR%" --check-graph "%HERE%F_SnaphuImport_SBAS_ref.xml" > "%LOGS%\REF.log" 2>&1
set "RC=%errorlevel%"
type "%LOGS%\REF.log"
if not "%RC%"=="0" (
  >>"%SUMMARY%" echo STEP REF FAILED - exit code %RC%
  echo STEP REF FAILED. Send me logs\REF.log
  goto :fail
)
set /a NREF=0
for %%U in ("%REFDIR%\UnwPhase*.img") do set /a NREF+=1
>>"%SUMMARY%" echo STEP REF OK %date% %time% - referenced %NREF% of 285
echo Referenced files: %NREF% of 285
if %NREF% LSS 285 (
  echo ERROR: not all 285 pairs were referenced.
  goto :fail
)

:F
set "EXTRA=-PsnaphuDir=%REFDIR%"
call :run F "F_SnaphuImport_SBAS_ref.xml" "F:\Students\Glory\Desending data\Stage_F\Oldman_IW2_FULL_SBAS_ref.dim"
if errorlevel 1 goto :fail

:G
set "EXTRA="
call :run G "G_TerrainCorrection_ref.xml" "F:\Students\Glory\Desending data\Stage_G\Oldman_IW2_FULL_SBAS_ref_TC.tif"
if errorlevel 1 goto :fail

echo.
echo ==================================================
echo  RESULT: SUCCESS - all steps finished %date% %time%
echo  Final map: F:\Students\Glory\Desending data\Stage_G\Oldman_IW2_FULL_SBAS_ref_TC.tif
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
echo The chain stopped. Send me the logs folder.
pause
exit /b 1
