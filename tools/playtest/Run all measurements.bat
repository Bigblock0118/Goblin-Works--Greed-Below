@echo off
rem Lighting costs, then the benchmark, both on High. Results are saved as they are made, so stopping
rem early keeps what is done. Press Esc in the game to stop.
set GAME="%~dp0Goblinworks.exe"
echo Two steps, about 7 minutes. Leave the mouse and keyboard alone. Esc in the game stops.
echo.
echo Step 1 of 2: lighting costs, about 3 minutes
start /wait "" %GAME% -- --costs --quality=high --step=1/2
if errorlevel 1 goto stopped
echo Step 2 of 2: benchmark, about 4 minutes
start /wait "" %GAME% -- --benchmark --quality=high --seconds=8 --quit --step=2/2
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
