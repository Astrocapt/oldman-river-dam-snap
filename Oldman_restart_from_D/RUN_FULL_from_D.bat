@echo off
setlocal EnableExtensions
REM =====================================================================
REM  Oldman River Dam - FULL - restart from step D (split into D1 + D2), then E1, E2, F, G
REM  Every gpt message is saved in the logs folder next to this file.
REM  To resume after a failure, set START to the step name of the failed step.
REM =====================================================================
set "START=D1"
set "HERE=%~dp0"
set "GPT=C:\path\to\esa-snap\bin\gpt.exe"
set "_JAVA_OPTIONS=-Xmx60G -Dsnap.userdir=F:\Students\Glory\SNAP_userdir -Djava.io.tmpdir=F:\Students\Glory\SNAP_temp"
set "CACHE=8G"
set "QN=4"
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
set "ESDLOG=F:\Students\Glory\SNAP_userdir\var\log"
REM The shift tables now in ESDLOG come from the last ESD run, group G3. Keep a copy, once.
if not exist "%LOGS%\G3_IW2_azimuth_shifts.json" if exist "%ESDLOG%\IW2_azimuth_shifts.json" copy /y "%ESDLOG%\IW2_azimuth_shifts.json" "%LOGS%\G3_IW2_azimuth_shifts.json" >nul
if not exist "%LOGS%\G3_IW2_range_shifts.json" if exist "%ESDLOG%\IW2_range_shifts.json" copy /y "%ESDLOG%\IW2_range_shifts.json" "%LOGS%\G3_IW2_range_shifts.json" >nul
set "EXTRA="
goto :%START%

:G1
set "EXTRA="
call :run G1 "G1_ESD_Deburst_Subset.xml" "F:\Students\Glory\Desending data\Stage_B_groups\B2_G1_Deb_Sub.dim"
if errorlevel 1 goto :fail
call :savejson G1

:G2
set "EXTRA="
call :run G2 "G2_ESD_Deburst_Subset.xml" "F:\Students\Glory\Desending data\Stage_B_groups\B2_G2_Deb_Sub.dim"
if errorlevel 1 goto :fail
call :savejson G2

:G3
set "EXTRA="
call :run G3 "G3_ESD_Deburst_Subset.xml" "F:\Students\Glory\Desending data\Stage_B_groups\B2_G3_Deb_Sub.dim"
if errorlevel 1 goto :fail
call :savejson G3

:STACK
set "EXTRA="
call :run STACK "STACK_BandMerge.xml" "F:\Students\Glory\Desending data\Stage_B_groups\B2_ALL_144dates_Deb_Sub.dim"
if errorlevel 1 goto :fail

:C
set "EXTRA="
call :run C "C_Subset_PhaseLinking.xml" "F:\Students\Glory\Desending data\Stage_C\Oldman_IW2_FULL_Stack_Deb_Sub_PL.dim"
if errorlevel 1 goto :fail

:D
:D1
REM Step D split in two: D1 interferograms written to disk, D2 Goldstein filter read from disk.
REM In one graph the filter made SNAP recompute the interferogram tiles over and over.
set "CACHE=16G"
set "QN=8"
set "EXTRA="
call :run D1 "D1_Interferograms.xml" "F:\Students\Glory\Desending data\Stage_D\Oldman_IW2_FULL_ifg.dim"
if errorlevel 1 goto :fail

:D2
set "CACHE=16G"
set "QN=8"
set "EXTRA="
call :run D2 "D2_Goldstein.xml" "F:\Students\Glory\Desending data\Stage_D\Oldman_IW2_FULL_ifg_Flt.dim"
if errorlevel 1 goto :fail
set "CACHE=8G"
set "QN=4"

:E1
if exist "F:\snp\full" rmdir /s /q "F:\snp\full"
mkdir "F:\snp\full"
set "EXTRA="
call :run E1 "E1_SnaphuExport.xml" ""
if errorlevel 1 goto :fail

:E2
call :findsnp "F:\snp\full" SNP
if errorlevel 1 goto :fail
set "SNAPHUEXE="
for /r "F:\snaphu_bin" %%X in (snaphu.exe) do if exist "%%X" set "SNAPHUEXE=%%X"
if not defined SNAPHUEXE (
  echo ERROR: snaphu.exe was not found inside F:\snaphu_bin
  goto :fail
)
set "EXTRA=-PsnaphuDir=%SNP% -PsnaphuExe=%SNAPHUEXE%"
call :run E2 "E2_SnaphuUnwrap.xml" "F:\Students\Glory\Desending data\Stage_E\Oldman_IW2_FULL_unw_NOT_USED.dim"
if errorlevel 1 goto :fail
call :checkunw "%SNP%" 285
if errorlevel 1 goto :fail

:F
call :findsnp "F:\snp\full" SNP
if errorlevel 1 goto :fail
set "EXTRA=-PsnaphuDir=%SNP%"
call :run F "F_SnaphuImport_SBAS.xml" "F:\Students\Glory\Desending data\Stage_F\Oldman_IW2_FULL_SBAS.dim"
if errorlevel 1 goto :fail

:G
set "EXTRA="
call :run G "G_TerrainCorrection.xml" "F:\Students\Glory\Desending data\Stage_G\Oldman_IW2_FULL_SBAS_TC.tif"
if errorlevel 1 goto :fail

echo.
echo ==================================================
echo  RESULT: SUCCESS - all steps finished %date% %time%
echo  Final map: F:\Students\Glory\Desending data\Stage_G\Oldman_IW2_FULL_SBAS_TC.tif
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

:savejson
REM keep this group's ESD shift tables before the next group overwrites them
copy /y "%ESDLOG%\IW2_azimuth_shifts.json" "%LOGS%\%~1_IW2_azimuth_shifts.json" >nul
copy /y "%ESDLOG%\IW2_range_shifts.json" "%LOGS%\%~1_IW2_range_shifts.json" >nul
>>"%SUMMARY%" echo %~1 ESD shift tables saved in logs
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

:fail
>>"%SUMMARY%" echo ==== CHAIN STOPPED %date% %time% ====
echo.
echo RESULT: FAILED - the chain stopped. See the message above and logs\SUMMARY.txt
pause
exit /b 1
