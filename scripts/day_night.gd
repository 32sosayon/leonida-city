class_name DayNight
extends Node
## Ciclo día/noche estilo atardecer rosa: cielo procedural, sol, luna, niebla y brillo (glow).

var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var hour := 19.2   # Vice City: arranca en el atardecer icónico
var rate := 1.0 / 75.0
var night := 0.0

# hora, cenit, horizonte, color sol, energia sol, ambiente, niebla
# Paleta Vice City: cielo tropical turquesa de día, atardecer rosa/magenta, noche azul/índigo con neon
const KEYS := [
	[0.0,  "#02041a", "#0a0e38", "#6070ff", 0.0,  0.22, "#080c2a"],
	[5.0,  "#0d0a2e", "#3a1a60", "#ff7a5a", 0.0,  0.28, "#2a1050"],
	[6.5,  "#2a4a9a", "#ff7040", "#ffaa50", 0.85, 0.48, "#e88060"],
	[9.0,  "#1a9adc", "#70e8f0", "#fff5d0", 1.5,  0.72, "#90d8e8"],
	[13.0, "#0a88cc", "#44d8f0", "#ffffff", 1.75, 0.82, "#70c8e0"],
	[16.5, "#1a70b8", "#f8c060", "#ffd880", 1.5,  0.68, "#f0c080"],
	[18.5, "#883088", "#ff5050", "#ff8830", 1.2,  0.58, "#e06060"],
	[19.4, "#4a2a80", "#e8604a", "#ff6a48", 0.7,  0.46, "#c06a7a"],
	[20.3, "#1a0a40", "#7020a0", "#ff50a0", 0.1,  0.35, "#501080"],
	[21.5, "#060820", "#180e48", "#5060ff", 0.0,  0.28, "#100c38"],
	[24.0, "#02041a", "#0a0e38", "#6070ff", 0.0,  0.22, "#080c2a"]
]

func setup(parent: Node3D) -> void:
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.18
	sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 30.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 1.4
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.85
	env.glow_normalized = true
	env.fog_enabled = true
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.65
	env.fog_aerial_perspective = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.3
	env.adjustment_contrast = 1.12
	env.tonemap_white = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	parent.add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("#7a8cff")
	moon.light_energy = 0.0
	parent.add_child(moon)
	apply()

func _lerp_key() -> Dictionary:
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= float(KEYS[i][0]) and hour <= float(KEYS[i + 1][0]):
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t := (hour - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
	return {
		"zen": Color(a[1]).lerp(Color(b[1]), t), "hor": Color(a[2]).lerp(Color(b[2]), t), "sun": Color(a[3]).lerp(Color(b[3]), t),
		"se": lerpf(float(a[4]), float(b[4]), t), "amb": lerpf(float(a[5]), float(b[5]), t), "fog": Color(a[6]).lerp(Color(b[6]), t)
	}

func apply() -> void:
	var k := _lerp_key()
	var day := smoothstep(6.5, 8.0, hour) * (1.0 - smoothstep(18.8, 20.5, hour))
	night = 1.0 - day
	# Curva de cielo más dramática al atardecer VC
	sky_mat.sky_curve = 0.14 + night * 0.08
	sky_mat.sky_top_color = k["zen"]
	sky_mat.sky_horizon_color = k["hor"]
	sky_mat.ground_horizon_color = (k["hor"] as Color).darkened(0.32)
	sky_mat.ground_bottom_color = (k["hor"] as Color).darkened(0.72)
	# Ambiente cálido de día, neon índigo-magenta de noche (Vice City vibes)
	var neon_night := Color(0.28, 0.08, 0.38)
	var amb_base := (k["hor"] as Color).lerp(Color(0.78, 0.84, 0.95), 0.58)
	env.ambient_light_color = amb_base.lerp(neon_night, night * 0.55)
	env.ambient_light_energy = float(k["amb"]) * 1.2 + night * 0.7
	env.fog_light_color = k["fog"]
	# Niebla más espesa de noche con tinte neon
	env.fog_density = 0.0009 + night * 0.0005
	# Saturación y glow cambian con la hora — máximo al atardecer VC
	var sunset_t := 1.0 - absf((hour - 19.2) / 1.5)
	sunset_t = clampf(sunset_t, 0.0, 1.0)
	env.adjustment_saturation = 1.12 + sunset_t * 0.12
	env.glow_intensity = 1.4 + sunset_t * 0.6 + night * 0.4
	var a := (hour - 6.2) / 13.0 * PI
	var dir := Vector3(cos(a), sin(a), 0.32).normalized()
	sun.light_color = k["sun"]
	sun.light_energy = float(k["se"]) * smoothstep(-0.04, 0.14, dir.y)
	sun.look_at_from_position(dir * 200.0, Vector3.ZERO, Vector3.UP)
	moon.light_energy = night * 0.9
	moon.look_at_from_position(Vector3(-dir.x, maxf(0.4, -dir.y), -dir.z) * 200.0, Vector3.ZERO, Vector3.UP)
	sun.visible = sun.light_energy > 0.01

func advance(dt: float) -> void:
	hour = fmod(hour + dt * rate, 24.0)
	apply()

func clock_text() -> String:
	return "%02d:%02d" % [int(hour), int((hour - floor(hour)) * 60.0)]
