extends CharacterBody2D

var inventory: Array[String] = []

func add_inventory_item(item_name: String) -> void:
	inventory.append(item_name)
