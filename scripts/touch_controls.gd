class_name TouchControls
extends CanvasLayer
## Controles tactiles v3 (analogicos). A pie: joystick flotante + arrastre de camara con aceleracion +
## 5 botones (ACCION contextual, SALTAR y 3 de sistema). En coche: volante flotante + pedales de gas/freno
## analogicos + freno de mano + nitro, camara automatica. Iconos vectoriales, zona segura, haptica,
## multitouch por indice y liberacion total al perder el foco.

signal look(rel: Vector2)

const REF_H := 900.0
const STICK_R := 105.0
const DEAD := 0.12

var mode := "foot"
var modal := false
var look_sens := 1.25
var haptics := true
var _draw: Control
var _stick_id := -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_id := -1
var _btn_touch: Dictionary = {}   # touch index -> button key
var _pedal_touch: Dictionary = {} # touch index -> "gas" | "brake"
var _held_actions: Dictionary = {}

# Botones: clave -> {p: fraccion de zona segura, r: radio px a 900p, a: accion, i: icono}
const FOOT := {
	"act": {"p": Vector2(0.90, 0.70), "r": 76.0, "a": "", "i": "act"},
	"jump": {"p": Vector2(0.77, 0.84), "r": 62.0, "a": "coast_brake", "i": "jump"},
	"reset": {"p": Vector2(0.95, 0.12), "r": 52.0, "a": "coast_reset", "i": "reset"},
	"cine": {"p": Vector2(0.84, 0.12), "r": 52.0, "a": "coast_cine", "i": "cine"},
	"qual": {"p": Vector2(0.73, 0.12), "r": 52.0, "a": "coast_quality", "i": "qual"},
}
const CAR := {
	"hand": {"p": Vector2(0.60, 0.80), "r": 60.0, "a": "coast_brake", "i": "hand"},
	"nitro": {"p": Vector2(0.745, 0.40), "r": 60.0, "a": "coast_nitro", "i": "nitro"},
	"exit": {"p": Vector2(0.95, 0.12), "r": 52.0, "a": "coast_use", "i": "car"},
	"reset": {"p": Vector2(0.84, 0.12), "r": 52.0, "a": "coast_reset", "i": "reset"},
	"cine": {"p": Vector2(0.73, 0.12), "r": 52.0, "a": "coast_cine", "i": "cine"},
}
# Pedales (rect en fracciones de zona segura)
const PEDAL_GAS := Rect2(0.86, 0.34, 0.13, 0.62)
const PEDAL_BRAKE := Rect2(0.70, 0.58, 0.14, 0.38)

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()

func _process(dt: float) -> void:
	var ga := 1.0 if _pedal_touch.values().has("gas") else 0.0
	var gb := 1.0 if _pedal_touch.values().has("brake") else 0.0
	TouchState.accel = move_toward(TouchState.accel, ga, dt * (5.0 if ga > 0.0 else 9.0))
	TouchState.brake = move_toward(TouchState.brake, gb, dt * (7.0 if gb > 0.0 else 10.0))

func _buttons() -> Dictionary:
	return CAR if mode == "car" else FOOT

func set_mode(m: String) -> void:
	if m == mode:
		return
	mode = m
	release_all()
	_draw.queue_redraw()

func set_modal(on: bool) -> void:
	modal = on
	if on:
		release_all()
		_draw.queue_redraw()

func release_all() -> void:
	_stick_id = -1
	_look_id = -1
	_btn_touch.clear()
	_pedal_touch.clear()
	for a in _held_actions.keys():
		Input.action_release(a)
	_held_actions.clear()
	TouchState.reset()
	if _draw != null:
		_draw.queue_redraw()

func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size

func _scale() -> float:
	return maxf(0.6, _vp().y / REF_H)

func _safe() -> Rect2:
	var vp := _vp()
	var l := 0.0
	var r := 0.0
	var win := Vector2(DisplayServer.window_get_size())
	var sa := DisplayServer.get_display_safe_area()
	if win.x > 0.0 and sa.size.x > 0:
		l = clampf(float(sa.position.x) / win.x, 0.0, 0.08)
		r = clampf(1.0 - float(sa.position.x + sa.size.x) / win.x, 0.0, 0.08)
	var mx := 0.02
	return Rect2(vp.x * (mx + l), vp.y * 0.03, vp.x * (1.0 - 2.0 * mx - l - r), vp.y * 0.94)

func _map(p: Vector2) -> Vector2:
	var s := _safe()
	return s.position + p * s.size

func _map_rect(rc: Rect2) -> Rect2:
	var s := _safe()
	return Rect2(s.position + rc.position * s.size, rc.size * s.size)

func _btn_center(b: Dictionary) -> Vector2:
	return _map(b["p"])

func _btn_at(pos: Vector2) -> String:
	var best := ""
	var bd := 1e9
	var bs := _buttons()
	for k in bs.keys():
		var d := pos.distance_to(_btn_center(bs[k]))
		var r := float(bs[k]["r"]) * _scale() * 1.2
		if d <= r and d < bd:
			bd = d
			best = k
	return best

func _pedal_at(pos: Vector2) -> String:
	if mode != "car":
		return ""
	if _map_rect(PEDAL_GAS).has_point(pos):
		return "gas"
	if _map_rect(PEDAL_BRAKE).has_point(pos):
		return "brake"
	return ""

func _press_action(a: String, down: bool) -> void:
	if a == "":
		return
	if down:
		Input.action_press(a)
		_held_actions[a] = true
	else:
		Input.action_release(a)
		_held_actions.erase(a)

func _button_action(key: String) -> String:
	var a: String = _buttons()[key]["a"]
	if key == "act":
		return "coast_use" if TouchState.ctx_use else "coast_act"
	return a

func _buzz(ms: int) -> void:
	if haptics:
		Input.vibrate_handheld(ms)

func _curve(x: float) -> float:
	var a := absf(x)
	if a < DEAD:
		return 0.0
	a = (a - DEAD) / (1.0 - DEAD)
	return signf(x) * pow(a, 1.5)

func _apply_stick(v: Vector2) -> void:
	TouchState.active = true
	var cx := _curve(v.x)
	var cy := _curve(v.y)
	if mode == "car":
		TouchState.steer = cx
		TouchState.move = Vector2.ZERO
	else:
		TouchState.move = Vector2(cx, cy).limit_length(1.0)
		TouchState.steer = 0.0
		TouchState.sprint = v.length() > 0.92
	_press_action("coast_sprint", TouchState.sprint and mode != "car")

func _input(ev: InputEvent) -> void:
	if modal:
		return
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		TouchState.active = true
		if st.pressed:
			var key := _btn_at(st.position)
			var pedal := _pedal_at(st.position) if key == "" else ""
			if key != "":
				_btn_touch[st.index] = key
				_press_action(_button_action(key), true)
				_buzz(16)
			elif pedal != "":
				_pedal_touch[st.index] = pedal
				_buzz(10)
			elif st.position.x < _vp().x * 0.5 and _stick_id < 0:
				_stick_id = st.index
				_stick_center = st.position
				_stick_pos = st.position
			elif mode != "car" and _look_id < 0:
				_look_id = st.index
		else:
			if st.index == _stick_id:
				_stick_id = -1
				_apply_stick(Vector2.ZERO)
			elif st.index == _look_id:
				_look_id = -1
			elif _btn_touch.has(st.index):
				_press_action(_button_action(_btn_touch[st.index]), false)
				_btn_touch.erase(st.index)
			elif _pedal_touch.has(st.index):
				_pedal_touch.erase(st.index)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _stick_id:
			_stick_pos = sd.position
			var d := _stick_pos - _stick_center
			var maxr := STICK_R * _scale()
			if d.length() > maxr:
				_stick_center += d.normalized() * (d.length() - maxr)
				_stick_pos = _stick_center + d.normalized() * maxr
			_apply_stick((_stick_pos - _stick_center) / maxr)
		elif sd.index == _look_id:
			var gesture := sd.relative.length()
			look.emit(sd.relative * look_sens * (1.0 + clampf(gesture / 28.0, 0.0, 1.0) * 0.7))
		elif _pedal_touch.has(sd.index):
			var p := _pedal_at(sd.position)
			if p == "":
				_pedal_touch.erase(sd.index)
			else:
				_pedal_touch[sd.index] = p
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()

# ---------- Dibujo ----------
func _on_draw() -> void:
	var font := ThemeDB.fallback_font
	var sc := _scale()
	if _stick_id >= 0:
		_draw.draw_circle(_stick_center, STICK_R * sc, Color(1, 1, 1, 0.10))
		_draw.draw_arc(_stick_center, STICK_R * sc, 0.0, TAU, 48, Color(1, 1, 1, 0.45), 2.5)
		_draw.draw_circle(_stick_pos, 44.0 * sc, Color(1.0, 0.3, 0.7, 0.65))
	else:
		var home := _map(Vector2(0.14, 0.72))
		_draw.draw_circle(home, 88.0 * sc, Color(1, 1, 1, 0.05))
		_draw.draw_arc(home, 88.0 * sc, 0.0, TAU, 48, Color(1, 1, 1, 0.22), 2.0)
		var lbl := "VOLANTE" if mode == "car" else "MOVER"
		var w := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_draw.draw_string(font, home + Vector2(-w * 0.5, 6), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.5))
	if mode == "car":
		_draw_pedal(PEDAL_GAS, "GAS", _pedal_touch.values().has("gas"), TouchState.accel, Color(0.2, 1.0, 0.6))
		_draw_pedal(PEDAL_BRAKE, "FRENO", _pedal_touch.values().has("brake"), TouchState.brake, Color(1.0, 0.35, 0.4))
	var bs := _buttons()
	for k in bs.keys():
		var b: Dictionary = bs[k]
		var c := _btn_center(b)
		var r := float(b["r"]) * sc
		var on := _btn_touch.values().has(k)
		var dim: bool = (k == "act" and TouchState.ctx == "")
		var fill := Color(0.95, 0.25, 0.65, 0.78) if on else Color(0.08, 0.05, 0.18, 0.30 if not dim else 0.18)
		_draw.draw_circle(c, r, fill)
		_draw.draw_arc(c, r, 0.0, TAU, 40, Color(0.0, 0.9, 1.0, 0.9 if on else (0.35 if dim else 0.6)), 3.0)
		_icon(b["i"], c, r * 0.52, Color(1, 1, 1, 0.95 if on else (0.4 if dim else 0.8)))
		if k == "act" and TouchState.ctx != "":
			var t: String = TouchState.ctx
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_draw.draw_string(font, c + Vector2(-tw * 0.5, r + 20.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.9))

func _draw_pedal(rc: Rect2, label: String, on: bool, amt: float, col: Color) -> void:
	var font := ThemeDB.fallback_font
	var r := _map_rect(rc)
	_draw.draw_rect(r, Color(0.08, 0.05, 0.18, 0.30), true)
	_draw.draw_rect(r, Color(col.r, col.g, col.b, 0.7), false, 3.0)
	if amt > 0.01:
		var h := r.size.y * amt
		_draw.draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, h), Color(col.r, col.g, col.b, 0.35 if not on else 0.55), true)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_draw.draw_string(font, r.position + Vector2((r.size.x - w) * 0.5, r.size.y * 0.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.85))

func _icon(kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"jump":
			_draw.draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.4), c + Vector2(0, -s * 0.5), c + Vector2(s, s * 0.4)]), col, 5.0)
			_draw.draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.95), c + Vector2(0, 0.05 * s), c + Vector2(s, s * 0.95)]), col, 5.0)
		"act":
			_draw.draw_circle(c, s * 0.28, col)
			_draw.draw_arc(c, s * 0.8, 0.0, TAU, 28, col, 4.0)
		"reset":
			_draw.draw_arc(c, s * 0.8, -0.4, TAU - 1.2, 24, col, 4.0)
			_draw.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.8, -s * 0.9), c + Vector2(s * 1.15, -s * 0.2), c + Vector2(s * 0.35, -s * 0.3)]), col)
		"cine":
			_draw.draw_rect(Rect2(c - Vector2(s, s * 0.7), Vector2(s * 2.0, s * 1.4)), col, false, 3.5)
			for i in 3:
				_draw.draw_rect(Rect2(c + Vector2(-s * 0.75 + i * s * 0.55, -s * 0.5), Vector2(s * 0.3, s * 0.25)), col, true)
				_draw.draw_rect(Rect2(c + Vector2(-s * 0.75 + i * s * 0.55, s * 0.25), Vector2(s * 0.3, s * 0.25)), col, true)
		"qual":
			_draw.draw_arc(c, s * 0.55, 0.0, TAU, 20, col, 4.0)
			for i in 8:
				var a := i * TAU / 8.0
				_draw.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.7, c + Vector2(cos(a), sin(a)) * s * 1.0, col, 4.0)
		"hand":
			_draw.draw_arc(c, s * 0.95, 0.0, TAU, 28, col, 4.0)
			var font := ThemeDB.fallback_font
			_draw.draw_string(font, c + Vector2(-s * 0.35, s * 0.4), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 1.3), col)
		"nitro":
			_draw.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.2, -s), c + Vector2(-s * 0.7, s * 0.15), c + Vector2(-s * 0.05, s * 0.15), c + Vector2(-s * 0.3, s), c + Vector2(s * 0.75, -s * 0.2), c + Vector2(s * 0.05, -s * 0.2)]), col)
		"car":
			_draw.draw_rect(Rect2(c + Vector2(-s, -s * 0.1), Vector2(s * 2.0, s * 0.7)), col, false, 3.5)
			_draw.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.6, -s * 0.1), c + Vector2(-s * 0.3, -s * 0.6), c + Vector2(s * 0.4, -s * 0.6), c + Vector2(s * 0.7, -s * 0.1)]), col, 3.5)
			_draw.draw_circle(c + Vector2(-s * 0.55, s * 0.6), s * 0.22, col)
			_draw.draw_circle(c + Vector2(s * 0.55, s * 0.6), s * 0.22, col)
