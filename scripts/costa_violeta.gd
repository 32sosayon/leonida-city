extends Node3D
## COSTA VIOLETA: distrito neon autocontenido (sin assets externos) jugable en PC y movil.
## Actividades: CARRERA (checkpoints + rival), REPARTO (entregas), monedas/combos, nitro, trafico, niveles.

const MC := preload("res://mapa_compartido/mapa_compartido.gd")
const START := Vector3(4.0, 1.0, 26.5)
const CAR_START := Vector3(2.5, 0.67, 24.0)
const ROUTE := [
	Vector3(2.5, 0.0, -35.0), Vector3(-54.0, 0.0, -69.5),
	Vector3(-92.5, 0.0, 0.0), Vector3(-55.0, 0.0, 62.5),
	Vector3(2.5, 0.0, 34.0)
]
const LOOP := [Vector3(2.5, 0.0, -69.5), Vector3(-92.5, 0.0, -69.5), Vector3(-92.5, 0.0, 62.5), Vector3(2.5, 0.0, 62.5)]
const DELIVERY_SPOTS := [
	Vector3(2.5, 0.0, -20.0), Vector3(12.0, 0.0, 40.0), Vector3(-40.0, 0.0, -69.5), Vector3(-92.5, 0.0, -30.0),
	Vector3(-92.5, 0.0, 35.0), Vector3(-30.0, 0.0, 62.5), Vector3(14.0, 0.0, -60.0), Vector3(-70.0, 0.0, -69.5),
	Vector3(-75.0, 0.0, 62.5), Vector3(2.5, 0.0, 55.0)
]
const SAVE_PATH := "user://leonida_save.json"
const RANKS := ["Novato", "Repartidor", "Piloto", "Corredor", "Leyenda de Costa", "Rey del Neon"]

var palette: Dictionary = {}
var player := CharacterBody3D.new()
var car := VehicleBody3D.new()
var player_shape: CollisionShape3D
var camera := Camera3D.new()
var pivot := Node3D.new()
var arm := SpringArm3D.new()
var beacon: Node3D
var avatar: Node3D
var wheels: Array[MeshInstance3D] = []
var status := Label.new()
var detail := Label.new()
var toast := Label.new()
var cash_label := Label.new()
var nitro_bar := ProgressBar.new()
var driving := false
var heading := 0.0
var pitch := -0.22
var speed := 0.0
var elapsed := 0.0
var checkpoint := 0
var rng := RandomNumberGenerator.new()
var lrng := RandomNumberGenerator.new()
var touch := false
var tc: TouchControls
var level := 1
var mode := "race"
var cash := 0
var best_level := 1
var nitro := 1.0
var boosting := false
var time_left := 0.0
var activity_on := false
var combo := 0
var combo_t := 0.0
var shake := 0.0
var toast_t := 0.0
const CLEAN_TARGET := 300.0
const CLEAN_REWARD := 60
var clean_distance := 0.0
var clean_last := Vector3.ZERO
var clean_tracking := false
var clean_bonus_ready := true
var hit_cd := 0.0
var route: Array[Vector3] = []
var coins: Array[Node3D] = []
var boosts: Array[Node3D] = []
var traffic: Array[Dictionary] = []
var loop_len := 0.0
var rival: Node3D
var rival_path: Array[Vector3] = []
var rival_d := 0.0
var rival_total := 0.0
var rival_done := false
var coins_got := 0
var selftest := false
var st_frame := 0
var life: Life
var body_parts: Dictionary = {}
var hair_len := 0.3
var selfie := false
var boss: BossDragon
var hair_acc := 0.0
var peds: Array[Dictionary] = []
var walk_t := 0.0
var n_concrete: NoiseTexture2D
var autodrive := false
var max_traffic := 10
var fps_label := Label.new()
var fps_t := 0.0
var tt_done := false
var rear_wheels: Array[VehicleWheel3D] = []
var car_hp := 100.0
var flip_t := 0.0
var last_vel := Vector3.ZERO
var vmax_recent := 0.0
var pt_phase := -1
var pt_tick := 0
var pt_data: Dictionary = {}
const FRONT_GRIP := 4.6
const REAR_GRIP := 3.7
const HAND_GRIP := 1.5
const ENGINE_F := 6600.0
const BRAKE_F := 34.0
const HAND_BRAKE := 14.0
var perf: PerfGovernor
var car_vis: Node3D
var smoke: CPUParticles3D
var prev_speed := 0.0
var coyote := 0.0
var jump_buf := 0.0
var was_driving := false
var city: InfiniteCity
var look: CostaLook
var day_cycle: DayNight
var in_city := false
var code_buf := ""
var wanted := 0
var wanted_t := 0.0
var armor := 0
var arena_hp := 3
var hunters: Array[Dictionary] = []
var crates: Array[Dictionary] = []
var crate_t := 6.0
var quest_hint := Label.new()

func _ready() -> void:
	rng.seed = 81263
	lrng.randomize()
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or _cli().has("--touch")
	selftest = _cli().has("--selftest") or _cli().has("--physics")
	if _cli().has("--physics"):
		pt_phase = 0
	for i in LOOP.size():
		loop_len += (LOOP[i] as Vector3).distance_to(LOOP[(i + 1) % LOOP.size()])
	_register_actions()
	_light_world()
	_build_district()
	_build_props()
	_build_actors()
	_build_avatar_parts()
	_build_peds()
	_build_hud()
	_build_vehicle_fx()
	_build_rival()
	life = Life.new()
	add_child(life)
	life.setup(self)
	city = InfiniteCity.new()
	add_child(city)
	city.setup(self)
	look = CostaLook.new()
	add_child(look)
	look.setup(day_cycle, pivot)
	perf = PerfGovernor.new()
	add_child(perf)
	perf.setup(get_viewport(), day_cycle.sun, day_cycle.env)
	perf.on_quality = _on_quality
	_load_game()
	People.set_hair_len(body_parts, hair_len)
	if touch:
		tc = TouchControls.new()
		add_child(tc)
		tc.look.connect(_on_look)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for a in _cli():
		if a.begins_with("--hora="):
			day_cycle.hour = float(a.substr(7))
			day_cycle.rate = 0.0
			day_cycle.advance(0.0)
	if _cli().has("--cine"):
		perf.set_cine(true)
	if selftest and _cli().has("--arena"):
		level = 3
	_reset()
	selfie = _cli().has("--selfie")
	if _cli().has("--dragon"):
		spawn_dragon()
	if _cli().has("--casa"):
		life._enter_house.call_deferred(Life.DOORS[0])
	if _cli().has("--housetest"):
		life.house_test.call_deferred()
	if _cli().has("--drive"):
		driving = true
		player.hide()
		player.collision_layer = 0
		player.collision_mask = 0
		heading = _car_yaw()
		autodrive = true
		_start_activity()

func _register_actions() -> void:
	var bindings := {
		"coast_forward": KEY_W, "coast_back": KEY_S, "coast_left": KEY_A,
		"coast_right": KEY_D, "coast_brake": KEY_SPACE, "coast_sprint": KEY_SHIFT,
		"coast_use": KEY_F, "coast_reset": KEY_R, "coast_nitro": KEY_E, "coast_act": KEY_Q, "coast_cine": KEY_C, "coast_quality": KEY_G
	}
	for action: String in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = bindings[action]
			InputMap.action_add_event(action, key)

func _light_world() -> void:
	var cycle := preload("res://scripts/day_night.gd").new()
	add_child(cycle)
	cycle.hour = 18.9
	cycle.rate = 0.012
	cycle.setup(self)
	day_cycle = cycle
	cycle.env.adjustment_saturation = 1.10
	cycle.env.adjustment_contrast = 1.05
	cycle.env.fog_density = 0.0015

func _material(tint: Color, emission: float) -> StandardMaterial3D:
	var key := Vector4(tint.r, tint.g, tint.b, emission)
	if not palette.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.82
		if emission <= 0.0:
			if n_concrete == null:
				n_concrete = _noise_tex(0.2, 2.5)
			material.normal_enabled = true
			material.normal_texture = n_concrete
			material.normal_scale = 0.3
			_triplanar(material, 0.4)
		if emission > 0.0:
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = emission
		palette[key] = material
	return palette[key]

func _noise_tex(freq: float, bump: float, normal := true) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = normal
	t.bump_strength = bump
	return t

func _triplanar(m: StandardMaterial3D, scale: float) -> void:
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)

func _asphalt_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#3a3d52")
	m.roughness = 0.34
	m.metallic = 0.12
	m.metallic_specular = 0.8
	m.normal_enabled = true
	m.normal_texture = _noise_tex(0.25, 3.0)
	m.normal_scale = 0.35
	_triplanar(m, 0.5)
	return m

func _sand_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#e6c6a0")
	m.roughness = 0.96
	m.normal_enabled = true
	m.normal_texture = _noise_tex(0.3, 3.0)
	m.normal_scale = 0.4
	_triplanar(m, 0.5)
	return m

func _parked_car(pos: Vector3, yaw: float, tint: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.2, 4.0)
	cs.shape = bs
	cs.position = Vector3(0, 0.6, 0)
	body.add_child(cs)
	var paint := _box(body, Vector3(0, 0.5, 0), Vector3(1.8, 0.55, 4.0), tint)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = tint
	pm.metallic = 0.6
	pm.roughness = 0.3
	paint.material_override = pm
	var gl := _box(body, Vector3(0, 1.0, 0.2), Vector3(1.45, 0.5, 1.9), Color("#14202e"))
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#14202e")
	gm.metallic = 0.9
	gm.roughness = 0.1
	gl.material_override = gm
	_box(body, Vector3(0, 1.3, 0.2), Vector3(1.4, 0.07, 1.5), tint)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.25, 1.3]:
			var w := _cylinder(body, Vector3(sx * 0.82, 0.34, z), 0.24, 0.34, Color("#16171d"))
			w.rotation.z = PI * 0.5
		_box(body, Vector3(0.6 * sx, 0.55, -2.01), Vector3(0.45, 0.12, 0.05), Color("#fff0ba"), false, 0.6)
		_box(body, Vector3(0.6 * sx, 0.55, 2.01), Vector3(0.45, 0.1, 0.05), Color("#ff243c"), false, 0.9)

func _build_props() -> void:
	var tints := [Color("#4fd0ff"), Color("#ffd23a"), Color("#9a7bff"), Color("#f0f0f0"), Color("#ff7a5a"), Color("#43d69a")]
	var i := 0
	for z in range(-62, 60, 17):
		_parked_car(Vector3(-9.3, 0, float(z) + rng.randf_range(-2.0, 2.0)), 0.0 if i % 2 == 0 else PI, tints[i % tints.size()])
		i += 1
	for x in range(-84, -14, 22):
		_parked_car(Vector3(float(x), 0, -66.5), PI * 0.5, tints[(i + 2) % tints.size()])
		_parked_car(Vector3(float(x) + 7.0, 0, 59.5), -PI * 0.5, tints[(i + 4) % tints.size()])
		i += 1
	for z in range(-60, 62, 15):
		var bz := float(z)
		_box(self, Vector3(22.5, 0.45, bz), Vector3(0.6, 0.12, 2.0), Color("#7a5a48"))
		_box(self, Vector3(22.85, 0.85, bz), Vector3(0.12, 0.7, 2.0), Color("#7a5a48"))
		_box(self, Vector3(22.5, 0.22, bz - 0.8), Vector3(0.5, 0.45, 0.12), Color("#2b2d3a"))
		_box(self, Vector3(22.5, 0.22, bz + 0.8), Vector3(0.5, 0.45, 0.12), Color("#2b2d3a"))
	for z in range(-70, 70, 6):
		var bol := _cylinder(self, Vector3(7.9, 0.4, float(z)), 0.8, 0.09, Color("#d8d8e8"))
		_mesh(self, _ring_cap(), Vector3(7.9, 0.82, float(z)), Color("#ff58b6"), 1.6)
	var boards := [["NEON & CO", Color("#ff58b6")], ["COSTA FM 108", Color("#47e7ed")], ["PALM BAR", Color("#ffd23a")]]
	for j in boards.size():
		var bz2 := -50.0 + j * 52.0
		_box(self, Vector3(25.5, 2.6, bz2), Vector3(0.3, 5.2, 0.3), Color("#2b2d3a"))
		_box(self, Vector3(25.2, 6.2, bz2), Vector3(0.4, 3.0, 8.0), Color("#12121c"))
		_box(self, Vector3(25.0, 6.2, bz2), Vector3(0.12, 2.5, 7.4), boards[j][1], false, 1.1)
		var lb := Label3D.new()
		lb.text = boards[j][0]
		lb.position = Vector3(24.8, 6.2, bz2)
		lb.rotation.y = -PI * 0.5
		lb.pixel_size = 0.03
		lb.font_size = 64
		lb.outline_size = 10
		lb.modulate = Color("#ffffff")
		add_child(lb)
	var aw := [Color("#ff58b6"), Color("#f8f0e0")]
	for row in range(6):
		var z0 := -54.0 + row * 21.0
		for k in range(8):
			_box(self, Vector3(-10.4, 3.1 - k * 0.0, z0 - 5.6 + k * 1.6), Vector3(1.6, 0.1, 1.5), aw[k % 2])
		_cylinder(self, Vector3(-9.0, 0.45, z0 + 7.6), 0.9, 0.35, Color("#43d69a"))
		_cylinder(self, Vector3(-9.0, 0.35, z0 + 6.2), 0.7, 0.14, Color("#c0392b"))

func _ring_cap() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 0.1
	s.height = 0.2
	s.radial_segments = 8
	s.rings = 4
	return s

func _build_avatar_parts() -> void:
	var spec := {"skin": Color(People.SKINS[2]), "hair_col": Color(People.HAIRS[1]), "style": "corto", "hair_len": hair_len,
		"shirt": Color("#56cbbf"), "pants": Color("#26293d"), "beard": false, "seed": 7}
	body_parts = People.build(avatar, spec)

func _animate_avatar(dt: float, hspeed: float) -> void:
	if body_parts.is_empty():
		return
	walk_t += hspeed * dt * 1.6
	var amp := clampf(hspeed / 4.3, 0.0, 1.6) * 0.75
	People.animate(body_parts, walk_t, amp)
	avatar.position.y = absf(sin(walk_t * 3.2)) * 0.05 * minf(1.0, amp)
	hair_acc += dt
	if hair_acc >= 1.0:
		hair_len = minf(1.0, hair_len + hair_acc / 240.0)
		hair_acc = 0.0
		People.set_hair_len(body_parts, hair_len)
	if Input.is_key_pressed(KEY_H) and hair_len > 0.1:
		hair_len = 0.05
		People.set_hair_len(body_parts, hair_len)
		_say("Corte de pelo! (crece con el tiempo)", Color("#ffffff"), 1.8)

func spawn_dragon() -> void:
	if boss != null and is_instance_valid(boss):
		return
	boss = BossDragon.new()
	add_child(boss)
	boss.setup(self)
	add_wanted(2)
	_say("EL DRAGON HA LLEGADO! Huye o sobrevive 45 s", Color("#ff6a1a"), 3.0)

func _build_peds() -> void:
	var prng := RandomNumberGenerator.new()
	prng.seed = 4242
	for i in 12:
		var node := Node3D.new()
		var holder := Node3D.new()
		node.add_child(holder)
		var spec := People.random_spec(prng)
		var parts := People.build(holder, spec)
		var x := prng.randf_range(10.5, 12.5)
		node.position = Vector3(x, 1.0, prng.randf_range(-58.0, 58.0))
		add_child(node)
		peds.append({"node": node, "holder": holder, "parts": parts, "dir": 1.0 if prng.randf() < 0.5 else -1.0,
			"speed": prng.randf_range(1.1, 2.1), "t": prng.randf() * 10.0, "grow": prng.randf_range(0.0, 1.0)})

func _update_peds(dt: float) -> void:
	var n_show := 4 if max_traffic <= 3 else (8 if max_traffic <= 6 else peds.size())
	for i in peds.size():
		var d: Dictionary = peds[i]
		var node: Node3D = d["node"]
		node.visible = i < n_show
		if not node.visible:
			continue
		d["down"] = maxf(0.0, float(d.get("down", 0.0)) - dt)
		var holder: Node3D = d["holder"]
		if float(d["down"]) > 0.0:
			holder.rotation.x = lerpf(holder.rotation.x, -PI * 0.5, 1.0 - exp(-12.0 * dt))
			node.position.y = 0.3
			continue
		holder.rotation.x = lerpf(holder.rotation.x, 0.0, 1.0 - exp(-8.0 * dt))
		node.position.y = 0.95
		var threat: Node3D = car if driving else player
		var tv := absf(car.linear_velocity.length()) if driving else 0.0
		var dist := threat.global_position.distance_to(node.global_position)
		var run := 1.0
		if dist < (9.0 if driving else 3.0) and (tv > 6.0 or not driving):
			run = 2.4
			d["dir"] = signf(node.global_position.z - threat.global_position.z) if absf(node.global_position.z - threat.global_position.z) > 0.5 else d["dir"]
		if driving and tv > 7.0 and dist < 2.4:
			d["down"] = 4.0
			add_wanted(1)
			_say("Atropellaste a un peaton!", Color("#ff5a6b"), 1.6)
			continue
		var z := node.position.z + float(d["dir"]) * float(d["speed"]) * run * dt
		if absf(z) > 60.0:
			d["dir"] = -float(d["dir"])
			z = clampf(z, -60.0, 60.0)
		node.position.z = z
		holder.rotation.y = 0.0 if float(d["dir"]) < 0.0 else PI
		d["t"] = float(d["t"]) + float(d["speed"]) * run * dt * 1.6
		People.animate(d["parts"], float(d["t"]), 0.6 * run)

func _mesh(parent: Node3D, geometry: Mesh, at: Vector3, tint: Color, glow := 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = _material(tint, glow)
	instance.position = at
	parent.add_child(instance)
	return instance

func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color, solid := false, glow := 0.0) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = size
	var instance := _mesh(parent, geometry, at, tint, glow)
	if solid:
		var body := StaticBody3D.new()
		instance.add_child(body)
		var bounds := BoxShape3D.new()
		bounds.size = size
		_set_shape(body, bounds)
	return instance

func _set_shape(body: CollisionObject3D, shape: Shape3D) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	return collider

func _cylinder(parent: Node3D, at: Vector3, height: float, radius: float, tint: Color) -> MeshInstance3D:
	var geometry := CylinderMesh.new()
	geometry.radial_segments = 10
	geometry.height = height
	geometry.top_radius = radius
	geometry.bottom_radius = radius
	return _mesh(parent, geometry, at, tint)

func _build_district() -> void:
	var asphalt := Color("#292c3b")
	var paving := Color("#bda9ac")
	_box(self, Vector3(-44, -0.51, -3), Vector3(136, 1, 162), asphalt, true).material_override = _asphalt_mat()
	_box(self, Vector3(19, -0.18, -3), Vector3(24, 0.35, 162), Color("#dec19d"), true).material_override = _sand_mat()
	var ocean := _box(self, Vector3(90, -0.48, 0), Vector3(150, 0.12, 300), Color("#28788d"))
	var water := ShaderMaterial.new()
	var wave := Shader.new()
	wave.code = "shader_type spatial; render_mode cull_disabled; varying vec2 p; void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;} void fragment(){float t=TIME; float a=sin(p.x*1.2+p.y*.18-t*1.45)+sin(p.y*.52-p.x*.9+t); ALBEDO=mix(vec3(.035,.19,.25),vec3(.12,.53,.56),smoothstep(-1.4,1.8,a)); ROUGHNESS=.24;}"
	water.shader = wave
	ocean.material_override = water
	for x: float in [-97.0, -7.0, 7.0]:
		_box(self, Vector3(x, 0.065, -3), Vector3(1.5, 0.15, 158), paving, true)
	for z: float in [-75.0, 70.0]:
		_box(self, Vector3(-47, 0.065, z), Vector3(104, 0.15, 1.5), paving, true)
	for i in range(-16, 17):
		var z := float(i) * 4.0
		for x: float in [0.0, -92.5]:
			_box(self, Vector3(x, 0.005, z), Vector3(0.14, 0.022, 1.9), Color("#f8c878"))
	for i in range(-21, 1):
		for z: float in [-69.5, 62.5]:
			_box(self, Vector3(i * 4.0, 0.005, z), Vector3(1.9, 0.022, 0.14), Color("#f8c878"))
	var signs := ["HOTEL VIOLETA", "SALON LUNA", "PASEO AZUL", "CLUB MAREA", "RADIO COSTA", "CAFÉ PALMA"]
	var tones := [Color("#e7aab6"), Color("#84c3b9"), Color("#ece0bf"), Color("#a2b5dc")]
	var shared: Dictionary = MC.cargar("res://mapa_compartido/mapa_compartido.json")
	if not shared.is_empty():
		# Edificios, letreros, palmeras y farolas salen del MAPA COMPARTIDO (mismos datos en todos los juegos).
		var costa: Dictionary = shared["distritos"]["costa_violeta"]
		for e: Dictionary in costa["edificios"]:
			_facade(Vector3(float(e["x"]), 0, float(e["z"])), float(e["alto"]), Color(str(e["tono"])), str(e.get("letrero", "")))
		for p: Dictionary in costa["palmeras"]:
			_palm(Vector3(float(p["x"]), 0.0, float(p["z"])), float(p["alto"]))
		for l: Dictionary in costa["farolas"]:
			_lamp(Vector3(float(l["x"]), 0, float(l["z"])), Color(str(l["color"])))
	else:
		_build_district_fallback(signs, tones)
	_build_district_rest()

func _build_district_fallback(signs: Array, tones: Array) -> void:
	for row in range(6):
		var z := -54.0 + row * 21.0
		for col in range(4):
			var x := -18.0 - col * 20.5
			_facade(Vector3(x, 0, z), rng.randf_range(9.0, 20.0), tones[(row + col) % 4], signs[row] if col == 0 else "")
		_palm(Vector3(11.0, 0.0, z + 3.0), rng.randf_range(4.2, 6.5))
		_lamp(Vector3(8.6, 0, z - 4.0), Color("#ffb1ae") if row % 2 == 0 else Color("#68d7ff"))

func _build_district_rest() -> void:
	var paving := Color("#bda9ac")
	for i in 30:
		_box(self, Vector3(27.8, 0.34, -75 + i * 5.1), Vector3(0.23, 0.75, 0.23), Color("#826d78"))
	_box(self, Vector3(27.8, 0.72, -1), Vector3(0.23, 0.11, 149), Color("#826d78"))
	_box(self, Vector3(18, 0.018, -3), Vector3(4, 0.055, 160), paving)
	for x: float in [-110.0, 29.5]:
		var boundary := _box(self, Vector3(x, 0.6, -3), Vector3(0.3, 1.3, 162), paving, true)
		boundary.hide()
	for z: float in [-83.5, 77.0]:
		var boundary := _box(self, Vector3(-42, 0.6, z), Vector3(144, 1.3, 0.3), paving, true)
		boundary.hide()

func _facade(at: Vector3, height: float, tint: Color, title: String) -> void:
	var b := Node3D.new()
	b.position = at
	add_child(b)
	var neon := Color("#ff58b6") if tint.r > 0.7 else Color("#47e7ed")
	_box(b, Vector3(0, height * 0.5, 0), Vector3(13, height, 16), tint, true)
	_box(b, Vector3(0, height + 0.5, 0), Vector3(10.4, 1.0, 12.7), tint.lightened(0.22))
	_box(b, Vector3(0, height + 1.45, 0), Vector3(6.1, 0.92, 8.3), tint)
	for level in range(1, int(height / 2.7)):
		for side in range(-2, 3):
			var at_window := Vector3(6.53, 1.0 + level * 2.52, side * 2.85)
			var lit := rng.randf() < 0.45
			_box(b, at_window, Vector3(0.1, 1.03, 1.75), Color("#f7c886") if lit else Color("#333652"),  false, 0.55 if lit else 0.0)
		_box(b, Vector3(6.57, level * 2.52 + 0.28, 0), Vector3(0.35, 0.13, 16.3), tint.lightened(0.25))
	_box(b, Vector3(6.7, height - 0.5, 0), Vector3(0.2, 0.11, 16.2), neon, false, 1.9)
	if title.is_empty():
		return
	_box(b, Vector3(7.2, 2.8, 0), Vector3(1.6, 0.16, 8.4), neon, false, 1.35)
	_box(b, Vector3(6.63, 1.25, 0), Vector3(0.12, 2.5, 3.3), Color("#30324a"))
	var text := Label3D.new()
	text.position = Vector3(6.76, 4.0, 0)
	text.rotation.y = PI * 0.5
	text.pixel_size = 0.02
	text.font_size = 52
	text.outline_size = 9
	text.text = title
	text.modulate = neon.lightened(0.45)
	b.add_child(text)

func _palm(at: Vector3, height: float) -> void:
	var trunk := _cylinder(self, at + Vector3.UP * height * 0.5, height, 0.18, Color("#754f4b"))
	trunk.rotation.z = -0.09
	for i in 8:
		var yaw := i * TAU / 8.0
		var frond := SphereMesh.new()
		frond.radial_segments = 8
		frond.rings = 4
		var crown := at + Vector3(0.24, height, 0)
		crown += Vector3(sin(yaw), 0.02, cos(yaw)) * 0.89
		var leaf := _mesh(self, frond, crown, Color("#3b7864").darkened((i % 3) * 0.09))
		leaf.scale = Vector3(0.52, 0.19, 3.3)
		leaf.rotation = Vector3(0.18, yaw, 0.0)

func _lamp(at: Vector3, tint: Color) -> void:
	_cylinder(self, at + Vector3.UP * 2.0, 4.0, 0.085, Color("#504652"))
	_box(self, at + Vector3.UP * 4.0, Vector3(0.63, 0.15, 0.63), tint, false, 1.5)
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 3.85
	light.light_color = tint
	light.light_energy = 0.82
	light.omni_range = 8.0
	add_child(light)

func _build_actors() -> void:
	add_child(player)
	player.collision_layer = 2
	player.collision_mask = 1 | 4
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.75
	player_shape = _set_shape(player, capsule)
	avatar = Node3D.new()
	player.add_child(avatar)
	add_child(car)
	car.collision_layer = 4
	car.collision_mask = 1 | 2 | 8
	_build_car_body()
	add_child(pivot)
	pivot.add_child(arm)
	arm.collision_mask = 1
	arm.margin = 0.17
	arm.add_excluded_object(player.get_rid())
	arm.add_excluded_object(car.get_rid())
	arm.add_child(camera)
	camera.current = true
	camera.fov = 71
	camera.far = 330
	beacon = Node3D.new()
	add_child(beacon)
	for side_k: float in [-1.0, 1.0]:
		_box(beacon, Vector3(side_k * 2.65, 1.25, 0), Vector3(0.16, 2.5, 0.16), Color("#5afbe6"), false, 1.7)
	_box(beacon, Vector3(0, 2.5, 0), Vector3(5.45, 0.13, 0.15), Color("#5afbe6"), false, 1.7)


func _on_quality(lvl: int) -> void:
	max_traffic = [3, 6, 10][lvl]
	if look != null and look.flies != null:
		look.flies.amount = [18, 40, 70][lvl]

func _build_vehicle_fx() -> void:
	car_vis = Node3D.new()
	car_vis.rotation.y = PI
	car.add_child(car_vis)
	for c in car.get_children():
		if c is MeshInstance3D:
			car.remove_child(c)
			car_vis.add_child(c)
	smoke = CPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 0.9
	smoke.emitting = false
	smoke.local_coords = false
	smoke.direction = Vector3(0, 1, 0)
	smoke.spread = 40.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.6
	smoke.gravity = Vector3(0, 0.4, 0)
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.3
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	sm.radial_segments = 6
	sm.rings = 3
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.85, 0.85, 0.92, 0.45)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mt
	smoke.mesh = sm
	smoke.position = Vector3(0, 0.1, -2.0)
	car.add_child(smoke)

func _fs(n: int) -> int:
	return int(n * (1.35 if touch else 1.0))

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(25, 25)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#181727df")
	style.border_color = Color("#ef649d")
	style.border_width_left = 3
	style.content_margin_left = 16
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var title := Label.new()
	title.text = "COSTA VIOLETA"
	title.add_theme_color_override("font_color", Color("#ff8dc4"))
	title.add_theme_font_size_override("font_size", _fs(22))
	stack.add_child(title)
	status.add_theme_font_size_override("font_size", _fs(17))
	stack.add_child(status)
	detail.modulate = Color("#b4e9e4")
	detail.add_theme_font_size_override("font_size", _fs(13))
	stack.add_child(detail)
	cash_label.anchor_left = 1.0
	cash_label.anchor_right = 1.0
	cash_label.offset_left = -360.0
	cash_label.offset_right = -25.0
	cash_label.offset_top = 25.0
	cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cash_label.add_theme_font_size_override("font_size", _fs(22))
	cash_label.add_theme_color_override("font_color", Color("#ffd86b"))
	cash_label.add_theme_color_override("font_outline_color", Color.BLACK)
	cash_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(cash_label)
	toast.anchor_left = 0.0
	toast.anchor_right = 1.0
	toast.offset_top = 110.0
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", _fs(34))
	toast.add_theme_color_override("font_outline_color", Color.BLACK)
	toast.add_theme_constant_override("outline_size", 9)
	layer.add_child(toast)
	nitro_bar.anchor_left = 0.30
	nitro_bar.anchor_right = 0.56
	nitro_bar.anchor_top = 1.0
	nitro_bar.anchor_bottom = 1.0
	nitro_bar.offset_top = -52.0
	nitro_bar.offset_bottom = -34.0
	nitro_bar.max_value = 1.0
	nitro_bar.step = 0.001
	nitro_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#3ee6ff")
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#181727cc")
	nitro_bar.add_theme_stylebox_override("fill", fill)
	nitro_bar.add_theme_stylebox_override("background", back)
	layer.add_child(nitro_bar)
	fps_label.anchor_left = 0.5
	fps_label.anchor_right = 0.5
	fps_label.offset_left = -160.0
	fps_label.offset_right = 160.0
	fps_label.offset_top = 4.0
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fps_label.add_theme_font_size_override("font_size", _fs(12))
	fps_label.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(fps_label)

func _build_rival() -> void:
	rival = Node3D.new()
	add_child(rival)
	_box(rival, Vector3.ZERO, Vector3(1.87, 0.55, 4.13), Color("#3ee6ff"), false, 0.9)
	_box(rival, Vector3(0, 0.45, 0.2), Vector3(1.47, 0.5, 1.9), Color("#16324a"))
	rival.hide()

func _say(text: String, color := Color("#ffffff"), secs := 1.8) -> void:
	toast.text = text
	toast.modulate = color
	toast_t = secs

func _on_look(rel: Vector2) -> void:
	heading = wrapf(heading - rel.x * 0.0055, -PI, PI)
	pitch = clampf(pitch - rel.y * 0.0055, -0.8, 0.17)

# ---------- Progresion / guardado ----------
func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary:
		clean_bonus_ready = not bool(data.get("clean_bonus_claimed", false))
		cash = int(data.get("cash", 0))
		level = maxi(1, int(data.get("level", 1)))
		best_level = maxi(level, int(data.get("best_level", level)))
		armor = int(data.get("armor", 0))
		hair_len = clampf(float(data.get("hair", 0.3)), 0.0, 1.0)
		if data.has("life") and life != null:
			life.from_dict(data["life"])

func _save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"cash": cash, "level": level, "best_level": best_level, "armor": armor, "hair": hair_len, "life": life.to_dict(), "clean_bonus_claimed": not clean_bonus_ready}))

func add_cash(n: int, raw := false) -> void:
	var m := 1.0
	if not raw:
		m += 0.15 * float(life.ups.get("botin", 0))
		if life.trip_t > 0.0:
			m *= 2.0
	cash += int(n * m)

func add_wanted(n: int) -> void:
	wanted = mini(5, wanted + n)
	wanted_t = 25.0
	_say("BUSCADO " + "*".repeat(wanted), Color("#ff5a6b"), 1.6)

func _rank() -> int:
	return clampi(cash / 500, 0, RANKS.size() - 1)

func _speed_mult() -> float:
	return 1.0 + 0.03 * float(mini(cash / 500, 10)) + 0.05 * float(life.ups.get("motor", 0))

# ---------- Niveles ----------
func _setup_level() -> void:
	mode = ["arena", "race", "delivery"][level % 3]
	route.clear()
	arena_hp = 3
	_clear_hunters()
	wanted = 0
	if mode == "arena":
		route.append(CAR_START)
	elif mode == "race":
		for p: Vector3 in ROUTE:
			route.append(p)
	else:
		var spots: Array = DELIVERY_SPOTS.duplicate()
		spots.shuffle()
		for i in mini(4 + level / 2, 8):
			route.append(spots[i])
	checkpoint = 0
	elapsed = 0.0
	coins_got = 0
	combo = 0
	nitro = 1.0
	rival_done = false
	rival_d = 0.0
	rival_path.clear()
	rival_path.append(CAR_START)
	for p in route:
		rival_path.append(p)
	rival_total = 0.0
	for i in rival_path.size() - 1:
		rival_total += rival_path[i].distance_to(rival_path[i + 1])
	rival.visible = false
	time_left = maxf(32.0, 48.0 - level * 1.5)
	beacon.hide()
	_spawn_pickups()
	_spawn_traffic()

func _start_activity() -> void:
	activity_on = true
	rival.visible = mode == "race"
	_show_checkpoint()
	var label: String = {"race": "CARRERA", "delivery": "REPARTO", "arena": "ARENA DE CHOQUES"}[mode]
	if mode == "arena":
		_spawn_hunters(2 + level / 3, false)
	_say("NIVEL %d · %s" % [level, label], Color("#ff8dc4"), 2.4)

func _pickup(at: Vector3, tint: Color, kind: String) -> Node3D:
	var m := MeshInstance3D.new()
	if kind == "coin":
		var c := CylinderMesh.new()
		c.top_radius = 0.5
		c.bottom_radius = 0.5
		c.height = 0.12
		c.radial_segments = 14
		m.mesh = c
		m.rotation.x = PI * 0.5
	else:
		var s := SphereMesh.new()
		s.radius = 0.6
		s.height = 1.2
		s.radial_segments = 12
		s.rings = 6
		m.mesh = s
	m.material_override = _material(tint, 1.6)
	m.position = at + Vector3(0, 0.55, 0)
	add_child(m)
	return m

func _spawn_pickups() -> void:
	for n in coins:
		if is_instance_valid(n):
			n.queue_free()
	for n in boosts:
		if is_instance_valid(n):
			n.queue_free()
	coins.clear()
	boosts.clear()
	for t in 8:
		var d0 := lrng.randf() * loop_len
		var lat := lrng.randf_range(-2.5, 2.5)
		for i in 5:
			var xf := _loop_at(d0 + i * 4.0, lat)
			coins.append(_pickup(xf.origin, Color("#ffd23a"), "coin"))
	for i in 5:
		var xf2 := _loop_at(lrng.randf() * loop_len, lrng.randf_range(-2.0, 2.0))
		boosts.append(_pickup(xf2.origin, Color("#3ee6ff"), "boost"))

func _loop_at(d: float, lane: float) -> Transform3D:
	d = fposmod(d, loop_len)
	for i in LOOP.size():
		var a: Vector3 = LOOP[i]
		var b: Vector3 = LOOP[(i + 1) % LOOP.size()]
		var l := a.distance_to(b)
		if d <= l:
			var dir := (b - a).normalized()
			var right := dir.cross(Vector3.UP)
			return Transform3D(Basis.looking_at(dir, Vector3.UP), a + dir * d + right * lane + Vector3(0, 0.55, 0))
		d -= l
	return Transform3D(Basis.IDENTITY, LOOP[0])

func _spawn_traffic() -> void:
	for t in traffic:
		if is_instance_valid(t["node"]):
			(t["node"] as Node).queue_free()
	traffic.clear()
	var n := mini(2 + level, max_traffic)
	for i in n:
		var body := CharacterBody3D.new()
		body.collision_layer = 8
		body.collision_mask = 0
		body.add_to_group("traffic")
		add_child(body)
		var kind := _dress_traffic_car(body)
		var d := lrng.randf() * loop_len
		for tries in 12:
			if (_loop_at(d, 2.5).origin - CAR_START).length() > 35.0:
				break
			d = lrng.randf() * loop_len
		body.global_transform = _loop_at(d, 2.5)
		traffic.append({"node": body, "d": d, "v": (7.0 + lrng.randf() * 5.0 + level * 0.5) * float(kind["speed"]), "pause": 0.0, "kind": kind["name"]})
	if level >= 2:
		_spawn_truck()

const CAR_KINDS := [
	{"name": "sedan", "size": Vector3(1.8, 0.6, 4.0), "cab": Vector3(1.4, 0.5, 1.9), "cab_z": 0.2, "speed": 1.0, "w": 3},
	{"name": "deportivo", "size": Vector3(1.9, 0.5, 4.2), "cab": Vector3(1.3, 0.38, 1.6), "cab_z": 0.3, "speed": 1.35, "w": 2},
	{"name": "pickup", "size": Vector3(1.95, 0.7, 4.8), "cab": Vector3(1.6, 0.6, 1.5), "cab_z": -0.9, "speed": 0.9, "w": 2},
	{"name": "furgoneta", "size": Vector3(2.0, 1.1, 4.6), "cab": Vector3(1.8, 0.8, 3.2), "cab_z": 0.5, "speed": 0.8, "w": 2},
	{"name": "taxi", "size": Vector3(1.8, 0.6, 4.0), "cab": Vector3(1.4, 0.5, 1.9), "cab_z": 0.2, "speed": 1.1, "w": 1},
]

func _dress_traffic_car(body: CharacterBody3D) -> Dictionary:
	var pool: Array = []
	for k in CAR_KINDS:
		for i in int(k["w"]):
			pool.append(k)
	var kind: Dictionary = pool[lrng.randi() % pool.size()]
	var sz: Vector3 = kind["size"]
	var hull := BoxShape3D.new()
	hull.size = Vector3(sz.x, 1.0 + sz.y * 0.3, sz.z)
	_set_shape(body, hull)
	var tint := Color("#ffd23a") if kind["name"] == "taxi" else Color.from_hsv(lrng.randf(), 0.55, 0.85)
	var paint := _box(body, Vector3(0, 0.1, 0), sz, tint)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = tint
	pm.metallic = 0.55
	pm.roughness = 0.3
	paint.material_override = pm
	var cab: Vector3 = kind["cab"]
	var glass := _box(body, Vector3(0, sz.y * 0.5 + cab.y * 0.5 - 0.05, float(kind["cab_z"])), cab, Color("#27384d"))
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#1a2a3d")
	gm.metallic = 0.9
	gm.roughness = 0.1
	glass.material_override = gm
	if kind["name"] == "taxi":
		_box(body, Vector3(0, sz.y * 0.5 + cab.y + 0.12, float(kind["cab_z"])), Vector3(0.5, 0.18, 0.25), Color("#fff6c0"), false, 1.4)
	if kind["name"] == "deportivo":
		_box(body, Vector3(0, sz.y * 0.5 + cab.y + 0.15, sz.z * 0.5 - 0.3), Vector3(1.7, 0.06, 0.4), tint.darkened(0.35))
	for sx: float in [-1.0, 1.0]:
		_box(body, Vector3(sx * sz.x * 0.35, 0.1, -sz.z * 0.5 - 0.02), Vector3(0.4, 0.14, 0.06), Color("#fff0ba"), false, 1.2)
		_box(body, Vector3(sx * sz.x * 0.35, 0.1, sz.z * 0.5 + 0.02), Vector3(0.4, 0.12, 0.06), Color("#ff243c"), false, 0.9)
		for z: float in [-sz.z * 0.33, sz.z * 0.33]:
			var w := _cylinder(body, Vector3(sx * (sz.x * 0.5 - 0.05), -0.2, z), 0.34, 0.3, Color("#16171d"))
			w.rotation.z = PI * 0.5
	return kind

func _spawn_truck() -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	add_child(body)
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.2, 1.6, 5.4)
	_set_shape(body, hull)
	_box(body, Vector3(0, 0.3, 0), Vector3(2.2, 1.5, 5.4), Color("#ffd23a"), false, 0.5)
	_box(body, Vector3(0, 0.9, -2.1), Vector3(1.8, 0.6, 1.0), Color("#27384d"))
	var l := Label3D.new()
	l.text = "BLINDADO"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.014
	l.position = Vector3(0, 2.4, 0)
	l.modulate = Color("#ffd23a")
	body.add_child(l)
	var d := lrng.randf() * loop_len
	body.global_transform = _loop_at(d, 2.5)
	traffic.append({"node": body, "d": d, "v": 11.0, "pause": 0.0, "armored": true, "hp": 3})

func _clear_hunters() -> void:
	for h in hunters:
		if is_instance_valid(h["node"]):
			(h["node"] as Node).queue_free()
	hunters.clear()

func _spawn_hunters(n: int, police: bool) -> void:
	for i in n:
		var body := CharacterBody3D.new()
		body.collision_layer = 8
		body.collision_mask = 1
		add_child(body)
		var hull := BoxShape3D.new()
		hull.size = Vector3(1.8, 1.0, 4.0)
		_set_shape(body, hull)
		var tint := Color("#2b4cff") if police else Color("#ff3d3d")
		_box(body, Vector3.ZERO, Vector3(1.8, 0.6, 4.0), tint, false, 0.6)
		_box(body, Vector3(0, 0.5, 0.2), Vector3(1.4, 0.5, 1.9), Color("#1b1b2e"))
		_box(body, Vector3(-0.4, 0.8, 0.2), Vector3(0.5, 0.2, 0.4), Color("#ff2040"), false, 2.0)
		_box(body, Vector3(0.4, 0.8, 0.2), Vector3(0.5, 0.2, 0.4), Color("#2060ff"), false, 2.0)
		var subject: Node3D = car if driving else player
		var xf := _loop_at(lrng.randf() * loop_len, 0.0)
		for tries in 12:
			if xf.origin.distance_to(subject.position) > 40.0:
				break
			xf = _loop_at(lrng.randf() * loop_len, 0.0)
		body.global_transform = xf
		hunters.append({"node": body, "police": police, "respawn": 0.0})

func _update_hunters(dt: float) -> void:
	if wanted > 0:
		wanted_t -= dt
		if wanted_t <= 0.0:
			wanted -= 1
			wanted_t = 25.0
			_say("Te buscan menos" if wanted > 0 else "Despistaste a la policia", Color("#b4e9e4"), 1.5)
	var police_n := 0
	for h in hunters:
		if h["police"]:
			police_n += 1
	if wanted > 0 and police_n < mini(wanted + 1, 5):
		_spawn_hunters(1, true)
	var subject: Node3D = car if driving else player
	for h in hunters.duplicate():
		var node := h["node"] as CharacterBody3D
		if wanted == 0 and h["police"]:
			node.queue_free()
			hunters.erase(h)
			continue
		var to := subject.position - node.position
		to.y = 0.0
		var dist := to.length()
		var dir := to / maxf(dist, 0.01)
		var sp := minf(13.0 + level * 0.8, 26.0)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-3.0 * dt))
		var vel := -node.basis.z * sp
		if float(h["respawn"]) > 0.0:
			h["respawn"] = float(h["respawn"]) - dt
			vel = Vector3.ZERO
		node.velocity = Vector3(vel.x, -4.0, vel.z)
		node.move_and_slide()
		if node.position.y < -2.0:
			node.position.y = 0.55
		if hit_cd <= 0.0 and dist < 3.0:
			if driving and absf(speed) > 20.0:
				hit_cd = 0.6
				shake = 0.5
				add_cash(60 + level * 10)
				_say("DERRIBADO!  +$%d" % (60 + level * 10), Color("#ffd23a"), 1.0)
				node.queue_free()
				hunters.erase(h)
			else:
				hit_cd = 0.9
				shake = 0.7
				speed *= 0.4
				_hit_penalty(3.0)
				h["respawn"] = 1.2
	if mode == "arena" and activity_on:
		var n := 0
		for h in hunters:
			if not h["police"]:
				n += 1
		if n < 2 + level / 3:
			_spawn_hunters(1, false)

func _update_crates(dt: float, subject: Node3D) -> void:
	crate_t -= dt
	if crate_t <= 0.0 and crates.size() < 5:
		crate_t = 12.0
		var kinds := ["cash", "cash", "shield", "star", "nitro"]
		var kind: String = kinds[lrng.randi() % kinds.size()]
		var cols := {"cash": Color("#7dff7d"), "shield": Color("#ff4fa3"), "star": Color("#ffd23f"), "nitro": Color("#20f8ff")}
		var xf := _loop_at(lrng.randf() * loop_len, lrng.randf_range(-3.0, 3.0))
		var box := _box(self, xf.origin + Vector3(0, 0.1, 0), Vector3(0.8, 0.8, 0.8), cols[kind], false, 1.4)
		crates.append({"node": box, "kind": kind})
	for c in crates.duplicate():
		var n := c["node"] as Node3D
		n.rotate_y(dt * 2.0)
		if n.global_position.distance_to(subject.global_position + Vector3(0, 0.6, 0)) < 2.6:
			match c["kind"]:
				"cash":
					var r := 100 + lrng.randi_range(0, 300)
					add_cash(r)
					_say("Caja: +$%d" % r, Color("#7dff7d"), 1.2)
				"shield":
					armor = mini(armor + 1, 5)
					_say("+1 ESCUDO", Color("#ff4fa3"), 1.2)
				"star":
					wanted = 0
					hit_cd = 8.0
					_say("INVENCIBLE 8 s y sin policia", Color("#ffd23f"), 1.5)
				"nitro":
					nitro = 1.0
					_say("NITRO AL MAXIMO", Color("#20f8ff"), 1.2)
			n.queue_free()
			crates.erase(c)

func _reset() -> void:
	driving = false
	activity_on = false
	player.position = START
	player.velocity = Vector3.ZERO
	player.show()
	player.collision_layer = 2
	player.collision_mask = 1 | 4
	_place_car(CAR_START, 0.0)
	heading = 0.0
	_setup_level()
	pivot.position = START + Vector3.UP * 0.55
	call_deferred("_reset_interp")
	_say("Sube al coche rosa (F) para empezar el nivel %d" % level, Color("#b4e9e4"), 4.0)

func _reset_interp() -> void:
	car.reset_physics_interpolation()
	player.reset_physics_interpolation()
	pivot.reset_physics_interpolation()

func enter_city() -> void:
	if in_city or life.menu_open:
		return
	_reset()
	in_city = true
	city.enter()
	var o := InfiniteCity.ORIGIN
	player.position = o + Vector3(3, 0.6, 3)
	_place_car(o + Vector3(0, 0.67, 8), 0.0)
	pivot.position = player.position
	beacon.hide()
	_say("CIUDAD INFINITA  (escribe 'costa' o usa la plaza para volver)", Color("#5afbe6"), 4.0)

func leave_city() -> void:
	if not in_city:
		return
	in_city = false
	city.leave()
	_reset()

func _respawn(penalty := true) -> void:
	call_deferred("_reset_interp")
	if in_city:
		_place_car(city.safe_pos, _car_yaw())
		if not driving:
			player.position = city.safe_pos + Vector3(2.0, 0.5, 0)
			player.velocity = Vector3.ZERO
		return
	var prev := CAR_START if checkpoint == 0 else route[checkpoint - 1]
	var target: Vector3 = route[mini(checkpoint, route.size() - 1)]
	var dir := target - prev
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(0, 0, -1)
	dir = dir.normalized()
	_place_car(Vector3(prev.x, 0.67, prev.z), atan2(-dir.x, -dir.z))
	heading = _car_yaw()
	if not driving:
		player.position = car.position + car.basis.x * 2.4 + Vector3.UP * 0.4
		player.velocity = Vector3.ZERO
	if activity_on and penalty:
		time_left -= 3.0
		_say("Reaparecer -3 s", Color("#ff9a6b"))

# ---------- Entrada ----------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.unicode > 0:
		code_buf = (code_buf + char(event.unicode).to_lower()).right(8)
		if code_buf.ends_with("gato") and not in_city:
			enter_city()
		elif code_buf.ends_with("costa") and in_city:
			leave_city()
	if touch:
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_on_look(event.relative * (0.0027 / 0.0055))

func _physics_process(dt: float) -> void:
	if selftest and pt_phase < 0:
		_selftest_step()
	if pt_phase >= 0:
		_phys_test()
	if "--touchtest" in _cli() and not tt_done and tc != null:
		tt_done = true
		_touch_test()
	if life.menu_open:
		_update_hud(dt)
		return
	if Input.is_action_just_pressed("coast_reset"):
		_respawn(activity_on)
	if Input.is_action_just_pressed("coast_use"):
		_toggle_vehicle()
	if Input.is_action_just_pressed("coast_cine"):
		perf.toggle_cine()
		_say("MODO CINE 24 fps" if perf.cine else "60 fps", Color("#ffffff"), 1.5)
	if tc != null:
		tc.set_mode("car" if driving else "foot")
	if driving != was_driving:
		was_driving = driving
		if touch:
			Input.vibrate_handheld(40)
	if Input.is_action_just_pressed("coast_quality"):
		_say("Calidad: " + perf.cycle_quality(), Color("#ffffff"), 1.2)
	_update_context()
	var input := _get_input()
	if driving:
		_drive(input, dt)
	else:
		boosting = false
		car.engine_force = 0.0
		car.brake = 8.0
		car.steering = 0.0
		nitro = minf(1.0, nitro + _nitro_regen() * dt)
		_walk(input, dt)
	var subject: Node3D = car if driving else player
	if subject.position.y < -8.0:
		_respawn(false)
	_update_world(dt, subject)
	_update_hunters(dt)
	_update_crates(dt, subject)
	_update_clean_drive(dt)
	life.update(dt, subject)
	if in_city:
		city.update(dt, subject)
	_update_activity(dt)
	var follow_k := 5.0 if perf.cine else 12.0
	pivot.position = pivot.position.lerp(subject.position + Vector3.UP * (1.16 if driving else 0.57), 1.0 - exp(-follow_k * dt))
	pivot.rotation = Vector3(pitch, heading + (PI if selfie else 0.0), 0)
	arm.spring_length = lerpf(arm.spring_length, 6.3 if driving else (1.9 if selfie else 3.6), 1.0 - exp(-9.0 * dt))
	var fov_goal := 60.0 if perf.cine else 71.0
	if driving:
		fov_goal += absf(speed) * 0.45 + (14.0 if boosting else 0.0)
	camera.fov = lerpf(camera.fov, fov_goal, 1.0 - exp(-6.0 * dt))
	perf.set_motion(absf(speed) / 40.0 if driving else 0.0)
	fps_t -= dt
	if fps_t <= 0.0:
		fps_t = 0.5
		fps_label.text = perf.status_text()
	shake = maxf(0.0, shake - dt * 1.6)
	camera.h_offset = rng.randf_range(-1.0, 1.0) * shake * 0.25
	camera.v_offset = rng.randf_range(-1.0, 1.0) * shake * 0.25
	_update_hud(dt)

func _get_input() -> Vector2:
	if autodrive and driving:
		return Vector2(0.0, -0.75)
	var kb := Input.get_vector("coast_left", "coast_right", "coast_forward", "coast_back")
	if not touch or kb.length() > 0.01:
		return kb
	if driving:
		return Vector2(TouchState.steer, -(TouchState.accel - TouchState.brake))
	return TouchState.move

func _update_context() -> void:
	if driving:
		TouchState.ctx = "BAJAR"
		TouchState.ctx_use = true
	elif player.position.distance_to(car.position) < 3.8:
		TouchState.ctx = "SUBIR"
		TouchState.ctx_use = true
	else:
		TouchState.ctx = life.ctx
		TouchState.ctx_use = false

func _toggle_vehicle() -> void:
	if driving:
		if absf(speed) > 2.0:
			_say("Frena para bajar", Color("#ff9a6b"), 1.0)
			return
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = player_shape.shape
		query.collision_mask = 1 | 4
		for side: float in [1.0, -1.0]:
			var exit := car.position + car.basis.x * side * 1.85 + Vector3.UP * 0.29
			query.transform = Transform3D(Basis.IDENTITY, exit)
			if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				player.position = exit
				player.velocity = Vector3.ZERO
				player.collision_layer = 2
				player.collision_mask = 1 | 4
				player.show()
				driving = false
				speed = 0.0
				return
	elif player.position.distance_to(car.position) < 3.8:
		driving = true
		player.hide()
		player.collision_layer = 0
		player.collision_mask = 0
		heading = _car_yaw()
		if not activity_on and not in_city:
			_start_activity()

func _walk(input: Vector2, dt: float) -> void:
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, heading)
	var target := dir * (7.1 if Input.is_action_pressed("coast_sprint") else 4.3)
	player.velocity.x = move_toward(player.velocity.x, target.x, 30.0 * dt)
	player.velocity.z = move_toward(player.velocity.z, target.z, 30.0 * dt)
	player.velocity.y -= 24.0 * dt
	coyote = 0.12 if player.is_on_floor() else maxf(0.0, coyote - dt)
	jump_buf = 0.12 if Input.is_action_just_pressed("coast_brake") else maxf(0.0, jump_buf - dt)
	if coyote > 0.0 and jump_buf > 0.0:
		player.velocity.y = 6.9
		coyote = 0.0
		jump_buf = 0.0
	if dir.length_squared() > 0.01:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-14.0 * dt))
	player.move_and_slide()
	_animate_avatar(dt, Vector2(player.velocity.x, player.velocity.z).length())
	_update_peds(dt)

func _paint(mi: MeshInstance3D, col: Color, metal := 0.55, rough := 0.28) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	mi.material_override = m

func _build_car_body() -> void:
	car.mass = 1200.0
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, -0.45, 0)
	car.linear_damp = 0.06
	car.angular_damp = 2.2
	car.continuous_cd = true
	var pink := Color("#d8346f")
	var glass := Color("#14202e")
	_paint(_box(car, Vector3(0, -0.02, 0), Vector3(1.86, 0.5, 4.1), pink), pink)
	var hood := _box(car, Vector3(0, 0.27, -1.32), Vector3(1.76, 0.14, 1.45), pink.lightened(0.1))
	hood.rotation.x = 0.07
	_paint(hood, pink.lightened(0.1))
	_paint(_box(car, Vector3(0, 0.5, 0.3), Vector3(1.5, 0.5, 1.95), glass), glass, 0.9, 0.08)
	_paint(_box(car, Vector3(0, 0.78, 0.33), Vector3(1.4, 0.07, 1.55), pink), pink)
	_paint(_box(car, Vector3(0, 0.6, 1.92), Vector3(1.7, 0.07, 0.5), pink.darkened(0.2)), pink.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		_box(car, Vector3(0.7 * s, 0.4, 1.9), Vector3(0.08, 0.35, 0.1), Color("#20212a"))
		_box(car, Vector3(0.96 * s, 0.42, -0.35), Vector3(0.14, 0.1, 0.22), pink.darkened(0.3))
		_box(car, Vector3(0.6 * s, 0.06, -2.075), Vector3(0.5, 0.14, 0.08), Color("#fff0ba"), false, 1.6)
		_box(car, Vector3(0.62 * s, 0.08, 2.075), Vector3(0.52, 0.1, 0.08), Color("#ff243c"), false, 2.0)
		_box(car, Vector3(0.95 * s, -0.24, 0), Vector3(0.06, 0.16, 3.0), Color("#1c1d26"))
	_box(car, Vector3(0, -0.2, -2.06), Vector3(1.7, 0.2, 0.14), Color("#1c1d26"))
	_box(car, Vector3(0, -0.2, 2.06), Vector3(1.7, 0.2, 0.14), Color("#1c1d26"))
	_box(car, Vector3(0, -0.3, 0), Vector3(1.5, 0.04, 3.4), Color("#3ee6ff"), false, 2.4)
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.86, 0.62, 4.1)
	_set_shape(car, hull).position = Vector3(0, 0.0, 0)
	var cab := BoxShape3D.new()
	cab.size = Vector3(1.5, 0.5, 1.9)
	_set_shape(car, cab).position = Vector3(0, 0.5, -0.3)
	for s: float in [-1.0, 1.0]:
		for z: float in [1.27, -1.31]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(0.86 * s, -0.15, z)
			w.wheel_radius = 0.34
			w.wheel_rest_length = 0.16
			w.suspension_travel = 0.28
			w.suspension_stiffness = 52.0
			w.suspension_max_force = 14000.0
			w.damping_compression = 0.85
			w.damping_relaxation = 0.95
			w.wheel_roll_influence = 0.12
			var front := z > 0.0
			w.use_as_steering = front
			w.use_as_traction = not front
			w.wheel_friction_slip = FRONT_GRIP if front else REAR_GRIP
			if not front:
				rear_wheels.append(w)
			car.add_child(w)
			var tire := _cylinder(w, Vector3.ZERO, 0.26, 0.34, Color("#16171d"))
			tire.rotation.z = PI * 0.5
			var rim := _cylinder(w, Vector3(0.0, 0.0, 0.0), 0.28, 0.2, Color("#c8ccd8"))
			rim.rotation.z = PI * 0.5
			rim.material_override = _material(Color("#c8ccd8"), 0.35)

func _car_yaw() -> float:
	var f := car.global_transform.basis.z
	return atan2(-f.x, -f.z)

func _place_car(pos: Vector3, yaw: float) -> void:
	_clear_clean_drive()
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), pos)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.engine_force = 0.0
	car.brake = 0.0
	car.steering = 0.0
	speed = 0.0
	car_hp = 100.0
	flip_t = 0.0
	last_vel = Vector3.ZERO
	vmax_recent = 0.0
	car.reset_physics_interpolation()

func _drive(input: Vector2, dt: float) -> void:
	var tf := car.global_transform
	var fwd := tf.basis.z
	var right := tf.basis.x
	var vel := car.linear_velocity
	speed = vel.dot(fwd)
	var lat := vel.dot(right)
	var throttle := -input.y
	var handbrake := Input.is_action_pressed("coast_brake")
	boosting = Input.is_action_pressed("coast_nitro") and nitro > 0.02 and throttle > 0.1
	if boosting:
		nitro = maxf(0.0, nitro - 0.4 * dt)
	else:
		nitro = minf(1.0, nitro + _nitro_regen() * dt)
	var hp_f := 0.6 + 0.4 * car_hp / 100.0
	var top := 34.0 * _speed_mult() * hp_f * (1.45 if boosting else 1.0)
	var force := 0.0
	var brake := 0.0
	if throttle > 0.05:
		if speed < -1.5:
			brake = BRAKE_F * throttle
		elif speed < top:
			force = ENGINE_F * throttle * (1.0 - 0.55 * clampf(speed / top, 0.0, 1.0)) * (1.7 if boosting else 1.0)
	elif throttle < -0.05:
		if speed > 1.5:
			brake = BRAKE_F * -throttle
		elif speed > -9.0:
			force = ENGINE_F * throttle * 0.5
	else:
		brake = 0.6
	car.engine_force = force
	car.brake = brake + (HAND_BRAKE if handbrake else 0.0)
	var max_a := lerpf(0.6, 0.13, clampf(absf(speed) / 42.0, 0.0, 1.0))
	var target := -input.x * max_a
	car.steering = move_toward(car.steering, target, dt * (4.5 if absf(target) > absf(car.steering) else 9.0))
	for w in rear_wheels:
		w.wheel_friction_slip = HAND_GRIP if handbrake else REAR_GRIP
	var assist := 0.25 if handbrake else 1.0
	car.apply_central_force(-right * lat * car.mass * 1.6 * assist)
	car.apply_central_force(Vector3.DOWN * speed * speed * 1.1)
	if tf.basis.y.y < 0.3:
		flip_t += dt
		if flip_t > 1.8:
			_place_car(car.global_position + Vector3(0, 1.2, 0), _car_yaw())
			_say("Coche enderezado", Color("#b4e9e4"), 1.2)
	else:
		flip_t = 0.0
	vmax_recent = maxf(vel.length(), vmax_recent - 60.0 * dt)
	var dv := vmax_recent - vel.length()
	if hit_cd <= 0.0 and dv > 7.0:
		vmax_recent = vel.length()
		car_hp = maxf(0.0, car_hp - (dv - 6.0) * 1.8)
		shake = maxf(shake, clampf(dv / 18.0, 0.2, 1.0))
		hit_cd = 0.45
		if touch:
			Input.vibrate_handheld(clampi(int(dv * 6.0), 30, 220))
		if car_hp < 35.0:
			_say("Coche muy danado", Color("#ff9a6b"), 1.0)
	last_vel = vel
	heading = lerp_angle(heading, atan2(-fwd.x, -fwd.z), 1.0 - exp(-4.2 * dt))
	smoke.emitting = (absf(speed) > 8.0 and (absf(lat) > 3.0 or handbrake)) or car_hp < 40.0

# ---------- Mundo vivo: trafico, monedas, rival ----------
func _update_world(dt: float, subject: Node3D) -> void:
	hit_cd = maxf(0.0, hit_cd - dt)
	combo_t -= dt
	if combo_t <= 0.0:
		combo = 0
	for t in traffic:
		var node := t["node"] as Node3D
		if float(t["pause"]) > 0.0:
			t["pause"] = float(t["pause"]) - dt
		else:
			t["d"] = float(t["d"]) + float(t["v"]) * dt
			node.global_transform = _loop_at(float(t["d"]), 2.5)
		if driving and hit_cd <= 0.0:
			var dv := node.global_position - car.global_position
			dv.y = 0.0
			if dv.length() < 3.0:
				_crash(t)
	var sp := subject.global_position + Vector3(0, 0.6, 0)
	for c in coins:
		if not is_instance_valid(c):
			continue
		c.rotate_y(dt * 3.0)
		if c.visible and c.global_position.distance_to(sp) < 2.4 + life.coin_bonus_radius():
			c.hide()
			combo = mini(combo + 1, 20)
			combo_t = 2.5
			var mult := 1 + combo / 5
			add_cash(10 * mult)
			coins_got += 1
			if activity_on:
				time_left += 0.4
			if combo % 5 == 0:
				_say("COMBO x%d" % mult, Color("#ffd23a"), 1.2)
	for b in boosts:
		if is_instance_valid(b) and b.visible and b.global_position.distance_to(sp) < 2.6:
			b.hide()
			nitro = minf(1.0, nitro + 0.5)
			_say("+NITRO", Color("#3ee6ff"), 1.0)
	if rival.visible and activity_on and not rival_done:
		rival_d += (16.0 + minf(level, 14) * 1.2) * dt
		if rival_d >= rival_total:
			rival_done = true
			_say("El rival ha llegado a la meta", Color("#3ee6ff"), 2.0)
		else:
			var d := rival_d
			for i in rival_path.size() - 1:
				var a: Vector3 = rival_path[i]
				var b2: Vector3 = rival_path[i + 1]
				var l := a.distance_to(b2)
				if d <= l:
					var dir := (b2 - a).normalized()
					rival.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), a + dir * d + Vector3(0, 0.6, 0))
					break
				d -= l

func _nitro_regen() -> float:
	return 0.05 + 0.03 * float(life.ups.get("nitro", 0))

func _crash(t: Dictionary) -> void:
	hit_cd = 0.8
	t["pause"] = 1.4
	shake = 0.8
	if t.get("armored", false):
		if absf(speed) > 16.0:
			t["hp"] = int(t["hp"]) - 1
			speed *= 0.6
			if int(t["hp"]) <= 0:
				var loot := 500 + level * 80
				add_cash(loot)
				_say("CAMION BLINDADO  +$%d" % loot, Color("#ffd23a"), 3.0)
				(t["node"] as Node3D).hide()
				t["d"] = -1e9
				t["pause"] = 1e9
			else:
				_say("Golpe! faltan %d" % int(t["hp"]), Color("#ffd23a"), 1.0)
		else:
			speed *= 0.5
			_say("Embiste al camion a mas de 60 km/h", Color("#ffd23a"), 1.2)
		return
	speed *= 0.25
	combo = 0
	_hit_penalty(2.0)

func _hit_penalty(secs: float) -> void:
	if armor > 0:
		armor -= 1
		_say("ESCUDO absorbio el choque (%d)" % armor, Color("#5afbe6"), 1.2)
		return
	if mode == "arena" and activity_on:
		arena_hp -= 1
		_say("CHOQUE  vida %d" % arena_hp, Color("#ff5a6b"), 1.2)
	elif activity_on:
		time_left -= secs
		_say("CHOQUE  -%d s" % int(secs), Color("#ff5a6b"), 1.2)
	else:
		_say("CHOQUE", Color("#ff5a6b"), 1.0)

# ---------- Actividad ----------
func _show_checkpoint() -> void:
	if mode == "arena":
		beacon.hide()
		return
	var cp: Vector3 = route[checkpoint]
	beacon.position = cp
	var prev := CAR_START if checkpoint == 0 else route[checkpoint - 1]
	var d := cp - prev
	beacon.rotation.y = PI * 0.5 if absf(d.x) > absf(d.z) else 0.0
	beacon.show()

func _update_activity(dt: float) -> void:
	if not activity_on:
		return
	elapsed += dt
	if mode != "arena":
		time_left -= dt
	if mode == "arena":
		if arena_hp <= 0:
			_fail()
		elif elapsed >= 26.0 + level * 2.0:
			_complete()
		return
	if time_left <= 0.0:
		_fail()
		return
	if mode == "race" and not driving:
		return
	var subject: Node3D = car if driving else player
	var dv := subject.position - route[checkpoint]
	dv.y = 0.0
	if dv.length() >= (5.0 if mode == "race" else 5.5):
		return
	checkpoint += 1
	if checkpoint >= route.size():
		_complete()
	else:
		var bonus := maxf(4.0, 9.0 - level * 0.4)
		time_left += bonus + 1.5 * float(life.ups.get("reloj", 0))
		add_cash(25)
		_say("%s  +%.0f s" % ["CONTROL" if mode == "race" else "ENTREGADO", bonus], Color("#5afbe6"), 1.2)
		_show_checkpoint()

func _fail() -> void:
	var lvl := level
	_reset()
	_say("TIEMPO AGOTADO · reintenta el nivel %d" % lvl, Color("#ff5a6b"), 3.5)

func _complete() -> void:
	var reward := 100 * level + int(maxf(0.0, time_left) * 5.0) + coins_got * 2
	var msg := "NIVEL %d COMPLETADO  +$%d" % [level, reward]
	if mode == "race" and not rival_done:
		reward += 200
		msg += "  · Rival derrotado +$200"
	add_cash(reward)
	level += 1
	best_level = maxi(best_level, level)
	_save_game()
	_reset()
	_say(msg, Color("#ffd23a"), 5.0)
	life.open_upgrades()

func _remaining() -> float:
	var subject: Node3D = car if driving else player
	var r := subject.position.distance_to(route[checkpoint])
	for i in range(checkpoint, route.size() - 1):
		r += route[i].distance_to(route[i + 1])
	return r

func _clear_clean_drive() -> void:
	clean_distance = 0.0
	clean_tracking = false

func _update_clean_drive(dt: float) -> void:
	# This bonus is for free-roaming without crashes, not an extra race objective.
	if not driving or activity_on or wanted > 0 or hit_cd > 0.0 or car.global_basis.y.y < 0.6:
		_clear_clean_drive()
		return
	var here := car.global_position
	if not clean_tracking:
		clean_tracking = true
		clean_last = here
		return
	var move := here - clean_last
	clean_last = here
	var travelled := Vector2(move.x, move.z).length()
	# Ignore teleports and reverse gear; a stationary car doesn't earn progress.
	if travelled > maxf(2.0, 80.0 * dt):
		_clear_clean_drive()
		return
	if speed <= 1.0:
		return
	clean_distance = minf(CLEAN_TARGET, clean_distance + travelled)
	if clean_distance >= CLEAN_TARGET and clean_bonus_ready:
		clean_bonus_ready = false
		add_cash(CLEAN_REWARD, true)
		_save_game()
		_say("PASEO LIMPIO · +$%d" % CLEAN_REWARD, Color("#a5efc8"), 3.0)

func _update_hud(dt: float) -> void:
	toast_t -= dt
	toast.modulate.a = clampf(toast_t * 2.0, 0.0, 1.0)
	var inv_t := life.inv_text()
	cash_label.text = "$%d  ·  %s\nEscudos %d%s%s" % [cash, RANKS[_rank()], armor, ("  BUSCADO " + "*".repeat(wanted)) if wanted > 0 else "", ("\n" + inv_t) if inv_t != "" else ""]
	if driving and not activity_on and clean_bonus_ready:
		cash_label.text += "\nPaseo limpio  %d/%d m" % [int(clean_distance), int(CLEAN_TARGET)]
	nitro_bar.value = nitro
	var kind: String = {"race": "CARRERA", "delivery": "REPARTO", "arena": "ARENA"}[mode]
	if activity_on and mode == "arena":
		status.text = "ARENA %d · sobrevive %.0f/%.0f s · vida %d · escudos %d" % [level, elapsed, 26.0 + level * 2.0, arena_hp, armor]
	elif activity_on:
		var line := "%s %d · punto %d/%d · %.1f s · %03d km/h" % [kind, level, mini(checkpoint + 1, route.size()), route.size(), time_left, roundi(absf(speed) * 3.6)]
		if combo > 1:
			line += " · combo x%d" % (1 + combo / 5)
		status.text = line
	else:
		status.text = "Nivel %d (%s) · mejor nivel %d" % [level, kind, best_level]
	if mode == "race" and activity_on and rival.visible:
		detail.text = "Rival: " + ("TE HA GANADO" if rival_done else ("vas ADELANTE" if _remaining() < rival_total - rival_d else "vas ATRAS"))
	elif in_city:
		detail.text = city.hud_line()
	elif touch:
		detail.text = "Joystick mover · arrastra: camara · COCHE sube/baja · NITRO acelera"
	elif driving:
		detail.text = "WASD Conducir  ESPACIO Freno  E Nitro  F Salir  R Reaparecer (-3 s)"
	else:
		detail.text = "WASD Caminar  RATON Camara  F Subir  ESPACIO Saltar  SHIFT Correr  R Reaparecer"

func _selftest_step() -> void:
	st_frame += 1
	if st_frame == 5:
		_toggle_vehicle()
	elif activity_on and st_frame % 12 == 0:
		car.position = route[checkpoint] + Vector3(0, 0.67, 0)
	elif not activity_on and not driving and st_frame % 30 == 0:
		player.position = car.position + Vector3(1.5, 0.3, 0)
		_toggle_vehicle()
	if st_frame == 400 and mode == "arena" and activity_on:
		elapsed = 1000.0
	if st_frame == 100 and mode != "arena":
		add_wanted(3)
		life.level_hack()
	if st_frame == 200 and "--city" in _cli():
		enter_city()
	if st_frame == 400 and in_city:
		city._build(InfiniteCity.GATO_CHUNK)
		var gp := city.gato
		print("CITY chunks=", city.chunks.size(), " gato=", gp != null)
		if gp != null:
			player.position = gp.global_position + Vector3(0, 1, 0)
			driving = false
	if st_frame == 500 and in_city:
		print("CITY gato_found=", city.gato_found, " cash=", cash, " chunks=", city.chunks.size())
		leave_city()
	if st_frame == 650:
		print("ARENA hunters=", hunters.size(), " hp=", arena_hp)
	if st_frame == 700:
		print("SELFTEST level=", level, " cash=", cash, " mode=", mode, " traffic=", traffic.size(), " coins=", coins.size())
		get_tree().quit()

func _phys_test() -> void:
	pt_tick += 1
	var fwd := car.global_transform.basis.z
	var spd := car.linear_velocity.dot(fwd)
	match pt_phase:
		0:
			if pt_tick == 1:
				_place_car(Vector3(2.5, 3.0, 24.0), 0.0)
				for t in traffic:
					(t["node"] as Node).queue_free()
				traffic.clear()
				driving = true
				player.hide()
				pt_data["maxy"] = 0.0
				pt_data["rest_y"] = 0.0
			if pt_tick > 40 and pt_tick < 200:
				pt_data["maxy"] = maxf(float(pt_data["maxy"]), car.global_position.y)
			if pt_tick == 200:
				print("PHYS drop: rest_y=%.3f (esperado ~0.4-0.7) vy=%.3f" % [car.global_position.y, car.linear_velocity.y])
				pt_phase = 1
				pt_tick = 0
		1:
			Input.action_press("coast_forward")
			if pt_tick == 1:
				_place_car(Vector3(2.5, 0.7, 72.0), 0.0)
			if spd >= 25.0 or pt_tick > 1500:
				print("PHYS accel: 0-%.1f m/s en %.2f s (ticks=%d)" % [spd, pt_tick / 60.0, pt_tick])
				pt_data["z0"] = car.global_position.z
				Input.action_release("coast_forward")
				Input.action_press("coast_back")
				pt_phase = 2
				pt_tick = 0
		2:
			if spd < 0.4 or pt_tick > 900:
				var d := absf(car.global_position.z - float(pt_data["z0"]))
				print("PHYS brake: parada en %.1f m desde ~25 m/s (esperado 15-40)" % d)
				Input.action_release("coast_back")
				pt_phase = 3
				pt_tick = 0
		3:
			if pt_tick == 1:
				_place_car(Vector3(10.0, 0.7, 0.0), 0.0)
				pt_data["lost"] = 0
			var want := 12.0
			Input.action_release("coast_back")
			if spd < want:
				Input.action_press("coast_forward", 0.6)
			else:
				Input.action_release("coast_forward")
			Input.action_press("coast_right", 0.9)
			if pt_tick == 360:
				Input.action_release("coast_forward")
				Input.action_release("coast_right")
				print("PHYS circulo: up.y=%.2f (volco si <0.3) v=%.1f hp=%.0f" % [car.global_transform.basis.y.y, spd, car_hp])
				pt_phase = 4
				pt_tick = 0
		4:
			Input.action_press("coast_forward")
			if pt_tick == 1:
				_place_car(Vector3(2.5, 0.7, 70.0), 0.0)
				pt_data["hp0"] = car_hp
			if absf(spd) < 1.0 and pt_tick > 60:
				pt_data["still"] = int(pt_data.get("still", 0)) + 1
			if (int(pt_data.get("still", 0)) > 15) or pt_tick > 1500:
				Input.action_release("coast_forward")
				print("PHYS choque: z=%.1f (muro en -83.5) hp %.0f -> %.0f (daño>0 = ok)" % [car.global_position.z, float(pt_data["hp0"]), car_hp])
				pt_phase = 5
		5:
			print("PHYS fin physics_ms=%.2f" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0))
			get_tree().quit()

func _tev(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	tc._input(e)

func _tdrag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	tc._input(e)

func _ok(name: String, cond: bool) -> void:
	print("TOUCH %s: %s" % [name, "PASS" if cond else "FAIL"])

func _touch_test() -> void:
	var vp := get_viewport().get_visible_rect().size
	var reach: float = tc.STICK_R * tc._scale() * 0.75
	tc.set_mode("foot")
	_tev(0, Vector2(300, 520), true)
	_tdrag(0, Vector2(300 + reach, 520), Vector2(reach, 0))
	_ok("joystick derecha analogico (x=%.2f)" % TouchState.move.x, TouchState.move.x > 0.3 and TouchState.move.x < 1.0)
	_tdrag(0, Vector2(300 + reach, 520 - reach), Vector2(0, -reach))
	_ok("joystick arriba (y=%.2f)" % TouchState.move.y, TouchState.move.y < -0.3)
	_tev(0, Vector2(300 + reach, 520 - reach), false)
	_ok("soltar joystick", TouchState.move == Vector2.ZERO)
	var look_acc: Array = [Vector2.ZERO]
	var cb := func(r: Vector2) -> void: look_acc[0] += r
	tc.look.connect(cb)
	_tev(1, Vector2(1000, 800), true)
	_tdrag(1, Vector2(1010, 800), Vector2(10, 0))
	_tdrag(1, Vector2(1080, 800), Vector2(70, 0))
	_tev(1, Vector2(1080, 800), false)
	var look_sum: Vector2 = look_acc[0]
	_ok("camara con aceleracion (suma=%.1f, lineal=%.1f)" % [look_sum.x, 80.0 * tc.look_sens], look_sum.x > 80.0 * tc.look_sens)
	var safe := tc._safe()
	var act_c: Vector2 = tc._map(tc.FOOT["act"]["p"])
	TouchState.ctx = "TIENDA"
	TouchState.ctx_use = false
	_tev(2, act_c, true)
	_ok("boton ACCION contextual -> coast_act", Input.is_action_pressed("coast_act") and not Input.is_action_pressed("coast_use"))
	_tev(2, act_c, false)
	_ok("soltar ACCION", not Input.is_action_pressed("coast_act"))
	var jump_c: Vector2 = tc._map(tc.FOOT["jump"]["p"])
	_tev(3, jump_c, true)
	_ok("boton SALTAR", Input.is_action_pressed("coast_brake"))
	tc.set_mode("car")
	_ok("cambiar a coche libera todo", not Input.is_action_pressed("coast_brake"))
	var gas_c: Vector2 = tc._map_rect(tc.PEDAL_GAS).get_center()
	_tev(4, gas_c, true)
	tc._process(0.5)
	_ok("pedal gas analogico (acc=%.2f)" % TouchState.accel, TouchState.accel > 0.9)
	_tev(4, gas_c, false)
	tc._process(0.5)
	_ok("soltar gas", TouchState.accel < 0.05)
	_tev(5, Vector2(300, 520), true)
	_tdrag(5, Vector2(300 - reach, 520), Vector2(-reach, 0))
	_ok("volante izquierda (steer=%.2f)" % TouchState.steer, TouchState.steer < -0.2)
	var nit_c: Vector2 = tc._map(tc.CAR["nitro"]["p"])
	_tev(6, nit_c, true)
	_ok("nitro pulsado", Input.is_action_pressed("coast_nitro"))
	tc.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_ok("perder foco suelta todo", not Input.is_action_pressed("coast_nitro") and TouchState.steer == 0.0 and TouchState.accel == 0.0)
	var min_r := 1e9
	for k in tc.FOOT.keys():
		min_r = minf(min_r, float(tc.FOOT[k]["r"]))
	var nbtn: int = tc.FOOT.size()
	_ok("botones a pie <=6 (%d) y radio minimo >=52 (%.0f)" % [nbtn, min_r], nbtn <= 6 and min_r >= 52.0)
	print("TOUCH zona segura=%s viewport=%s" % [safe, vp])
	get_tree().quit()

func _cli() -> PackedStringArray:
	var out := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		for part in a.split(","):
			if part != "":
				out.append(part)
	return out
