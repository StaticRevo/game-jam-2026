class_name LevelRestart
## Shared restart used by hazards and enemies.
## Developer 4's level manager can own it: put it in group "level_manager"
## with a restart_level() method. Otherwise the scene just reloads.

static func restart(tree: SceneTree) -> void:
	var manager := tree.get_first_node_in_group("level_manager")
	if manager != null and manager.has_method("restart_level"):
		manager.restart_level()
	else:
		tree.reload_current_scene()
