extends RefCounted

static func is_alive(character: Node) -> bool:
	return is_instance_valid(character) and (not character.has_method(&"is_alive") or character.is_alive())
