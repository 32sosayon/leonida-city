class_name PerfGovernor
extends Node
## Calidad adaptativa: niveles BAJO / MEDIO / ALTO + resolucion dinamica (DRS) hacia 60 fps,
## benchmark inicial y MODO CINE (24 fps, desenfoque de movimiento radial, grading, grano, vineta, letterbox).

const NAMES := ["BAJO", "MEDIO", "ALTO"]
const SCALE_CAP := [0.7, 0.85, 1.0]
const CINE_SHADER := "shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float blur = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = vec2(0.5) - uv;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float t = float(i) / 5.0;
		c += texture(scr, uv + dir * blur * t * 0.07).rgb;
	}
	c /= 6.0;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, c * vec3(1.10, 1.0, 0.88), smoothstep(0.5, 1.0, l) * 0.55);
	c = mix(c, c * vec3(0.88, 1.0, 1.12), (1.0 - smoothstep(0.0, 0.45, l)) * 0.55);
	c = (c - 0.5) * 1.12 + 0.5;
	float v = smoothstep(0.95, 0.3, distance(uv, vec2(0.5)));
	c *= mix(0.55, 1.0, v);
	float g = fract(sin(dot(uv * 1000.0 + TIME, vec2(12.9898, 78.233))) * 43758.5453);
	c += (g - 0.5) * 0.045;
	COLOR = vec4(c, 1.0);
}"

var viewport: Viewport
var sun: DirectionalLight3D
var env: Environment
var cine := false
var level := 2
var forced := -1
var scale3d := 1.0
var acc := 0.0
var frames := 0
var cooldown := 3.0
var bench_done := false
var bench_text := "benchmark en curso"
var fps_now := 60.0
var ms_now := 16.0
var bars: Array[ColorRect] = []
var fx: ColorRect
var fx_mat: ShaderMaterial
var on_quality: Callable
var blur_target := 0.0

func setup(vp: Viewport, sun_light: DirectionalLight3D, environment: Environment) -> void:
	viewport = vp
	sun = sun_light
	env = environment
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	fx = ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_mat = ShaderMaterial.new()
	fx_mat.shader = Shader.new()
	(fx_mat.shader as Shader).code = CINE_SHADER
	fx.material = fx_mat
	fx.hide()
	layer.add_child(fx)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_left = 0.0
		b.anchor_right = 1.0
		b.anchor_top = 0.0 if i == 0 else 0.875
		b.anchor_bottom = 0.125 if i == 0 else 1.0
		b.hide()
		layer.add_child(b)
		bars.append(b)
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	level = 1 if (OS.has_feature("mobile") or adapter.contains("intel")) else 2
	scale3d = SCALE_CAP[level]
	Engine.max_fps = 60
	_apply()

func set_cine(on: bool) -> void:
	cine = on
	Engine.max_fps = 24 if on else 60
	fx.visible = on
	for b in bars:
		b.visible = on
	viewport.scaling_3d_scale = 1.0 if on else scale3d

func toggle_cine() -> void:
	set_cine(not cine)

func cycle_quality() -> String:
	forced += 1
	if forced > 2:
		forced = -1
	if forced >= 0:
		level = forced
		scale3d = SCALE_CAP[level]
		_apply()
		return NAMES[level]
	return "AUTO"

func set_motion(v: float) -> void:
	blur_target = clampf(v, 0.0, 1.0)

func status_text() -> String:
	var q := "CINE 24" if cine else "%s%s %d%%" % [NAMES[level], "" if forced < 0 else "*", int(scale3d * 100.0)]
	return "%d fps · %.1f ms · %s" % [int(fps_now), ms_now, q]

func _apply() -> void:
	if sun != null:
		sun.shadow_enabled = level >= 2
	if env != null:
		env.glow_enabled = level >= 1
	viewport.msaa_3d = Viewport.MSAA_2X if level >= 2 else Viewport.MSAA_DISABLED
	if on_quality.is_valid():
		on_quality.call(level)
	if not cine:
		viewport.scaling_3d_scale = scale3d

func _process(dt: float) -> void:
	if cine:
		fx_mat.set_shader_parameter("blur", lerpf(float(fx_mat.get_shader_parameter("blur")), blur_target, 1.0 - exp(-6.0 * dt)))
	acc += dt
	frames += 1
	if acc < 1.0:
		return
	fps_now = float(frames) / acc
	ms_now = 1000.0 * acc / float(frames)
	acc = 0.0
	frames = 0
	if cine:
		return
	cooldown -= 1.0
	if not bench_done and cooldown <= 0.0:
		bench_done = true
		bench_text = "benchmark inicial: %d fps en %s" % [int(fps_now), NAMES[level]]
	if cooldown > 0.0 or forced >= 0:
		return
	if fps_now < 52.0:
		if scale3d > 0.62:
			scale3d = maxf(0.62, scale3d - 0.1)
		elif level > 0:
			level -= 1
			scale3d = SCALE_CAP[level]
		cooldown = 2.0
		_apply()
	elif fps_now > 58.0 and (scale3d < SCALE_CAP[level] or level < 2):
		if scale3d < SCALE_CAP[level]:
			scale3d = minf(SCALE_CAP[level], scale3d + 0.05)
		else:
			level += 1
			scale3d = 0.8 * SCALE_CAP[level]
		cooldown = 6.0
		_apply()
