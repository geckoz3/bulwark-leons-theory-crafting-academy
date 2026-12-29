# Leveling guides (Professions page, Guide tab)

`tools/guides.json` holds the Guide tab's data; `build_addon_data.py` writes it into `Data.lua` as `guides`. Everything
is a fact written in our own words. No text, maps or routes are copied. Read 2026-12-29.

## Sources

All from wow-professions.com's WoW: Forever section:

- https://www.wow-professions.com/forever/herbalism-leveling-guide
- https://www.wow-professions.com/forever/mining-leveling-guide
- https://www.wow-professions.com/forever/skinning-leveling-guide
- https://www.wow-professions.com/forever/fishing-leveling-guide
- https://www.wow-professions.com/forever/cooking-leveling-guide
- https://www.wow-professions.com/forever/fishing-and-cooking-leveling-guide
- https://www.wow-professions.com/forever/lockpicking-leveling-guide

The Expert Cooking and Expert Fishing books (`expert` in `tools/trainers.json`) come from the same pages.

## Choices

- A herb shows the skill it needs only where the guide gives one. The rest are pickable at the start of their step.
- The item ids of Hot Spices (2692) and Alterac Swiss (8932) are set by hand under `ids`: the materials list lacks them.

## Open questions

- One source: nothing here has been checked in game or against a second guide.
- Our recipe data (Classic Era) has no Hot Spices in Goblin Deviled Clams and Roast Raptor, while the guide does. The
  Skill-Up Helper's costs for the two may be short of the spices.
- The guide's routes are drawn on its maps, so the tab names zones and places, not paths or coordinates.
