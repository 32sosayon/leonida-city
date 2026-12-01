class_name CostaLook
extends Node
## Look propio de Costa Violeta: cielo shader (estrellas, aurora, planeta con anillo), luciernagas
## violetas y niebla/brillo ajustados. Todo generado por codigo.

const SKY := "shader_type sky;
uniform vec3 top : source_color = vec3(0.1, 0.1, 0.3);
uniform vec3 hor : source_color = vec3(0.9, 0.4, 0.4);
uniform float night = 0.0;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(hor, top, pow(h, 0.55));
	if (d.y < 0.0) {
		c = mix(hor, hor * 0.25, clamp(-d.y * 4.0, 0.0, 1.0));
	}
	if (d.y > 0.0) {
		vec2 p = d.xz / (d.y + 0.35) * 55.0;
		vec2 cell = floor(p);
		float s = step(0.985, h21(cell));
		float tw = 0.6 + 0.4 * sin(TIME * 2.0 + h21(cell + 3.0) * 6.28);
		c += vec3(s * tw) * night * smoothstep(0.05, 0.4, d.y);
		float a = sin(d.x * 5.0 + TIME * 0.15 + sin(d.z * 3.0 + TIME * 0.1) * 1.5) * 0.5 + 0.5;
		float band = smoothstep(0.45, 0.95, a) * exp(-abs(d.y - 0.38) * 7.0);
		c += mix(vec3(0.9, 0.2, 0.8), vec3(0.2, 0.9, 0.8), a) * band * night * 0.55;
	}
	vec3 pd = normalize(vec3(0.45, 0.32, -0.83));
	float dp = dot(d, pd);
	float planet = smoothstep(0.9965, 0.9975, dp);
	c = mix(c, vec3(0.95, 0.65, 0.85) * (0.5 + 0.5 * dp), planet * (0.35 + 0.65 * night));
	vec3 side = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
	vec3 up2 = cross(side, pd);
	vec3 rel = d - pd * dp;
	float rx = dot(rel, side);
	float ry = dot(rel, up2) * 3.2;
	float rr = sqrt(rx * rx + ry * ry);
	float ring = smoothstep(0.045, 0.05, rr) * (1.0 - smoothstep(0.065, 0.07, rr)) * step(0.0, dp);
	c = mix(c, vec3(1.0, 0.85, 0.95), ring * 0.7 * (0.3 + 0.7 * night));
	COLOR = c;
}"

var cycle: DayNight
var mat: ShaderMaterial
var flies: CPUParticles3D

func setup(day: DayNight, follow: Node3D) -> void:
	cycle = day
	mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	(mat.shader as Shader).code = SKY
	day.env.sky.sky_material = mat
	day.env.fog_aerial_perspective = 0.55
	day.env.fog_sky_affect = 0.8
	day.env.glow_bloom = 0.3
	day.env.adjustment_saturation = 1.22
	day.env.adjustment_contrast = 1.08
	flies = CPUParticles3D.new()
	flies.amount = 70
	flies.lifetime = 7.0
	flies.local_coords = false
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(28, 4, 28)
	flies.direction = Vector3(0, 1, 0)
	flies.spread = 180.0
	flies.initial_velocity_min = 0.2
	flies.initial_velocity_max = 0.8
	flies.gravity = Vector3.ZERO
	flies.scale_amount_min = 0.5
	flies.scale_amount_max = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#d98cff")
	m.emission_enabled = true
	m.emission = Color("#d98cff")
	m.emission_energy_multiplier = 3.0
	mesh.material = m
	flies.mesh = mesh
	flies.position = Vector3(0, 2.5, 0)
	follow.add_child(flies)

func _process(_dt: float) -> void:
	if cycle == null or mat == null:
		return
	var sm := cycle.sky_mat
	mat.set_shader_parameter("top", sm.sky_top_color)
	mat.set_shader_parameter("hor", sm.sky_horizon_color)
	mat.set_shader_parameter("night", cycle.night)
