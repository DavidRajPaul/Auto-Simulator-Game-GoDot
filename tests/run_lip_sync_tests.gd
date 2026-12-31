extends Node
## Lip sync: every Tripo character has a mouth that moves while it talks and rests closed after.
const MODELS: PackedStringArray = [
	"res://assets/models/people/casual_boy_mustard.glb",
	"res://assets/models/people/casual_boy_teal.glb",
	"res://assets/models/people/casual_boy_red.glb",
	"res://assets/models/people/casual_boy_blue.glb",
	"res://assets/models/people/casual_girl_yellow.glb",
	"res://assets/models/people/casual_girl_pink.glb",
	"res://assets/models/people/casual_girl_green.glb",
	"res://assets/models/people/casual_girl_sky.glb",
	"res://assets/models/people/school_boy_sky.glb",
	"res://assets/models/people/school_boy_white.glb",
	"res://assets/models/people/school_boy_cream.glb",
	"res://assets/models/people/school_boy_yellow.glb",
	"res://assets/models/people/school_girl_red.glb",
	"res://assets/models/people/school_girl_green.glb",
	"res://assets/models/people/school_girl_blue.glb",
	"res://assets/models/people/school_girl_mustard.glb",
	"res://assets/models/people/woman_saree_mustard.glb",
	"res://assets/models/people/woman_saree_teal.glb",
	"res://assets/models/people/woman_saree_rose.glb",
	"res://assets/models/people/woman_saree_violet_check.glb",
	"res://assets/models/people/woman_saree_blue_check.glb",
	"res://assets/models/people/woman_saree_red_check.glb",
	"res://assets/models/people/old_man_veshti.glb",
	"res://assets/models/people/old_man_veshti_2.glb",
	"res://assets/models/people/old_man_veshti_3.glb",
	"res://assets/models/people/young_man.glb",
	"res://assets/models/people/young_man_2.glb",
	"res://assets/models/people/young_man_3.glb",
	"res://assets/models/people/man_casual.glb",
	"res://assets/models/people/man_casual_2.glb",
	"res://assets/models/people/man_casual_3.glb",
	"res://assets/models/people/man_lungi.glb",
	"res://assets/models/people/man_lungi_2.glb",
	"res://assets/models/people/man_lungi_3.glb",
	"res://assets/models/people/girl_churidar.glb",
	"res://assets/models/people/girl_churidar_2.glb",
	"res://assets/models/people/girl_churidar_3.glb",
	"res://assets/models/people/woman_coat.glb",
	"res://assets/models/people/woman_coat_2.glb",
	"res://assets/models/people/woman_coat_3.glb",
	"res://assets/models/people/girl_pavadai.glb",
	"res://assets/models/people/girl_pavadai_2.glb",
	"res://assets/models/people/girl_pavadai_3.glb",
	"res://assets/models/people/quest/meena.glb",
	"res://assets/models/police/traffic_constable.glb",
	"res://assets/models/police/officer_cap.glb",
	"res://assets/models/police/officer_cap_2.glb",
	"res://assets/models/police/officer_cap_3.glb",
	"res://assets/models/police/officer_bare.glb",
	"res://assets/models/police/officer_bare_2.glb",
	"res://assets/models/police/officer_bare_3.glb",
	"res://assets/models/police/traffic_woman.glb",
	"res://assets/models/police/khaki_woman.glb",
	"res://assets/models/police/singappen_woman.glb",
	"res://assets/models/people/man_check_blue.glb",
	"res://assets/models/people/man_elder_green.glb",
	"res://assets/models/people/man_clean_maroon.glb",
	"res://assets/models/people/quest/paati.glb",
	"res://assets/models/people/quest/musician.glb",
	"res://assets/models/people/quest/student.glb",
	"res://assets/models/people/quest/job_seeker.glb",
]
var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: ", what)

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame

## The widest the mouth gets over the next `n` frames.
func _widest(lips: LipSync, n: int) -> float:
	var most: float = 0.0
	for i: int in n:
		await get_tree().process_frame
		most = maxf(most, lips.openness())
	return most

func _run() -> void:
	for path: String in MODELS:
		var tag: String = path.get_file().get_basename()
		var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		add_child(model)
		var lips: LipSync = LipSync.attach(model)
		_check(lips != null, tag + " has a mouth")
		if lips == null:
			continue
		_check(LipSync.attach(model) == lips, tag + " attaches once")
		_check(await _widest(lips, 20) == 0.0, tag + " is closed when silent")
		lips.speak(2.2)
		_check(await _widest(lips, 110) > 0.35, tag + " opens while speaking")
		await _frames(120)
		_check(lips.openness() == 0.0, tag + " closes after the line")
		var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		if anim.has_animation("talk_2"):
			anim.play("talk_2")
			_check(await _widest(lips, 110) > 0.35, tag + " moves its mouth on the talking clip")
			anim.play("idle")
			await _frames(120)
			_check(lips.openness() == 0.0, tag + " stops with the clip")
		var length: float = LipSync.recite(model, null, 2.2)
		_check(length == 2.2, tag + " recites a line with no recording")
		_check(await _widest(lips, 110) > 0.35, tag + " opens while reciting")
		model.queue_free()
	var plain: Node3D = (load("res://assets/models/city/eb_transformer.glb") as PackedScene).instantiate() as Node3D
	add_child(plain)
	_check(LipSync.attach(plain) == null, "a model without a mouth is left alone")
	_check(LipSync.recite(plain, null, 1.0) == 0.0, "and reciting on it says so")
	print("Lip sync: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
