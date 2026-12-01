class_name NPC
extends CharacterBody3D
## GTA San Andreas NPC / Ped using real 3D Skinned Models (SkinPLG 0x0116) + PedAnimator +
## All 5 Gangs_All factions (Grove, Ballas, Vagos, Aztecas, Triads) + Police + Civilians +
## Sidewalk pedNodes pathing + Live Gang Wars + Clean Knockdown Death + Distance LOD Throttling.

const FACTION_MODELS := {
	"grove":   ["fam1", "fam2", "fam3"],
	"ballas":  ["ballas1", "ballas2", "ballas3"],
	"vagos":   ["lsv1", "lsv2", "lsv3"],
	"aztecas": ["vla1", "vla2", "vla3"],
	"triads":  ["triada", "triadb"],
	"police":  ["lapd1", "sfpd1", "csher"],
	"civ":     ["bmyri", "omyst", "wmybmx", "bfyri", "hfyst", "bmydj", "wmyst", "hmyst", "bmycr", "sbmyst"]
}

const FACTION_COLOR := {
	"grove":   Color(0.18, 0.80, 0.28),
	"ballas":  Color(0.70, 0.18, 0.88),
	"vagos":   Color(0.96, 0.82, 0.14),
	"aztecas": Color(0.14, 0.84, 0.90),
	"triads":  Color(0.92, 0.24, 0.22),
	"police":  Color(0.20, 0.50, 0.98),
	"civ":     Color(0.88, 0.88, 0.90)
}

var assets: SAAssets
var faction := "civ"
var model_name := "bmyri"
var health := 100.0
var money := 45
var fear := 0.5
var temper := 0.35
var lawfulness := 0.5
var has_gun := false
var weapon_name := ""

var state := "stroll"    # "stroll", "chat", "flee", "attack", "follow"
var state_t := 4.0
var target_node: Node3D = null
var emergency_goal := Vector3.ZERO
var emergency_response := false
var follow_leader: Node3D = null
var waypoint := Vector3.ZERO
var has_waypoint := false
var dir := Vector3.FORWARD
var speed := 2.1
var cur_speed := 0.0
var turn_rate := 0.0
var fire_cd := 0.0
var _scan_t := 0.6
var grudge := false   # memoria: este civil recuerda que el jugador le hizo daño
var dead := false
var _tick_mod := 0

var body_root: Node3D
var animator: PedAnimator
var gun_attach: BoneAttachment3D
var gun_node: MeshInstance3D
var tag_mesh: MeshInstance3D
var colors: Array[Color] = [Color(0.7, 0.5, 0.35), Color(0.2, 0.6, 0.3), Color(0.2, 0.25, 0.45)]

func setup(p_assets: SAAssets, p_faction := "", p_profile: Dictionary = {}) -> void:
	assets = p_assets
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if p_faction != "" and FACTION_MODELS.has(p_faction):
		faction = p_faction
	else:
		var roll := rng.randf()
		if roll < 0.22: faction = "grove"
		elif roll < 0.35: faction = "ballas"
		elif roll < 0.44: faction = "vagos"
		elif roll < 0.50: faction = "aztecas"
		elif roll < 0.55: faction = "triads"
		elif roll < 0.65: faction = "police"
		else: faction = "civ"

	var mlist: Array = FACTION_MODELS.get(faction, FACTION_MODELS["civ"])
	model_name = str(mlist[rng.randi() % mlist.size()])

	health = float(p_profile.get("health", 100))
	money = int(p_profile.get("money", rng.randi_range(25, 180)))
	if faction in ["grove", "ballas", "vagos", "aztecas", "triads"]:
		fear = 0.22; temper = 0.85; lawfulness = 0.20
		has_gun = true
		weapon_name = "micro_uzi" if rng.randf() < 0.5 else "colt45"
	elif faction == "police":
		fear = 0.12; temper = 0.68; lawfulness = 0.95
		has_gun = true
		weapon_name = "colt45"
	else:
		fear = rng.randf_range(0.55, 0.90)
		temper = rng.randf_range(0.10, 0.35)
		lawfulness = rng.randf_range(0.50, 0.85)
		has_gun = false

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1 | 4 | 8 | 16 | 32
	floor_snap_length = 0.72
	floor_max_angle = deg_to_rad(52.0)
	safe_margin = 0.025
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)
	add_to_group("npc")

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_tick_mod = rng.randi() % 2
	speed = rng.randf_range(1.65, 2.55)
	colors[1] = FACTION_COLOR.get(faction, Color(0.5, 0.5, 0.5))

	body_root = Node3D.new()
	add_child(body_root)

	var height_scale := rng.randf_range(0.95, 1.06)
	var build_scale := rng.randf_range(0.95, 1.05)
	var tone := rng.randf_range(0.92, 1.05)
	var tint := Color(tone, tone * 0.99, tone * 0.98, 1.0)

	var skel_ref: Skeleton3D = null
	var built := assets.create_skinned_ped(model_name, tint) if assets != null else {}
	if not built.is_empty():
		var ped_node: Node3D = built["root"]
		ped_node.scale = Vector3(build_scale, height_scale, build_scale)
		body_root.add_child(ped_node)
		skel_ref = built.get("skeleton", null)
		if skel_ref != null:
			animator = PedAnimator.new(skel_ref, float(built.get("side_sign", 1.0)), float(built.get("base_pelvis_y", 0.93)))
	else:
		_build_fallback_mesh()

	if has_gun and assets != null and weapon_name != "":
		var wm := assets.get_weapon_mesh(weapon_name)
		if wm != null:
			gun_node = MeshInstance3D.new()
			gun_node.mesh = wm
			gun_node.scale = Vector3(0.68, 0.68, 0.68)
			gun_node.rotation = Vector3(0.0, PI * 0.5, 0.0)
			gun_node.visible = false
			if skel_ref != null:
				gun_attach = BoneAttachment3D.new()
				gun_attach.bone_name = "b_6"
				skel_ref.add_child(gun_attach)
				gun_node.position = Vector3(0.02, -0.22, -0.06)
				gun_attach.add_child(gun_node)
			else:
				gun_node.position = Vector3(0.28, 1.15, -0.32)
				body_root.add_child(gun_node)

	if faction != "civ":
		tag_mesh = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.02
		cyl.height = 0.14
		var tmat := StandardMaterial3D.new()
		var fcol: Color = FACTION_COLOR.get(faction, Color.WHITE)
		tmat.albedo_color = fcol
		tmat.emission_enabled = true
		tmat.emission = fcol
		tmat.emission_energy_multiplier = 1.3
		cyl.material = tmat
		tag_mesh.mesh = cyl
		tag_mesh.position = Vector3(0, 2.08 * height_scale, 0)
		body_root.add_child(tag_mesh)

	if rng.randf() < 0.22:
		state = "chat"
		state_t = rng.randf_range(3.0, 6.5)
	else:
		_pick_dir()

func _build_fallback_mesh() -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.46, 1.65, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colors[1]
	b.material = mat
	m.mesh = b
	m.position.y = 0.85
	body_root.add_child(m)

func _pick_dir() -> void:
	has_waypoint = false
	if assets != null:
		var ped_nodes: Array = assets.port_data.get("pedNodes", [])
		if not ped_nodes.is_empty() and randf() < 0.65:
			var best_wp := Vector3.ZERO
			var best_d := 48.0
			for _k in 6:
				var pn: Array = ped_nodes[randi() % ped_nodes.size()]
				var cand := Vector3(float(pn[0]), global_position.y, float(pn[2]))
				var d := global_position.distance_to(cand)
				if d > 5.0 and d < best_d:
					best_d = d
					best_wp = cand
					has_waypoint = true
			if has_waypoint:
				waypoint = best_wp
				var to_w := waypoint - global_position
				to_w.y = 0.0
				if to_w.length_squared() > 0.1:
					dir = to_w.normalized()
					state = "stroll"
					state_t = randf_range(5.0, 10.0)
					return
	var a := randf() * TAU
	dir = Vector3(sin(a), 0, cos(a))
	state = "stroll"
	state_t = randf_range(3.5, 7.5)

func _is_rival(other_faction: String) -> bool:
	if faction == "grove":
		return other_faction in ["ballas", "vagos"]
	if faction == "ballas":
		return other_faction in ["grove", "vagos", "aztecas"]
	if faction == "vagos":
		return other_faction in ["grove", "ballas", "aztecas"]
	if faction == "aztecas":
		return other_faction in ["ballas", "vagos"]
	return false

func recruit_follow(leader: Node3D) -> void:
	follow_leader = leader
	state = "follow"
	state_t = 999.0
	has_gun = true
	if gun_node: gun_node.visible = true

func react_to_invasion(origin: Vector3) -> void:
	if dead or state == "follow":
		return
	if faction == "civ":
		state = "flee"
		state_t = 12.0
		dir = (global_position - origin).normalized()
		dir.y = 0.0
		return
	for threat in get_tree().get_nodes_in_group("sandbox_creature"):
		if is_instance_valid(threat) and threat.get("team") == "hostile":
			if faction == "police" or faction in ["grove", "ballas", "vagos", "aztecas"]:
				state = "attack"
				target_node = threat
				state_t = 18.0
				if gun_node: gun_node.visible = true
			return

func respond_to_disaster(goal: Vector3) -> void:
	if dead or state == "follow":
		return
	if faction == "civ":
		state = "flee"
		state_t = 16.0
		dir = (global_position - goal).normalized()
		dir.y = 0.0
		return
	if faction in ["police", "grove", "aztecas"]:
		emergency_goal = goal
		emergency_response = true
		state = "respond"
		state_t = 240.0
		target_node = null
		if gun_node:
			gun_node.visible = faction == "police"

func notify_gunshot(shot_pos: Vector3, shooter: Node3D) -> void:
	if dead or global_position.distance_to(shot_pos) > 36.0:
		return
	if state == "follow" and shooter == follow_leader:
		return
	if faction == "police" or (faction in ["ballas", "vagos"] and randf() < temper):
		state = "attack"
		target_node = shooter
		state_t = 12.0
		if gun_node: gun_node.visible = true
	elif randf() < fear:
		state = "flee"
		state_t = 7.0
		var away := (global_position - shot_pos)
		away.y = 0.0
		if away.length_squared() > 0.01:
			dir = away.normalized()

func take_damage(amount: float, impulse := Vector3.ZERO, from_player := true) -> void:
	if dead:
		return
	health -= amount
	if health <= 0.0:
		destroy(impulse, false)
		return
	if from_player and faction == "civ":
		grudge = true
	var scene := get_tree().current_scene
	if has_gun and (faction != "grove" or from_player) and randf() < temper:
		state = "attack"
		if from_player and scene != null:
			target_node = scene.get("player")
		state_t = 14.0
		if gun_node: gun_node.visible = true
	else:
		state = "flee"
		state_t = 8.0
		if impulse.length_squared() > 0.01:
			dir = Vector3(impulse.x, 0, impulse.z).normalized()

func _physics_process(delta: float) -> void:
	if dead:
		if animator != null:
			animator.update(delta, {"dead": true, "speed": 0.0})
		return
	var scene := get_tree().current_scene
	var player: Node3D = scene.get("player") if scene != null else null
	var dist_to_player := global_position.distance_to(player.global_position) if player != null else 0.0
	# Distance LOD: throttle distant NPCs to reduce physics cost
	var frames := Engine.get_physics_frames()
	if dist_to_player > 60.0 and (frames % 4) != _tick_mod:
		return
	elif dist_to_player > 30.0 and (frames % 2) != _tick_mod:
		return

	var wanted: int = int(scene.get("wanted_level")) if (scene != null and scene.get("wanted_level") != null) else 0

	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.75 if dist_to_player < 40.0 else 2.5
		for threat in get_tree().get_nodes_in_group("sandbox_creature"):
			if emergency_response:
				break
			if not is_instance_valid(threat) or threat.get("team") != "hostile":
				continue
			var threat_distance: float = global_position.distance_to(threat.global_position)
			if threat_distance > 28.0 or state == "follow":
				continue
			if faction == "civ":
				state = "flee"
				state_t = maxf(state_t, 8.0)
				dir = (global_position - threat.global_position).normalized()
				dir.y = 0.0
				break
			if has_gun:
				state = "attack"
				target_node = threat
				state_t = maxf(state_t, 10.0)
				if gun_node: gun_node.visible = true
				break
		# Vehicle dodge check: jump/flee away if a fast car approaches!
		for v in get_tree().get_nodes_in_group("vehicle"):
			if v is Car and dist_to_player < 50.0:
				var cv: Car = v as Car
				if cv.linear_velocity.length() > 6.0:
					var to_me: Vector3 = global_position - cv.global_position
					if to_me.length() < 6.5 and to_me.normalized().dot(cv.linear_velocity.normalized()) > 0.45:
						var side: Vector3 = Vector3(-cv.linear_velocity.z, 0.0, cv.linear_velocity.x).normalized()
						dir = side if randf() < 0.5 else -side
						if is_on_floor():
							velocity.y = 5.4
						if state != "follow":
							state = "flee"
							state_t = 4.0
						break
		if grudge and player != null and not emergency_response and state != "flee" and state != "follow" and dist_to_player < 14.0:
			state = "flee"
			state_t = 6.0
			dir = (global_position - player.global_position)
			dir.y = 0.0
			dir = dir.normalized() if dir.length_squared() > 0.01 else dir
		if player != null and not emergency_response and state != "attack" and state != "flee":
			if faction == "police" and wanted > 0 and dist_to_player < 42.0:
				state = "attack"
				target_node = player
				state_t = 12.0
				if gun_node: gun_node.visible = true
			elif faction in ["ballas", "vagos"] and dist_to_player < 18.0 and randf() < 0.22:
				state = "attack"
				target_node = player
				state_t = 10.0
				if gun_node: gun_node.visible = true
			elif has_gun and (state == "follow" or randf() < 0.16):
				for other in get_tree().get_nodes_in_group("npc"):
					if other is NPC and other != self and not other.dead and _is_rival(other.faction):
						if global_position.distance_to(other.global_position) < 22.0:
							state = "attack"
							target_node = other
							state_t = 10.0
							if gun_node: gun_node.visible = true
							break

	if state != "follow" and state != "respond":
		state_t -= delta
		if state_t <= 0.0:
			if follow_leader != null and is_instance_valid(follow_leader):
				state = "follow"
				state_t = 999.0
			else:
				if gun_node: gun_node.visible = false
				target_node = null
				_pick_dir()

	var target_spd := 0.0
	var is_sprint := false
	var is_aiming := false
	var head_yaw := 0.0
	var head_pitch := 0.0

	if player != null and dist_to_player < 9.5 and dist_to_player > 0.2:
		var to_p := player.global_position - global_position
		var world_yaw := atan2(-to_p.x, -to_p.z)
		head_yaw = wrapf(world_yaw - body_root.rotation.y, -PI, PI)
		head_pitch = clampf(to_p.y * 0.12, -0.35, 0.35)

	if state == "chat":
		target_spd = 0.0
	elif state == "respond" and emergency_response:
		var to_goal := emergency_goal - global_position
		var flat_goal := Vector3(to_goal.x, 0.0, to_goal.z)
		if flat_goal.length() > 2.5:
			dir = flat_goal.normalized()
			target_spd = speed * 2.25
			is_sprint = true
		else:
			target_spd = 0.0
	elif state == "follow":
		if follow_leader == null or not is_instance_valid(follow_leader):
			state = "stroll"
			_pick_dir()
		else:
			var to_l := follow_leader.global_position - global_position
			var dl := Vector2(to_l.x, to_l.z).length()
			if dl > 0.2:
				dir = Vector3(to_l.x, 0, to_l.z).normalized()
			if dl > 7.5:
				target_spd = speed * 2.65
				is_sprint = true
			elif dl > 3.6:
				target_spd = speed * 1.45
			else:
				target_spd = 0.0
	elif state == "flee":
		target_spd = speed * 2.45
		is_sprint = true
	elif state == "attack":
		if target_node == null or not is_instance_valid(target_node) or (target_node is NPC and target_node.dead):
			target_node = null
			if gun_node: gun_node.visible = false
			_pick_dir()
		else:
			var to_t := target_node.global_position - global_position
			var dist_t := Vector2(to_t.x, to_t.z).length()
			if dist_t > 0.2:
				dir = Vector3(to_t.x, 0, to_t.z).normalized()
			if dist_t > 12.0:
				target_spd = speed * 1.9
				is_sprint = true
			else:
				target_spd = 0.0
				is_aiming = true
				fire_cd -= delta
				if fire_cd <= 0.0:
					fire_cd = randf_range(0.75, 1.45)
					if animator: animator.trigger_recoil()
					if target_node is NPC:
						target_node.take_damage(18.0, dir, false)
					elif target_node.is_in_group("sandbox_creature") and target_node.has_method("take_damage"):
						target_node.take_damage(18.0, dir, false)
					elif scene != null and scene.has_method("on_npc_fire"):
						scene.on_npc_fire(self, target_node)
	else:
		if has_waypoint and global_position.distance_to(waypoint) < 2.2:
			_pick_dir()
		target_spd = speed

	cur_speed = move_toward(cur_speed, target_spd, delta * (13.0 if target_spd > cur_speed else 17.0))
	var separation := Vector3.ZERO
	for other in get_tree().get_nodes_in_group("npc"):
		if other == self or not other is NPC or other.dead:
			continue
		var away: Vector3 = global_position - other.global_position
		away.y = 0.0
		var d2 := away.length_squared()
		if d2 > 0.001 and d2 < 2.25:
			separation += away.normalized() * (1.5 - sqrt(d2))
	var move_dir := dir
	if separation.length_squared() > 0.001:
		move_dir = (dir + separation.normalized() * 0.8).normalized()
	velocity.x = move_dir.x * cur_speed
	velocity.z = move_dir.z * cur_speed
	if not is_on_floor():
		velocity.y = maxf(velocity.y - 24.0 * delta, -22.0)
	else:
		velocity.y = 0.0
	move_and_slide()

	if get_slide_collision_count() > 0 and is_on_wall():
		# Smoothly steer away from wall instead of getting stuck
		dir = dir.rotated(Vector3.UP, randf_range(1.2, 2.4))
		has_waypoint = false

	if dir.length_squared() > 0.01:
		var target_yaw := atan2(-dir.x, -dir.z)
		var prev_yaw := body_root.rotation.y
		body_root.rotation.y = lerp_angle(prev_yaw, target_yaw, minf(1.0, delta * 9.0))
		turn_rate = wrapf(body_root.rotation.y - prev_yaw, -PI, PI) / maxf(0.001, delta)

	if animator != null:
		animator.update(delta, {
			"speed": cur_speed,
			"sprint": is_sprint,
			"grounded": is_on_floor(),
			"aiming": is_aiming,
			"holding_gun": has_gun and state == "attack",
			"fleeing": state == "flee",
			"chatting": state == "chat",
			"turn_rate": turn_rate,
			"head_yaw": head_yaw,
			"head_pitch": head_pitch
		})

	if global_position.y < -20.0:
		queue_free()

func destroy(impulse := Vector3.ZERO, shatter := false) -> void:
	if dead:
		return
	dead = true
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("on_npc_killed"):
		scene.on_npc_killed(self, money)
	if not shatter and animator != null:
		# Clean GTA knockdown death + despawn after 4.5s
		if gun_node: gun_node.visible = false
		if tag_mesh: tag_mesh.visible = false
		(get_child(0) as CollisionShape3D).set_deferred("disabled", true)
		get_tree().create_timer(4.5).timeout.connect(queue_free)
		return
	for i in 8:
		var rb := RigidBody3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := randf_range(0.14, 0.24)
		bm.size = Vector3(s, s, s)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colors[i % 3]
		bm.material = mat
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
		rb.global_position = global_position + Vector3(randf_range(-0.2, 0.2), randf_range(0.3, 1.6), randf_range(-0.2, 0.2))
		rb.linear_velocity = impulse * randf_range(2.5, 6.5) + Vector3(randf_range(-2, 2), randf_range(1.5, 4.5), randf_range(-2, 2))
		get_tree().create_timer(randf_range(3.5, 5.5)).timeout.connect(rb.queue_free)
	queue_free()
