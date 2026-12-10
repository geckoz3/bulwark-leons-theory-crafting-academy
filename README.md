# Leon's Academy

Protection Paladin theorycrafting for **WoW: Forever**: an in-game addon and a web gear planner.
The project's code name is **Bulwark** (the addon folder, `/blw`, saved data `BulwarkDB`).

## What's here

| Folder | What it is |
|---|---|
| `addon/Bulwark/` | The WoW addon. Window (`/blw`), tabbed stat sheet, editable stat weights with export and import, item tooltips, best runs, OneForAll / EllesmereUI integration. |
| `web/` | The gear planner page, its item data, and the offline launcher (`Start Bulwark.bat`). |
| `tools/` | Builds the item data: `build_items.py` (web) and `build_addon_data.py` (addon). `goals.json` is shared by both. |
| `tests/` | Addon tests that run outside the game, on a mock of the WoW API. |
| `.claude/skills/` | Skills for Claude when working on this repo. |

## Install the addon

Copy `addon/Bulwark` into `World of Warcraft\_forever_\Interface\AddOns\`, then restart the game.
Or get the zip from CurseForge / GitHub Releases.

## Run the planner offline

Double-click `web\Start Bulwark.bat` (needs Python 3). It serves the page on http://localhost:8765 and reads your
equipped gear from Syndicator's save file in your WoW folder. The sim engine (`web\lib.wasm`, 33 MB) isn't in git:
the launcher copies it from your old Bulwark-offline download, or get `lib.wasm.gz` from wowsims.com/forever and unzip it into `web\`.

## Develop

```
pip install lupa
python tests/test_addon.py                                   # addon tests
python tools/build_addon_data.py web/items.json addon/Bulwark/Data.lua
python tools/build_items.py <wowsims-forever>/assets/database/db.json web/items.json
```

See `AGENTS.md` for how the code fits together and `GLOSSARY.md` for the terms.

## Release

Tag a version (`git tag v2.2.0 && git push --tags`). GitHub Actions runs the tests and the BigWigs packager, which
uploads the zip to GitHub Releases and, once set up, CurseForge. CurseForge setup, once:

1. Create the project on CurseForge (World of Warcraft > Addons), name "Leon's Academy".
2. Add its project ID to `addon/Bulwark/Bulwark.toc`: `## X-Curse-Project-ID: 123456`.
3. Create an API token (CurseForge > My API Tokens) and add it to this repo as the secret `CF_API_KEY`.

## Credits

Item data: [WoWSims Forever](https://github.com/wowsims/forever) (MIT). Drop chances: Wowhead loot data.
Sim engine: WoWSims (MIT). See `THIRD_PARTY.md`.
