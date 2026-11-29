class_name Chaos
extends Node
## Modo sandbox estilo Minecraft: T cambia lo que spawneas, Y lo spawnea donde miras.
## Dragon, monstruos de bloques, explosiones, meteoritos, civiles/bandas con IA.
## Los NPC reaccionan solos (huyen, policia/bandas atacan) via NPC.respond_to_disaster / react_to_invasion.

const ITEMS := ["DRAGON", "MONSTRUO", "EXPLOSION", "METEORITOS", "TORMENTA DE DRAGONES", "CIVILES", "BANDA GROVE", "BANDA BALLAS", "POLICIAS"]
var main: Node
var assets: SAAssets
var sel := 0
var _thought_t := 0.0

func setup(p_main: Node, p_assets: SAAssets) -> void:
	main = p_main
	assets = p_assets

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_T:
			sel = (sel + 1) % ITEMS.size()
			main.hud.toast("Spawn: " + ITEMS[sel] + "  (Y para crear)", Color("#ff9d3d"))
		elif ev.keycode == KEY_Y:
			spawn(ITEMS[sel], _aim_point())

func _aim_point() -> Vector3:
	var cam: Camera3D = main.player.cam
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * 120.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [main.player.get_rid()])
	var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return (h["position"] as Vector3) if not h.is_empty() else to

func _ground_y_safe(p: Vector3) -> float:
	return main._ground_y(p.x, p.z, p.y)

func spawn(what: String, p: Vector3) -> void:
	match what:
		"DRAGON": spawn_dragon(p + Vector3(0, 25, 0))
		"MONSTRUO": spawn_monster(p + Vector3(0, 2, 0))
		"EXPLOSION": explode(p, 22.0)
		"METEORITOS": _meteor_shower(p)
		"TORMENTA DE DRAGONES":
			for i in 4:
				spawn_dragon(p + Vector3(randf_range(-30, 30), 30 + i * 6, randf_range(-30, 30)))
		"CIVILES": _spawn_npcs(p, "civ", 6)
		"BANDA GROVE": _spawn_npcs(p, "grove", 4)
		"BANDA BALLAS": _spawn_npcs(p, "ballas", 4)
		"POLICIAS": _spawn_npcs(p, "police", 4)
	main.hud.toast("Creado: " + what, Color("#ff4d6d"))

func _spawn_npcs(p: Vector3, faction: String, n: int) -> void:
	for i in n:
		var npc := NPC.new()
		npc.setup(assets, faction)
		main.add_child(npc)
		var q := p + Vector3(randf_range(-4, 4), 1.5, randf_range(-4, 4))
		npc.global_position = q

## ---------- Explosiones y destruccion ----------
func explode(p: Vector3, radius: float) -> void:
	# destruye objetos del mapa en radio (se reconstruyen a los 45 s)
	var n_destroyed := 0
	for o in get_tree().get_nodes_in_group("sa_object"):
		if o is SAObject and not o.broken and o.global_position.distance_to(p) < radius:
			if o.destroy(false, (o.global_position - p).normalized() * 6.0):
				n_destroyed += 1
				if n_destroyed > 40:
					break
	for b in get_tree().get_nodes_in_group("placed_block"):
		if b.global_position.distance_to(p) < radius and b.has_method("destroy"):
			b.destroy()
	for c in get_tree().get_nodes_in_group("vehicle"):
		if c is RigidBody3D and c.global_position.distance_to(p) < radius * 1.5:
			var d: Vector3 = (c.global_position - p)
			c.apply_central_impulse(d.normalized() * 9000.0 / maxf(1.0, d.length() * 0.3) + Vector3(0, 3500, 0))
	for n in get_tree().get_nodes_in_group("npc"):
		if n is NPC and not n.dead:
			var dist: float = n.global_position.distance_to(p)
			if dist < radius * 1.6:
				n.take_damage(maxf(0.0, 160.0 * (1.0 - dist / (radius * 1.6))), (n.global_position - p).normalized() * 8.0, true)
			if dist < 120.0:
				n.respond_to_disaster(p)
	var pl = main.player
	var pd: float = pl.global_position.distance_to(p)
	if pd < radius:
		main.hurt(60.0 * (1.0 - pd / radius))
	main.audio.play("pistol", -2.0, 0.5)
	_fx(p, radius)

func _fx(p: Vector3, radius: float) -> void:
	var s := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	s.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.05)
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.material_override = mat
	main.add_child(s)
	s.global_position = p
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 8.0
	l.omni_range = radius * 2.0
	s.add_child(l)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector3.ONE * radius * 0.7, 0.35)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(s.queue_free)

func _meteor_shower(p: Vector3) -> void:
	for i in 12:
		var t := get_tree().create_timer(0.25 * i)
		var target := p + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
		t.timeout.connect(func() -> void: _meteor(target))

func _meteor(target: Vector3) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 3.0
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.1, 0.05)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.35, 0.05)
	m.material_override = mat
	main.add_child(m)
	m.global_position = target + Vector3(20, 120, 10)
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", target, 1.2)
	tw.tween_callback(func() -> void:
		explode(target, 16.0)
		m.queue_free())

## ---------- Criaturas ----------
func spawn_dragon(p: Vector3) -> void:
	var d := Dragon.new()
	d.chaos = self
	main.add_child(d)
	d.global_position = p

func spawn_monster(p: Vector3) -> void:
	var d := BlockMonster.new()
	d.chaos = self
	main.add_child(d)
	d.global_position = p

## ---------- Conciencia: pensamientos sobre la cabeza ----------
func _process(dt: float) -> void:
	_thought_t -= dt
	if _thought_t > 0.0 or main == null or not main.started:
		return
	_thought_t = 1.2
	var ppos: Vector3 = main.player.global_position
	for n in get_tree().get_nodes_in_group("npc"):
		if not (n is NPC) or n.dead or n.global_position.distance_to(ppos) > 40.0:
			continue
		var lab: Label3D = n.get_node_or_null("Thought")
		if lab == null:
			lab = Label3D.new()
			lab.name = "Thought"
			lab.position = Vector3(0, 2.3, 0)
			lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lab.font_size = 28
			lab.pixel_size = 0.006
			lab.no_depth_test = true
			n.add_child(lab)
		var txt := ""
		match n.state:
			"flee": txt = ["¡Socorro!", "¿Qué es eso?!", "¡Corran!", "Quiero vivir..."][randi() % 4]
			"attack": txt = ["¡Te voy a matar!", "¡Fuego!", "Hoy no."][randi() % 3]
			"respond": txt = "Voy para allá"
			"chat": txt = "Hola, ¿qué tal?"
			_: txt = ""
		lab.text = txt
