---
name: ship-addon
description: Model- and user-invoked (/ship-addon). Every change ships this way - a pull request with a detailed description, merged at once, then installed in the player's AddOns folder. Use after any change to the repo, without being asked.
---

# Ship a change

The player's rule: **every change is a pull request with a detailed description, merged right away, then installed**.
Never push to main directly. `tools/ship.py` does the mechanics; you write the description.

## 1. Before shipping
- Addon change: both suites must pass (`python tests/test_addon.py`, `python tests/test_selfcheck.py`); ship.py runs
  them again and stops on a failure. A new feature gets a `SelfCheck.lua` check guarded with `need()`.
- Player-facing change: add it to `CHANGELOG.md` under the top section (it's also the in-game What's new box, built
  into Data.lua by `tools/build_addon_data.py`: rebuild after editing the changelog). A release bumps
  `## Version` in `addon/Bulwark/Bulwark.toc` and renames the section `## X.Y.Z (date)`.

## 2. The pull request
Write the description to `/tmp/pr.md` (player's words first, then the technical part):

```
## What changed for the player
- one bullet per visible change, in plain words

## Why
- the report, screenshot or request it answers

## How it works
- files and functions touched, data rebuilt, anything a reviewer should know (limits, guesses, what's unverified)
```

Then: `python tools/ship.py pr --branch <short-kebab-name> --title "<what changed, for the player>" --body /tmp/pr.md`.
It appends Checks (test counts), Files, and "In game" (`/reload` or full restart), opens the PR, squash-merges it,
deletes the branch, and leaves you on an up-to-date main. Its JSON output has the PR number, URL and addon files.

## 3. Install in the player's AddOns folder
1. `mcp__remote-devices__device_list_dir` on `F:\World of Warcraft\_forever_\Interface\AddOns\Bulwark` with
   `recursive: true`; save the JSON result to `/tmp/listing.json` (Write tool).
2. `python tools/ship.py install --listing /tmp/listing.json` (the last merge's files; `--all` for everything).
3. Pass its printed JSON as `files` to `mcp__remote-devices__device_commit_files`. A rejection for an unread file:
   stage that file with `device_stage_files`, then retry with the mtime it returns.
4. Files deleted in the repo can't be deleted on the PC: tell the player which.

## 4. The player's local git (`D:\git\bulwark`)
You can't write `.git` folders on the PC. The player's scheduled task "Leon's Academy git sync" (set up by
`D:\git\Turn on automatic sync.bat`, copies in `tools/windows/`) pulls main every 10 minutes, so a merge reaches it by
itself. If `D:\git\bulwark` has no `.git` yet, remind the player to run that script once.
After each pull, `Bulwark sync quiet.bat` also copies `addon\Bulwark` into the WoW AddOns folder (adds and
updates files, never deletes), so a merge reaches the game within 10 minutes even without step 3's install.
The task runs the copy in `D:\git`, not the one in `tools/windows/`: when that script changes, ask the player to copy
it up to `D:\git` once.

## 5. Tell the player
One short message: the PR link, what changed, `/reload` or full restart (restart only when ship.py says so: never for a version bump), and what to check in game (`/lab selftest`
then `/reload` lets you read the results from their WTF folder with `tools/read_selfcheck.py`).

## Release (only when the player asks)
`git tag vX.Y.Z && git push --tags`: GitHub Actions packages it for CurseForge and GitHub.
