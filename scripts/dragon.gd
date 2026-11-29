class_name Dragon
extends Node3D
## Dragon de bloques (estilo Minecraft). Vuela en circulos sobre el jugador, escupe fuego y destruye la ciudad.

var chaos: Chaos
var team := "hostile"
var hp := 400.0
var t := randf() * 10.0
var fire_cd := 3.0
var wings: Array[Node3D] = []
var _center := Vector3.ZERO

func _ready() -> void:
	add_to_group("sandbox_creature")
	var skin := _mat(Color(0.12, 0.45, 0.15))
	var belly := _mat(Color(0.8, 0.7, 0.3))
	var eye := _mat(Color(1, 0.1, 0.1))
	eye.emission_enabled = true
	eye.emission = Color(1, 0.1, 0.1)
	_box(Vector3(3, 2.5, 8), Vector3.ZERO, skin)
	_box(Vector3(2.6, 0.5, 7), Vector3(0, -1.2, 0), belly)
	_box(Vector3(2, 2, 2.6), Vector3(0, 1.4, -5.2), skin)  # cabeza
	_box(Vector3(0.5, 0.5, 0.2), Vector3(0.7, 2.0, -6.5), eye)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(-0.7, 2.0, -6.5), eye)
	_box(Vector3(1.4, 1.4, 5), Vector3(0, 0.3, 6), skin)  # cola
	_box(Vector3(0.9, 0.9, 4), Vector3(0, 0.1, 10), skin)
	for s in [-1, 1]:
		var w := Node3D.new()
		w.position = Vector3(s * 1.5, 1.0, -0.5)
		add_child(w)
		_box_in(w, Vector3(8, 0.3, 4), Vector3(s * 4.0, 0, 0), _mat(Color(0.08, 0.3, 0.1)))
		wings.append(w)
		w.set_meta("side", s)
	_center = global_position

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _box(sz: Vector3, pos: Vector3, m: Material) -> void:
	_box_in(self, sz, pos, m)

func _box_in(parent: Node3D, sz: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

func _process(dt: float) -> void:
	t += dt
	var pl: Node3D = chaos.main.player
	var target := pl.global_position + Vector3(cos(t * 0.35) * 45.0, 28.0 + sin(t * 0.6) * 6.0, sin(t * 0.35) * 45.0)
	var to := target - global_position
	var vel := to.normalized() * minf(to.length() * 0.6, 22.0)
	global_position += vel * dt
	var look := global_position + Vector3(vel.x, 0, vel.z).normalized() * 5.0 if Vector2(vel.x, vel.z).length() > 0.5 else global_position - global_transform.basis.z
	var yaw_dir := look - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-yaw_dir.x, -yaw_dir.z), dt * 2.0)
	for w in wings:
		w.rotation.z = sin(t * 5.0) * 0.6 * float(w.get_meta("side"))
	fire_cd -= dt
	if fire_cd <= 0.0:
		fire_cd = randf_range(1.2, 2.4)
		_breathe(pl.global_position)

func _breathe(at: Vector3) -> void:
	var origin := global_position - global_transform.basis.z * 6.0
	var aim := at + Vector3(randf_range(-25, 25), 0, randf_range(-25, 25))
	var f := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.4
	s.height = 2.8
	f.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.5, 0.1)
	m.emission_enabled = true
	m.emission = Color(1, 0.4, 0.0)
	m.emission_energy_multiplier = 2.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f.material_override = m
	chaos.main.add_child(f)
	f.global_position = origin
	var ground := Vector3(aim.x, chaos._ground_y_safe(aim), aim.z)
	var tw := f.create_tween()
	tw.tween_property(f, "global_position", ground, 0.9)
	tw.tween_callback(func() -> void:
		chaos.explode(ground, 14.0)
		f.queue_free())

func take_damage(n: float, _imp := Vector3.ZERO, _p := true) -> void:
	hp -= n
	if hp <= 0.0:
		chaos.explode(global_position, 18.0)
		queue_free()
