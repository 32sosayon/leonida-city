class_name TouchState
extends RefCounted
## Estado tactil analogico compartido: el juego lee estos valores directamente (sin teclas WASD digitales).

static var active := false          ## true tras el primer toque real
static var move := Vector2.ZERO     ## joystick a pie (x derecha, y abajo), ya con curva y zona muerta
static var steer := 0.0             ## volante en coche, -1..1 (derecha positivo)
static var accel := 0.0             ## pedal de gas 0..1 (suavizado)
static var brake := 0.0             ## pedal de freno/reversa 0..1 (suavizado)
static var sprint := false          ## auto-correr cuando el joystick pasa de 0.92
static var ctx := ""                ## etiqueta del boton de accion contextual
static var ctx_use := true          ## true: dispara coast_use (coche) / false: coast_act (mundo)

static func reset() -> void:
	move = Vector2.ZERO
	steer = 0.0
	accel = 0.0
	brake = 0.0
	sprint = false
