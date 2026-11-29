class_name PlacedBlock
extends StaticBody3D
## 1m Minecraft-style block. Solid, customizable size/color, destroyed cleanly into debris.

var block_size := 1.0
var block_color := Color(0.55, 0.42, 0.28)
var block_type_name := "TIERRA"
var block_material: StandardMaterial3D
var _mesh_inst: MeshInstance3D
var _col_shape: CollisionShape3D

func _init() -> void:
	_mesh_inst = MeshInstance3D.new()
	add_child(_mesh_inst)
	_col_shape = CollisionShape3D.new()
	add_child(_col_shape)
	collision_layer = 1
	collision_mask = 0
	add_to_group("placed_block")
	setup(1.0, block_color)

func setup(p_size := 1.0, p_color := Color(0.55, 0.42, 0.28), p_type_name := "TIERRA") -> void:
	block_size = maxf(0.25, p_size)
	block_color = p_color
	block_type_name = p_type_name
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * block_size
	var m := StandardMaterial3D.new()
	m.albedo_color = block_color
	m.roughness = 0.85
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var seed_value := absi(block_type_name.hash()) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in 16:
		for x in 16:
			var shade := rng.randf_range(0.84, 1.12)
			if x % 4 == 0 or y % 4 == 0:
				shade *= 0.76
			image.set_pixel(x, y, Color(clampf(block_color.r * shade, 0.0, 1.0), clampf(block_color.g * shade, 0.0, 1.0), clampf(block_color.b * shade, 0.0, 1.0), 1.0))
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(4, 4, 4)
	block_material = m
	bm.material = m
	_mesh_inst.mesh = bm
	var bs := BoxShape3D.new()
	bs.size = Vector3.ONE * block_size
	_col_shape.shape = bs

func destroy(dir := Vector3.ZERO, _shatter := true) -> void:
	var scene := get_tree().current_scene
	if scene != null and _shatter:
		for i in 4:
			var rb := RigidBody3D.new()
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * (block_size * 0.3)
			var m := block_material.duplicate() as StandardMaterial3D if block_material != null else StandardMaterial3D.new()
			m.albedo_color = block_color.darkened(randf() * 0.3)
			bm.material = m
			mi.mesh = bm
			rb.add_child(mi)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = bm.size
			cs.shape = bs
			rb.add_child(cs)
			rb.collision_layer = 2
			rb.collision_mask = 3
			scene.add_child(rb)
			rb.global_position = global_position + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * (block_size * 0.6)
			rb.linear_velocity = dir * 3.0 + Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2))
			get_tree().create_timer(4.0).timeout.connect(rb.queue_free)
	queue_free()
