extends CanvasLayer

const PlayableCharacter = preload("res://scripts/characters/playable_character.gd")

@onready var ginger_health: ProgressBar = %GingerHealth
@onready var human_health: ProgressBar = %HumanHealth
@onready var stamina: ProgressBar = %Stamina
@onready var stamina_title: Label = %StaminaTitle
@onready var stats_panel: PanelContainer = %StatsPanel
@onready var stats_title: Label = %StatsTitle
@onready var stats_values: Label = %StatsValues
@onready var inventory: VBoxContainer = %Inventory
@onready var inventory_items: Label = %InventoryItems
@onready var hint: Label = %Hint

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_stats"):
		stats_panel.visible = not stats_panel.visible
		get_viewport().set_input_as_handled()

func update_status(ginger: PlayableCharacter, human: PlayableCharacter, active: PlayableCharacter) -> void:
	ginger_health.max_value = ginger.max_health
	ginger_health.value = ginger.health
	human_health.max_value = human.max_health
	human_health.value = human.health
	stamina.max_value = active.max_stamina
	stamina.value = active.stamina

	var human_active := active == human
	stamina_title.text = "Soldier stamina" if human_active else "Ginger stamina"
	if stats_panel.visible:
		stats_title.text = "Soldier stats" if human_active else "Ginger stats"
		stats_values.text = "Health  %d / %d\nStamina  %d / %d\nMove speed  %d px/s\nJump speed  %d px/s" % [
			active.health, active.max_health, active.stamina, active.max_stamina,
			active.move_speed, active.jump_speed,
		]
		inventory.visible = human_active
		inventory_items.text = "Empty" if human.inventory.is_empty() else "\n".join(human.inventory)

	var target := active.get_interaction_target()
	if target != null:
		var action: String = target.interaction_hint() if target.has_method(&"interaction_hint") else "Interact"
		hint.text = "[E]  " + action
	elif human_active:
		hint.text = "Walk into the crate to push it. Look for the lever and the supply pickup."
	else:
		hint.text = "Try the flowerpot, or jump onto the ledge to the right."
