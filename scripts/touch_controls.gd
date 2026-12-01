class_name TouchControls
extends CanvasLayer
## Controles tactiles v2: dos disposiciones (a pie / en coche), joystick flotante analogico con curva,
## volante (solo eje X) + pedales grandes al conducir, camara por arrastre, vibracion y multitouch.

signal look(rel: Vector2)

const FOOT := [
	{"t": "SALTAR", "a": "coast_brake", "p": Vector2(0.88, 0.74), "r": 78.0},
	{"t": "ACCION", "a": "coast_act", "p": Vector2(0.74, 0.62), "r": 58.0},
	{"t": "CORRER", "a": "coast_sprint", "p": Vector2(0.64, 0.85), "r": 46.0},
	{"t": "COCHE", "a": "coast_use", "p": Vector2(0.93, 0.46), "r": 50.0},
]
const CAR := [
	{"t": "GAS", "a": "coast_forward", "p": Vector2(0.89, 0.72), "r": 92.0},
	{"t": "FRENO/REV", "a": "coast_back", "p": Vector2(0.73, 0.84), "r": 62.0},
	{"t": "NITRO", "a": "coast_nitro", "p": Vector2(0.90, 0.40), "r": 56.0},
	{"t": "DERRAPE", "a": "coast_brake", "p": Vector2(0.62, 0.64), "r": 50.0},
	{"t": "BAJAR", "a": "coast_use", "p": Vector2(0.94, 0.20), "r": 40.0},
]
const COMMON := [
	{"t": "REAPARECER", "a": "coast_reset", "p": Vector2(0.78, 0.10), "r": 36.0},
	{"t": "CINE", "a": "coast_cine", "p": Vector2(0.66, 0.10), "r": 34.0},
]
const STICK_R := 100.0
const DEAD := 0.12

var mode := "foot"
var modal := false
var look_sens := 1.4
var _draw: Control
var _stick_id := -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_id := -1
var _btn_touch: Dictionary = {}

func _ready() -> void:
	layer = 40
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)

func _buttons() -> Array:
	return (CAR if mode == "car" else FOOT) + COMMON

func set_mode(m: String) -> void:
	if m == mode:
		return
	mode = m
	_release_all()
	_draw.queue_redraw()

func set_modal(on: bool) -> void:
	modal = on
	if on:
		_release_all()
		_draw.queue_redraw()

func _release_all() -> void:
	_stick_id = -1
	_look_id = -1
	_apply_stick(Vector2.ZERO)
	for i in _btn_touch.values():
		var bs := _buttons()
		if int(i) < bs.size():
			_set_action(bs[int(i)]["a"], false)
	for a in ["coast_forward", "coast_back", "coast_nitro", "coast_brake", "coast_use", "coast_act", "coast_sprint"]:
		Input.action_release(a)
	_btn_touch.clear()

func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size

func _btn_pos(b: Dictionary) -> Vector2:
	return (b["p"] as Vector2) * _vp()

func _btn_at(pos: Vector2) -> int:
	var bs := _buttons()
	var best := -1
	var bd := 1e9
	for i in bs.size():
		var d := pos.distance_to(_btn_pos(bs[i]))
		if d <= float(bs[i]["r"]) * 1.25 and d < bd:
			bd = d
			best = i
	return best

func _set_action(a: String, down: bool) -> void:
	if down:
		Input.action_press(a)
	else:
		Input.action_release(a)

func _curve(x: float) -> float:
	var a := absf(x)
	if a < DEAD:
		return 0.0
	a = (a - DEAD) / (1.0 - DEAD)
	return signf(x) * pow(a, 1.35)

func _apply_stick(v: Vector2) -> void:
	for a in ["coast_left", "coast_right"]:
		Input.action_release(a)
	var x := _curve(v.x)
	if x < 0.0:
		Input.action_press("coast_left", minf(1.0, -x))
	elif x > 0.0:
		Input.action_press("coast_right", minf(1.0, x))
	if mode == "car":
		return
	for a in ["coast_forward", "coast_back"]:
		Input.action_release(a)
	var y := _curve(v.y)
	if y < 0.0:
		Input.action_press("coast_forward", minf(1.0, -y))
	elif y > 0.0:
		Input.action_press("coast_back", minf(1.0, y))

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
				_set_action(_buttons()[bi]["a"], true)
				Input.vibrate_handheld(14)
			elif st.position.x < vp.x * 0.5 and _stick_id < 0:
				_stick_id = st.index
				_stick_center = st.position
				_stick_pos = st.position
			elif _look_id < 0 and st.position.x >= vp.x * 0.3:
				_look_id = st.index
		else:
			if st.index == _stick_id:
				_stick_id = -1
				_apply_stick(Vector2.ZERO)
			elif st.index == _look_id:
				_look_id = -1
			elif _btn_touch.has(st.index):
				var bs := _buttons()
				var idx := int(_btn_touch[st.index])
				if idx < bs.size():
					_set_action(bs[idx]["a"], false)
				_btn_touch.erase(st.index)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _stick_id:
			_stick_pos = sd.position
			var d := _stick_pos - _stick_center
			if d.length() > STICK_R:
				_stick_center += d.normalized() * (d.length() - STICK_R)
				_stick_pos = _stick_center + d.normalized() * STICK_R
			_apply_stick((_stick_pos - _stick_center) / STICK_R)
		elif sd.index == _look_id:
			look.emit(sd.relative * look_sens)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()

func _on_draw() -> void:
	var font := ThemeDB.fallback_font
	if _stick_id >= 0:
		_draw.draw_circle(_stick_center, STICK_R, Color(1, 1, 1, 0.10))
		_draw.draw_arc(_stick_center, STICK_R, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0)
		_draw.draw_circle(_stick_pos, 42.0, Color(1.0, 0.3, 0.7, 0.6))
	else:
		var home := Vector2(_vp().x * 0.13, _vp().y * 0.72)
		_draw.draw_circle(home, 84.0, Color(1, 1, 1, 0.06))
		_draw.draw_arc(home, 84.0, 0.0, TAU, 40, Color(1, 1, 1, 0.25), 2.0)
		_draw.draw_string(font, home + Vector2(-48, 6), "VOLANTE" if mode == "car" else "MOVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.55))
	var bs := _buttons()
	for i in bs.size():
		var b: Dictionary = bs[i]
		var p := _btn_pos(b)
		var on := _btn_touch.values().has(i)
		var r := float(b["r"])
		_draw.draw_circle(p, r, Color(0.95, 0.25, 0.65, 0.6) if on else Color(0.1, 0.05, 0.2, 0.42))
		_draw.draw_arc(p, r, 0.0, TAU, 32, Color(0.0, 0.9, 1.0, 0.85), 2.5)
		var s: String = b["t"]
		var fs := 18 if r > 60.0 else 13
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_draw.draw_string(font, p + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
