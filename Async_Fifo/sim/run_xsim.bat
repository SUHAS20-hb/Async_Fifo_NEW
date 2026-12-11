@echo off
setlocal enabledelayedexpansion

REM ============================================================================
REM File        : sim\run_xsim.bat
REM Description : Compile & run async_fifo UVM tests with free AMD Vivado xsim.
REM Usage       : sim\run_xsim.bat [test_name | regression | stretch]
REM Examples    :
REM   sim\run_xsim.bat fifo_smoke_rw_test
REM   sim\run_xsim.bat regression
REM   sim\run_xsim.bat stretch
REM ============================================================================

pushd "%~dp0\.."

where xvlog >nul 2>nul
if errorlevel 1 (
    echo [ERROR] xvlog/xsim not found in PATH.
    echo         Source Vivado settings64.bat first, or check your simulator install.
    popd
    exit /b 1
)

if not exist sim\logs  mkdir sim\logs
if not exist sim\waves mkdir sim\waves
if not exist sim\cov   mkdir sim\cov

set MODE=%~1
if "%MODE%"=="" set MODE=fifo_smoke_rw_test

if /I "%MODE%"=="regression" goto :RUN_REGRESSION
if /I "%MODE%"=="stretch"    goto :RUN_STRETCH

call :COMPILE_SIM 8 7
if errorlevel 1 goto :FAIL

call :RUN_ONE %MODE% "%MODE%" 10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
goto :PASS

:RUN_REGRESSION
echo === Compiling Default 8x128 Regression ===
call :COMPILE_SIM 8 7
if errorlevel 1 goto :FAIL

call :RUN_ONE fifo_reset_test           fifo_reset_test           10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_smoke_rw_test        fifo_smoke_rw_test        10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_full_overflow_test   fifo_full_overflow_test   10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_empty_underflow_test fifo_empty_underflow_test 10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_wraparound_test      fifo_wraparound_test      10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_data_patterns_test   fifo_data_patterns_test   10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_random_stress_test   fifo_random_stress_test   10.0 10.0 0.0 0
if errorlevel 1 goto :FAIL

REM F-06: Three clock-ratio regimes
call :RUN_ONE fifo_async_clocks_test    fifo_async_fast_w         10.0 35.0 0.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_async_clocks_test    fifo_async_near_eq        10.0 11.0 3.0 0
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_async_clocks_test    fifo_async_slow_w         35.0 10.0 0.0 0
if errorlevel 1 goto :FAIL

echo === Generating Functional Coverage Report (xcrg) ===
if exist xsim.covdb (
    xcrg -dir xsim.covdb -report_dir sim\cov\min_report -report_format html
)
goto :PASS

:RUN_STRETCH
echo === Compiling & Running Stretch F-09 (16x16) ===
call :COMPILE_SIM 16 4
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_param_sweep_test     fifo_param_16x16          10.0 13.0 2.0 0
if errorlevel 1 goto :FAIL

echo === Compiling & Running Stretch F-09 (32x8) ===
call :COMPILE_SIM 32 3
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_param_sweep_test     fifo_param_32x8           13.0 10.0 1.0 0
if errorlevel 1 goto :FAIL

echo === Compiling & Running Stretch F-10 (Mid-Op Reset) ===
call :COMPILE_SIM 8 7
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_mid_reset_test       fifo_mid_rst_empty        10.0 10.0 0.0 400
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_mid_reset_test       fifo_mid_rst_full         10.0 10.0 0.0 1850
if errorlevel 1 goto :FAIL
call :RUN_ONE fifo_mid_reset_test       fifo_mid_rst_mid          10.0 10.0 0.0 2500
if errorlevel 1 goto :FAIL
goto :PASS

:COMPILE_SIM
set DW=%1
set AW=%2
echo [COMPILE] DATA_WIDTH=%DW% ADDR_WIDTH=%AW%
xvlog -sv -L uvm -d FIFO_DATA_WIDTH=%DW% -d FIFO_ADDR_WIDTH=%AW% -i tb -i tests -f sim\filelist.f -log sim\logs\xvlog_%DW%x%AW%.log
if errorlevel 1 exit /b 1
xelab -L uvm -timescale 1ns/1ps -relax tb_top -s fifo_sim_%DW%x%AW% -log sim\logs\xelab_%DW%x%AW%.log
if errorlevel 1 exit /b 1
set LAST_SNAP=fifo_sim_%DW%x%AW%
exit /b 0

:RUN_ONE
set TESTNAME=%1
set LOGTAG=%2
set WPER=%3
set RPER=%4
set RPHS=%5
set MRST=%6
echo [RUN] %LOGTAG% (UVM_TESTNAME=%TESTNAME% W=%WPER% R=%RPER% PHS=%RPHS% MID_RST=%MRST%)
xsim %LAST_SNAP% -tclbatch sim\run_xsim.tcl ^
    -testplusarg UVM_TESTNAME=%TESTNAME% ^
    -testplusarg UVM_VERBOSITY=UVM_MEDIUM ^
    -testplusarg W_PERIOD_NS=%WPER% ^
    -testplusarg R_PERIOD_NS=%RPER% ^
    -testplusarg R_PHASE_NS=%RPHS% ^
    -testplusarg MID_RESET_NS=%MRST% ^
    -log sim\logs\%LOGTAG%.log
if errorlevel 1 exit /b 1
findstr /C:"UVM_ERROR :    0" sim\logs\%LOGTAG%.log >nul
if errorlevel 1 (
    echo [FAIL] UVM_ERROR detected in sim\logs\%LOGTAG%.log
    exit /b 1
)
findstr /C:"UVM_FATAL :    0" sim\logs\%LOGTAG%.log >nul
if errorlevel 1 (
    echo [FAIL] UVM_FATAL detected in sim\logs\%LOGTAG%.log
    exit /b 1
)
findstr /C:"Error:" sim\logs\%LOGTAG%.log >nul
if not errorlevel 1 (
    echo [FAIL] SVA/Simulator Error detected in sim\logs\%LOGTAG%.log
    exit /b 1
)
echo [PASS] %LOGTAG%
exit /b 0

:PASS
echo === ALL REQUESTED RUNS PASSED ===
popd
exit /b 0

:FAIL
echo === SIMULATION FAILED (see sim\logs\) ===
popd
exit /b 1
