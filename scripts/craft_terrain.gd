extends RefCounted
## Terrain height rule adapted from fogleman/Craft src/world.c (MIT).
## FastNoiseLite supplies the two deterministic simplex fractal fields.
static var continental := _field(4, 0.5)
static var relief := _field(2, 0.9)

static func _field(octaves: int, gain: float) -> FastNoiseLite:
	var field := FastNoiseLite.new()
	field.seed = 0
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX
	field.frequency = 0.01
	field.fractal_type = FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves = octaves
	field.fractal_gain = gain
	field.fractal_lacunarity = 2.0
	return field

static func height_at(x: int, z: int) -> int:
	var f := 0.5 + 0.5 * continental.get_noise_2d(x, z)
	var g := 0.5 + 0.5 * relief.get_noise_2d(-x, -z)
	return maxi(12, int(f * int(g * 32.0 + 16.0)))
