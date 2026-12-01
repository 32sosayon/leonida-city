class_name InfiniteCity
extends Node3D
## Ciudad Infinita ORIGINAL generada por codigo (sin assets de terceros): manzanas con edificios
## de ventanas procedurales, calles con neon, palmeras y un huevo de pascua (Gato Dorado).

const ORIGIN := Vector3(1000, 0, 0)
const S := 60.0
const R := 2
const GATO_CHUNK := Vector2i(9, -7)
const PALETTES := [Color("#e7aab6"), Color("#84c3b9"), Color("#a2b5dc"), Color("#ece0bf"), Color("#c9a0ff"), Color("#ff9a7a")]
const WIN_SHADER := "shader_type spatial;
uniform vec3 base : source_color = vec3(0.8);
uniform float seed = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	ALBEDO = base;
	ROUGHNESS = 0.7;
	if (abs(wn.y) < 0.5) {
		float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
		vec2 cell = vec2(floor(u / 2.6), floor(wp.y / 3.0));
		vec2 f = vec2(fract(u / 2.6), fract(wp.y / 3.0));
		float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.25, f.y) * step(f.y, 0.8);
		float lit = step(0.5, h(cell + seed));
		vec3 wc = mix(vec3(0.12, 0.14, 0.25), vec3(1.0, 0.78, 0.45), lit);
		ALBEDO = mix(base, wc, win);
		EMISSION = win * lit * vec3(1.0, 0.7, 0.35) * 1.2;
	}
}"

var g: Node
var active := false
var chunks: Dictionary = {}
var queue: Array[Vector2i] = []
var mats: Array[ShaderMaterial] = []
var cache: Dictionary = {}
var safe_pos := ORIGIN + Vector3(0, 1.0, 0)
var gato_found := false
var gato: Node3D
var hinted := false
var from_origin := 0.0

func setup(game: Node) -> void:
	g = game
	var i := 0
	for c: Color in PALETTES:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		(m.shader as Shader).code = WIN_SHADER
		m.set_shader_parameter("base", c)
		m.set_shader_parameter("seed", float(i) * 7.3)
		mats.append(m)
		i += 1

func _h(cx: int, cz: int, k: int) -> float:
	return fposmod(sin(float(cx) * 127.1 + float(cz) * 311.7 + float(k) * 74.7) * 43758.5453, 1.0)

func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var key := Vector4(col.r, col.g, col.b, glow)
	if not cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.85
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = glow
		cache[key] = m
	return cache[key]

func _box(parent: Node3D, at: Vector3, size: Vector3, col: Color, glow := 0.0, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(col, glow)
	mi.position = at
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi

func enter() -> void:
	active = true
	for dx in range(-R, R + 1):
		for dz in range(-R, R + 1):
			_build(Vector2i(dx, dz))
	safe_pos = ORIGIN + Vector3(0, 1.0, 0)
	hinted = false

func leave() -> void:
	active = false
	for k in chunks.keys():
		(chunks[k]["node"] as Node).queue_free()
	chunks.clear()
	queue.clear()

func _chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - ORIGIN.x) / S), roundi((p.z - ORIGIN.z) / S))

func update(dt: float, subject: Node3D) -> void:
	if not active:
		return
	var c := _chunk_of(subject.position)
	for dx in range(-R, R + 1):
		for dz in range(-R, R + 1):
			var k := Vector2i(c.x + dx, c.y + dz)
			if not chunks.has(k) and not queue.has(k):
				queue.append(k)
	for k in chunks.keys():
		if absi(k.x - c.x) > R + 1 or absi(k.y - c.y) > R + 1:
			(chunks[k]["node"] as Node).queue_free()
			chunks.erase(k)
	for n in 2:
		if queue.is_empty():
			break
		var k2: Vector2i = queue.pop_front()
		if absi(k2.x - c.x) <= R and absi(k2.y - c.y) <= R:
			_build(k2)
	if subject.position.y > -1.0 and chunks.has(c):
		safe_pos = subject.position + Vector3(0, 1.0, 0)
	from_origin = Vector2(subject.position.x - ORIGIN.x, subject.position.z - ORIGIN.z).length()
	var sp := subject.global_position + Vector3(0, 0.6, 0)
	for k in chunks.keys():
		var shards: Array = chunks[k]["shards"]
		for s in shards.duplicate():
			var n := s as Node3D
			n.rotate_y(dt * 3.0)
			if n.global_position.distance_to(sp) < 2.6 + g.life.coin_bonus_radius():
				g.add_cash(15)
				n.queue_free()
				shards.erase(s)
	if from_origin > 350.0 and not hinted and not gato_found:
		hinted = true
		g._say("Oyes un maullido dorado muy lejos... al ESTE y al NORTE", Color("#ffd23a"), 4.0)
	if gato != null and is_instance_valid(gato) and not gato_found and gato.global_position.distance_to(sp) < 3.5:
		_find_cat()
	if g.player.visible and not g.driving and Input.is_action_just_pressed("coast_act") and subject.position.distance_to(ORIGIN) < 6.0:
		g.leave_city()

func _find_cat() -> void:
	gato_found = true
	g.life.stats["gato"] = 1
	g.add_cash(5000, true)
	g.life.ups["botin"] = int(g.life.ups.get("botin", 0)) + 2
	g._say("SECRETO: GATO DORADO\n+$5000 y +30% de dinero para siempre", Color("#ffd23a"), 6.0)
	g.life.speak("Miau. Has encontrado al gato dorado.")
	g._save_game()

func hud_line() -> String:
	var s := "CIUDAD INFINITA  ·  a %d m del origen  ·  [Q] en la plaza: volver" % int(from_origin)
	if hinted and not gato_found and gato != null and is_instance_valid(gato):
		s += "  ·  maullido a %d m" % int((gato.global_position - (g.car if g.driving else g.player).position).length())
	return s

func _build(k: Vector2i) -> void:
	if chunks.has(k):
		return
	var node := Node3D.new()
	node.position = ORIGIN + Vector3(k.x * S, 0, k.y * S)
	add_child(node)
	var shards: Array = []
	# suelo con colision
	var ground := _box(node, Vector3(0, -0.5, 0), Vector3(S, 1.0, S), Color("#272a3a"), 0.0, true)
	ground.name = "ground"
	_box(node, Vector3(0, 0.02, 0), Vector3(48, 0.04, 48), Color("#bda9ac"))
	_box(node, Vector3(-S * 0.5, 0.03, 0), Vector3(0.22, 0.03, S), Color("#f8c878"), 0.8)
	_box(node, Vector3(0, 0.03, -S * 0.5), Vector3(S, 0.03, 0.22), Color("#f8c878"), 0.8)
	var plaza := k == Vector2i.ZERO
	for i in 4:
		var lx := (-12.0 if i % 2 == 0 else 12.0)
		var lz := (-12.0 if i < 2 else 12.0)
		var r := _h(k.x, k.y, i)
		var is_gato_lot := k == GATO_CHUNK and i == 3
		if plaza or is_gato_lot or r < 0.16:
			_park(node, Vector3(lx, 0, lz), k, i)
			if is_gato_lot:
				_make_cat(node, Vector3(lx, 0, lz))
			continue
		var w := 13.0 + _h(k.x, k.y, i + 10) * 8.0
		var d := 13.0 + _h(k.x, k.y, i + 20) * 8.0
		var h := 8.0 + pow(_h(k.x, k.y, i + 30), 2.0) * 52.0
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(w, h, d)
		mi.mesh = b
		var pi := int(_h(k.x, k.y, i + 40) * mats.size()) % mats.size()
		mi.material_override = mats[pi]
		mi.position = Vector3(lx, h * 0.5, lz)
		node.add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w, h, d)
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
		var neon: Color = Color("#ff58b6") if pi % 2 == 0 else Color("#47e7ed")
		_box(node, Vector3(lx, h + 0.25, lz), Vector3(w + 0.5, 0.5, d + 0.5), neon, 1.8)
		if h > 36.0:
			_box(node, Vector3(lx, h + 2.2, lz), Vector3(0.3, 4.0, 0.3), Color("#ff3355"), 2.0)
	for i in 3:
		var sh2 := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = 0.12
		cm.radial_segments = 12
		sh2.mesh = cm
		sh2.rotation.x = PI * 0.5
		sh2.material_override = _mat(Color("#ffd23a"), 1.6)
		sh2.position = Vector3(-S * 0.5 + 0.0, 1.1, -18.0 + i * 18.0)
		node.add_child(sh2)
		shards.append(sh2)
	if plaza:
		var pad := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 3.0
		cyl.bottom_radius = 3.0
		cyl.height = 0.08
		pad.mesh = cyl
		pad.material_override = _mat(Color("#5afbe6"), 1.6)
		pad.position = Vector3(0, 0.08, 0)
		node.add_child(pad)
		var l := Label3D.new()
		l.text = "VOLVER A COSTA VIOLETA  [Q]"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.012
		l.font_size = 44
		l.modulate = Color("#5afbe6")
		l.position = Vector3(0, 3.0, 0)
		l.no_depth_test = true
		node.add_child(l)
	chunks[k] = {"node": node, "shards": shards}

func _park(node: Node3D, at: Vector3, k: Vector2i, i: int) -> void:
	_box(node, at + Vector3(0, 0.06, 0), Vector3(20, 0.12, 20), Color("#3b7864").darkened(0.3))
	for j in 3:
		var p := at + Vector3((_h(k.x, k.y, i * 5 + j) - 0.5) * 14.0, 0, (_h(k.x, k.y, i * 5 + j + 50) - 0.5) * 14.0)
		var trunk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.18
		cm.bottom_radius = 0.22
		cm.height = 5.0
		cm.radial_segments = 8
		trunk.mesh = cm
		trunk.material_override = _mat(Color("#754f4b"))
		trunk.position = p + Vector3(0, 2.5, 0)
		node.add_child(trunk)
		var crown := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 2.2
		sm.height = 1.6
		sm.radial_segments = 8
		sm.rings = 4
		crown.mesh = sm
		crown.material_override = _mat(Color("#3b7864"))
		crown.position = p + Vector3(0, 5.2, 0)
		node.add_child(crown)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.4
		sh.height = 5.0
		cs.shape = sh
		body.add_child(cs)
		trunk.add_child(body)

func _make_cat(node: Node3D, at: Vector3) -> void:
	gato = Node3D.new()
	gato.position = at + Vector3(0, 0.0, 0)
	node.add_child(gato)
	var gold := Color("#ffd23a")
	_box(gato, Vector3(0, 1.0, 0), Vector3(1.4, 1.2, 2.0), gold, 1.2)
	_box(gato, Vector3(0, 1.9, -1.1), Vector3(1.1, 1.0, 1.0), gold, 1.2)
	_box(gato, Vector3(-0.4, 2.6, -1.1), Vector3(0.25, 0.5, 0.25), gold, 1.4)
	_box(gato, Vector3(0.4, 2.6, -1.1), Vector3(0.25, 0.5, 0.25), gold, 1.4)
	_box(gato, Vector3(0, 1.4, 1.4), Vector3(0.25, 1.6, 0.25), gold, 1.2)
	_box(gato, Vector3(0, 12.0, 0), Vector3(0.2, 24.0, 0.2), Color("#fff2a8"), 2.2)
	var l := Label3D.new()
	l.text = "miau?"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.012
	l.font_size = 40
	l.modulate = gold
	l.position = Vector3(0, 3.6, 0)
	gato.add_child(l)
