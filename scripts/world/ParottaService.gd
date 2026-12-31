class_name ParottaService
extends Node3D
## Static stalls are city props. The single shared scheduler is owned by TeaService.
const KIND: String = "parotta_crew"
const RANGE: float = 34.0
var manager: AmbientActivityManager
var crew: ParottaCrewActor
var stalls: Array[ParottaShowcase] = []
var anchors: Array[Transform3D] = []
var registered: Array[bool] = []
var last_minute: float = -999.0

func make_crew() -> AmbientActivityActor:
	crew = ParottaCrewActor.new()
	return crew

func prepare(shared: AmbientActivityManager) -> bool:
	manager = shared
	return manager.prepare_pool(KIND,make_crew,1,2,1.23,3.0) and manager.configure_pool(KIND,7.0,8.0,false,true)

func register(stall: ParottaShowcase) -> void:
	var i: int = stalls.size()
	stalls.append(stall)
	var anchor: Transform3D = stall.global_transform
	anchors.append(anchor)
	registered.append(manager.register_site(_site(i),KIND,"city_props",anchor,RANGE,Vector2(6.0,23.0),stall.variant,anchor,2.5))
	if not registered[i]:
		push_warning("Parotta site not registered: %d" % i)
	for part: MeshInstance3D in [stall.furnishing,stall.gravy,stall.tube,stall.steam_mesh]:
		part.visibility_range_end = 65.0 if part != stall.steam_mesh else 28.0
		part.visibility_range_end_margin = 5.0

func _site(i: int) -> String:
	return "parotta_%05d" % i

func sync(minute: float, world_clock: float) -> void:
	crew.world_time = world_clock
	var m: float = fposmod(minute,1440.0)
	var open: bool = m >= 360.0 and m < 1380.0
	var update_light: bool = absf(m-last_minute) >= 1.0
	if update_light:
		last_minute = m
		var night: float = (1.0-smoothstep(330.0,420.0,m)+smoothstep(1050.0,1140.0,m)) if open else 0.0
		crew.set_night(night)
	for i: int in stalls.size():
		if not registered[i]:
			continue
		if not is_instance_valid(stalls[i]) or not stalls[i].is_inside_tree():
			manager.unregister_site(_site(i))
			registered[i] = false
			continue
		var anchor: Transform3D = stalls[i].global_transform
		if not anchor.is_equal_approx(anchors[i]):
			manager.move_site(_site(i),anchor,anchor)
			anchors[i] = anchor
		if update_light:
			stalls[i].set_conditions(m,open,open)

func tick(delta: float, world_clock: float) -> void:
	crew.world_time = world_clock
	crew.tick(delta)
