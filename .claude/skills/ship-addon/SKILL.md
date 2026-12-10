---
name: ship-addon
description: User-invoked (/ship-addon). Test, version, commit and install the addon into the player's WoW folder, and release when asked.
---

# Ship the addon

1. Run the `test-addon` skill. Stop on any failure.
2. Bump `## Version` in `addon/Bulwark/Bulwark.toc` and add a `CHANGELOG.md` entry in the player's words.
3. Commit with a message that says what changed for the player.
4. Install: copy the changed files from `addon/Bulwark/` to
   `F:\World of Warcraft\_forever_\Interface\AddOns\Bulwark\` (device file tools, folder already granted).
5. Tell the player: `/reload` for edited files, a full restart if a file was added or the TOC changed.
6. Release only when the player says so: `git tag vX.Y.Z && git push --tags` (GitHub Actions packages it).
