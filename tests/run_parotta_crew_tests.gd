extends Node3D
var passed: int = 0
var failed: int = 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, name: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ",name)

func _run() -> void:
	var manager: AmbientActivityManager = AmbientActivityManager.new()
	add_child(manager)
	var service: ParottaService = ParottaService.new()
	add_child(service)
	_check(service.prepare(manager),"prewarm crew")
	manager.seal()
	for i: int in 3:
		var shop: ParottaShowcase = ParottaShowcase.new()
		shop.variant = i
		shop.position = Vector3(i*200,0,0)
		add_child(shop)
		service.register(shop)
	var actor: ParottaCrewActor = service.crew
	_check(actor.people.size()==3 and actor.rigs.size()==3,"three prewarmed people")
	_check((actor.hands[0] as Array).size()==2,"private shaped master hands")
	var child_count: int = actor.get_child_count()
	_check(actor.cast_people.size()==9,"all three costume models prewarmed for each role")
	var seen: Dictionary = {}
	for i: int in 3:
		service.sync(720.0,0.0)
		manager.reconcile(Vector3(i*200,1,-4),12.0,2,0.2)
		_check(actor.variant==i and not actor.activity_id.is_empty(),"site variant "+str(i))
		_check(actor.cast_index==i,"deterministic site costume")
		seen[actor.people[0].get_instance_id()] = true
		var visible_people: int = 0
		for person: Node3D in actor.cast_people:
			if person.visible:
				visible_people += 1
		_check(visible_people==3,"only active cast visible")
		service.sync(1200.0,0.0)
		_check(actor.shop_light.visible and actor.shop_light.light_energy>0.0 and not actor.shop_light.shadow_enabled,"active night fill")
		service.sync(720.0,0.0)
		_check(not actor.shop_light.visible,"day fill disabled")
		for frame: int in 160:
			var t: float = frame*0.1
			actor.pose(t)
			var finite: bool = true
			for rig: Skeleton3D in actor.rigs:
				for b: int in rig.get_bone_count():
					finite = finite and rig.get_bone_global_pose(b).is_finite()
			_check(finite and actor.plate.transform.is_finite() and actor.utensils[0].transform.is_finite(),"finite pose")
		actor.pose(6.0)
		var tip0: Vector3 = actor.utensils[0].transform*Vector3(0,-0.191,0)
		_check(absf(tip0.y-1.05)<0.025,"right blade contacts kal")
		actor.pose(6.0+1.0/6.0)
		var tip1: Vector3 = actor.utensils[1].transform*Vector3(0,-0.191,0)
		_check(absf(tip1.y-1.05)<0.025,"left blade contacts kal")
		actor.pose(8.0)
		_check(not actor.plate.visible and actor.dough.visible,"work phase")
		actor.pose(12.5)
		_check(actor.plate.visible and not actor.dough.visible,"serving phase")
		actor.world_time = 0.0
		actor.prior_strike = -1
		actor.contact_count = 0
		for f: int in 480:
			actor.world_time += 1.0/30.0
			actor.tick(1.0/30.0)
		_check(actor.contact_count >= 18 and actor.contact_count <= 24,"contact timing gated to kothu phase")
		manager.reconcile(Vector3.INF,12.0,2,0.2)
		_check(actor.activity_id.is_empty() and not actor.visible and not actor.sizzle.playing and not actor.contact.playing,"park resets sound")
		_check(not actor.shop_light.visible,"park resets light")
	_check(seen.size()==3,"three different cook models")
	# Exercise each cook in every footprint, not only the normal map pairing.
	for variant: int in 3:
		actor.variant = variant
		for casting: int in 6:
			actor.activate_at("parotta_%05d" % casting,Transform3D.IDENTITY)
			for hand: int in 2:
				actor.pose(6.0+float(hand)/6.0)
				var tip: Vector3 = actor.utensils[hand].transform*Vector3(0,-0.191,0)
				_check(absf(tip.y-1.05)<0.025,"variant/cast contact")
			actor.park()
	_check(actor.get_child_count()==child_count,"no runtime node allocations")
	manager.reconcile(Vector3(0,1,-4),3.0,2,0.2)
	_check(actor.activity_id.is_empty(),"closed at 03:00")
	print("Parotta crew: %d passed, %d failed" % [passed,failed])
	get_tree().quit(1 if failed else 0)

