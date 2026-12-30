extends Node3D
## Dev-only: close-ups of every Tripo character, mouth closed and talking.
## SHOT_DIR=/tmp/lips xvfb-run godot --path . --rendering-driver opengl3 res://tests/shot_lips.tscn
const MODELS: PackedStringArray = [
	"res://assets/models/people/woman_saree_mustard.glb",
	"res://assets/models/people/woman_saree_violet_check.glb",
	"res://assets/models/police/traffic_constable.glb",
	"res://assets/models/people/man_check_blue.glb",
	"res://assets/models/people/man_elder_green.glb",
	"res://assets/models/people/man_clean_maroon.glb",
	"res://assets/models/people/quest/paati.glb",
	"res://assets/models/people/quest/musician.glb",
	"res://assets/models/people/quest/student.glb",
	"res://assets/models/people/quest/job_seeker.glb",
]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, 20.0, 0.0)
	add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.55, 0.65)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 20.0
	add_child(cam)
	cam.make_current()
	for path: String in MODELS:
		var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		add_child(model)
		var lips: LipSync = LipSync.attach(model)
		var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var idle: String = "idle" if anim.has_animation("idle") else str(anim.get_animation_list()[0])
		anim.play(idle)
		anim.seek(0.0, true)
		anim.pause()
		for i: int in 3:
			await get_tree().process_frame
		var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var head_i: int = skel.find_bone("Head")
		var head: Vector3 = skel.global_transform * skel.get_bone_global_pose(head_i).origin
		var tall: float = maxf(head.y, 0.3)
		cam.global_position = head + Vector3(0.0, tall * 0.02, tall * 0.62)
		cam.look_at(head + Vector3(0.0, tall * 0.02, 0.0))
		for pose: String in ["closed", "talking"]:
			var mesh: MeshInstance3D = lips._mesh
			lips.set_process(false)
			mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(&"open"), 0.0 if pose == "closed" else 0.85)
			for i: int in 6:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("%s_%s.png" % [path.get_file().get_basename(), pose]))
		model.queue_free()
		await get_tree().process_frame
	get_tree().quit()
