@echo off
rem Everything in one go, most useful first. Each result is saved as it is made, so stopping early
rem keeps what is done. Press Esc in the game to stop.
set GAME="%~dp0Goblinworks.exe"
echo Five steps, about 25 minutes. Leave the mouse and keyboard alone. Esc in the game stops.
echo The lighting costs run three times, once for each quality, so the same places come round again.
echo.
echo Step 1 of 5: lighting costs on High
start /wait "" %GAME% -- --costs --quality=high --step=1/5
if errorlevel 1 goto stopped
echo Step 2 of 5: benchmark
start /wait "" %GAME% -- --benchmark --quality=high --quit --step=2/5
if errorlevel 1 goto stopped
echo Step 3 of 5: pictures
start /wait "" %GAME% -- --benchmark --pictures --quality=high --quit --step=3/5
if errorlevel 1 goto stopped
echo Step 4 of 5: lighting costs on Medium
start /wait "" %GAME% -- --costs --quality=medium --step=4/5
if errorlevel 1 goto stopped
echo Step 5 of 5: lighting costs on Low
start /wait "" %GAME% -- --costs --quality=low --step=5/5
if errorlevel 1 goto stopped
echo.
echo All done. The results are in the benchmark-results folder.
start "" "%~dp0benchmark-results"
goto end
:stopped
echo.
echo Stopped early. What was finished is saved in the benchmark-results folder.
:end
pause
