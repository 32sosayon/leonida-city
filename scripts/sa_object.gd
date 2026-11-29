class_name SAObject
extends StaticBody3D
## A placed San Andreas object. Always has collision. Can be destroyed instantly
## (Minecraft-style): it shatters into physical cube debris and respawns later.

const RESPAWN_SECONDS := 45.0
const MAX_DEBRIS := 14

var model_name: String = ""
var aabb: AABB
var base_color: Color = Color(0.6, 0.6, 0.6)
var mesh_node: MeshInstance3D
var debris_material: Material
var col_node: CollisionShape3D
var broken := false
var terrain := false   # huge ground/road pieces: not breakable unless forced

func setup(p_name: String, model: Dictionary) -> void:
	model_name = p_name
	aabb = model["aabb"]
	base_color = model["color"]
	var low := p_name.to_lower()
	var big := maxf(aabb.size.x, aabb.size.z) > 70.0
	terrain = big or low.contains("ground") or low.contains("road") or low.contains("landhub") or low.contains("grass")
	mesh_node = MeshInstance3D.new()
	mesh_node.mesh = model["mesh"]
	if mesh_node.mesh != null and mesh_node.mesh.get_surface_count() > 0:
		var source_material := mesh_node.mesh.surface_get_material(0)
		if source_material != null:
			debris_material = source_material.duplicate()
	var diag := aabb.size.length()
	mesh_node.visibility_range_end = 155.0 if diag < 10.0 else (275.0 if diag < 50.0 else 0.0)
	add_child(mesh_node)
	col_node = CollisionShape3D.new()
	if terrain:
		col_node.shape = model["shape"]
	else:
		# Static props use a cheap AABB collider; roads and terrain keep their mesh collision.
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(aabb.size.x, 0.15), maxf(aabb.size.y, 0.15), maxf(aabb.size.z, 0.15))
		col_node.shape = box
		col_node.position = aabb.get_center()
	add_child(col_node)
	add_to_group("sa_object")

func destroy(force := false, impulse_dir := Vector3.ZERO) -> bool:
	if broken or (terrain and not force):
		return false
	broken = true
	mesh_node.visible = false
	col_node.set_deferred("disabled", true)
	_spawn_debris(impulse_dir)
	get_tree().create_timer(RESPAWN_SECONDS).timeout.connect(_respawn)
	return true

func _respawn() -> void:
	if not is_inside_tree():
		return
	broken = false
	mesh_node.visible = true
	col_node.disabled = false

func _spawn_debris(impulse_dir: Vector3) -> void:
	var world_aabb := global_transform * aabb
	var size := world_aabb.size
	var volume := maxf(size.x * size.y * size.z, 0.01)
	var count := clampi(int(volume * 2.0), 4, MAX_DEBRIS)
	var cube := maxf(minf(size.x, minf(size.y, size.z)) * 0.35, 0.18)
	cube = minf(cube, 1.2)
	var parent := get_tree().current_scene
	for i in count:
		var rb := RigidBody3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := cube * randf_range(0.6, 1.1)
		bm.size = Vector3(s, s, s)
		var mat: Material = debris_material.duplicate() if debris_material != null else StandardMaterial3D.new()
		if mat is StandardMaterial3D:
			(mat as StandardMaterial3D).albedo_color = base_color.darkened(randf() * 0.3)
		bm.material = mat
		mi.mesh = bm
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		rb.add_child(cs)
		rb.mass = 0.5
		rb.collision_layer = 2   # debris never pushes/blocks the player
		rb.collision_mask = 3
		parent.add_child(rb)
		rb.global_position = world_aabb.position + Vector3(randf() * size.x, randf() * size.y, randf() * size.z)
		rb.linear_velocity = impulse_dir * randf_range(2.0, 7.0) + Vector3(randf_range(-3, 3), randf_range(1, 6), randf_range(-3, 3))
		rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		get_tree().create_timer(randf_range(5.0, 9.0)).timeout.connect(rb.queue_free)
