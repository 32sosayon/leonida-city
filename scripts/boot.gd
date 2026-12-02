extends Node
## Arranque: modo GTA SA completo si hay datos extraidos + chunks horneados en PC;
## si no (movil / sin datos) -> Costa Violeta (autocontenido).

const LocalMap := preload("res://scripts/local_map.gd")

func _ready() -> void:
	var local_map := not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("--costa") and LocalMap.is_available(LocalMap.data_dir())
	if not local_map:
		print("Leonida: Costa Violeta (sin mapa local listo o modo Costa solicitado).")
	get_tree().change_scene_to_file.call_deferred("res://main.tscn" if local_map else "res://costa_violeta.tscn")
