class_name Life
extends Node3D
## Sistemas de vida de Costa Violeta (mezcla de ideas de los demas juegos de 32sosayon):
## tiendas+atracos, banco, mineria, crafteo, pesca, huerto, mascota, portales psicodelicos,
## capitulos de lore con voz (TTS) y mejoras roguelike tras cada nivel.

const ORE_TABLE := [["Carbon", 0.40], ["Hierro", 0.35], ["Oro", 0.18], ["Diamante", 0.07]]
const FISH_TABLE := [["Sardina", 0.42], ["Atun", 0.28], ["Pargo", 0.18], ["Pez espada", 0.09], ["Tiburon", 0.03]]
const PRICES := {
	"Sardina": 25, "Atun": 70, "Pargo": 110, "Pez espada": 320, "Tiburon": 900,
	"Hierro": 30, "Carbon": 15, "Oro": 120, "Diamante": 400, "Lingote": 110, "Joya": 1500, "Cosecha": 90,
}
const SHOPS := [Vector3(16, 0, -45), Vector3(16, 0, 5), Vector3(16, 0, 52)]
const BANK := Vector3(16, 0, -22)
const ORES := [Vector3(22, 0, -62), Vector3(22, 0, -38), Vector3(22, 0, -12), Vector3(22, 0, 20), Vector3(22, 0, 38), Vector3(22, 0, 60)]
const FISH_SPOTS := [Vector3(26.5, 0, -30), Vector3(26.5, 0, 12), Vector3(26.5, 0, 48)]
const PORTALS := [Vector3(19, 0, -66), Vector3(-92.5, 0, -35)]
const GARDENS := [Vector3(13, 0, 40), Vector3(13, 0, 46)]
const DOORS := [Vector3(-9.6, 0, -37), Vector3(-9.6, 0, -3), Vector3(-9.6, 0, 31)]
const INT := Vector3(400, 0, 0)
const PET_SPOT := Vector3(18, 0, 28)
const CHAPTERS := [
	{"t": "Cap. 1 - Apagon en Costa Violeta", "goal": "Vende o compra en una tienda [Q]", "key": "sold", "n": 1,
	 "lore": "Una noche el apagon se comio la costa. Tu tio Vice desaparecio dejando solo una llave y una deuda."},
	{"t": "Cap. 2 - La deuda", "goal": "Atraca una tienda [mantener Q 5 s]", "key": "robbed", "n": 1,
	 "lore": "El prestamista quiere veinte mil antes del amanecer. Empieza por el efectivo de las tiendas."},
	{"t": "Cap. 3 - Bajo tierra", "goal": "Mina 6 minerales [mantener Q en rocas]", "key": "mined", "n": 6,
	 "lore": "En las rocas de la playa hay oro que tu tio escondio. Un pico y paciencia."},
	{"t": "Cap. 4 - Taller", "goal": "Crafteo automatico: reune 3 hierro y vende [Q]", "key": "crafted", "n": 1,
	 "lore": "Con lingotes y carbon se hace de todo: chalecos, joyas. Los viejos del muelle lo saben."},
	{"t": "Cap. 5 - El muelle", "goal": "Pesca 3 peces [Q en el muelle]", "key": "fished", "n": 3,
	 "lore": "El mar guarda lo que la tierra olvida, decia tu tio. Algo grande rondaba la costa."},
	{"t": "Cap. 6 - La Entidad", "goal": "Cruza un portal violeta", "key": "tripped", "n": 1,
	 "lore": "Un anillo aparecio tras el apagon. Dentro, una voz: no eres el primero. Tu tio tampoco volvio igual."},
	{"t": "Cap. 7 - Compania", "goal": "Adopta al perro callejero [Q]", "key": "pet", "n": 1,
	 "lore": "Nadie sobrevive solo en Costa Violeta. Un amigo de cuatro patas te cuidara la espalda."},
	{"t": "Cap. 8 - El golpe", "goal": "Atraca el Banco [mantener Q 12 s, nivel 3+]", "key": "bank", "n": 1,
	 "lore": "La boveda guarda la llave de tu tio. Mucha policia y una sola oportunidad."},
	{"t": "Epilogo - Rey del Neon", "goal": "Reune $20000", "key": "cash", "n": 20000,
	 "lore": "Pagas la deuda, abres la caja y dentro hay una foto: tu tio, sonriendo, dentro de un portal. Continuara."},
]
const ENTITY_LINES := [
	"No eres el primero en llegar aqui.",
	"El tiempo es una puerta. Todas las puertas se abren por dentro.",
	"Tu tio dejo algo para ti. Sigue la luz violeta.",
	"Respira. Todo esto ya ocurrio, y volvera a ocurrir.",
]
const UPGRADES := {
	"motor": ["Motor turbo", "+5% velocidad maxima"],
	"reloj": ["Cronometro", "+1.5 s por control"],
	"iman": ["Iman de monedas", "+0.8 m de recogida"],
	"nitro": ["Deposito de nitro", "recarga mas rapida"],
	"blindaje": ["Blindaje", "+1 escudo anti-choque"],
	"botin": ["Doble o nada", "+15% de dinero"],
}
const TRIP_SHADER := "shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float amt = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(uv.y * 30.0 + TIME * 3.0), cos(uv.x * 24.0 + TIME * 2.5)) * 0.008 * amt;
	vec3 c = texture(scr, uv).rgb;
	c = mix(c, vec3(c.g, c.b, c.r), 0.5 * amt * (0.5 + 0.5 * sin(TIME * 0.8)));
	c = mix(c, c.bgr * vec3(1.2, 0.6, 1.4), 0.25 * amt);
	COLOR = vec4(c, 1.0);
}"

var g: Node
var inv: Dictionary = {}
var stats: Dictionary = {"sold": 0, "robbed": 0, "mined": 0, "crafted": 0, "fished": 0, "tripped": 0, "pet": 0, "bank": 0}
var ups: Dictionary = {}
var chap := 0
var pet_on := false
var markers: Array[Dictionary] = []
var hold_t := 0.0
var house_ret := Vector3.ZERO
var inside := false
var inside_t := 0.0
var alarm := false
var resident: Node3D
var ctx := ""
var fish_state := ""
var fish_t := 0.0
var trip_t := 0.0
var trip_cd := 0.0
var trip_amt := 0.0
var menu_open := false
var menu_opts: Array = []
var pet: Node3D
var prompt := Label.new()
var hold_bar := ProgressBar.new()
var quest := Label.new()
var menu_label := Label.new()
var overlay: ColorRect
var overlay_mat: ShaderMaterial

func setup(game: Node) -> void:
	g = game
	_build_ui()
	for p: Vector3 in SHOPS:
		_marker(p, "shop", "TIENDA 24/7  [Q vender · mantener atracar]", Color("#ffd23a"), Vector3(2.6, 2.2, 1.8))
	_marker(BANK, "bank", "BANCO COSTA  [mantener Q 12 s]", Color("#5afbe6"), Vector3(3.6, 3.0, 2.4))
	for p: Vector3 in ORES:
		_marker(p, "ore", "Roca [mantener Q]", Color("#9aa3b8"), Vector3(1.4, 1.0, 1.4))
	for p: Vector3 in FISH_SPOTS:
		_marker(p, "fish", "Pesca [Q]", Color("#4fd0ff"), Vector3(0.9, 0.2, 0.9))
	for p: Vector3 in PORTALS:
		_marker(p, "portal", "", Color("#c040ff"), Vector3.ZERO)
	for p: Vector3 in GARDENS:
		_marker(p, "garden", "Huerto", Color("#7dff7d"), Vector3(1.6, 0.25, 1.6))
	_marker(Vector3(17, 0, 22), "gate", "CIUDAD INFINITA  [Q]", Color("#5afbe6"), Vector3(1.2, 2.6, 0.4))
	_marker(Vector3(18, 0, -8), "altar", "ALTAR DEL DRAGON  [Q]", Color("#ff6a1a"), Vector3(1.6, 1.2, 1.6))
	for dp: Vector3 in DOORS:
		_marker(dp, "door", "CASA  [Q] entrar", Color("#ffcf8a"), Vector3(1.4, 2.4, 0.3))
	_build_house()
	_marker(PET_SPOT, "pet", "Perro callejero [Q]", Color("#ffb070"), Vector3(0.5, 0.5, 0.9))

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	prompt.anchor_left = 0.0
	prompt.anchor_right = 1.0
	prompt.anchor_top = 1.0
	prompt.anchor_bottom = 1.0
	prompt.offset_top = -135.0
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", g._fs(20))
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 6)
	layer.add_child(prompt)
	hold_bar.anchor_left = 0.36
	hold_bar.anchor_right = 0.64
	hold_bar.anchor_top = 1.0
	hold_bar.anchor_bottom = 1.0
	hold_bar.offset_top = -100.0
	hold_bar.offset_bottom = -82.0
	hold_bar.max_value = 1.0
	hold_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ff8dc4")
	hold_bar.add_theme_stylebox_override("fill", fill)
	hold_bar.hide()
	layer.add_child(hold_bar)
	quest.anchor_left = 0.0
	quest.offset_left = 25.0
	quest.offset_top = 200.0
	quest.add_theme_font_size_override("font_size", g._fs(13))
	quest.add_theme_color_override("font_color", Color("#ffe9a8"))
	quest.add_theme_color_override("font_outline_color", Color.BLACK)
	quest.add_theme_constant_override("outline_size", 5)
	layer.add_child(quest)
	menu_label.anchor_left = 0.0
	menu_label.anchor_right = 1.0
	menu_label.anchor_top = 0.5
	menu_label.anchor_bottom = 0.5
	menu_label.offset_top = -170.0
	menu_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_label.add_theme_font_size_override("font_size", g._fs(26))
	menu_label.add_theme_color_override("font_outline_color", Color.BLACK)
	menu_label.add_theme_constant_override("outline_size", 9)
	menu_label.hide()
	layer.add_child(menu_label)
	var tl := CanvasLayer.new()
	tl.layer = 5
	add_child(tl)
	overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TRIP_SHADER
	overlay_mat.shader = sh
	overlay.material = overlay_mat
	overlay.hide()
	tl.add_child(overlay)

func _glow(col: Color, e := 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m

func _hbox(at: Vector3, size: Vector3, col: Color, glow := 0.0, solid := false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	mi.material_override = m
	mi.layers = 2
	add_child(mi)
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		sb.position = at
		add_child(sb)

func _build_house() -> void:
	_hbox(INT + Vector3(0, -0.25, 0), Vector3(12, 0.5, 12), Color("#8a6a4a"), 0.0, true)
	_hbox(INT + Vector3(0, 3.25, 0), Vector3(12, 0.5, 12), Color("#9a8a78"), 0.0, true)
	for sx: float in [-1.0, 1.0]:
		_hbox(INT + Vector3(sx * 6.25, 1.5, 0), Vector3(0.5, 3.0, 12), Color("#8a7a68"), 0.0, true)
		_hbox(INT + Vector3(0, 1.5, sx * 6.25), Vector3(12, 3.0, 0.5), Color("#8a7a68"), 0.0, true)
	var lamp := OmniLight3D.new()
	lamp.position = INT + Vector3(0, 2.6, 0)
	lamp.light_energy = 2.2
	lamp.omni_range = 16.0
	lamp.light_color = Color("#ffe2b0")
	lamp.light_cull_mask = 3
	if g.day_cycle != null:
		g.day_cycle.sun.light_cull_mask = 0xFFFFF & ~2
		g.day_cycle.env.ambient_light_energy = g.day_cycle.env.ambient_light_energy
	add_child(lamp)
	_hbox(INT + Vector3(-4.5, 0.4, -3.0), Vector3(2.8, 0.8, 1.2), Color("#4a6aa0"), 0.0, true)
	_hbox(INT + Vector3(0, 0.3, -2.5), Vector3(2.0, 0.6, 1.2), Color("#7a4a30"), 0.0, true)
	_hbox(INT + Vector3(0.0, 1.6, -5.9), Vector3(2.2, 1.2, 0.15), Color("#78b8ff"), 1.6)
	_marker(INT + Vector3(4, 0, -4), "loot", "Caja fuerte", Color("#ffd23a"), Vector3(0.9, 0.9, 0.9))
	_marker(INT + Vector3(-1, 0, -4.5), "loot", "Joyas", Color("#ff58b6"), Vector3(0.6, 0.5, 0.6))
	_marker(INT + Vector3(0, 0, 4.5), "exit", "SALIR  [Q]", Color("#ffffff"), Vector3(1.4, 2.4, 0.3))
	resident = Node3D.new()
	resident.position = INT + Vector3(-3.5, 1.0, 2.5)
	add_child(resident)
	var holder := Node3D.new()
	resident.add_child(holder)
	var prng := RandomNumberGenerator.new()
	prng.seed = 99
	var spec := People.random_spec(prng)
	spec["hair_len"] = 0.9
	spec["style"] = "largo"
	People.build(holder, spec)
	resident.rotation.z = PI * 0.5
	resident.position.y = 0.8

func _enter_house(door: Vector3) -> void:
	house_ret = door + Vector3(1.6, 0.0, 0.0)
	_tp(INT + Vector3(0, 1.0, 0.5))
	inside = true
	inside_t = 0.0
	alarm = false
	resident.rotation.z = PI * 0.5
	resident.position.y = 0.8
	_toast("Shhh... el residente duerme. Roba rapido.", Color("#ffcf8a"), 2.5)

func _exit_house() -> void:
	_tp(house_ret + Vector3(0, 1.0, 0))
	inside = false

func _tp(p: Vector3) -> void:
	g.player.global_position = p
	g.player.velocity = Vector3.ZERO
	g.player.reset_physics_interpolation()
	g.pivot.global_position = p
	g.pivot.reset_physics_interpolation()

func _marker(p: Vector3, type: String, label: String, col: Color, size: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var mi := MeshInstance3D.new()
	if type == "portal":
		var t := TorusMesh.new()
		t.inner_radius = 1.5
		t.outer_radius = 2.0
		mi.mesh = t
		mi.rotation.x = PI * 0.5
		mi.position.y = 2.2
		mi.material_override = _glow(col, 2.6)
	else:
		var b := BoxMesh.new()
		b.size = size
		mi.mesh = b
		mi.position.y = size.y * 0.5
		mi.material_override = _glow(col.darkened(0.45), 0.5)
	n.add_child(mi)
	if type != "portal":
		var pillar := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.15, 3.2, 0.15)
		pillar.mesh = pb
		pillar.position = Vector3(0, 1.6, 0)
		pillar.material_override = _glow(col, 2.0)
		n.add_child(pillar)
	if label != "":
		var l := Label3D.new()
		l.text = label
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.012
		l.font_size = 40
		l.outline_size = 8
		l.modulate = col.lightened(0.3)
		l.position = Vector3(0, 3.6, 0)
		l.no_depth_test = true
		n.add_child(l)
	markers.append({"node": n, "type": type, "pos": p, "mesh": mi, "cd": 0.0, "state": 0, "t": 0.0, "col": col})

# ---------- Bucle ----------
func update(dt: float, subject: Node3D) -> void:
	if inside:
		inside_t += dt
		if inside_t > 9.0 and not alarm:
			alarm = true
			resident.rotation.z = 0.0
			resident.position.y = 1.0
			g.add_wanted(1)
			_toast("¡LADRON! El residente llamo a la policia", Color("#ff5a6b"), 3.0)
	trip_cd = maxf(0.0, trip_cd - dt)
	_update_trip(dt, subject)
	_update_pet(dt, subject)
	_update_gardens(dt)
	_update_fish(dt)
	_interact(dt)
	_check_chapter()
	quest.text = quest_text()

func quest_text() -> String:
	if chap >= CHAPTERS.size():
		return "Historia completa. Continuara..."
	var c: Dictionary = CHAPTERS[chap]
	return "%s\n> %s (%d/%d)" % [c["t"], c["goal"], mini(_prog(c), int(c["n"])), int(c["n"])]

func _prog(c: Dictionary) -> int:
	if c["key"] == "cash":
		return int(g.cash)
	return int(stats.get(c["key"], 0))

func _check_chapter() -> void:
	if chap >= CHAPTERS.size():
		return
	var c: Dictionary = CHAPTERS[chap]
	if _prog(c) < int(c["n"]):
		return
	chap += 1
	g.add_cash(400, true)
	g._say("%s\n%s" % [c["t"], c["lore"]], Color("#ffe9a8"), 7.0)
	speak(c["lore"])
	g._save_game()

func speak(text: String) -> void:
	if g.selftest:
		return
	var voices := DisplayServer.tts_get_voices_for_language("es")
	if voices.is_empty():
		var all := DisplayServer.tts_get_voices()
		if all.is_empty():
			return
		voices = [all[0]["id"]]
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, voices[0])

func _nearest(r: float) -> Dictionary:
	var sp: Vector3 = (g.car if g.driving else g.player).position
	var best := {}
	var bd := r
	for m in markers:
		if m["type"] == "portal":
			continue
		var d := sp.distance_to(m["pos"])
		if d < bd and Time.get_ticks_msec() >= float(m["cd"]):
			bd = d
			best = m
	return best

func _toast(t: String, c := Color("#ffffff"), s := 2.0) -> void:
	g._say(t, c, s)

func _interact(dt: float) -> void:
	var near := {}
	if not g.driving and not menu_open:
		near = _nearest(3.4)
	if near.is_empty() and not g.driving and not menu_open:
		for pd: Dictionary in g.peds:
			var pn: Node3D = pd["node"]
			if pn.visible and float(pd.get("down", 0.0)) <= 0.0 and pn.global_position.distance_to(g.player.global_position) < 2.2:
				near = {"type": "ped", "pos": pn.global_position, "cd": 0.0, "ref": pd, "node": pn}
				break
	ctx = "" if near.is_empty() else {"shop": "TIENDA", "bank": "BANCO", "ore": "MINAR", "fish": "PESCAR", "garden": "HUERTO", "pet": "ADOPTAR", "gate": "VIAJAR", "altar": "INVOCAR", "door": "ENTRAR", "exit": "SALIR", "loot": "ROBAR", "ped": "ROBAR"}.get(near["type"], "ACCION")
	if near.is_empty():
		hold_t = 0.0
		prompt.text = ""
		hold_bar.hide()
		if fish_state != "":
			fish_state = ""
		return
	var type: String = near["type"]
	var need := 0.0
	match type:
		"shop":
			need = 5.0
		"bank":
			need = 12.0
		"ore":
			need = 1.5
		"loot":
			need = 3.0
		"ped":
			need = 2.0
	prompt.text = _prompt_for(near)
	var act := Input.is_action_pressed("coast_act")
	var just := Input.is_action_just_pressed("coast_act")
	if need > 0.0:
		if act:
			if hold_t >= 0.0:
				hold_t += dt
				if hold_t > 0.4:
					hold_bar.show()
					hold_bar.value = clampf(hold_t / need, 0.0, 1.0)
				if hold_t >= need:
					_hold_done(near)
					hold_t = -1.0
					hold_bar.hide()
		else:
			if hold_t > 0.0 and hold_t < 0.4 and type != "ore":
				_tap(near)
			hold_t = 0.0
			hold_bar.hide()
	else:
		hold_bar.hide()
		if just:
			_tap(near)

func _prompt_for(m: Dictionary) -> String:
	match m["type"]:
		"shop":
			return "[Q] vender/craftear  ·  mantener 5 s: atracar"
		"bank":
			return "mantener Q 12 s: golpe al banco" if g.level >= 3 else "Banco: vuelve en el nivel 3"
		"ore":
			return "mantener Q: minar"
		"fish":
			return {"": "[Q] lanzar la cana", "wait": "espera la picada...", "bite": "¡AHORA! [Q]"}[fish_state]
		"garden":
			return ["[Q] plantar semilla ($20)", "creciendo... %ds" % int(maxf(0.0, 45.0 - float(m["t"]))), "[Q] cosechar"][int(m["state"])]
		"pet":
			return "[Q] adoptar al perro"
		"gate":
			return "[Q] viajar a la Ciudad Infinita"
		"altar":
			return "[Q] invocar al dragon (45 s de caos)"
		"door":
			return "[Q] entrar a la casa"
		"exit":
			return "[Q] salir a la calle"
		"loot":
			return "mantener Q: robar" + ("  (¡el residente despierta!)" if alarm else "")
		"ped":
			return "mantener Q: robar al peaton"
	return ""

func _tap(m: Dictionary) -> void:
	match m["type"]:
		"shop":
			_sell()
		"fish":
			_fish_tap(m)
		"garden":
			_garden_tap(m)
		"pet":
			if not pet_on:
				pet_on = true
				stats["pet"] += 1
				_build_pet()
				_toast("¡Guau! Tienes mascota: imán de monedas", Color("#ffb070"))
				m["cd"] = Time.get_ticks_msec() + 3600000.0
				(m["node"] as Node3D).hide()
		"bank":
			_toast("Mantén Q 12 s para el golpe (nivel 3+)", Color("#5afbe6"))
		"gate":
			g.enter_city()
		"door":
			_enter_house(m["pos"])
		"exit":
			_exit_house()
		"altar":
			g.spawn_dragon()
			m["cd"] = Time.get_ticks_msec() + 60000.0

func _hold_done(m: Dictionary) -> void:
	match m["type"]:
		"shop":
			var take := int((250 + g.lrng.randi_range(0, 350)) * (1.0 + g.level * 0.1))
			g.add_cash(take)
			g.add_wanted(1)
			stats["robbed"] += 1
			m["cd"] = Time.get_ticks_msec() + 25000.0
			_toast("ATRACO  +$%d  ¡la policia viene!" % take, Color("#ff9a6b"))
		"bank":
			if g.level < 3:
				_toast("Aun no estas listo: nivel 3", Color("#ff9a6b"))
				return
			var take2: int = 1500 + int(g.level) * 250
			g.add_cash(take2)
			g.add_wanted(3)
			stats["bank"] += 1
			m["cd"] = Time.get_ticks_msec() + 90000.0
			_toast("GOLPE AL BANCO  +$%d" % take2, Color("#5afbe6"), 3.0)
		"loot":
			var tk: int = 200 + g.lrng.randi_range(0, 400)
			g.add_cash(tk)
			stats["robbed"] += 1
			m["cd"] = Time.get_ticks_msec() + 120000.0
			(m["node"] as Node3D).hide()
			g.get_tree().create_timer(120.0).timeout.connect(func() -> void: (m["node"] as Node3D).show())
			_toast("ROBO EN CASA  +$%d" % tk, Color("#ffd23a"), 2.0)
		"ped":
			var tk2: int = 20 + g.lrng.randi_range(0, 70)
			g.add_cash(tk2)
			stats["robbed"] += 1
			(m["ref"] as Dictionary)["down"] = 3.0
			if g.lrng.randf() < 0.5:
				g.add_wanted(1)
			_toast("Robaste a un peaton +$%d" % tk2, Color("#ff9a6b"), 1.6)
		"ore":
			var item := _roll(ORE_TABLE)
			inv[item] = int(inv.get(item, 0)) + 1
			stats["mined"] += 1
			m["cd"] = Time.get_ticks_msec() + 40000.0
			(m["node"] as Node3D).hide()
			g.get_tree().create_timer(40.0).timeout.connect(func() -> void: (m["node"] as Node3D).show())
			_toast("Minado: %s" % item, Color("#c0c8e0"), 1.4)

func _roll(table: Array) -> String:
	var r: float = g.lrng.randf()
	for e in table:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return table[0][0]

func inv_text() -> String:
	var parts: Array[String] = []
	for k in inv.keys():
		if int(inv[k]) > 0:
			parts.append("%s x%d" % [k, int(inv[k])])
	return ", ".join(parts)

func _add(k: String, n: int) -> void:
	inv[k] = int(inv.get(k, 0)) + n

func _sell() -> void:
	while int(inv.get("Hierro", 0)) >= 3:
		_add("Hierro", -3)
		_add("Lingote", 1)
		stats["crafted"] += 1
	while int(inv.get("Lingote", 0)) >= 2 and int(inv.get("Carbon", 0)) >= 1 and g.armor < 3:
		_add("Lingote", -2)
		_add("Carbon", -1)
		g.armor += 1
		stats["crafted"] += 1
		_toast("Chaleco crafteado: +1 escudo", Color("#5afbe6"))
	while int(inv.get("Oro", 0)) >= 2 and int(inv.get("Diamante", 0)) >= 1:
		_add("Oro", -2)
		_add("Diamante", -1)
		_add("Joya", 1)
		stats["crafted"] += 1
	var total := 0
	for k in inv.keys():
		total += int(PRICES.get(k, 0)) * int(inv[k])
	if total > 0:
		var txt := inv_text()
		inv.clear()
		g.add_cash(total)
		stats["sold"] += 1
		_toast("Vendido: %s\n+$%d" % [txt, total], Color("#ffd23a"), 3.0)
	elif g.cash >= 300 and g.armor < 3:
		g.cash -= 300
		g.armor += 1
		stats["sold"] += 1
		_toast("Compraste un escudo (-$300)", Color("#5afbe6"))
	else:
		_toast("Nada que vender. Mina, pesca o cosecha.", Color("#b4e9e4"))
	g._save_game()

# ---------- Pesca ----------
func _fish_tap(m: Dictionary) -> void:
	match fish_state:
		"":
			fish_state = "wait"
			fish_t = g.lrng.randf_range(1.2, 3.2)
			_toast("Cana lanzada...", Color("#4fd0ff"), 1.2)
		"wait":
			fish_state = ""
			_toast("Muy pronto, se asusto", Color("#ff9a6b"), 1.2)
		"bite":
			fish_state = ""
			var f := _roll(FISH_TABLE)
			_add(f, 1)
			stats["fished"] += 1
			_toast("¡Pescaste: %s! (vale $%d)" % [f, PRICES[f]], Color("#4fd0ff"), 2.0)

func _update_fish(dt: float) -> void:
	if fish_state == "wait":
		fish_t -= dt
		if fish_t <= 0.0:
			fish_state = "bite"
			fish_t = 0.9
			_toast("¡PICO! ¡Pulsa Q!", Color("#ffffff"), 0.9)
	elif fish_state == "bite":
		fish_t -= dt
		if fish_t <= 0.0:
			fish_state = ""
			_toast("Se escapo", Color("#ff9a6b"), 1.2)

# ---------- Huerto ----------
func _garden_tap(m: Dictionary) -> void:
	match int(m["state"]):
		0:
			if g.cash >= 20:
				g.cash -= 20
				m["state"] = 1
				m["t"] = 0.0
				_toast("Semilla plantada (45 s)", Color("#7dff7d"), 1.2)
			else:
				_toast("Faltan $20", Color("#ff9a6b"), 1.2)
		2:
			m["state"] = 0
			_add("Cosecha", 1)
			(m["mesh"] as MeshInstance3D).scale = Vector3(1, 1, 1)
			_toast("Cosecha recogida (vale $90)", Color("#7dff7d"), 1.4)

func _update_gardens(dt: float) -> void:
	for m in markers:
		if m["type"] != "garden":
			continue
		if int(m["state"]) == 1:
			m["t"] = float(m["t"]) + dt
			var f := clampf(float(m["t"]) / 45.0, 0.0, 1.0)
			(m["mesh"] as MeshInstance3D).scale = Vector3(1, 1.0 + f * 5.0, 1)
			if f >= 1.0:
				m["state"] = 2
				(m["mesh"] as MeshInstance3D).material_override = _glow(Color("#7dff7d"), 1.4)

# ---------- Mascota ----------
func _build_pet() -> void:
	pet = Node3D.new()
	add_child(pet)
	var body := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.45, 0.4, 0.9)
	body.mesh = b
	body.material_override = _glow(Color("#c98a4b"), 0.2)
	pet.add_child(body)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.36, 0.34, 0.36)
	head.mesh = hb
	head.position = Vector3(0, 0.25, -0.55)
	head.material_override = _glow(Color("#d9a066"), 0.2)
	pet.add_child(head)
	pet.position = (g.player as Node3D).position

func _update_pet(dt: float, subject: Node3D) -> void:
	if pet == null:
		return
	var target := subject.position + Vector3(2.0, -0.4, 2.0)
	target.y = 0.3
	pet.position = pet.position.lerp(target, 1.0 - exp(-4.0 * dt))
	var d := target - pet.position
	d.y = 0.0
	if d.length() > 0.2:
		pet.rotation.y = lerp_angle(pet.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * dt))
	pet.position.y = 0.3 + absf(sin(Time.get_ticks_msec() * 0.01)) * 0.08

func coin_bonus_radius() -> float:
	return float(ups.get("iman", 0)) * 0.8 + (3.0 if pet_on else 0.0)

# ---------- Portales / viaje ----------
func _update_trip(dt: float, subject: Node3D) -> void:
	for m in markers:
		if m["type"] != "portal":
			continue
		(m["mesh"] as MeshInstance3D).rotate_object_local(Vector3.UP, dt * 1.5)
		if trip_cd <= 0.0 and trip_t <= 0.0 and subject.position.distance_to((m["pos"] as Vector3) + Vector3(0, 1, 0)) < 3.2:
			trip_t = 0.0
			trip_cd = 30.0
			stats["tripped"] += 1
			var line: String = ENTITY_LINES[g.lrng.randi() % ENTITY_LINES.size()]
			_toast("PORTAL · " + line, Color("#d98cff"), 4.0)
			speak(line)
	if trip_t > 0.0:
		trip_t -= dt
	trip_amt = lerpf(trip_amt, 1.0 if trip_t > 0.0 else 0.0, 1.0 - exp(-2.5 * dt))
	overlay.visible = trip_amt > 0.01
	overlay_mat.set_shader_parameter("amt", trip_amt)

# ---------- Mejoras roguelike ----------
func open_upgrades() -> void:
	var ids: Array = UPGRADES.keys()
	ids.shuffle()
	menu_opts = ids.slice(0, 3)
	if g.selftest:
		_pick(0)
		return
	menu_open = true
	var lines := "ELIGE UNA MEJORA\n\n"
	for i in menu_opts.size():
		lines += "[%d]  %s  -  %s\n" % [i + 1, UPGRADES[menu_opts[i]][0], UPGRADES[menu_opts[i]][1]]
	lines += "\n(toca el tercio izquierdo / central / derecho)" if g.touch else "\n(pulsa 1, 2 o 3)"
	menu_label.text = lines
	menu_label.show()
	if g.tc != null:
		g.tc.set_modal(true)

func _pick(i: int) -> void:
	var id: String = menu_opts[i]
	ups[id] = int(ups.get(id, 0)) + 1
	if id == "blindaje":
		g.armor += 1
	menu_open = false
	menu_label.hide()
	if g.tc != null:
		g.tc.set_modal(false)
	_toast("Mejora: " + UPGRADES[id][0], Color("#ffd23a"), 2.5)
	g._save_game()

func _input(ev: InputEvent) -> void:
	if not menu_open:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var idx := int(ev.keycode) - int(KEY_1)
		if idx >= 0 and idx < menu_opts.size():
			_pick(idx)
	elif ev is InputEventScreenTouch and ev.pressed:
		var w := get_viewport().get_visible_rect().size.x
		_pick(clampi(int(ev.position.x / (w / 3.0)), 0, menu_opts.size() - 1))

# ---------- Guardado ----------
func to_dict() -> Dictionary:
	return {"inv": inv, "stats": stats, "ups": ups, "chap": chap, "pet": pet_on}

func from_dict(d: Dictionary) -> void:
	inv = d.get("inv", {})
	for k in d.get("stats", {}):
		stats[k] = int(d["stats"][k])
	ups = d.get("ups", {})
	chap = int(d.get("chap", 0))
	if bool(d.get("pet", false)):
		pet_on = true
		_build_pet()
		for m in markers:
			if m["type"] == "pet":
				(m["node"] as Node3D).hide()
				m["cd"] = Time.get_ticks_msec() + 3600000.0 * 24.0

func level_hack() -> void:
	## autoprueba: ejercita todas las acciones sin pasar por la entrada
	g.level = maxi(g.level, 3)
	for m in markers:
		match m["type"]:
			"ore", "bank":
				_hold_done(m)
			"shop":
				_hold_done(m)
				_tap(m)
			"fish":
				_fish_tap(m)
				fish_state = "bite"
				_fish_tap(m)
			"garden":
				_garden_tap(m)
				m["state"] = 2
				_garden_tap(m)
			"pet":
				_tap(m)
	_sell()
	trip_t = 0.0
	for m in markers:
		if m["type"] == "portal":
			(g.player as Node3D).position = (m["pos"] as Vector3) + Vector3(0, 1, 0)
			g.driving = false
			_update_trip(0.1, g.player)
			break
	print("LIFE stats=", stats, " inv=", inv, " chap=", chap, " trip=", trip_t, " pet=", pet_on, " armor=", g.armor)

func house_test() -> void:
	var cash0: int = g.cash
	_enter_house(DOORS[0])
	await g.get_tree().physics_frame
	await g.get_tree().physics_frame
	var in_pos: Vector3 = g.player.global_position
	print("HOUSE entrar: pos=%s dentro=%s" % [in_pos.snapped(Vector3(0.1, 0.1, 0.1)), inside])
	var floor_ok: bool = in_pos.distance_to(INT) < 7.0 and in_pos.y > -0.5
	for m in markers:
		if m["type"] == "loot":
			_hold_done(m)
			break
	print("HOUSE robo: cash %d -> %d robbed=%d" % [cash0, g.cash, stats["robbed"]])
	inside_t = 9.5
	update(0.1, g.player)
	print("HOUSE alarma=%s buscado=%d" % [alarm, g.wanted])
	_exit_house()
	await g.get_tree().physics_frame
	print("HOUSE salir: pos=%s dentro=%s" % [g.player.global_position.snapped(Vector3(0.1, 0.1, 0.1)), inside])
	print("HOUSE resultado: ", "PASS" if (floor_ok and g.cash > cash0 and alarm and not inside and g.player.global_position.x < -5.0) else "FAIL")
	g.get_tree().quit()
