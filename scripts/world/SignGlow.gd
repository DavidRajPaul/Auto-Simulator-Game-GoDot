class_name SignGlow
extends RefCounted
## One rule for every name board, signboard and advertisement (AGENTS.md "Signs glow"): it
## blooms at night and in rain. Painted boards take their emission energy from here; lettering
## (Label3D) is unshaded and crosses the lowered bloom threshold (Atmosphere._apply_grade).
## tests/test_sign_glow.py fails on a sign that skips this.

const ENERGY: float = 0.7
const RAIN_DAY: float = 0.7 # share of the night glow under rain cloud

## 0 on a dry day, 1 at night.
static func amount(minute: float, raining: bool) -> float:
	var night: float = 1.0 - smoothstep(-0.05, 0.2, Atmosphere.sun_height(minute))
	return maxf(night, RAIN_DAY if raining else 0.0)

static func energy(minute: float, raining: bool) -> float:
	return ENERGY * amount(minute, raining)

## A painted board: emits its own picture.
static func material(mat: StandardMaterial3D, picture: Texture2D) -> void:
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color.WHITE
	mat.emission_texture = picture
	mat.emission_energy_multiplier = 0.0

## Lettering: never shaded, so it stays bright enough to bloom at night.
static func label(l: Label3D) -> void:
	l.shaded = false
