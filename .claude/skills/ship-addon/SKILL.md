---
name: ship-addon
description: Model- and user-invoked (/ship-addon). Every change ships this way - a pull request with a detailed description, merged at once, then installed in the player's AddOns folder. Use after any change to the repo, without being asked.
---

# Ship a change

The player's rule: **every change is a pull request with a detailed description, merged right away, then installed**.
Never push to main directly. `tools/ship.py` does the mechanics; you write the description.

## Version numbers
The player's rule (2026-12-14), from 2.10.0 on: **MAJOR.MINOR.PATCH**.
- **MAJOR** (first number up by one, the other two back to 0): something new, a big change to what the addon is or does.
- **MINOR** (second number, 2.10.0 -> 2.11.0): a new or updated feature, a page, a tab, a new option.
- **PATCH** (third number, 2.10.0 -> 2.10.1): a minor fix or a bug fix, small wording or layout fixes, and look
  changes to something that's already there (colours, corners, art, restyling a page). The run from 3.14.1 to 3.14.5
  shows the pattern; 3.15.0 (a restyle) should have been a patch.
- A doc-only pull request (README, docs, skills, guides, no addon or data change) doesn't bump the version.
- A bump resets the numbers after it (2.11.2 -> 2.12.0). One pull request, one bump: when a change has
  both a feature and fixes, the feature decides (minor).
- Before 2.10.0 everything after 2.9.0 went into the last number (up to 2.9.100); don't follow that pattern.

## 1. Before shipping
- Addon change: both suites must pass (`python tests/test_addon.py`, `python tests/test_selfcheck.py`); ship.py runs
  them again and stops on a failure. A new feature gets a `SelfCheck.lua` check guarded with `need()`, and a test in
  `tests/test_addon.py` for what it does (labels, layout that must not overlap, the numbers it shows).
- Player-facing change: add it to `CHANGELOG.md` under the top section (it's also the in-game What's new box, built
  into Data.lua by `tools/build_addon_data.py`: rebuild after editing the changelog). A release bumps
  `## Version` in `addon/Bulwark/Bulwark.toc` (by the rules under **Version numbers** above) and renames the section
  `## X.Y.Z (date)`.
- Feature guide: a pull request that adds, renames, moves or removes a feature updates its entry in `NS.GUIDE`
  (`addon/Bulwark/Guide.lua`), the in-game guide that shows after updates. One entry per feature, under its page, in
  the same plain words as the changelog: a name and one or two short sentences. A new sidebar page gets its own area
  (a test fails without one).
- One request, one pull request. When the player sends several notes (several screenshots, say), each gets its own
  branch, version and pull request, in the order they asked.

### Writing the changelog
The changelog is read in game by the player, so it describes what they see, not the code.
- One bullet per visible change. Open with the feature's name in bold as the game shows it (**Clear and sync**,
  **Top 10**), then say where it is and what it does now, in plain words.
- Say what it was before when a name or place changed ("**Weights** is the new name of the Goal row").
- No file names, functions, variables or test names. The one exception is a bug fix: a bullet that starts
  **Fixed:** may name the file and function that was wrong, after saying what the player saw go wrong.
- Keep each bullet to one or two sentences. Wrap lines at about 120 characters.

## 2. The pull request
Write the description to `/tmp/pr.md`. It is read by the player first, so it leads with what they'll see, in their
words, and keeps code out unless the change fixes a bug. Use every heading below, in this order; write "None" under
one that has nothing, rather than dropping it.

```
## Summary
One or two sentences: what the player gets, and which request it answers.

## What changed in game
- **Feature or page name:** what it looks like or does now. One bullet per visible change, grouped by page.
- Say what it replaced when a name, place or behaviour changed.

## Why
- The request it answers: quote the player's note or describe the screenshot ("Sets line: move Sim to its own row").
- How you read the note, when it could be read more than one way, and anything you decided for them.

## How to see it in game
1. What to do after `/reload` (or a full restart): which page to open, what to click.
2. What they should see, and what would mean it's wrong.

## Bug fix details
Only for a bug fix (otherwise "None"): what went wrong, the cause with file and function names, and the fix.

## Tests
- Each new or changed check in plain words: what it proves ("the Sets row and the Custom row don't overlap").
- Anything only the game can show (layout, fonts, live numbers): say it needs a look in game.

## Open questions and limits
- Guesses, numbers you couldn't check, things left for later, data the addon doesn't have. "None" if none.
```

Leave file lists and test counts out: ship.py appends **Checks** (test counts), **Files** and **In game** (`/reload`
or full restart) by itself. The title says what changed for the player, with the version first ("2.9.8: Sim gets its
own row on Character's Sets line"). `.github/pull_request_template.md` holds the same headings for pull requests
opened on GitHub.

Then: `python tools/ship.py pr --branch <short-kebab-name> --title "<what changed, for the player>" --body /tmp/pr.md`.
It appends Checks (test counts), Files, and "In game" (`/reload` or full restart), opens the PR, squash-merges it,
deletes the branch, and leaves you on an up-to-date main. Its JSON output has the PR number, URL and addon files.
Add `--open-only` when the player merges it themselves (they asked to review first, or this session may not merge
without their word): it stops after opening the pull request. `--message <file>` sets the commit message.

## 3. Install in the player's AddOns folder
1. `mcp__remote-devices__device_list_dir` on `F:\World of Warcraft\_forever_\Interface\AddOns\Bulwark` with
   `recursive: true`; save the JSON result to `/tmp/listing.json` (Write tool).
2. `python tools/ship.py install --listing /tmp/listing.json` (the last merge's files; `--all` for everything).
3. Pass its printed JSON as `files` to `mcp__remote-devices__device_commit_files`. A rejection for an unread file:
   stage that file with `device_stage_files`, then retry with the mtime it returns.
4. Files deleted in the repo can't be deleted on the PC: tell the player which.

## 4. The player's local git (`D:\git\bulwark`)
You can't write `.git` folders on the PC from the sandbox. The scheduled task "Leon's Academy git sync"
runs `D:\git\bulwark\tools\windows\bulwark sync hidden.vbs` every 10 minutes: it pulls main and copies
`addon\Bulwark` into the WoW AddOns folder (adds and updates files, never deletes). A merge reaches the
game within 10 minutes even without step 3's install. The log is `D:\git\local\bulwark\bulwark-sync.log`.
`D:\git` holds one folder per git project. `D:\git\local` is this PC only (logs, the old bundle, one-time
setup). The sync scripts that run are the ones in the repo (`tools/windows/`). If `D:\git\bulwark` has no
`.git` yet, the player runs `D:\git\local\bulwark\Update Bulwark from GitHub.bat` once, then
`tools\windows\Turn on automatic sync.bat` once.

## 5. Tell the player
One short message: the PR link, what changed, `/reload` or full restart (restart only when ship.py says so: never for a version bump), and what to check in game (`/lab selftest`
then `/reload` lets you read the results from their WTF folder with `tools/read_selfcheck.py`).

## Release to CurseForge (only when the player asks)
Claude's sessions can't push tags, so a release is a pull request too:
1. Main must already hold the version (its changelog section and `## Version`). Release the version on main; don't bump.
2. Write the version, alone, to `docs/release.txt` (`3.14.6`), and ship it as a doc-only pull request titled
   "Release X.Y.Z to CurseForge" (no version bump).
3. The merge starts `.github/workflows/release.yml`: it checks that `docs/release.txt`, the TOC and the changelog agree
   and that the version isn't released yet, runs both suites, tags the merge `vX.Y.Z` and packages it. CurseForge gets
   the zip with that version's changelog section; GitHub Releases gets the same.
4. Check the run: `gh api 'repos/geckoz3/bulwark-leons-theory-crafting-academy/actions/runs?per_page=5'` (name
   "Release"). A failed run names its reason in the log (no CF_API_KEY secret, versions that don't match, a version
   already tagged). A good run's log ends with "Uploading ... to https://wow.curseforge.com/projects/1866211" and
   "Success!", and a GitHub release vX.Y.Z appears. Release a new version each time: a version that's already tagged
   is refused, since it may already be on CurseForge (3.15.3 is, without a GitHub release).
5. The player can still release by hand: `git tag vX.Y.Z && git push --tags` from `D:\git\bulwark`.
The CurseForge description isn't part of the upload: it lives in `docs/curseforge-description.md` and is pasted on the
project's Description tab, after the player has read the text.
