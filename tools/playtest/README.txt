Goblinworks - Greed Below: playtest copy
=========================================

Play:      double-click Goblinworks.exe
Everything: double-click "Run all measurements.bat" (timing, pictures and benchmark, about 20 minutes)
Benchmark: double-click "Run benchmark.bat"
Pictures:  double-click "Take pictures.bat" (about a minute, no timing)

Keep both files from the zip together: unzip the whole folder first.
If Windows says it protected your PC, choose "More info", then "Run anyway".
The copy isn't signed, which is why Windows asks.

The benchmark
-------------
It takes about four minutes. It runs full screen, visits the heavy places by itself and
measures every frame. Leave the mouse and keyboard alone, and close other games and
recording tools first. Esc stops it. At the end it shows a table, and saves it in the
"benchmark-results" folder beside the game, with a picture of each place in a "pictures"
folder there. Send back the newest .txt file, and the pictures if something looks wrong.

Under the table it lists the longest frames and what the game was doing in them.

It plays in a sandbox and saves nothing of yours.

The first run on a computer can stutter more, while the graphics driver prepares its
shaders, so run it twice and send both.

The target is 60 frames a second at 1080p to 1440p on an RTX 2060-class PC.

To compare settings, run from a command prompt in this folder:
  Goblinworks.exe -- --benchmark --quality=medium     (or low)

To run only some places:
  Goblinworks.exe -- --benchmark "--only=Busy quarry,Creature fight"

To see what each part of the picture costs the graphics card, double-click "Measure costs.bat".
It takes about five minutes and writes a file starting with "costs_" to the same folder.

Your saves are shared with the copy you update with goblinworks.ps1: both use the same
save folder. To keep them safe while testing, start a new game rather than saving over one.
