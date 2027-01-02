@echo off
rem Times each lighting effect at Low, Medium and High, takes the pictures, then runs the benchmark.
rem About 20 minutes, hands off. Everything is saved in the benchmark-results folder.
for %%q in (low medium high) do start /wait "" "%~dp0Goblinworks.exe" -- --costs --quality=%%q
start /wait "" "%~dp0Goblinworks.exe" -- --benchmark --pictures --quality=high --quit
start "" "%~dp0Goblinworks.exe" -- --benchmark --quality=high
