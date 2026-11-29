# Game improvement review

The Graphify scan covers the campaign scenes, scripts, resources, shaders, and
tests. It includes explicit dependencies and direct calls within a script.
Runtime signal connections, node lookups, and movement still need playtesting.

| Priority | Improvement | What to check in a playtest |
| --- | --- | --- |
| 1 | Keep the Deepwood melody visible after Ginger reads the stone. Show the completed notes, the next note, and a symbol for each mushroom. Today the clue expires after 14 seconds and a wrong note resets the full sequence. | A first-time player can finish each route without going back to reread the stone or identifying caps by color alone. |
| 2 | Make the Level 1 route choice visible before the player crosses the log bridge. Highlight the mouse or dog for the active character and show the next route when the choice is recorded. Today the exit requires a choice, while the gate already looks open. | The player can tell what is left to do and why they are taking a particular route to Deepwood. |
| 3 | Make recovery predictable. Add a checkpoint cue when a milestone saves, name the spot in the death menu, and visually distinguish a Sky Ruins fall recovery from a death. Chapters 1 and 2 send falls to Retry, while Chapter 3 can move a character back automatically. | Both characters return to safe ground, completed puzzles stay complete, and the player understands what just happened. |
| 4 | Make the ending test reliable in headless runs. The owl-bell test tries to capture screenshots without a renderer and exits successfully despite the resulting script error. Only capture on a rendered run, use a portable output path, and return the assertion failure count. | The full-house and empty-house ending checks both run, and a failed assertion makes the test command fail. |

## Code to start with

- [Deepwood melody and hint flow](../game-jam-2026/scripts/level_2.gd)
- [Level 1 exit and route choice](../game-jam-2026/scripts/level_1.gd) and
  [choice rules](../game-jam-2026/scripts/story/level_1_choices.gd)
- [Shared retry and checkpoint flow](../game-jam-2026/scripts/campaign_level.gd)
  and [Sky Ruins fall recovery](../game-jam-2026/scripts/level_3.gd)
- [Owl-bell and ending checks](../game-jam-2026/tests/owl_bell_endings_test.gd)

The shared campaign controller is inherited by all three chapters and the
experimental Level 1. Exercise pause, rewind, and retry in all chapters when
changing its input or recovery logic. Nine existing Godot test scripts ran
cleanly in the headless review. The owl-bell test reported a screenshot error.
