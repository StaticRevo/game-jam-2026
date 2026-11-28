extends Area2D

signal shop_requested
var elapsed := 0.0

func _process(delta: float) -> void:
	elapsed += delta
	$Cat.frame = floori(elapsed * 6) % $Cat.hframes

func interaction_hint() -> String:
	return "Trade with Clover"

func can_interact(actor: Node2D) -> bool:
	return actor == get_parent().get("active") and get_parent().can_shop()

func interact(actor: Node2D) -> void:
	if can_interact(actor):
		shop_requested.emit()
