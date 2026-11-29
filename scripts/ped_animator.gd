class_name PedAnimator
extends RefCounted
## Animates the 13-bone Skeleton3D of real GTA San Andreas peds (SkinPLG 0x0116):
## [0:Pelvis, 1:Spine, 2:Head, 3:L_UA, 4:L_FA, 5:R_UA, 6:R_FA, 7:L_Th, 8:L_Ca, 9:L_Ft, 10:R_Th, 11:R_Ca, 12:R_Ft]
## Upgraded: Natural relaxed shoulder drop (no A-pose), Skate 3 push/grab/grind, Parkour vault/roll, Melee slash.

var skel: Skeleton3D
var side_sign := 1.0
var base_pelvis_y := 0.93
var phase := 0.0
var punch_timer := 0.0
var punch_side := 1.0
var recoil := 0.0
var roll_timer := 0.0
var head_yaw := 0.0
var head_pitch := 0.0
var _cur_rot: Array[Vector3] = []
var _cur_pelvis_y := 0.93

func _init(p_skel: Skeleton3D, p_side_sign := 1.0, p_base_pelvis_y := 0.93) -> void:
	skel = p_skel
	side_sign = p_side_sign
	base_pelvis_y = p_base_pelvis_y
	_cur_pelvis_y = p_base_pelvis_y
	phase = randf() * TAU
	for i in 13:
		_cur_rot.append(Vector3.ZERO)
	if skel != null and skel.get_bone_count() >= 13:
		_apply_immediate()

func trigger_punch() -> void:
	punch_timer = 0.28
	punch_side *= -1.0

func trigger_recoil() -> void:
	recoil = 1.0

func trigger_roll() -> void:
	roll_timer = 0.42

func _apply_immediate() -> void:
	if skel == null or skel.get_bone_count() < 13:
		return
	for i in 13:
		skel.set_bone_pose_rotation(i, Quaternion.from_euler(_cur_rot[i]))

func update(dt: float, state: Dictionary) -> void:
	if skel == null or skel.get_bone_count() < 13:
		return
	var s := side_sign
	var spd := float(state.get("speed", 0.0))
	var sprint := bool(state.get("sprint", false))
	var grounded := bool(state.get("grounded", true))
	var aiming := bool(state.get("aiming", false))
	var holding_gun := bool(state.get("holding_gun", false))
	var crouching := bool(state.get("crouching", false))
	var sliding := bool(state.get("sliding", false))
	var skating := bool(state.get("skating", false))
	var grinding := bool(state.get("grinding", false))
	var grab_trick := str(state.get("grab_trick", ""))
	var fleeing := bool(state.get("fleeing", false))
	var chatting := bool(state.get("chatting", false))
	var bailing := bool(state.get("bailing", false))
	var dead_pose := bool(state.get("dead", false))
	var turn_rate := float(state.get("turn_rate", 0.0))
	var target_head_yaw := clampf(float(state.get("head_yaw", 0.0)), -0.85, 0.85)
	var target_head_pitch := clampf(float(state.get("head_pitch", 0.0)), -0.45, 0.45)

	var is_moving := spd > 0.35
	var rate := 13.5 if sprint else (8.8 if is_moving else 2.1)
	phase += dt * rate
	if punch_timer > 0.0:
		punch_timer = maxf(0.0, punch_timer - dt)
	if recoil > 0.0:
		recoil = maxf(0.0, recoil - dt * 7.5)
	if roll_timer > 0.0:
		roll_timer = maxf(0.0, roll_timer - dt)

	var pel_y := base_pelvis_y
	var pel_x := 0.0
	var spine := Vector3.ZERO
	var head := Vector3(target_head_pitch, target_head_yaw, 0.0)
	# Natural arm drop toward hips (eliminates stiff A-pose)
	var drop_z := 0.16
	var l_ua := Vector3(0.04, 0.0, drop_z * s)
	var l_fa := Vector3(0.16, 0.0, 0.0)
	var r_ua := Vector3(0.04, 0.0, -drop_z * s)
	var r_fa := Vector3(0.16, 0.0, 0.0)
	var l_th := Vector3.ZERO
	var l_ca := Vector3.ZERO
	var r_th := Vector3.ZERO
	var r_ca := Vector3.ZERO

	if dead_pose:
		pel_y = 0.22
		pel_x = -1.48
		spine = Vector3(0.12, 0.08, 0.0)
		l_ua = Vector3(-0.35, 0.0, -0.35 * s)
		r_ua = Vector3(-0.25, 0.0, 0.42 * s)
		l_th = Vector3(0.15, 0.0, 0.12)
		r_th = Vector3(-0.1, 0.0, -0.14)
	elif roll_timer > 0.0:
		var u := 1.0 - (roll_timer / 0.42)
		pel_y = base_pelvis_y - 0.38
		pel_x = u * TAU
		spine = Vector3(0.55, 0.0, 0.0)
		l_th.x = 1.0; l_ca.x = -1.25
		r_th.x = 1.0; r_ca.x = -1.25
		l_ua = Vector3(-0.85, 0.0, 0.1 * s)
		r_ua = Vector3(-0.85, 0.0, -0.1 * s)
	elif bailing:
		var w := sin(phase * 2.5)
		pel_y = base_pelvis_y - 0.36
		pel_x = 0.88 + w * 0.35
		spine = Vector3(0.35, w * 0.4, w * 0.3)
		l_ua = Vector3(-0.9 + w * 0.5, 0.0, -0.4 * s)
		r_ua = Vector3(-0.9 - w * 0.5, 0.0, 0.4 * s)
		l_th = Vector3(0.5 - w * 0.4, 0.0, 0.0)
		r_th = Vector3(-0.4 + w * 0.4, 0.0, 0.0)
	elif skating:
		var air := not grounded and not grinding
		pel_y = base_pelvis_y - (0.22 if crouching else (0.04 if air else 0.08))
		spine.y = 0.68 if grinding else 0.54
		spine.x = 0.24 if crouching else (0.10 if air else 0.07)
		spine.z = clampf(turn_rate * 0.08, -0.22, 0.22)
		l_th.x = 0.55 if crouching else (0.45 if air else 0.32)
		l_ca.x = -0.68 if crouching else (-0.55 if air else -0.38)
		r_th.x = 0.48 if crouching else (0.40 if air else 0.28)
		r_ca.x = -0.60 if crouching else (-0.50 if air else -0.34)
		# Kick-push leg motion when accelerating on flat ground
		if grounded and not grinding and not crouching and sprint:
			var push := sin(phase * 0.9)
			if push > 0.0:
				r_th.x = -push * 0.55
				r_ca.x = -push * 0.45
		if grab_trick == "CHRIST AIR":
			spine.x = -0.28
			l_ua = Vector3(0.0, 0.0, -0.55 * s)
			r_ua = Vector3(0.0, 0.0, 0.55 * s)
			l_th.x = 0.15; r_th.x = -0.15
		elif grab_trick != "":
			spine.x = 0.42
			r_ua = Vector3(-0.95, 0.0, -0.15 * s)
			r_fa.x = 0.45
			l_ua = Vector3(0.35, 0.0, -0.25 * s)
		elif grinding or air:
			var sway := sin(phase * 1.8) * 0.22
			l_ua = Vector3(-0.35, 0.0, (-0.22 + sway) * s)
			r_ua = Vector3(-0.35, 0.0, (0.22 + sway) * s)
			l_fa.x = 0.35; r_fa.x = 0.35
		else:
			l_ua = Vector3(-0.32 if crouching else -0.10, 0.0, (drop_z - 0.12) * s)
			r_ua = Vector3(0.22 if crouching else 0.10, 0.0, -(drop_z - 0.12) * s)
			l_fa.x = 0.32; r_fa.x = 0.32
	elif not grounded:
		l_th.x = 0.52; l_ca.x = -0.78
		r_th.x = 0.22; r_ca.x = -0.48
		l_ua = Vector3(-0.55, 0.0, 0.06 * s)
		r_ua = Vector3(-0.55, 0.0, -0.06 * s)
		spine.x = -0.08
	elif sliding:
		pel_y = base_pelvis_y - 0.34
		spine.x = -0.32
		l_th.x = -0.58; l_ca.x = -0.12
		r_th.x = 0.52; r_ca.x = -0.88
		l_ua = Vector3(0.45, 0.0, 0.15 * s)
		r_ua = Vector3(-0.52, 0.0, -0.15 * s)
	elif crouching:
		var cr := sin(phase * 0.9) * 0.025
		pel_y = base_pelvis_y - 0.32 + cr
		spine.x = 0.20
		l_th.x = 0.82; r_th.x = 0.82
		l_ca.x = -0.95; r_ca.x = -0.95
		l_ua = Vector3(-0.48, 0.0, (drop_z - 0.18) * s)
		r_ua = Vector3(-0.48, 0.0, -(drop_z - 0.18) * s)
		l_fa.x = 0.58; r_fa.x = 0.58
	elif fleeing and is_moving:
		var sin_p := sin(phase)
		var cos_p := cos(phase)
		pel_y = base_pelvis_y + absf(sin_p) * 0.09
		l_th.x = -sin_p * 0.95; r_th.x = sin_p * 0.95
		l_ca.x = -maxf(0.0, -cos_p) * 1.1; r_ca.x = -maxf(0.0, cos_p) * 1.1
		spine.x = 0.22
		l_ua = Vector3(-2.1 + sin_p * 0.3, 0.0, 0.1 * s)
		r_ua = Vector3(-2.1 - sin_p * 0.3, 0.0, -0.1 * s)
		l_fa.x = 0.45; r_fa.x = 0.45
	elif chatting and not is_moving:
		var g1 := sin(phase * 1.4)
		var g2 := cos(phase * 0.9)
		spine.x = g2 * 0.04
		head.x += g1 * 0.07
		r_ua = Vector3(-0.52 - g1 * 0.28, 0.0, -0.15 * s)
		r_fa.x = 0.65 - g2 * 0.2
		l_ua = Vector3(-0.22 + g2 * 0.16, 0.0, (drop_z + 0.06) * s)
		l_fa.x = 0.42
	elif is_moving:
		var amp := 0.88 if sprint else 0.56
		var sin_p := sin(phase)
		var cos_p := cos(phase)
		pel_y = base_pelvis_y + absf(sin_p) * (0.08 if sprint else 0.042)
		l_th.x = -sin_p * amp
		r_th.x = sin_p * amp
		l_ca.x = -maxf(0.0, -cos_p) * (0.98 if sprint else 0.62)
		r_ca.x = -maxf(0.0, cos_p) * (0.98 if sprint else 0.62)
		spine.x = 0.18 if sprint else 0.07
		spine.y = sin_p * (0.15 if sprint else 0.08)
		spine.z = clampf(turn_rate * 0.07, -0.15, 0.15)
		var arm_amp := 0.82 if sprint else 0.48
		l_ua = Vector3(sin_p * arm_amp, 0.0, drop_z * s)
		r_ua = Vector3(-sin_p * arm_amp, 0.0, -drop_z * s)
		l_fa.x = 0.82 if sprint else (0.30 + maxf(0.0, sin_p) * 0.26)
		r_fa.x = 0.82 if sprint else (0.30 + maxf(0.0, -sin_p) * 0.26)
	else:
		# Natural relaxed idle (arms resting cleanly at sides)
		var breath := sin(phase)
		spine.x = breath * 0.025
		head.x -= breath * 0.02
		l_ua = Vector3(0.05 - breath * 0.03, 0.0, (drop_z + breath * 0.02) * s)
		r_ua = Vector3(0.05 + breath * 0.03, 0.0, -(drop_z + breath * 0.02) * s)
		l_fa.x = 0.18
		r_fa.x = 0.18

	# Holding gun ready pose / Aiming / Firing recoil
	if not dead_pose and not skating and not bailing and roll_timer <= 0.0:
		if aiming or (holding_gun and recoil > 0.05):
			spine.y = 0.22
			spine.x = 0.10
			r_ua = Vector3(-1.42 - recoil * 0.26, 0.0, -0.18 * s)
			r_fa.x = 0.14
			l_ua = Vector3(-1.12 - recoil * 0.12, 0.25 * s, 0.14 * s)
			l_fa.x = 0.38
		elif holding_gun and not sprint:
			# Low-ready tactical gun carry pose
			r_ua = Vector3(-0.55, 0.0, -0.12 * s)
			r_fa.x = 0.65
		elif punch_timer > 0.0:
			var p := sin((punch_timer / 0.28) * PI)
			if punch_side > 0.0:
				r_ua = Vector3(-1.68 * p, 0.0, -0.22 * s)
				r_fa.x = 0.22 * (1.0 - p)
				spine.y = -0.45 * p
				l_ua.x = -0.35 * p
			else:
				l_ua = Vector3(-1.68 * p, 0.0, 0.22 * s)
				l_fa.x = 0.22 * (1.0 - p)
				spine.y = 0.45 * p
				r_ua.x = -0.35 * p
			spine.x = 0.18 * p

	var targets: Array[Vector3] = [
		Vector3(pel_x, 0.0, 0.0), # 0: Pelvis
		spine,                    # 1: Spine
		head,                     # 2: Head
		l_ua,                     # 3: L_UA
		l_fa,                     # 4: L_FA
		r_ua,                     # 5: R_UA
		r_fa,                     # 6: R_FA
		l_th,                     # 7: L_Th
		l_ca,                     # 8: L_Ca
		Vector3.ZERO,             # 9: L_Ft
		r_th,                     # 10: R_Th
		r_ca,                     # 11: R_Ca
		Vector3.ZERO              # 12: R_Ft
	]
	var blend := minf(1.0, dt * 16.0)
	_cur_pelvis_y = lerpf(_cur_pelvis_y, pel_y, blend)
	var rest0 := skel.get_bone_rest(0).origin
	skel.set_bone_pose_position(0, Vector3(rest0.x, _cur_pelvis_y, rest0.z))
	for i in 13:
		_cur_rot[i] = _cur_rot[i].lerp(targets[i], blend)
		skel.set_bone_pose_rotation(i, Quaternion.from_euler(_cur_rot[i]))
