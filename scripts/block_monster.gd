class_name BlockMonster
extends CharacterBody3D
## Monstruo de bloques (tipo creeper): persigue al jugador y explota al llegar.

var chaos: Chaos
var team := "hostile"
var hp := 60.0
var fuse := -1.0

func _ready() -> void:
	add_to_group("sandbox_creature")
	collision_layer = 8
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1, 2.4, 1)
	cs.shape = bs
	cs.position.y = 1.2
	add_child(cs)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.75, 0.2)
	for part in [[Vector3(1, 1, 1), Vector3(0, 2.0, 0)], [Vector3(1, 1.4, 0.6), Vector3(0, 0.9, 0)]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		mi.mesh = b
		mi.material_override = m
		mi.position = part[1]
		add_child(mi)

func _physics_process(dt: float) -> void:
	var pl: Node3D = chaos.main.player
	var d := pl.global_position - global_position
	d.y = 0.0
	if not is_on_floor():
		velocity.y -= 25.0 * dt
	else:
		velocity.y = 0.0
	if d.length() > 2.5:
		velocity.x = d.normalized().x * 5.5
		velocity.z = d.normalized().z * 5.5
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if fuse < 0.0:
			fuse = 1.2
	move_and_slide()
	if fuse >= 0.0:
		fuse -= dt
		scale = Vector3.ONE * (1.0 + (1.2 - fuse) * 0.25)
		if fuse <= 0.0:
			chaos.explode(global_position, 12.0)
			queue_free()

func take_damage(n: float, _imp := Vector3.ZERO, _p := true) -> void:
	hp -= n
	if hp <= 0.0:
		chaos.explode(global_position, 6.0)
		queue_free()
