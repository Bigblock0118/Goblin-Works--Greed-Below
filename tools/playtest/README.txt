Goblinworks - Greed Below: playtest copy
=========================================

Play:      double-click Goblinworks.exe
Benchmark: double-click "Run benchmark.bat"

Keep both files from the zip together: unzip the whole folder first.
If Windows says it protected your PC, choose "More info", then "Run anyway".
The copy isn't signed, which is why Windows asks.

The benchmark
-------------
It takes about four minutes. It runs full screen, visits the heavy places by itself and
measures every frame. Leave the mouse and keyboard alone, and close other games and
recording tools first. Esc stops it. At the end it shows a table, and saves it in the
"benchmark-results" folder beside the game. Send back the newest .txt file.

Under the table it lists the longest frames and what the game was doing in them.

It plays in a sandbox and saves nothing of yours.

To run only some places:
  Goblinworks.exe -- --benchmark "--only=Busy quarry,Creature fight"

The first run on a computer can stutter more, while the graphics driver prepares its
shaders, so run it twice and send both.

The target is 60 frames a second at 1080p to 1440p on an RTX 2060-class PC.

To compare settings, run from a command prompt in this folder:
  Goblinworks.exe -- --benchmark --quality=medium     (or low)

Your saves are shared with the copy you update with goblinworks.ps1: both use the same
save folder. To keep them safe while testing, start a new game rather than saving over one.
