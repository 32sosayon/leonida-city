extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> bool:
	if not value:
		push_error(label)
	return value

func _run() -> void:
	change_scene_to_file("res://boot.tscn")
	for _i in range(7):
		await process_frame
	var game: Node3D = current_scene
	if not _check(game != null and game.has_method("_update_clean_drive"), "El arranque no abrió Costa Violeta"):
		quit(1)
		return
	game.enter_city()
	game.player.position = game.car.position + Vector3(1.7, 0, 0)
	game._toggle_vehicle()
	var ok := _check(game.driving and not game.activity_on, "subir al auto en paseo libre")
	game.speed = 15.0
	var original_cash: int = game.cash
	game._update_clean_drive(0.02)
	game.car.position += Vector3(75, 0, 0)
	game._update_clean_drive(0.02)
	ok = _check(game.clean_distance == 0.0, "saltar de posición no da metros") and ok
	game._update_clean_drive(0.02)
	for _i in range(20):
		game.car.position.x += 1.0
		game._update_clean_drive(0.02)
	ok = _check(game.clean_distance == 20.0, "avance válido") and ok
	game.hit_cd = 0.1
	game._update_clean_drive(0.02)
	ok = _check(game.clean_distance == 0.0, "choque reinicia la racha") and ok
	game.hit_cd = 0.0
	game._update_clean_drive(0.02)
	for _i in range(320):
		game.car.position.x += 1.0
		game._update_clean_drive(0.02)
	ok = _check(game.cash == original_cash + 60 and not game.clean_bonus_ready, "recompensa única") and ok
	game.clean_bonus_ready = true
	game._load_game()
	ok = _check(not game.clean_bonus_ready, "recompensa guardada") and ok
	if ok:
		print("PASS paseo limpio (6 comprobaciones)")
	quit(0 if ok else 1)
