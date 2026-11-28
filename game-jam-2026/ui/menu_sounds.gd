extends RefCounted

const SELECT := preload("res://assets/SFX/UI/sci_fi_select.wav")
const SELECT_BIG := preload("res://assets/SFX/UI/sci_fi_select_big.wav")


static func bind(button: BaseButton, major_action: bool = false) -> void:
	button.pressed.connect(func() -> void:
		play(button.get_tree(), major_action)
	)


static func play(tree: SceneTree, major_action: bool = false) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = SELECT_BIG if major_action else SELECT
	player.volume_db = -12.0
	# Keep the click audible when its button changes the current scene.
	tree.root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player
