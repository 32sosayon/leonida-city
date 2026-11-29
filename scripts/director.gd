class_name Director
extends Node
## Mantiene peatones, trafico y policia alrededor del jugador usando los nodos reales de GTA SA
## (pedNodes / roadNodes). Reparte el trabajo en el tiempo para no romper los 60 FPS.

var main: Node3D
var assets: SAAssets
var npc_target := 22
var car_target := 10
var _t := 0.0
var _k := 0
var vehicle_pool: Array = ["bravura", "landstal", "greenwoo", "sultan", "elegy", "voodoo", "savanna", "tahoma", "sabre", "remingtn", "cheetah", "banshee", "bullet", "turismo", "infernus", "zr350"]

func setup(p_main: Node3D, p_assets: SAAssets) -> void:
	main = p_main
	assets = p_assets
	var avail: Array = assets.port_data.get("availableVehicles", [])
	var pool: Array = []
	for v in avail:
		var n := str(v)
		if n != "bmx" and n != "copcarla":
			pool.append(n)
	if not pool.is_empty():
		vehicle_pool = pool

func ground_at(x: float, z: float, ref_y: float) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, ref_y + 40.0, z), Vector3(x, ref_y - 40.0, z), 1)
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.8:
		return null
	return hit["position"]

func update(dt: float, ppos: Vector3, wanted: int) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.25
	_k += 1
	_prune(ppos)
	match _k % 3:
		0: _spawn_npc(ppos, wanted)
		1: _spawn_traffic(ppos)
		2: _spawn_police(ppos, wanted)

func _prune(ppos: Vector3) -> void:
	for n in main.get_tree().get_nodes_in_group("npc"):
		if n.global_position.distance_to(ppos) > 210.0 or n.global_position.y < ppos.y - 80.0:
			n.queue_free()
	for c in main.get_tree().get_nodes_in_group("vehicle"):
		if c == main.player.in_car or c.get("driven") == true:
			continue
		if c.get("ai_mode") == "none":
			if c.global_position.distance_to(ppos) > 420.0:
				c.queue_free()
			continue
		var lim := 300.0 if c.get("ai_mode") == "traffic" else 360.0
		if c.global_position.distance_to(ppos) > lim or c.global_position.y < ppos.y - 80.0:
			c.queue_free()
		elif c.get("ai_mode") == "police" and main.wanted_level == 0 and c.global_position.distance_to(ppos) > 160.0:
			c.queue_free()

var _grid := {}
func _build_grid(key: String, nodes: Array) -> void:
	var g := {}
	for n in nodes:
		var k := Vector2i(int(floor(float(n[0]) / 100.0)), int(floor(float(n[2]) / 100.0)))
		if not g.has(k):
			g[k] = []
		g[k].append(n)
	_grid[key] = g

func _node_near(nodes: Array, ppos: Vector3, rmin: float, rmax: float) -> Variant:
	var key := "p" if nodes == assets.port_data.get("pedNodes", []) else "r"
	if not _grid.has(key):
		_build_grid(key, nodes)
	var g: Dictionary = _grid[key]
	var cx := int(floor(ppos.x / 100.0))
	var cz := int(floor(ppos.z / 100.0))
	var r := int(ceil(rmax / 100.0))
	var cands: Array = []
	for x in range(cx - r, cx + r + 1):
		for z in range(cz - r, cz + r + 1):
			var k := Vector2i(x, z)
			if g.has(k):
				cands.append_array(g[k])
	if cands.is_empty():
		return null
	for i in 20:
		var n: Array = cands[randi() % cands.size()]
		var d := Vector2(float(n[0]) - ppos.x, float(n[2]) - ppos.z).length()
		if d > rmin and d < rmax:
			return Vector3(float(n[0]), float(n[1]), float(n[2]))
	return null

func _spawn_npc(ppos: Vector3, wanted: int) -> void:
	var npcs := main.get_tree().get_nodes_in_group("npc")
	if npcs.size() >= npc_target:
		return
	var nodes: Array = assets.port_data.get("pedNodes", [])
	if nodes.is_empty():
		return
	var p = _node_near(nodes, ppos, 25.0, 150.0)
	if p == null:
		# pocos pedNodes cerca: caer a un punto aleatorio alrededor del jugador
		var a := randf() * TAU
		var r := randf_range(20.0, 70.0)
		p = Vector3(ppos.x + cos(a) * r, ppos.y, ppos.z + sin(a) * r)
	var g = ground_at(p.x, p.z, p.y)
	if g == null:
		return
	var n := NPC.new()
	var faction := ""
	if wanted > 0:
		var cops := 0
		for c in npcs:
			if c is NPC and c.faction == "police":
				cops += 1
		if cops < mini(wanted * 2, 6):
			faction = "police"
	var profiles: Array = assets.port_data.get("pedProfiles", [])
	n.setup(assets, faction, profiles[randi() % profiles.size()] if not profiles.is_empty() else {})
	main.add_child(n)
	n.global_position = (g as Vector3) + Vector3(0, 0.15, 0)

func _spawn_traffic(ppos: Vector3) -> void:
	var cnt := 0
	for c in main.get_tree().get_nodes_in_group("vehicle"):
		if c.get("ai_mode") == "traffic":
			cnt += 1
	if cnt >= car_target:
		return
	var nodes: Array = assets.port_data.get("roadNodes", [])
	if nodes.is_empty():
		return
	var p = _node_near(nodes, ppos, 70.0, 240.0)
	if p == null:
		return
	var g = ground_at(p.x, p.z, p.y)
	if g == null:
		return
	var car := Car.new()
	if car.setup(assets, str(vehicle_pool[randi() % vehicle_pool.size()]), -1, "traffic"):
		main.add_child(car)
		car.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), (g as Vector3) + Vector3(0, 0.75, 0))

func _spawn_police(ppos: Vector3, wanted: int) -> void:
	if wanted <= 0:
		return
	var cnt := 0
	for c in main.get_tree().get_nodes_in_group("vehicle"):
		if c.get("ai_mode") == "police":
			cnt += 1
	if cnt >= mini(1 + wanted, 6):
		return
	var nodes: Array = assets.port_data.get("roadNodes", [])
	if nodes.is_empty():
		return
	var p = _node_near(nodes, ppos, 90.0, 200.0)
	if p == null:
		return
	var g = ground_at(p.x, p.z, p.y)
	if g == null:
		return
	var car := Car.new()
	if car.setup(assets, "copcarla", -1, "police"):
		main.add_child(car)
		car.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), (g as Vector3) + Vector3(0, 0.75, 0))
