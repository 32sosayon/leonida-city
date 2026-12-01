class_name BossDragon
extends Node3D
## Dragon de bloques invocable en un altar: vuela en circulos, lanza bolas de fuego que EXPLOTAN,
## lanzan escombros (RigidBody3D), tiran a los peatones y danan el coche. Dura DURATION s y paga premio.

const DURATION := 45.0
const FIRE_EVERY := 2.4
const BLAST_R := 7.0

var g: Node3D
var t := 0.0
var fire_cd := 2.0
var wings: Array[Node3D] = []
var balls: Array[Dictionary] = []
var debris: Array[RigidBody3D] = []
var done := false

func setup(game: Node3D) -> void:
	g = game
	var skin := _mat(Color("#1f7a2a"), 0.0)
	var belly := _mat(Color("#d8c060"), 0.0)
	var eye := _mat(Color("#ff2020"), 2.5)
	_box(Vector3(3, 2.5, 8), Vector3.ZERO, skin)
	_box(Vector3(2.6, 0.5, 7), Vector3(0, -1.2, 0), belly)
	_box(Vector3(2, 2, 2.6), Vector3(0, 1.4, -5.2), skin)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(0.7, 2.0, -6.5), eye)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(-0.7, 2.0, -6.5), eye)
	_box(Vector3(1.4, 1.4, 5), Vector3(0, 0.3, 6), skin)
	_box(Vector3(0.9, 0.9, 4), Vector3(0, 0.1, 10), skin)
	for s: float in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(s * 1.5, 1.0, -0.5)
		add_child(w)
		_box(Vector3(7, 0.3, 4), Vector3(s * 3.5, 0, 0), skin, w)
		wings.append(w)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff7a30")
	light.light_energy = 2.0
	light.omni_range = 22.0
	light.position = Vector3(0, 1.4, -6.5)
	add_child(light)
	position = g.player.global_position + Vector3(30, 24, 0)

func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _box(size: Vector3, at: Vector3, m: Material, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	mi.material_override = m
	(parent if parent != null else self).add_child(mi)

func _process(dt: float) -> void:
	if done:
		return
	t += dt
	var target: Node3D = g.car if g.driving else g.player
	var c: Vector3 = target.global_position
	var ang := t * 0.45
	var goal := c + Vector3(cos(ang) * 30.0, 22.0 + sin(t * 0.9) * 3.0, sin(ang) * 30.0)
	var prev := position
	position = position.lerp(goal, 1.0 - exp(-1.5 * dt))
	var dir := position - prev
	if dir.length() > 0.001:
		look_at(position + Vector3(dir.x, 0, dir.z) * 10.0 + Vector3.UP * 0.0, Vector3.UP)
	for i in wings.size():
		wings[i].rotation.z = sin(t * 5.0) * 0.5 * (1.0 if i == 0 else -1.0)
	fire_cd -= dt
	if fire_cd <= 0.0 and t < DURATION - 3.0:
		fire_cd = FIRE_EVERY
		_shoot(c)
	_update_balls(dt)
	if t >= DURATION:
		_finish()

func _shoot(at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.9
	s.height = 1.8
	m.mesh = s
	m.material_override = _mat(Color("#ff6a1a"), 4.0)
	g.add_child(m)
	m.global_position = global_position + (-global_transform.basis.z) * 6.0
	var jitter := Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(-6.0, 6.0))
	var vel_hint: Vector3 = g.car.linear_velocity * 0.9 if g.driving else Vector3.ZERO
	var tgt := at + jitter + vel_hint
	tgt.y = 0.0
	var v := (tgt - m.global_position).normalized() * 34.0
	balls.append({"node": m, "v": v})

func _update_balls(dt: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var n: MeshInstance3D = b["node"]
		n.global_position += (b["v"] as Vector3) * dt
		if n.global_position.y <= 0.8:
			_explode(n.global_position)
			n.queue_free()
			balls.remove_at(i)

func _explode(p: Vector3) -> void:
	g.shake = maxf(g.shake, 0.9)
	var flash := OmniLight3D.new()
	flash.light_color = Color("#ffa040")
	flash.light_energy = 6.0
	flash.omni_range = 20.0
	g.add_child(flash)
	flash.global_position = p + Vector3.UP * 2.0
	get_tree().create_timer(0.25).timeout.connect(flash.queue_free)
	for i in 14:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		var sz := randf_range(0.25, 0.7)
		b.size = Vector3(sz, sz, sz)
		mi.mesh = b
		mi.material_override = _mat(Color.from_hsv(randf_range(0.0, 0.1), 0.6, randf_range(0.3, 1.0)), 1.2 if i % 3 == 0 else 0.0)
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b.size
		cs.shape = bs
		rb.add_child(cs)
		g.add_child(rb)
		rb.global_position = p + Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0))
		rb.linear_velocity = Vector3(randf_range(-9.0, 9.0), randf_range(8.0, 18.0), randf_range(-9.0, 9.0))
		debris.append(rb)
		get_tree().create_timer(5.0).timeout.connect(rb.queue_free)
	if g.driving:
		var d: float = g.car.global_position.distance_to(p)
		if d < BLAST_R:
			g.car_hp = maxf(0.0, g.car_hp - (BLAST_R - d) * 4.0)
			g.car.apply_central_impulse(((g.car.global_position - p).normalized() + Vector3.UP * 0.6) * g.car.mass * 5.0)
	else:
		var d2: float = g.player.global_position.distance_to(p)
		if d2 < BLAST_R:
			g.player.velocity += ((g.player.global_position - p).normalized() + Vector3.UP * 0.5) * 14.0
	for ped: Dictionary in g.peds:
		var pn: Node3D = ped["node"]
		if pn.global_position.distance_to(p) < BLAST_R + 3.0:
			ped["down"] = 5.0

func _finish() -> void:
	done = true
	g.add_cash(500, true)
	g._say("El dragon se fue. Botin +$500", Color("#ffd23a"), 3.0)
	for b: Dictionary in balls:
		(b["node"] as Node).queue_free()
	balls.clear()
	queue_free()
