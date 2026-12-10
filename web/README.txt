Bulwark offline (prot paladin planner for WoW: Forever)

1. Unzip this folder anywhere, for example Documents\Bulwark.
2. Double-click "Start Bulwark.bat". Bulwark opens in your browser at http://localhost:8765/
3. Keep the black window open while you use it; close it to stop.

Needs Python 3 (python.org). Do not double-click the .js or .json files: they are
data for the page, and Windows will show a "Windows Script Host" error if you do.

Offline differences: your plan is saved in this browser on this PC only (no sync
to your Claude account). Use Talents & setup > Copy plan as text to move it.

Sims: WoWSims Forever engine (MIT, github.com/wowsims/forever).
Drop chances: Wowhead loot data, December 2026.

Load my gear from the game: the Loadout tab shows a button that reads your equipped gear
from Syndicator's save file in your WoW: Forever folder (found on drives C to H; to use another
folder, put its path in wow-path.txt next to serve.py). The game saves that file when you log out
or type /reload.

The sim engine (lib.wasm, 33 MB) is not kept in git. Start Bulwark.bat copies it from
Downloads\Bulwark-offline\Bulwark the first time, if it is there.
