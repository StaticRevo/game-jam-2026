# The Lost Whiskers (Paws of Chaos): Developer 2 puzzle system (feature/puzzle-mechanics)

Godot 4.3+. Drop `scripts/` and `scenes/` into the project root (they follow the folder structure in the plan).
Test rooms (press F6 on each):
- `scenes/debug/chain_test_level.tscn`: Level 1 chain (crate, flowerpot, broom, mechanism, gate) and plate, squirrel, branch, rock, bridge.
- `scenes/debug/swamp_sky_test_level.tscn`: Level 2 and 3 pieces (enemy mouse, floating log, balloon, rainbow).

## What's here (scripts/interactables)

| Script | Plan task |
|---|---|
| `chain_link.gd` (ChainLink) | Signal-based chain reactions + one-shot guard. Base class for everything below. |
| `interaction_zone.gd` (InteractionZone) | Reusable interactable, following Developer 1's system: monitorable Area2D on physics layer 3, group `interactable`, `interact(character)`, `can_interact(character)` (Human / Ginger / Both, and not already used), `interaction_hint()` (set **Hint Text** in the Inspector). |
| `pushable_crate.gd` (PushableCrate) | Pushable crates / logs (human only; Ginger can stand on them). |
| `pressure_plate.gd` (PressurePlate) | Pressure plates. |
| `lever.gd` (Lever) | Levers and hanging mechanisms. |
| `falling_object.gd` (FallingObject) | Falling and breakable objects: flowerpot, broom, branch, rolling rock. |
| `scripted_animal.gd` (ScriptedAnimal) | Scripted bird / squirrel movement along waypoints, no AI. |
| `gate.gd` (Gate) / `bridge.gd` (Bridge) | Opening gates and lowering bridges. |
| `enemy_mouse.gd` (EnemyMouse) | Level 2 mice: patrol, touching a visible Human is lethal, while visible Ginger nearby scares them away (can start a chain). Make its CollisionShape2D tall (about the human's jump height) so the human can't hop over it. |
| `moving_platform.gd` (MovingPlatform) | Level 2 floating log, Level 3 hot air balloons. Needs an AnimatableBody2D child; characters ride it. Can loop back and forth. |
| `hazard_zone.gd` (HazardZone) | Water, swamp, pits: a character falling in dies individually. Also put one under the whole level as a safety net. |
| `level_restart.gd` (LevelRestart) | Shared restart used by mice and hazards. |
| `appearing_platform.gd` (AppearingPlatform) | Level 3 rainbow: invisible and not solid until triggered, then fades in and becomes walkable. |

**Reset:** every object starts from its scene state, so restart = `get_tree().reload_current_scene()` (Developer 4's R key).

## How to use it (for Developer 3)

1. Add a Node2D, attach e.g. `falling_object.gd`, add your Sprite2D and (if solid) a StaticBody2D child.
2. If the player presses E on it, add an Area2D child with `interaction_zone.gd` and a CollisionShape2D, and set **Allowed** to Human, Ginger or Both.
3. In **Next Links**, add the objects that should react after it. That's the whole chain: no code.
4. Tweak **Delay Before** for comic timing.

## Agreements with other devs

- **Developer 1 (agreed):** characters find puzzle objects on layer 3 in group `interactable` and call `can_interact`, `interaction_hint` and `interact`. Characters must stay on physics **layer 1**, because pressure plates, mice and water hazards detect bodies on layer 1.

- **Developer 1:** characters are in group `human` or `ginger` and have `var is_active: bool`.
- **Developer 4:** if you add a level manager, put it in group `level_manager` with a `restart_level()` method and the mice will use it (otherwise they reload the scene).
- **Developer 4:** input actions are named `move_left`, `move_right`, `jump`, `interact`, `switch_character`, `restart`.
- `scripts/debug/` contains stand-in characters for testing only. Delete them once Developer 1's characters are merged.


For an instant lethal hazard, call `character.die()`. For health-based damage use
`character.change_health(-damage)`. The playable character owns death and the
level controller handles handoff, rewind lockout, and game over. Use
`character.is_alive()` when adding new targeting or contact rules. Enemies use
physics layer 1 as solid cover by default. Add any separate solid obstacle layer
to the enemy's Vision Mask. Stand-in characters in the legacy puzzle debug
rooms still use the restart fallback.
