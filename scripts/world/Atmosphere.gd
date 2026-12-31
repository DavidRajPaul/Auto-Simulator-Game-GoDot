class_name Atmosphere
extends Node
## Day/night and monsoon look, driven by GameState's shift clock and weather (GDD §3):
## Agni Nakshatram noon glare → golden Marina sunset → night; rain = overcast, denser fog.
## Headlights (group "headlight") switch on at dusk or in rain.

const SUNRISE_MIN: float = 360.0 # 6:00 over the sea
const SUNSET_MIN: float = 1110.0 # 18:30
const MAX_ELEVATION_DEG: float = 72.0
const LOW_SUN_SHADOW_H: float = 0.26 # sun height where low-sun shadows start fading
const LOW_SUN_SHADOW_OFF_H: float = 0.13 # and are gone (shadow pass off)
const UPDATE_INTERVAL_S: float = 0.25
## The sun only moves in coarse steps, eased over SUN_EASE_S. A sun that creeps every frame
## (or every 0.25 s) makes shadow-map texels crawl — the "fast moving shadows" seen from the
## cockpit. Stepping it rarely keeps shadows rock-steady between steps.
const SUN_STEP_DEG: float = 3.0
const SUN_EASE_S: float = 2.5
## Chennai sky (shaders/chennai_sky.gdshader): humid haze horizon, drifting cumulus, monsoon
## overcast, dusk tints, stars. Clouds come from one seamless noise texture generated once.
## Oct 31 device test: the old ProceduralSkyMaterial cover (alpha 0.24) showed no clouds at all.
const SKY_SHADER: Shader = preload("res://shaders/chennai_sky.gdshader")
const CLOUD_TEXTURE_SIZE: int = 512
const CLOUD_NOISE_SEED: int = 13080
## Cloud cover 0..1: scattered fair-weather cumulus on dry days, closed overcast in the monsoon.
const COVERAGE_RAIN: float = 0.97
const MOON_CYCLE_DAYS: int = 7
const MOON_EARLY_MIN: float = 420.0 # Moonrise after sunrise: half moon, up by the afternoon.
const MOON_LATE_MIN: float = 840.0 # Moonrise about 8 PM: just past full.
## Each day picks a sky: [cumulus cover, cirrus amount]. Some days are clear blue, some carry the
## high cirrus that makes the best sunsets.
const DAY_SKIES: Array[Vector2] = [Vector2(0.34, 0.55), Vector2(0.42, 0.3), Vector2(0.27, 0.8),
	Vector2(0.46, 0.65), Vector2(0.3, 0.2), Vector2(0.38, 0.95)]
## Sky through the day, by minute (colours are sRGB hex, researched from Chennai photos and
## weather notes: docs/CHENNAI_SKY.md):
## zenith, mid, horizon on the sun's side, horizon opposite, cloud lit, cloud shade, cirrus,
## sun glow, sunlight, ambient. 0 and 1440 must match so the day wraps.
const SKY_KEYS: Array[Array] = [
	[0.0, "050a1c", "0b1430", "2a2438", "141a34", "3a4058", "12162a", "2a3048", "6a78a0", "8c9edb", "454355"],
	[300.0, "050a1c", "0b1430", "2a2438", "141a34", "3a4058", "12162a", "2a3048", "6a78a0", "8c9edb", "454355"],
	[330.0, "0f1f4f", "2a3f7a", "e08a5a", "5a5a8c", "8a6f8a", "2a2f52", "e8907a", "ff9a60", "a89ac0", "4c4a60"],
	[360.0, "2a55a0", "7aa0d0", "ffb070", "c8b4d0", "ffd0a8", "7a6f90", "ffb090", "ffa050", "ffb070", "6a5e62"],
	[400.0, "1f5ebf", "5a9ae6", "f2e0c0", "cfe0f0", "fff4e4", "9fb0cc", "fff0e0", "ffd8a0", "ffe2b8", "6c6c76"],
	[480.0, "1a56bd", "4a92e8", "d4e8f6", "cde4f5", "ffffff", "aebfd8", "ffffff", "ffe8c0", "fff6e6", "6b6b78"],
	[720.0, "2460c0", "5a9cea", "dfeaf2", "d8e8f2", "ffffff", "b4c2d8", "f4f8ff", "ffeecc", "fffaf0", "6b6b78"],
	[960.0, "1d58b8", "5494e4", "efe8d4", "d0e4f2", "fffaf0", "a6b4cc", "fff6e8", "ffe0b0", "ffeed6", "6c6a74"],
	[1050.0, "2a5ab0", "6f9ad8", "ffd090", "d8d0dc", "ffe6bc", "8f8fb0", "ffd8a0", "ffc070", "ffc080", "746660"],
	[1095.0, "2f4f9c", "8a88c0", "ff8a3c", "e0a8b8", "ffb070", "6a5a8c", "ff8a50", "ff9040", "ff9a58", "7a5e5e"],
	[1110.0, "2a3f8a", "9a6fa8", "ff5a1e", "d88aa8", "ff8048", "4a3a6c", "ff4a3a", "ff6a20", "ff8040", "6e5462"],
	[1125.0, "1c2a6c", "6a4a90", "e8481f", "7a5a96", "d04a5a", "2e2650", "ff3a5a", "ff5030", "b06a70", "564a66"],
	[1140.0, "101c52", "34347a", "a03c50", "3a3f78", "5a3a6a", "1c1c3c", "8a3a70", "c04040", "8c8ccc", "4a4660"],
	[1165.0, "070f30", "121e4c", "32284c", "1a2244", "2a2c48", "10142a", "30284c", "6a5a90", "8c9edb", "454355"],
	[1200.0, "050a1c", "0b1430", "2a2438", "141a34", "3a4058", "12162a", "2a3048", "6a78a0", "8c9edb", "454355"],
	[1440.0, "050a1c", "0b1430", "2a2438", "141a34", "3a4058", "12162a", "2a3048", "6a78a0", "8c9edb", "454355"],
]

## Colour grade through the day: minute, brightness, contrast, saturation. Warm golden hours are
## richer, noon stays restrained (glare), night is a little muted. 0 and 1440 must match.
const GRADE_KEYS: Array[Array] = [
	[0.0, 1.02, 1.06, 1.02],
	[300.0, 1.02, 1.06, 1.02],
	[390.0, 1.01, 1.05, 1.14], # sunrise
	[720.0, 1.0, 1.08, 1.08], # noon
	[960.0, 1.0, 1.08, 1.1],
	[1095.0, 1.0, 1.1, 1.18], # golden evening
	[1200.0, 1.02, 1.06, 1.02], # night
	[1440.0, 1.02, 1.06, 1.02],
]
## Soft glow on lamps, signals and bright sky only (values above the HDR threshold).
const GLOW_INTENSITY: float = 0.4
const GLOW_BLOOM: float = 0.05
const GLOW_HDR_THRESHOLD: float = 1.0
const GLOW_INTENSITY_LIT: float = 0.55
const GLOW_HDR_THRESHOLD_LIT: float = 0.85
const LUT_SIZE: int = 17

static var _film_lut: ImageTexture3D

## The film look, as a 3D colour table: a gentle S-curve, teal shadows, warm highlights.
static func film_colour(c: Color) -> Color:
	var v: Vector3 = Vector3(c.r, c.g, c.b)
	v = v.lerp(v * v * (Vector3.ONE * 3.0 - v * 2.0), 0.28)
	var l: float = v.dot(Vector3(0.2126, 0.7152, 0.0722))
	v += Vector3(-0.022, 0.008, 0.032) * (1.0 - l) * (1.0 - l)
	v += Vector3(0.034, 0.01, -0.03) * l * l
	return Color(clampf(v.x, 0.0, 1.0), clampf(v.y, 0.0, 1.0), clampf(v.z, 0.0, 1.0))

static func film_lut() -> ImageTexture3D:
	var slices: Array[Image] = []
	var k: float = 1.0 / float(LUT_SIZE - 1)
	for b: int in LUT_SIZE:
		var img: Image = Image.create_empty(LUT_SIZE, LUT_SIZE, false, Image.FORMAT_RGB8)
		for g: int in LUT_SIZE:
			for r: int in LUT_SIZE:
				img.set_pixel(r, g, film_colour(Color(r * k, g * k, b * k)))
		slices.append(img)
	var tex: ImageTexture3D = ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, LUT_SIZE, LUT_SIZE, LUT_SIZE, false, slices)
	return tex

@export var environment_path: NodePath
@export var sun_path: NodePath

var _env: Environment
var _sun: DirectionalLight3D
var _sky: ShaderMaterial
var _cloud_texture: NoiseTexture2D
var _timer: float = 0.0
var _rain_blend: float = 0.0
var _base_fog_density: float = 0.0028
var _sun_target: Vector3 = Vector3.ZERO
var _sun_dir: Vector3 = Vector3.ZERO

func _ready() -> void:
	var we: WorldEnvironment = get_node_or_null(environment_path) as WorldEnvironment
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	if we != null:
		_env = we.environment
		_base_fog_density = _env.fog_density
		# The sky draws its own horizon air. Fog over the sky turned the whole dome grey.
		_env.fog_sky_affect = 0.0
		if _env.sky != null:
			# The sky resource can be shared between scenes; only modify our copy.
			_env.sky = _env.sky.duplicate() as Sky
			_sky = ShaderMaterial.new()
			_sky.shader = SKY_SHADER
			_env.sky.sky_material = _sky
			# Ambient is a colour and reflections are off (Env), so the sky never feeds a radiance
			# cubemap; keep it tiny and incremental in case a later change turns one on.
			_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
			_env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
			_setup_clouds()
	_rain_blend = 1.0 if GameState.is_raining else 0.0
	apply(GameState.shift_minute, _rain_blend)

## Deterministic, asset-free cloud noise, generated asynchronously by Godot; mipmapped so the
## distant cloud layer near the horizon doesn't shimmer.
func _setup_clouds() -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = CLOUD_NOISE_SEED
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.014
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.5
	_cloud_texture = NoiseTexture2D.new()
	_cloud_texture.width = CLOUD_TEXTURE_SIZE
	_cloud_texture.height = CLOUD_TEXTURE_SIZE
	_cloud_texture.seamless = true
	_cloud_texture.generate_mipmaps = true
	_cloud_texture.noise = noise
	_sky.set_shader_parameter("cloud_noise", _cloud_texture)

func _process(delta: float) -> void:
	_rain_blend = move_toward(_rain_blend, 1.0 if GameState.is_raining else 0.0, delta * 0.25)
	_timer += delta
	if _timer >= UPDATE_INTERVAL_S:
		_timer = 0.0
		apply(GameState.shift_minute, _rain_blend)
	_ease_sun(delta)

func _ease_sun(delta: float) -> void:
	if _sun == null or _sun_target == Vector3.ZERO:
		return
	if _sun_dir == Vector3.ZERO:
		_sun_dir = _sun_target
	elif _sun_dir.is_equal_approx(_sun_target):
		return
	else:
		_sun_dir = _sun_dir.slerp(_sun_target, clampf(delta / SUN_EASE_S * 3.0, 0.0, 1.0)).normalized()
		if _sun_dir.angle_to(_sun_target) < 0.002:
			_sun_dir = _sun_target
	_sun.global_transform = Transform3D(Basis.looking_at(-_sun_dir, Vector3.UP if absf(_sun_dir.y) < 0.99 else Vector3.FORWARD), _sun.global_position)

## Where the moon is. It rises later each day and its phase changes, staying between a half
## moon and just past full, so a night shift nearly always has one to see.
static func moon_direction(minute: float, game_day: int) -> Vector3:
	var cycle: int = posmod(game_day, MOON_CYCLE_DAYS * 2)
	var age: float = float(mini(cycle, MOON_CYCLE_DAYS * 2 - cycle)) / float(MOON_CYCLE_DAYS)
	var rise: float = SUNRISE_MIN + lerpf(MOON_LATE_MIN, MOON_EARLY_MIN, age)
	var t: float = fposmod(minute - rise, 1440.0) / (SUNSET_MIN - SUNRISE_MIN)
	return Vector3(cos(PI * t), sin(PI * t) * sin(deg_to_rad(MAX_ELEVATION_DEG)) if t <= 1.9 else -0.3, -0.3).normalized()

## 0 at the horizon → 1 at noon; slightly negative through twilight, -0.3 at night.
static func sun_height(minute: float) -> float:
	var t: float = (minute - SUNRISE_MIN) / (SUNSET_MIN - SUNRISE_MIN)
	return maxf(sin(PI * t), -0.3) if t >= -0.5 and t <= 1.5 else -0.3

## Sky colours at this minute, blended between the two nearest SKY_KEYS.
static func sky_colours(minute: float) -> Array[Color]:
	var m: float = fposmod(minute, 1440.0)
	var i: int = 0
	while i < SKY_KEYS.size() - 2 and m >= float(SKY_KEYS[i + 1][0]):
		i += 1
	var a: Array = SKY_KEYS[i]
	var b: Array = SKY_KEYS[i + 1]
	var f: float = smoothstep(float(a[0]), float(b[0]), m)
	var out: Array[Color] = []
	for k: int in range(1, a.size()):
		out.append(Color(str(a[k])).lerp(Color(str(b[k])), f))
	return out

## (brightness, contrast, saturation) at this minute. Rain takes some colour and contrast out.
static func grade(minute: float, rain: float) -> Vector3:
	var m: float = fposmod(minute, 1440.0)
	var i: int = 0
	while i < GRADE_KEYS.size() - 2 and m >= float(GRADE_KEYS[i + 1][0]):
		i += 1
	var a: Array = GRADE_KEYS[i]
	var b: Array = GRADE_KEYS[i + 1]
	var f: float = smoothstep(float(a[0]), float(b[0]), m)
	var day_grade: Vector3 = Vector3(a[1], a[2], a[3]).lerp(Vector3(b[1], b[2], b[3]), f)
	return day_grade.lerp(Vector3(day_grade.x, 1.03, 0.92), rain)

## The Low graphics preset skips grading and glow.
func _apply_grade(minute: float, rain: float) -> void:
	var quality: int = int(GameState.settings.get("graphics", 1))
	var g: Vector3 = grade(minute, rain)
	_env.adjustment_enabled = quality > 0
	_env.adjustment_brightness = g.x
	_env.adjustment_contrast = g.y
	_env.adjustment_saturation = g.z
	_env.glow_enabled = quality > 0
	# Night and rain: a lower threshold, so sign lettering and lamps bloom (SignGlow).
	var lit: float = SignGlow.amount(minute, rain > 0.5)
	_env.glow_intensity = lerpf(GLOW_INTENSITY, GLOW_INTENSITY_LIT, lit)
	_env.glow_bloom = GLOW_BLOOM
	_env.glow_hdr_threshold = lerpf(GLOW_HDR_THRESHOLD, GLOW_HDR_THRESHOLD_LIT, lit)
	if quality > 0:
		if _film_lut == null:
			_film_lut = film_lut()
		_env.adjustment_color_correction = _film_lut

func apply(minute: float, rain: float) -> void:
	var t: float = (minute - SUNRISE_MIN) / (SUNSET_MIN - SUNRISE_MIN)
	var h: float = sun_height(minute)
	var day: float = smoothstep(-0.05, 0.25, h) # 0 night … 1 day
	var low: float = (1.0 - smoothstep(0.06, 0.42, h)) * smoothstep(-0.3, -0.1, h)
	var c: Array[Color] = sky_colours(minute)
	# True sun, below the horizon in twilight. The light itself stops just above it.
	var true_sun: Vector3 = Vector3(cos(PI * t), h * sin(deg_to_rad(MAX_ELEVATION_DEG)), 0.35).normalized()

	var moon: Vector3 = moon_direction(minute, GameState.day)

	if _sun != null:
		# East (+x) at sunrise → overhead (tilted south, +z, at 13°N) → west at sunset.
		var to_sun: Vector3 = Vector3(cos(PI * clampf(t, 0.0, 1.0)), maxf(h, 0.08) * sin(deg_to_rad(MAX_ELEVATION_DEG)), 0.35).normalized()
		if day < 0.01:
			to_sun = Vector3(-0.3, 0.8, -0.4).normalized() # Moonlight, from high when the moon is low.
			if moon.y > 0.3:
				to_sun = moon
		if _sun_target == Vector3.ZERO or _sun_target.angle_to(to_sun) >= deg_to_rad(SUN_STEP_DEG) or day < 0.01:
			var first: bool = _sun_target == Vector3.ZERO
			_sun_target = to_sun
			if first or not is_inside_tree():
				_sun_dir = to_sun
				_sun.global_transform = Transform3D(Basis.looking_at(-to_sun, Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.FORWARD), _sun.global_position)
		_sun.light_color = c[8].lerp(Color(0.9, 0.9, 0.92), rain * 0.6)
		_sun.light_energy = lerpf(0.28, 0.85, day) * lerpf(1.0, 0.35, rain)
		# Under rain cloud the sun is a diffuse glow: shadows almost vanish (Nov 14 rain pass).
		# Low sun (first / last ~30 min of daylight): the shadow map has to take in casters far up
		# the sun's long line, which cost ~50 extra draws on the Mobile renderer at 18:30 (Nov 28
		# perf pass), and those long shadows are faint in Chennai's evening haze anyway. They fade
		# out between LOW_SUN_SHADOW_H and its off point and the shadow pass stops.
		var low_fade: float = smoothstep(LOW_SUN_SHADOW_OFF_H, LOW_SUN_SHADOW_H, h)
		_sun.shadow_opacity = lerpf(1.0, 0.18, rain) * low_fade
		# ...and makes no hot spot on the wet road (it showed as a white glare near the camera).
		_sun.light_specular = lerpf(0.5, 0.04, rain)
		# Night: under the street lights moon shadows are lost in the city glow, and the shadow
		# pass is a whole extra draw of everything near the camera (Nov 15: night drew 151 / 150).
		# The Low preset has no sun shadows at all (GameState._apply_settings); this per-frame
		# update used to switch them back on.
		_sun.shadow_enabled = day > 0.02 and h > LOW_SUN_SHADOW_OFF_H and int(GameState.settings.get("graphics", 1)) > 0

	if _env != null:
		_apply_grade(minute, rain)
		# Night stays readable: sodium-lit Chennai streets, never pitch black.
		_env.ambient_light_color = c[9].lerp(Color(0.38, 0.4, 0.44) * lerpf(0.75, 1.0, day), rain * 0.7)
		var horizon: Color = c[2].lerp(c[3], 0.5)
		var fog: Color = horizon.lerp(Color(0.5, 0.52, 0.55) * lerpf(0.35, 1.0, day), rain)
		_env.fog_light_color = fog * 0.8
		_env.fog_density = lerpf(_base_fog_density, _base_fog_density * 2.6, rain) * lerpf(1.3, 1.0, day)
		if _sky != null:
			var slate: Color = Color(0.52, 0.55, 0.6) * lerpf(0.3, 1.0, day)
			var mood: Vector2 = DAY_SKIES[posmod(GameState.day, DAY_SKIES.size())]
			_sky.set_shader_parameter("zenith_colour", c[0].lerp(Color(0.42, 0.45, 0.5) * lerpf(0.3, 1.0, day), rain))
			_sky.set_shader_parameter("mid_colour", c[1].lerp(Color(0.48, 0.5, 0.55) * lerpf(0.3, 1.0, day), rain))
			_sky.set_shader_parameter("horizon_sun", c[2].lerp(Color(0.5, 0.52, 0.56) * lerpf(0.35, 1.0, day), rain))
			_sky.set_shader_parameter("horizon_far", c[3].lerp(Color(0.5, 0.52, 0.56) * lerpf(0.35, 1.0, day), rain))
			_sky.set_shader_parameter("ground_colour", fog * 0.6)
			_sky.set_shader_parameter("cloud_lit", c[4].lerp(slate, rain))
			_sky.set_shader_parameter("cloud_shade", c[5].lerp(Color(0.33, 0.36, 0.41) * lerpf(0.3, 1.0, day), rain))
			_sky.set_shader_parameter("cirrus_colour", c[6])
			_sky.set_shader_parameter("sun_glow_colour", c[7])
			_sky.set_shader_parameter("sun_dir", true_sun)
			_sky.set_shader_parameter("moon_dir", moon)
			_sky.set_shader_parameter("coverage", lerpf(mood.x, COVERAGE_RAIN, rain))
			# High cloud thickens toward evening: it is what catches the sunset.
			_sky.set_shader_parameter("cirrus", clampf(mood.y + low * 0.35, 0.0, 1.0) * (1.0 - rain))
			_sky.set_shader_parameter("cloud_alpha", lerpf(0.7, 1.0, day))
			_sky.set_shader_parameter("base_dark", lerpf(0.45, 0.9, maxf(rain, low)))
			_sky.set_shader_parameter("low_sun", low * (1.0 - rain))
			_sky.set_shader_parameter("rays", low * smoothstep(0.25, 0.45, mood.x) * (1.0 - rain))
			_sky.set_shader_parameter("night", 1.0 - smoothstep(-0.22, -0.02, h))
			_sky.set_shader_parameter("overcast", rain)
			_sky.set_shader_parameter("wind_speed", lerpf(0.004, 0.012, rain))

	var lights_on: bool = day < 0.55 or rain > 0.5
	# GL Compatibility draws every object a light touches again (multi-pass): there the headlight
	# is a lit patch on the road (headlight_beam.gdshader) instead of a real SpotLight3D.
	var compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for n: Node in get_tree().get_nodes_in_group("headlight"):
		(n as Light3D).visible = lights_on and not compat
		var beam: MeshInstance3D = _headlight_beam(n as Node3D)
		if beam != null:
			beam.visible = lights_on and compat
		if not n.has_meta("undamaged_energy"):
			n.set_meta("undamaged_energy", (n as Light3D).light_energy)
		(n as Light3D).light_energy = float(n.get_meta("undamaged_energy")) * lerpf(1.0, 0.25, float(GameState.damage_state()["lights"]) / 100.0)
		if beam != null:
			(beam.material_override as ShaderMaterial).set_shader_parameter("energy", (n as Light3D).light_energy / 3.0)

## One lit patch per headlight (built once, at the first dusk), on the road ahead of the vehicle.
func _headlight_beam(light: Node3D) -> MeshInstance3D:
	var host: Node3D = light.get_parent() as Node3D
	if host == null:
		return null
	var beam: MeshInstance3D = host.get_node_or_null("HeadlightBeam") as MeshInstance3D
	if beam != null:
		return beam
	beam = MeshInstance3D.new()
	beam.name = "HeadlightBeam"
	var q: PlaneMesh = PlaneMesh.new()
	q.size = Vector2(2.0, 2.0)
	beam.mesh = q
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/headlight_beam.gdshader") as Shader
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 18 m wide × 32 m long, starting at the lamp, just above the road.
	beam.scale = Vector3(9.0, 1.0, 16.0)
	beam.position = Vector3(light.position.x, AutoRickshawModel.GROUND_Y + 0.08, light.position.z - 16.0)
	beam.visible = false
	host.add_child(beam)
	return beam
