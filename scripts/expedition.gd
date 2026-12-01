extends Control
signal returned
const Terrain = preload("res://scripts/craft_terrain.gd")
const GRID := Vector2i(30, 20)
const DOOR := Vector2i(14, 10)
const PORTAL := Vector2i(5, 10)
const WORLD_NAMES := ["Costa Violeta", "Sierra Craft", "Interior"]
const SHOP := Vector2i(21, 9)
var world := 0
var home_door := DOOR
var pos := Vector2(8.5, 10.5)
var blocks := [{}, {}, {}]
var people: Array[Dictionary] = []
var beasts: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var earnings := 0
var looted := {}
var touch_goal := Vector2(-1, -1)
var board := Rect2()
var unit := 1.0
var info := Label.new()
var action := Button.new()
var timer := 0.0
var note := ""
var panel := HBoxContainer.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	for x in range(2, GRID.x - 2):
		for y in range(2, GRID.y - 2):
			if x % 7 < 4 and y % 7 < 4 and y != 10:
				blocks[0][Vector2i(x,y)] = true
			if Terrain.height_at(x * 8,y * 8) > Terrain.height_at(40,80) and y != 10 and x % 6 != 0:
				blocks[1][Vector2i(x,y)] = true
	for door in [DOOR, SHOP, PORTAL]:
		blocks[0].erase(door)
		blocks[0].erase(door + Vector2i.DOWN)
	blocks[1].erase(PORTAL)
	for w in range(3):
		for i in range(4 if w < 2 else 1):
			people.append({"w":w,"p":Vector2(10.5 + i * 3, 10.5),"home":Vector2(10.5 + i * 3,10.5),"fear":0.0,"away":Vector2.ZERO,"cash":true,"phase":i * 1.6})
	info.position = Vector2(12, 6)
	add_child(info)
	panel.position = Vector2(12, 40)
	add_child(panel)
	_button("Volver", func(): returned.emit())
	_button("Dragón", func(): _summon(false))
	_button("Wither", func(): _summon(true))
	action = _button("Usar", _use)
	resized.connect(queue_redraw)

func _button(title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(80, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(callback)
	panel.add_child(b)
	return b

func _summon(wither: bool) -> void:
	if beasts.size() >= 6:
		beasts.pop_front()
	beasts.append({"w":world,"p":pos + Vector2(3,-3),"t":0.0,"cd":0.4,"wither":wither})

func _free(p: Vector2) -> bool:
	return p.x >= 0.5 and p.x <= GRID.x - 0.5 and p.y >= 0.5 and p.y <= GRID.y - 0.5 and not blocks[world].has(Vector2i(p))

func _walk(from: Vector2, delta: Vector2) -> Vector2:
	var result := from
	if _free(result + Vector2(delta.x,0)):
		result.x += delta.x
	if _free(result + Vector2(0,delta.y)):
		result.y += delta.y
	return result

func _near(tile: Vector2i) -> bool:
	return pos.distance_to(Vector2(tile) + Vector2(0.5,0.5)) < 1.8

func _context() -> String:
	if world == 2:
		if _near(DOOR): return "Salir"
		if _near(SHOP): return "Revisar caja"
	elif _near(PORTAL): return "Cruzar portal"
	elif world == 0 and (_near(DOOR) or _near(SHOP)): return "Entrar"
	for p in people:
		if p.w == world and p.cash and pos.distance_to(p.p) < 1.6: return "Robar"
	return ""

func _use() -> void:
	match _context():
		"Cruzar portal":
			world = 1 - world
			pos = Vector2(PORTAL) + Vector2(1.4,0.5)
		"Entrar":
			home_door = SHOP if _near(SHOP) else DOOR
			world = 2
			pos = Vector2(DOOR) + Vector2(1.4,0.5)
		"Salir":
			world = 0
			pos = Vector2(home_door) + Vector2(0.5,1.1)
		"Revisar caja":
			if not looted.has(home_door):
				earnings += 45 if home_door == SHOP else 18
				looted[home_door] = true
				_alarm(pos)
			else: note = "Caja vacía"
		"Robar":
			for p in people:
				if p.w == world and p.cash and pos.distance_to(p.p) < 1.6:
					p.cash = false
					earnings += 8
					_alarm(pos)
					break
	touch_goal = Vector2(-1,-1)

func _alarm(source: Vector2) -> void:
	for p in people:
		if p.w == world and source.distance_to(p.p) < 9:
			p.fear = 4.0
			p.away = source

func _burst(p: Vector2, radius: float) -> void:
	for tile in blocks[world].keys():
		if (Vector2(tile) + Vector2(0.5,0.5)).distance_to(p) < radius:
			blocks[world].erase(tile)
	flashes.append({"p":p,"r":radius,"t":0.4,"w":world})
	_alarm(p)

func _physics_process(dt: float) -> void:
	timer += dt
	var v := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	v += Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	if v.length_squared() > 0:
		touch_goal.x = -1
	elif touch_goal.x >= 0 and pos.distance_to(touch_goal) > 0.12:
		v = pos.direction_to(touch_goal)
	pos = _walk(pos, v.limit_length() * 5.0 * dt)
	for p in people:
		if p.w != world: continue
		p.fear = maxf(0.0,p.fear - dt)
		var target: Vector2 = p.home + Vector2(sin(timer * 0.6 + p.phase)*2.0,0)
		var direction: Vector2 = (p.p - p.away).normalized() if p.fear > 0 else (target - p.p).limit_length()
		if direction == Vector2.ZERO and p.fear > 0: direction = Vector2.LEFT
		p.p = _walk(p.p,direction * dt * (3.2 if p.fear > 0 else 1.0))
	for b in beasts:
		if b.w != world: continue
		b.t += dt
		b.cd -= dt
		b.p = pos + Vector2(cos(b.t),sin(b.t)) * 4.0
		if b.cd <= 0:
			b.cd = 1.6 if b.wither else 2.4
			_burst(b.p,2.7 if b.wither else 3.7)
	for i in range(flashes.size()-1,-1,-1):
		flashes[i].t -= dt
		if flashes[i].t <= 0: flashes.remove_at(i)
	var context := _context()
	action.visible = not context.is_empty()
	action.text = context
	info.text = "%s   ·   $%d   ·   %s" % [WORLD_NAMES[world],earnings,note if note != "" else "Toca el suelo para andar"]
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_E:
		_use()
		accept_event()
	elif (ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed and board.has_point(ev.position):
		touch_goal = (ev.position - board.position) / unit
		accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#11191f"))
	unit = maxf(1,minf((size.x-20)/GRID.x,(size.y-104)/GRID.y))
	board = Rect2(Vector2((size.x-GRID.x*unit)*0.5,94),Vector2(GRID)*unit)
	draw_rect(board,[Color("#3d5054"),Color("#52714d"),Color("#795d4d")][world])
	for tile in blocks[world]:
		draw_rect(Rect2(board.position+Vector2(tile)*unit,Vector2.ONE*(unit-1)),Color("#987060") if world == 0 else Color("#304e36"))
	if world != 2: _marker(PORTAL,"Portal",Color("#e99bff"))
	if world != 1:
		_marker(DOOR,"Salida" if world == 2 else "Casa",Color("#ffdf91"))
		_marker(SHOP,"Caja" if world == 2 else "Tienda",Color("#a1e5dc"))
	for p in people:
		if p.w == world: draw_circle(board.position + p.p*unit,unit*0.3,Color.CORAL if p.fear > 0 else Color.BISQUE)
	for b in beasts:
		if b.w == world:
			var c: Vector2 = board.position + b.p*unit
			if b.wither:
				for k in [-1,0,1]: draw_rect(Rect2(c+Vector2(k*0.44,-0.3)*unit,Vector2.ONE*unit*0.45),Color("#272332"))
			else:
				draw_colored_polygon(PackedVector2Array([c+Vector2(-1,-0.5)*unit,c,c+Vector2(1,-0.5)*unit,c+Vector2(0,0.65)*unit]),Color("#ff964b"))
	for flash in flashes:
		if flash.w == world: draw_arc(board.position+flash.p*unit,flash.r*unit,0,TAU,32,Color("#ffcd64"),2.0)
	draw_circle(board.position+pos*unit,unit*0.36,Color.WHITE)

func _marker(tile: Vector2i, title: String, color: Color) -> void:
	var at := board.position + Vector2(tile)*unit
	draw_rect(Rect2(at,Vector2.ONE*unit),color,false,2.0)
	draw_string(ThemeDB.fallback_font,at-Vector2(0,2),title,HORIZONTAL_ALIGNMENT_LEFT,-1,clampi(int(unit*0.55),10,20),color)
