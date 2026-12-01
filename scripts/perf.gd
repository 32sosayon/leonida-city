class_name PerfGovernor
extends Node
## Rendimiento adaptativo (objetivo 60 fps en cualquier dispositivo) + modo CINE 24 fps
## (letterbox, vineta, grano y 24 fps con interpolacion de fisica).

const CINE_SHADER := "shader_type canvas_item;
uniform float amt = 1.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	float v = smoothstep(0.95, 0.25, distance(uv, vec2(0.5)));
	float g = fract(sin(dot(uv * 1000.0 + TIME, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(0.0, 0.0, 0.0, (1.0 - v) * 0.55 * amt + (g - 0.5) * 0.06 * amt);
}"

var viewport: Viewport
var sun: DirectionalLight3D
var cine := false
var level := 2            # 0 bajo, 1 medio, 2 alto
var scale3d := 1.0
var acc := 0.0
var frames := 0
var cooldown := 3.0
var bars: Array[ColorRect] = []
var fx: ColorRect
var on_quality: Callable

func setup(vp: Viewport, sun_light: DirectionalLight3D) -> void:
	viewport = vp
	sun = sun_light
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	fx = ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	(m.shader as Shader).code = CINE_SHADER
	fx.material = m
	fx.hide()
	layer.add_child(fx)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_left = 0.0
		b.anchor_right = 1.0
		b.anchor_top = 0.0 if i == 0 else 0.88
		b.anchor_bottom = 0.12 if i == 0 else 1.0
		b.hide()
		layer.add_child(b)
		bars.append(b)
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	level = 0 if (OS.has_feature("mobile") or adapter.contains("intel")) else 2
	_apply_level()
	Engine.max_fps = 60

func set_cine(on: bool) -> void:
	cine = on
	Engine.max_fps = 24 if on else 60
	fx.visible = on
	for b in bars:
		b.visible = on

func toggle_cine() -> void:
	set_cine(not cine)

func _apply_level() -> void:
	if sun != null:
		sun.shadow_enabled = level >= 1
	if on_quality.is_valid():
		on_quality.call(level)
	viewport.scaling_3d_scale = scale3d

func _process(dt: float) -> void:
	if cine:
		return
	acc += dt
	frames += 1
	cooldown -= dt
	if acc < 1.5:
		return
	var fps := float(frames) / acc
	acc = 0.0
	frames = 0
	if cooldown > 0.0:
		return
	if fps < 52.0:
		if scale3d > 0.62:
			scale3d = maxf(0.62, scale3d - 0.1)
		elif level > 0:
			level -= 1
		cooldown = 2.5
		_apply_level()
	elif fps > 58.5 and (scale3d < 1.0 or level < 2):
		if scale3d < 1.0:
			scale3d = minf(1.0, scale3d + 0.05)
		else:
			level += 1
		cooldown = 8.0
		_apply_level()
