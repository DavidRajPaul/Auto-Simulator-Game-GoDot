class_name FestivalCalendar
extends RefCounted
## Real-calendar festivals. While one is on, the streets carry festive bunting, every ride pays a
## festival bonus and the menu says so. Pongal falls on fixed dates; Deepavali moves with the moon,
## so its date is a table (extend it each year; checked against the Tamil Nadu holiday list).
## A festival is "on" from the day before to the day after the listed day, so a one-day mistake in
## the table never makes the player miss it.

const PONGAL: String = "pongal"
const DEEPAVALI: String = "deepavali"
## Share added to every ride's total during a festival.
const FARE_BONUS: float = 0.15
## Deepavali (main day) by year: [month, day].
const DEEPAVALI_DAYS: Dictionary = {2026: [11, 8], 2027: [10, 29], 2028: [10, 17], 2029: [11, 5], 2030: [10, 26]}
## Thai Pongal is 14-15 January; Bhogi the day before, Kaanum Pongal the day after.
const PONGAL_FIRST: Vector2i = Vector2i(1, 13)
const PONGAL_LAST: Vector2i = Vector2i(1, 16)
## Bunting colours per festival (sRGB).
const PALETTES: Dictionary = {
	PONGAL: [Color(0.35, 0.7, 0.2), Color(1.0, 0.82, 0.1), Color(0.9, 0.15, 0.2), Color(1.0, 1.0, 0.95), Color(0.95, 0.5, 0.1)],
	DEEPAVALI: [Color(1.0, 0.55, 0.05), Color(0.9, 0.1, 0.5), Color(1.0, 0.82, 0.2), Color(0.85, 0.1, 0.15), Color(0.6, 0.15, 0.75)],
}
const NAME_KEYS: Dictionary = {PONGAL: "FEST_PONGAL", DEEPAVALI: "FEST_DEEPAVALI"}

## The festival on `date` ({year, month, day}), or "" when there is none.
static func festival_on(date: Dictionary) -> String:
	var y: int = int(date.get("year", 0))
	var md: Vector2i = Vector2i(int(date.get("month", 0)), int(date.get("day", 0)))
	if md.x == PONGAL_FIRST.x and md.y >= PONGAL_FIRST.y and md.y <= PONGAL_LAST.y:
		return PONGAL
	if DEEPAVALI_DAYS.has(y):
		var main_day: Array = DEEPAVALI_DAYS[y]
		var main_ts: int = Time.get_unix_time_from_datetime_dict({"year": y, "month": int(main_day[0]), "day": int(main_day[1]), "hour": 12, "minute": 0, "second": 0})
		var ts: int = Time.get_unix_time_from_datetime_dict({"year": y, "month": md.x, "day": md.y, "hour": 12, "minute": 0, "second": 0})
		if absi(ts - main_ts) <= 86400:
			return DEEPAVALI
	return ""

static func palette(id: String) -> Array[Color]:
	var out: Array[Color] = []
	for c: Color in PALETTES.get(id, []):
		out.append(c)
	return out

static func name_key(id: String) -> String:
	return str(NAME_KEYS.get(id, ""))
