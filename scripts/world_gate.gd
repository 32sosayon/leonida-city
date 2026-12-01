extends CanvasLayer
## Side expedition. Keeping the original scene paused preserves its vehicles, missions and inventory.
const Expedition = preload("res://scripts/expedition.gd")
var trip: Control
var launch := Button.new()
var previous_mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	launch.text = "Mundos"
	launch.position = Vector2(16, 100)
	launch.custom_minimum_size = Vector2(112, 50)
	launch.pressed.connect(open_trip)
	add_child(launch)

func open_trip() -> void:
	if trip != null or get_tree().paused or get_tree().current_scene == null:
		return
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	launch.hide()
	trip = Expedition.new()
	add_child(trip)
	trip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	trip.returned.connect(close_trip)
	trip.grab_focus()

func close_trip() -> void:
	if trip == null:
		return
	var host: Node = get_tree().current_scene
	if host != null and host.has_method("add_cash") and trip.earnings > 0:
		host.add_cash(trip.earnings)
	trip.queue_free()
	trip = null
	launch.show()
	get_tree().paused = false
	Input.mouse_mode = previous_mouse

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and trip != null:
			close_trip()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F8 and trip == null:
			open_trip()
			get_viewport().set_input_as_handled()
