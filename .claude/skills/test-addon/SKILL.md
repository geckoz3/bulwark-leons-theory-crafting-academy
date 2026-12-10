---
name: test-addon
description: Model-invoked. Run and extend the addon's offline tests after any change under addon/ or tools/goals.json.
---

# Test the addon

1. `pip install lupa` (once), then `python tests/test_addon.py`. It must end with `all passed`.
2. A failure names the step. Fix the addon, not the test, unless the test is wrong about the game.
3. New behaviour gets a check in `tests/test_addon.py`. New game API calls get a mock in `tests/mock_ui.lua`.
4. The mock answers unknown methods with a function returning nil, and unknown fields with a function too:
   set fields the addon tests for (like `TT.bulwarkDivider = false`) before the code runs.
5. The tests can't see layout. For anything visual, ask the player for an in-game screenshot.
