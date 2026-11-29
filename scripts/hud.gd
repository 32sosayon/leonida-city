class_name HUD
extends CanvasLayer
## HUD estilo GTA: dinero, hora, estrellas, vida, velocimetro, aviso y minimapa (camara cenital).

var money_l: Label
var clock_l: Label
var stars_l: Label
var speed_l: Label
var radio_l: Label
var info_l: Label
var hint_l: Label
var big_l: Label
var toast_box: VBoxContainer
var hp_bar: ProgressBar
var armor_bar: ProgressBar
var mini_vp: SubViewport
var mini_cam: Camera3D
var mini_rect: TextureRect
var mini_t := 0.0
var _big_t := 0.0

func _mk_label(size: int, col: Color, outline := 6) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", outline)
	return l

func setup(world3d: World3D) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	money_l = _mk_label(40, Color("#ff9f60"))
	money_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	money_l.position = Vector2(-300, 40)
	money_l.size = Vector2(270, 50)
	money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(money_l)
	clock_l = _mk_label(22, Color("#e0d8ff"))
	clock_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock_l.position = Vector2(-300, 12)
	clock_l.size = Vector2(270, 30)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(clock_l)
	stars_l = _mk_label(34, Color("#ffdf50"))
	stars_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stars_l.position = Vector2(-300, 92)
	stars_l.size = Vector2(270, 44)
	stars_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(stars_l)
	info_l = _mk_label(14, Color(1, 1, 1, 0.75), 4)
	info_l.position = Vector2(12, 8)
	root.add_child(info_l)
	# minimapa
	mini_vp = SubViewport.new()
	mini_vp.size = Vector2i(280, 280)
	mini_vp.world_3d = world3d
	mini_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mini_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(mini_vp)
	mini_cam = Camera3D.new()
	mini_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	mini_cam.size = 210.0
	mini_cam.far = 600.0
	mini_cam.cull_mask = 1
	mini_vp.add_child(mini_cam)
	mini_rect = TextureRect.new()
	mini_rect.texture = mini_vp.get_texture()
	mini_rect.position = Vector2(26, 0)
	mini_rect.size = Vector2(230, 230)
	mini_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_rect.stretch_mode = TextureRect.STRETCH_SCALE
	mini_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	mini_rect.position = Vector2(26, -258)
	root.add_child(mini_rect)
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	frame.position = Vector2(22, -262)
	frame.size = Vector2(238, 238)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color("#ff6090")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", sb)
	root.add_child(frame)
	var arrow := Label.new()
	arrow.text = "▲"
	arrow.add_theme_font_size_override("font_size", 22)
	arrow.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	arrow.position = Vector2(130, -160)
	root.add_child(arrow)
	hp_bar = _bar(Color("#ff3366"))
	hp_bar.position = Vector2(26, -282)
	root.add_child(hp_bar)
	armor_bar = _bar(Color("#38d0ff"))
	armor_bar.position = Vector2(26, -272)
	root.add_child(armor_bar)
	speed_l = _mk_label(70, Color("#ffe8c0"))
	speed_l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_l.position = Vector2(-330, -130)
	speed_l.size = Vector2(300, 85)
	speed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(speed_l)
	radio_l = _mk_label(18, Color("#48e8ff"))
	radio_l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	radio_l.position = Vector2(-330, -52)
	radio_l.size = Vector2(300, 30)
	radio_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(radio_l)
	hint_l = _mk_label(22, Color.WHITE)
	hint_l.set_anchors_preset(Control.PRESET_CENTER)
	hint_l.position = Vector2(-200, 120)
	hint_l.size = Vector2(400, 36)
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint_l)
	big_l = _mk_label(96, Color.WHITE, 10)
	big_l.set_anchors_preset(Control.PRESET_CENTER)
	big_l.position = Vector2(-500, -80)
	big_l.size = Vector2(1000, 120)
	big_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_l.modulate.a = 0.0
	root.add_child(big_l)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.position = Vector2(-360, 150)
	toast_box.size = Vector2(330, 200)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	var cross := Label.new()
	cross.name = "cross"
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 30)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-8, -20)
	cross.visible = false
	root.add_child(cross)

func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.size = Vector2(230, 8)
	b.max_value = 100.0
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	b.add_theme_stylebox_override("fill", fg)
	b.add_theme_stylebox_override("background", bg)
	return b

func toast(msg: String, col := Color("#ff4fa3")) -> void:
	var l := _mk_label(16, Color.WHITE, 4)
	l.text = "  " + msg
	l.add_theme_color_override("font_color", col.lightened(0.4))
	toast_box.add_child(l)
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func big(msg: String, col: Color) -> void:
	big_l.text = msg
	big_l.add_theme_color_override("font_color", col)
	big_l.modulate.a = 1.0
	_big_t = 2.8

func show_cross(v: bool) -> void:
	var c := get_node_or_null("Control/cross")
	if c == null:
		for ch in get_children():
			if ch is Control and ch.has_node("cross"):
				ch.get_node("cross").visible = v

func update(dt: float, s: Dictionary) -> void:
	money_l.text = "$%d" % int(s["money"])
	clock_l.text = str(s["clock"])
	stars_l.text = "★".repeat(int(s["wanted"])) + "☆".repeat(5 - int(s["wanted"]))
	hp_bar.value = s["hp"]
	armor_bar.value = s["armor"]
	info_l.text = str(s["info"])
	hint_l.text = str(s["hint"])
	speed_l.visible = s["in_car"]
	radio_l.visible = s["in_car"]
	if s["in_car"]:
		speed_l.text = "%d" % int(s["kmh"])
		radio_l.text = "♪ " + str(s["radio"])
	show_cross(bool(s["aiming"]))
	if _big_t > 0.0:
		_big_t -= dt
		if _big_t < 0.6:
			big_l.modulate.a = maxf(0.0, _big_t / 0.6)
	# minimapa: actualizar ~4 veces por segundo
	mini_t -= dt
	if mini_t <= 0.0:
		mini_t = 0.25
		var p: Vector3 = s["pos"]
		mini_cam.global_position = Vector3(p.x, p.y + 220.0, p.z)
		mini_cam.global_rotation = Vector3(-PI / 2.0, float(s["yaw"]), 0.0)
		mini_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
