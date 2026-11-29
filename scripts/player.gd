class_name Player
extends CharacterBody3D
## Jugador a pie: modelo SA con esqueleto, camara en tercera persona con SpringArm3D.

var assets: SAAssets
var cam: Camera3D
var arm: SpringArm3D
var yaw := 0.0
var pitch := -0.18
var model: Node3D
var animator: PedAnimator
var speed_now := 0.0
var aiming := false
var in_car: Node3D = null
var hp := 100.0
var armor := 0.0
var money := 500
var dead := false
var face := 0.0
var sens := 0.0026

func setup(p_assets: SAAssets, ped_model: String) -> void:
	assets = p_assets
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.78
	col.shape = cap
	col.position.y = 0.89
	add_child(col)
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.45
	var built := assets.create_skinned_ped(ped_model, Color.WHITE)
	if not built.is_empty():
		model = built["root"]
		add_child(model)
		var sk: Skeleton3D = built.get("skeleton", null)
		if sk != null:
			animator = PedAnimator.new(sk, float(built.get("side_sign", 1.0)), float(built.get("base_pelvis_y", 0.93)))
	arm = SpringArm3D.new()
	arm.spring_length = 5.2
	arm.margin = 0.28
	arm.collision_mask = 1
	arm.position = Vector3(0, 1.72, 0)
	arm.add_excluded_object(get_rid())
	add_child(arm)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.1
	cam.far = 2800.0
	cam.current = true
	arm.add_child(cam)
	cam.position = Vector3(0.68, -0.08, 0.0)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= ev.relative.x * sens
		pitch = clampf(pitch - ev.relative.y * sens, -1.2, 0.7)

func get_move_dir() -> Vector3:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var d := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): d += f
	if Input.is_physical_key_pressed(KEY_S): d -= f
	if Input.is_physical_key_pressed(KEY_D): d += r
	if Input.is_physical_key_pressed(KEY_A): d -= r
	return d.normalized() if d.length_squared() > 0.01 else Vector3.ZERO

func _physics_process(dt: float) -> void:
	arm.rotation = Vector3(pitch, yaw, 0)
	if in_car != null or dead:
		return
	aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT)
	var d := get_move_dir()
	var spd := 7.6 if sprint else (2.2 if aiming else 3.8)
	var target := d * spd
	var accel := 14.0 if is_on_floor() else 6.0
	velocity.x = lerpf(velocity.x, target.x, minf(1.0, dt * accel))
	velocity.z = lerpf(velocity.z, target.z, minf(1.0, dt * accel))
	if not is_on_floor():
		velocity.y -= 22.0 * dt
	elif Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = 8.6
	else:
		velocity.y = -2.0
	move_and_slide()
	speed_now = Vector2(velocity.x, velocity.z).length()
	if aiming:
		face = lerp_angle(face, yaw, minf(1.0, dt * 16.0))
	elif d != Vector3.ZERO:
		face = lerp_angle(face, atan2(-d.x, -d.z), minf(1.0, dt * 14.0))
	if model != null:
		model.rotation.y = face
	if animator != null:
		animator.update(dt, {"speed": speed_now, "sprint": sprint, "grounded": is_on_floor(), "aiming": aiming, "holding_gun": aiming, "dead": dead})
