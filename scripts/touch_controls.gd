class_name TouchControls
extends CanvasLayer
## Controles tactiles: joystick izquierdo analogico (acciones coast_*), arrastre derecho (camara), botones.
## Adaptado de bahia_omega/touch_controls.gd.

signal look(rel: Vector2)

const BUTTONS := [
	{"t": "NITRO", "a": "coast_nitro", "p": Vector2(0.86, 0.60), "r": 62.0},
	{"t": "ACCION", "a": "coast_act", "p": Vector2(0.72, 0.58), "r": 56.0},
	{"t": "FRENO", "a": "coast_brake", "p": Vector2(0.74, 0.80), "r": 56.0},
	{"t": "COCHE", "a": "coast_use", "p": Vector2(0.93, 0.80), "r": 56.0},
	{"t": "CORRER", "a": "coast_sprint", "p": Vector2(0.62, 0.86), "r": 42.0},
	{"t": "REAPARECER", "a": "coast_reset", "p": Vector2(0.94, 0.30), "r": 44.0},
]
const STICK_R := 90.0

var _draw: Control
var _stick_id := -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_id := -1
var _btn_touch: Dictionary = {}
var modal := false

func set_modal(on: bool) -> void:
	modal = on
	if on:
		_stick_id = -1
		_look_id = -1
		_apply_stick(Vector2.ZERO)
		for i in _btn_touch.values():
			_set_action(BUTTONS[int(i)]["a"], false)
		_btn_touch.clear()
		_draw.queue_redraw()

func _ready() -> void:
	layer = 40
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)

func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size

func _btn_pos(b: Dictionary) -> Vector2:
	return (b["p"] as Vector2) * _vp()

func _btn_at(pos: Vector2) -> int:
	for i in BUTTONS.size():
		if pos.distance_to(_btn_pos(BUTTONS[i])) <= float(BUTTONS[i]["r"]) * 1.2:
			return i
	return -1

func _set_action(a: String, down: bool) -> void:
	if down:
		Input.action_press(a)
	else:
		Input.action_release(a)

func _apply_stick(v: Vector2) -> void:
	var dz := 0.15
	Input.action_release("coast_left")
	Input.action_release("coast_right")
	Input.action_release("coast_forward")
	Input.action_release("coast_back")
	if v.x < -dz:
		Input.action_press("coast_left", minf(1.0, -v.x))
	elif v.x > dz:
		Input.action_press("coast_right", minf(1.0, v.x))
	if v.y < -dz:
		Input.action_press("coast_forward", minf(1.0, -v.y))
	elif v.y > dz:
		Input.action_press("coast_back", minf(1.0, v.y))

func _input(ev: InputEvent) -> void:
	if modal:
		return
	var vp := _vp()
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			var bi := _btn_at(st.position)
			if bi >= 0:
				_btn_touch[st.index] = bi
				_set_action(BUTTONS[bi]["a"], true)
			elif st.position.x < vp.x * 0.45 and _stick_id < 0:
				_stick_id = st.index
				_stick_center = st.position
				_stick_pos = st.position
			elif _look_id < 0:
				_look_id = st.index
		else:
			if st.index == _stick_id:
				_stick_id = -1
				_apply_stick(Vector2.ZERO)
			elif st.index == _look_id:
				_look_id = -1
			elif _btn_touch.has(st.index):
				_set_action(BUTTONS[int(_btn_touch[st.index])]["a"], false)
				_btn_touch.erase(st.index)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _stick_id:
			_stick_pos = sd.position
			var d := _stick_pos - _stick_center
			if d.length() > STICK_R:
				_stick_pos = _stick_center + d.normalized() * STICK_R
			_apply_stick((_stick_pos - _stick_center) / STICK_R)
		elif sd.index == _look_id:
			look.emit(sd.relative * 1.4)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()

func _on_draw() -> void:
	var font := ThemeDB.fallback_font
	if _stick_id >= 0:
		_draw.draw_circle(_stick_center, STICK_R, Color(1, 1, 1, 0.12))
		_draw.draw_circle(_stick_pos, 38.0, Color(1.0, 0.3, 0.7, 0.55))
	else:
		var home := Vector2(_vp().x * 0.12, _vp().y * 0.74)
		_draw.draw_circle(home, 80.0, Color(1, 1, 1, 0.07))
		_draw.draw_string(font, home + Vector2(-26, 6), "MOVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.5))
	for i in BUTTONS.size():
		var b: Dictionary = BUTTONS[i]
		var p := _btn_pos(b)
		var on := _btn_touch.values().has(i)
		_draw.draw_circle(p, float(b["r"]), Color(0.9, 0.2, 0.6, 0.55) if on else Color(0.1, 0.05, 0.2, 0.45))
		_draw.draw_arc(p, float(b["r"]), 0.0, TAU, 28, Color(0.0, 0.9, 1.0, 0.8), 2.0)
		var s: String = b["t"]
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_draw.draw_string(font, p + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
