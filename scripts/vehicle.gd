class_name Car
extends VehicleBody3D
## Drivable & AI-Traffic GTA San Andreas vehicle powered by authentic handling.cfg
## (decompiled via REA FUN_005bd830), carcols.dat paint, carmods.dat Nitro & Hydraulics,
## anti-roll stabilization, working headlights/brake lights, and police sirens.

var model_name := ""
var display_name := "VEHICLE"
var driven := false
var ai_mode := "none"      # "none", "traffic", "police"
var ai_stuck_t := 0.0
var half_len := 2.2
var spawn_ms := 0
var last_safe_position := Vector3.ZERO
var has_safe_position := false

var max_speed_ms := 40.0
var max_vel_kmh := 180.0
var engine_power := 11500.0
var brake_power := 75.0
var max_steer := 0.56
var has_nitro := true
var has_hydraulics := true
var nitro_charge := 100.0
var nitro_active := false
var hyd_cd := 0.0

var nitro_flames: Array[MeshInstance3D] = []
var brake_lights: Array[MeshInstance3D] = []
var headlights: Array[MeshInstance3D] = []
var rear_wheels: Array[VehicleWheel3D] = []
var base_traction_slip := 3.6
var _assets_ref: SAAssets = null
var ai_waypoint := Vector3.ZERO
var has_ai_waypoint := false
var siren_l: MeshInstance3D
var siren_r: MeshInstance3D
var siren_t := 0.0

func setup(assets: SAAssets, p_name: String, color_variant := -1, p_ai_mode := "none") -> bool:
	_assets_ref = assets
	model_name = p_name.to_lower()
	ai_mode = p_ai_mode
	spawn_ms = Time.get_ticks_msec()
	var model := assets.get_car(model_name, color_variant)
	if model.is_empty():
		return false

	var info: Dictionary = model.get("info", {})
	var mods: Dictionary = model.get("mods", {})
	display_name = str(info.get("gameName", model_name.to_upper()))
	mass = clampf(float(info.get("mass", 1450.0)), 800.0, 3200.0)
	max_vel_kmh = float(info.get("maxVelKmh", 185.0))
	max_speed_ms = clampf(float(info.get("maxSpeed", 40.0)), 22.0, 68.0)
	var accel_stat := float(info.get("accel", 24.0))
	engine_power = mass * clampf(accel_stat * 0.38, 6.8, 15.0)
	brake_power = clampf(float(info.get("brake", 24.0)) * 3.2, 48.0, 125.0)
	max_steer = clampf(float(info.get("steerLock", 0.56)), 0.38, 0.74)
	has_nitro = bool(mods.get("nitro", true))
	has_hydraulics = bool(mods.get("hydraulics", true))

	var aabb: AABB = model["aabb"]
	var mi := MeshInstance3D.new()
	mi.mesh = model["mesh"]
	add_child(mi)

	collision_layer = 8
	collision_mask = 1 | 8 | 16
	continuous_cd = true
	add_to_group("vehicle")

	var wheel_list: Array = model["wheels"]
	if wheel_list.is_empty():
		var wx := aabb.size.x * 0.5 - 0.14
		var wz := aabb.size.z * 0.5 * 0.62
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				wheel_list.append({"pos": Vector3(sx * wx, aabb.position.y + 0.36, sz * wz), "front": sz < 0, "left": sx < 0})

	var avg_wheel_y := 0.0
	for wd in wheel_list:
		avg_wheel_y += (wd["pos"] as Vector3).y
	avg_wheel_y /= maxf(1.0, float(wheel_list.size()))

	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, avg_wheel_y + 0.08, aabb.get_center().z)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var box_h := maxf(0.55, aabb.size.y * 0.48)
	bs.size = Vector3(maxf(1.2, aabb.size.x * 0.88), box_h, maxf(2.2, aabb.size.z * 0.92))
	cs.shape = bs
	cs.position = Vector3(aabb.get_center().x, maxf(avg_wheel_y + box_h * 0.5 + 0.08, aabb.position.y + aabb.size.y * 0.55), aabb.get_center().z)
	add_child(cs)
	half_len = aabb.size.z * 0.5

	var traction_slip := clampf(float(info.get("traction", 0.82)) * 3.8, 2.4, 4.4)
	base_traction_slip = traction_slip
	for wd in wheel_list:
		var w := VehicleWheel3D.new()
		var wp: Vector3 = wd["pos"]
		w.position = wp + Vector3(0, 0.18, 0)
		w.wheel_radius = 0.36
		w.wheel_rest_length = 0.22
		w.suspension_travel = 0.32
		w.suspension_stiffness = 62.0
		w.suspension_max_force = mass * 17.0
		w.damping_compression = 3.8
		w.damping_relaxation = 4.8
		w.wheel_friction_slip = traction_slip
		var is_front := bool(wd["front"])
		w.use_as_steering = is_front
		w.use_as_traction = true
		add_child(w)
		if not is_front:
			rear_wheels.append(w)
		if model["wheel_mesh"] != null:
			var wm := MeshInstance3D.new()
			wm.mesh = model["wheel_mesh"]
			if bool(wd["left"]):
				wm.rotation.y = PI
			w.add_child(wm)

	_build_nitro_and_lights(aabb, avg_wheel_y)
	if model_name == "copcarla" or ai_mode == "police":
		_build_police_sirens(aabb)

	contact_monitor = true
	max_contacts_reported = 6
	body_entered.connect(_on_hit)
	return true

func _build_nitro_and_lights(aabb: AABB, wheel_y: float) -> void:
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.1, 0.85, 1.0, 0.88)
	fmat.emission_enabled = true
	fmat.emission = Color(0.0, 0.75, 1.0)
	fmat.emission_energy_multiplier = 3.2
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for sx in [-0.42, 0.42]:
		var fm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.02
		cyl.bottom_radius = 0.09
		cyl.height = 0.65
		cyl.material = fmat
		fm.mesh = cyl
		fm.rotation.x = PI * 0.5
		fm.position = Vector3(sx, wheel_y + 0.12, aabb.position.z + aabb.size.z + 0.32)
		fm.visible = false
		add_child(fm)
		nitro_flames.append(fm)

	# Rear brake lights
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.12, 0.08)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.08, 0.05)
	bmat.emission_energy_multiplier = 2.6
	for sx in [-aabb.size.x * 0.34, aabb.size.x * 0.34]:
		var bl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.26, 0.12, 0.06)
		bm.material = bmat
		bl.mesh = bm
		bl.position = Vector3(sx, wheel_y + 0.48, aabb.position.z + aabb.size.z + 0.01)
		bl.visible = false
		add_child(bl)
		brake_lights.append(bl)

	# Front headlights (auto-on at sunset/night/Vice Neon)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.96, 0.82)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.94, 0.78)
	hmat.emission_energy_multiplier = 2.4
	for sx in [-aabb.size.x * 0.34, aabb.size.x * 0.34]:
		var hl := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(0.24, 0.12, 0.06)
		hbm.material = hmat
		hl.mesh = hbm
		hl.position = Vector3(sx, wheel_y + 0.44, aabb.position.z - 0.01)
		add_child(hl)
		headlights.append(hl)

func _build_police_sirens(aabb: AABB) -> void:
	var top_y := aabb.position.y + aabb.size.y + 0.06
	var mat_l := StandardMaterial3D.new()
	mat_l.albedo_color = Color(1.0, 0.1, 0.1)
	mat_l.emission_enabled = true
	mat_l.emission = Color(1.0, 0.05, 0.05)
	mat_l.emission_energy_multiplier = 2.8
	siren_l = MeshInstance3D.new()
	var bm_l := BoxMesh.new()
	bm_l.size = Vector3(0.28, 0.10, 0.16)
	bm_l.material = mat_l
	siren_l.mesh = bm_l
	siren_l.position = Vector3(-0.22, top_y, 0.0)
	add_child(siren_l)

	var mat_r := StandardMaterial3D.new()
	mat_r.albedo_color = Color(0.1, 0.4, 1.0)
	mat_r.emission_enabled = true
	mat_r.emission = Color(0.05, 0.35, 1.0)
	mat_r.emission_energy_multiplier = 2.8
	siren_r = MeshInstance3D.new()
	var bm_r := BoxMesh.new()
	bm_r.size = Vector3(0.28, 0.10, 0.16)
	bm_r.material = mat_r
	siren_r.mesh = bm_r
	siren_r.position = Vector3(0.22, top_y, 0.0)
	add_child(siren_r)

func _on_hit(body: Node) -> void:
	var flat := Vector3(linear_velocity.x, 0, linear_velocity.z)
	var speed := flat.length()
	if speed < 6.5 or Time.get_ticks_msec() - spawn_ms < 2500:
		return
	if body is SAObject:
		if body.destroy(false, linear_velocity.normalized()):
			linear_velocity *= 0.92
	elif body is PlacedBlock or body is NPC:
		body.destroy(linear_velocity.normalized(), false)

func trigger_hydraulics() -> void:
	if not has_hydraulics or hyd_cd > 0.0:
		return
	hyd_cd = 0.55
	apply_central_impulse(Vector3(0, mass * 4.6, 0))
	apply_torque_impulse(global_transform.basis.x * mass * 1.4)

func _physics_process(delta: float) -> void:
	if hyd_cd > 0.0:
		hyd_cd = maxf(0.0, hyd_cd - delta)
	if linear_velocity.y < -20.0:
		linear_velocity.y = -20.0

	var thr := 0.0
	var steer := 0.0
	var brake_f := 0.0
	nitro_active = false

	if driven:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): thr += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): thr -= 0.65
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): steer += 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): steer -= 1.0
		if Input.is_physical_key_pressed(KEY_SPACE): brake_f = brake_power
		if has_nitro and thr > 0.1 and Input.is_physical_key_pressed(KEY_SHIFT) and nitro_charge > 5.0:
			nitro_active = true
			nitro_charge = maxf(0.0, nitro_charge - 26.0 * delta)
		else:
			nitro_charge = minf(100.0, nitro_charge + 12.0 * delta)
	elif ai_mode != "none":
		var ai_out := _compute_ai_drive(delta)
		thr = ai_out.x
		steer = ai_out.y
		brake_f = ai_out.z

	for fm in nitro_flames:
		fm.visible = nitro_active
		if nitro_active:
			fm.scale = Vector3(1.0, randf_range(0.85, 1.35), 1.0)

	var braking_now := brake_f > 0.5 or thr < -0.1
	for bl in brake_lights:
		bl.visible = driven and braking_now

	# Handbrake drift — VC style: más agresivo, trasero resbala más
	var handbrake := driven and Input.is_physical_key_pressed(KEY_SPACE) and linear_velocity.length() > 4.0
	var target_rear_slip := 0.95 if handbrake else base_traction_slip
	for rw in rear_wheels:
		rw.wheel_friction_slip = lerpf(rw.wheel_friction_slip, target_rear_slip, minf(1.0, delta * 10.0))

	if siren_l != null and siren_r != null:
		siren_t += delta * 9.0
		var on_l := sin(siren_t) > 0.0
		siren_l.visible = on_l
		siren_r.visible = not on_l

	var spd := linear_velocity.length()
	var eff_max_spd := max_speed_ms * (1.4 if nitro_active else 1.0)
	var eff_power := engine_power * (1.9 if nitro_active else 1.0)
	# Steering más rápido a baja velocidad (VC arcade feel), se reduce a alta
	var steer_lim := max_steer / (1.0 + spd * 0.044)
	steering = move_toward(steering, steer * steer_lim, delta * 4.2)
	engine_force = thr * eff_power * (1.0 if spd < eff_max_spd else 0.0)
	brake = (brake_f * 0.28 if handbrake else brake_f) if brake_f > 0.0 else (6.0 if absf(thr) < 0.05 else 0.0)

	# Anti-roll suave — VC tenía coches más floaty
	var up_dot := global_transform.basis.y.dot(Vector3.UP)
	if up_dot > 0.42 and up_dot < 0.99:
		var corr := global_transform.basis.y.cross(Vector3.UP)
		apply_torque(corr * mass * 5.8)

	if global_position.y > -300.0 and global_transform.basis.y.dot(Vector3.UP) > 0.45:
		last_safe_position = global_position
		has_safe_position = true
	if global_position.y < -60.0:
		var recovery := last_safe_position if has_safe_position else Vector3(0, 1.2, 0)
		reset_upright(recovery + Vector3.UP * 0.35)

func _compute_ai_drive(delta: float) -> Vector3:
	var fwd := -global_transform.basis.z
	var right_v := global_transform.basis.x
	var spd := Vector2(linear_velocity.x, linear_velocity.z).length()
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 0.7, 0)
	var q_front := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 11.0, 1 | 4 | 8 | 16, [get_rid()])
	var hit := space.intersect_ray(q_front)

	var thr := 0.52 if ai_mode == "traffic" else 0.82
	var steer := 0.0
	var brk := 0.0

	# Police active pursuit when player has wanted stars, otherwise follow SA roadNodes!
	var scene := get_tree().current_scene
	var player: Node3D = scene.get("player") if scene != null else null
	var wanted: int = int(scene.get("wanted_level")) if (scene != null and scene.get("wanted_level") != null) else 0
	if ai_mode == "police" and wanted > 0 and player != null:
		var to_p := player.global_position - global_position
		to_p.y = 0.0
		var dp := to_p.length()
		if dp > 6.0 and dp < 120.0:
			var nd := to_p.normalized()
			steer = clampf(-right_v.dot(nd) * 1.4, -1.0, 1.0)
			thr = 0.92
		elif dp <= 6.0:
			thr = 0.0
			brk = brake_power * 0.9
	elif _assets_ref != null:
		var rnodes: Array = _assets_ref.port_data.get("roadNodes", [])
		if not rnodes.is_empty():
			if not has_ai_waypoint or Vector2(ai_waypoint.x - global_position.x, ai_waypoint.z - global_position.z).length() < 9.0:
				var best_d := 140.0
				for _k in 8:
					var rn: Array = rnodes[randi() % rnodes.size()]
					var cand := Vector3(float(rn[0]), global_position.y, float(rn[2]))
					var d := global_position.distance_to(cand)
					if d > 18.0 and d < best_d:
						best_d = d
						ai_waypoint = cand
						has_ai_waypoint = true
			if has_ai_waypoint:
				var to_w := ai_waypoint - global_position
				to_w.y = 0.0
				if to_w.length_squared() > 1.0:
					steer = clampf(-right_v.dot(to_w.normalized()) * 1.15, -0.85, 0.85)

	if not hit.is_empty():
		var dist := origin.distance_to(hit["position"] as Vector3)
		if dist < 4.5:
			thr = 0.0
			brk = brake_power * 0.8
			steer = 0.85
		else:
			thr = 0.25
			steer = 0.65

	if spd < 1.2:
		ai_stuck_t += delta
		if ai_stuck_t > 2.2:
			thr = -0.6
			steer = -0.8
			if ai_stuck_t > 3.4:
				ai_stuck_t = 0.0
				has_ai_waypoint = false
	else:
		ai_stuck_t = 0.0

	return Vector3(thr, steer, brk)

func reset_upright(pos: Vector3) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, rotation.y), pos)
