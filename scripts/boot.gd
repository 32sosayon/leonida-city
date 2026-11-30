extends Node
## Arranque: modo GTA SA completo si hay datos extraidos + chunks horneados en PC;
## si no (movil / sin datos) -> Costa Violeta (autocontenido).

func _ready() -> void:
	var raw := DirAccess.dir_exists_absolute("C:/Users/Admin/Documents/saaaaa/godot_sa/data/world_chunks")
	var baked := FileAccess.file_exists(ProjectSettings.globalize_path("res://baked").path_join("index.json"))
	var gta := raw and baked and not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("--costa")
	get_tree().change_scene_to_file.call_deferred("res://main.tscn" if gta else "res://costa_violeta.tscn")
