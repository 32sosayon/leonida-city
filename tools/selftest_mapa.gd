extends SceneTree
## godot --headless --path . --script tools/selftest_mapa.gd
const MC := preload("res://mapa_compartido/mapa_compartido.gd")

func _initialize() -> void:
	var h: String = MC.selftest("res://mapa_compartido/mapa_compartido.json", "godot")
	quit(0 if h != "" else 1)
