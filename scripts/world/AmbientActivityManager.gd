class_name AmbientActivityManager
extends Node3D
## World-local, opt-in scheduler. No autoload, scene hook, or gameplay changes in this foundation.
## Host prewarms pools on loading, seals them, registers streamed sites and calls advance().
## All APIs run on the main thread. Calls made from inside an actor hook are refused.
const DEFAULT_BUDGET: AmbientActivityBudget = preload("res://data/ambient/default_budget.tres")

class Site:
	extends RefCounted
	var id: String
	var kind: String
	var chunk: String
	var placement: Transform3D
	var anchor: Transform3D
	var rear_limit_m: float = INF
	var range_m: float
	var hours: Vector2
	var variant: int = 0
	var actor: AmbientActivityActor = null
	var hidden_s: float = 0.0
	var score: float = 0.0

class Pool:
	extends RefCounted
	var credits: int
	var size: int  ## actors still alive, idle or active
	var view_height: float
	var view_radius: float
	var exit_margin_m: float = -1.0
	var switch_margin_m: float = -1.0
	var use_frustum: bool = true
	var strict_range: bool = false
	var idle: Array[AmbientActivityActor] = []

@export var budget: AmbientActivityBudget = DEFAULT_BUDGET
var _sites: Dictionary = {}
var _active: Array[Site] = []
var _busy: bool = false  ## true while an actor hook may be running
var _pools: Dictionary = {}
var _pool_size: int = 0
var _sealed: bool = false
var _elapsed: float = 0.0
var _last_tier: int = -1

func _ready() -> void:
	# A private copy: a host tuning its budget must not retune every other manager.
	budget = (budget if budget != null else DEFAULT_BUDGET).duplicate() as AmbientActivityBudget

## Factory returns a fresh, unparented AmbientActivityActor. Only call during world loading.
## The factory can instantiate a preloaded scene or build a procedural actor.
## The camera test uses a sphere of view_radius centred view_height above the site anchor.
func prepare_pool(kind: String, factory: Callable, capacity: int, credits: int = 1,
		view_height: float = 1.0, view_radius: float = 1.2) -> bool:
	if _busy or _sealed or not is_inside_tree() or kind.is_empty() or _pools.has(kind):
		return false
	if not factory.is_valid() or capacity <= 0 or credits <= 0 or capacity > budget.pool_limit - _pool_size:
		return false
	if not is_finite(view_height) or not is_finite(view_radius) or view_radius < 0.0:
		return false
	var pool: Pool = Pool.new()
	pool.credits = credits
	pool.view_height = view_height
	pool.view_radius = view_radius
	var made: Array[AmbientActivityActor] = []
	for i: int in capacity:
		var product: Variant = factory.call()
		var actor: AmbientActivityActor = product as AmbientActivityActor if product is AmbientActivityActor else null
		if not is_instance_valid(actor) or actor.get_parent() != null or actor.is_inside_tree() or actor.is_queued_for_deletion():
			if product is Node and is_instance_valid(product):
				var wrong_node: Node = product as Node
				if wrong_node.get_parent() == null and not wrong_node.is_inside_tree():
					wrong_node.free()
			for created: AmbientActivityActor in made:
				created.free()
			return false
		actor.visible = false
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(actor)
		_busy = true
		actor.park()
		_busy = false
		made.append(actor)
		pool.idle.append(actor)
	pool.size = capacity
	_pools[kind] = pool
	_pool_size += capacity
	return true

## Optional kind-specific selection policy, set during loading only.
func configure_pool(kind: String, exit_margin_m: float, switch_margin_m: float,
		use_frustum: bool = true, strict_range: bool = false) -> bool:
	if _busy or _sealed or not _pools.has(kind) or not is_finite(exit_margin_m) or not is_finite(switch_margin_m) or exit_margin_m < 0.0 or switch_margin_m < 0.0:
		return false
	var pool: Pool = _pools[kind]
	pool.exit_margin_m = exit_margin_m
	pool.switch_margin_m = switch_margin_m
	pool.use_frustum = use_frustum
	pool.strict_range = strict_range
	return true

## No actor creation after this point.
func seal() -> void:
	_sealed = true

## Placement is in world coordinates. Hours are [open, close), with midnight wrap;
## (0, 24) is always open; equal endpoints mean closed. IDs must be stable and unique.
## variant is handed to whichever actor serves the site, so a shop keeps its look.
func register_site(id: String, kind: String, chunk: String, placement: Transform3D,
		range_m: float, hours: Vector2 = Vector2(0.0, 24.0), variant: int = 0,
		anchor: Variant = null, rear_limit_m: float = INF) -> bool:
	if _busy or not _sealed or id.is_empty() or chunk.is_empty() or _sites.has(id) or not _pools.has(kind):
		return false
	if _sites.size() >= budget.site_limit or not placement.is_finite() or not is_finite(range_m) or range_m <= 0.0:
		return false
	if not hours.is_finite() or hours.x < 0.0 or hours.x >= 24.0 or hours.y < 0.0 or hours.y > 24.0:
		return false
	if (anchor != null and (not anchor is Transform3D or not (anchor as Transform3D).is_finite())) or is_nan(rear_limit_m) or rear_limit_m < 0.0:
		return false
	var site: Site = Site.new()
	site.id = id
	site.kind = kind
	site.chunk = chunk
	site.placement = placement
	site.anchor = placement if anchor == null else anchor as Transform3D
	site.rear_limit_m = rear_limit_m
	site.range_m = range_m
	site.hours = hours
	site.variant = variant
	_sites[id] = site
	return true

## For the streamer's late ground snap: moves the site and any actor serving it.
func move_site(id: String, placement: Transform3D, anchor: Variant = null) -> bool:
	var site: Site = _sites.get(id) as Site
	if _busy or site == null or not placement.is_finite() or (anchor != null and (not anchor is Transform3D or not (anchor as Transform3D).is_finite())):
		return false
	site.placement = placement
	site.anchor = placement if anchor == null else anchor as Transform3D
	if is_instance_valid(site.actor):
		site.actor.global_transform = placement
		site.actor.reset_physics_interpolation()
	return true

func unregister_site(id: String) -> bool:
	var site: Site = _sites.get(id) as Site
	if _busy or site == null:
		return false
	_release(site)
	_sites.erase(id)
	return true

## Return all actors for an unloaded chunk immediately, before host destroys static scenery.
func unregister_chunk(chunk: String) -> void:
	for id: String in _sites.keys():
		var site: Site = _sites[id] as Site
		if site.chunk == chunk:
			unregister_site(id)

func clear_sites() -> void:
	for id: String in _sites.keys():
		unregister_site(id)

## Host calls once per frame with the player position, current shift hour and graphics tier
## (0/1/2 = Low/Medium/High). The camera test is frustum only, not occlusion. Null = distance only.
## At most one scheduling pass per frame; no catch-up burst following a hitch.
func advance(delta: float, player: Vector3, hour: float, tier: int, camera: Camera3D = null) -> void:
	if _busy or not _sealed or not is_finite(delta) or delta < 0.0:
		return
	var quality: int = clampi(tier, 0, 2)
	_elapsed += delta
	if _last_tier == quality and _elapsed < maxf(0.05, budget.update_seconds):
		return
	var visibility: Callable = Callable()
	if is_instance_valid(camera) and camera.is_inside_tree():
		visibility = _sphere_in_frustum.bind(camera.get_frustum())
	reconcile(player, hour, quality, _elapsed, visibility)
	_elapsed = 0.0
	_last_tier = quality

## Frustum planes face outwards: a sphere is out once it is wholly in front of any of them.
static func _sphere_in_frustum(centre: Vector3, radius: float, planes: Array[Plane]) -> bool:
	for plane: Plane in planes:
		if plane.distance_to(centre) > radius:
			return false
	return true

## Single deterministic scheduling pass; also usable by headless tests with a visibility predicate
## (centre, radius) -> bool without side effects. Invalid callable = distance only.
func reconcile(player: Vector3, hour: float, tier: int, elapsed: float, visibility: Callable = Callable()) -> void:
	if _busy or not _sealed:
		return
	_busy = true
	_drop_freed()
	if not player.is_finite() or not is_finite(hour):
		_park_all()
	else:
		var dt: float = maxf(0.0, elapsed) if is_finite(elapsed) else 0.0
		var candidates: Array[Site] = _candidates(player, hour, dt, visibility)
		var quality: int = clampi(tier, 0, 2)
		var max_active: int = maxi(0, budget.active_limits[quality])
		var max_credits: int = maxi(0, budget.credit_limits[quality])
		_apply(candidates, _select(candidates, max_active, max_credits), max_active, max_credits)
	_busy = false

func _candidates(player: Vector3, hour: float, dt: float, visibility: Callable) -> Array[Site]:
	var result: Array[Site] = []
	var margin: float = maxf(0.0, budget.distance_hysteresis_m)
	var held: float = clampf(budget.active_distance_weight, 0.1, 1.0)
	for id: String in _sites:
		var site: Site = _sites[id]
		var active: bool = site.actor != null
		var pool: Pool = _pools[site.kind]
		var offset: Vector3 = player - site.anchor.origin
		var distance_sq: float = offset.length_squared()
		var exit_margin: float = pool.exit_margin_m if pool.exit_margin_m >= 0.0 else margin
		var radius: float = site.range_m + (exit_margin if active else 0.0)
		if distance_sq > radius * radius or (pool.strict_range and distance_sq >= radius * radius) or not _is_open(site.hours, hour):
			continue
		if site.rear_limit_m != INF and offset.dot(site.anchor.basis.z) >= site.rear_limit_m:
			continue
		if pool.use_frustum and visibility.is_valid():
			var scale_y: float = site.placement.basis.get_scale().y
			var centre: Vector3 = site.placement.origin + Vector3.UP * pool.view_height * scale_y
			if bool(visibility.call(centre, pool.view_radius * scale_y)):
				site.hidden_s = 0.0
			else:
				if not active:
					continue
				site.hidden_s += dt
				if site.hidden_s >= maxf(0.0, budget.offscreen_grace_seconds):
					continue
		if active and pool.switch_margin_m >= 0.0:
			var biased: float = sqrt(distance_sq) - pool.switch_margin_m
			# Preserve the sign: within the switch margin even a zero-distance challenger loses.
			site.score = biased * absf(biased)
		else:
			site.score = distance_sq * (held if active else 1.0)
		result.append(site)
	return result

## Greedy nearest-first under count, weighted cost and per-kind capacity. Repeated minimum
## instead of a sort: at most a handful win, however many sites are in range.
func _select(candidates: Array[Site], max_active: int, max_credits: int) -> Array[Site]:
	var chosen: Array[Site] = []
	var taken: Dictionary = {}
	var per_kind: Dictionary = {}
	var credits_left: int = max_credits
	while chosen.size() < max_active:
		var best: Site = null
		for site: Site in candidates:
			if best != null and not _nearer(site, best):
				continue
			if taken.has(site.id):
				continue
			var pool: Pool = _pools[site.kind]
			if pool.credits <= credits_left and int(per_kind.get(site.kind, 0)) < pool.size:
				best = site
		if best == null:
			break
		var winner: Pool = _pools[best.kind]
		chosen.append(best)
		taken[best.id] = true
		per_kind[best.kind] = int(per_kind.get(best.kind, 0)) + 1
		credits_left -= winner.credits
	return chosen

## Ineligible actors leave at once. An eligible one that has merely been outranked stays until its
## replacement can actually start, so the start rate limit never leaves the street empty.
func _apply(candidates: Array[Site], chosen: Array[Site], max_active: int, max_credits: int) -> void:
	var outranked: Array[Site] = []
	for site: Site in _active.duplicate():
		if not candidates.has(site):
			_release(site)
		elif not chosen.has(site):
			outranked.append(site)
	outranked.sort_custom(_nearer)
	var starts_left: int = maxi(0, budget.starts_per_update)
	for site: Site in chosen:
		if starts_left <= 0:
			break
		if site.actor != null:
			continue
		var pool: Pool = _pools[site.kind]
		while pool.idle.is_empty() or _active.size() >= max_active or active_credits() + pool.credits > max_credits:
			if not _release_worst(outranked, site.kind if pool.idle.is_empty() else ""):
				break
		if pool.idle.is_empty() or _active.size() >= max_active or active_credits() + pool.credits > max_credits:
			continue
		var actor: AmbientActivityActor = pool.idle.pop_back()
		site.actor = actor
		site.hidden_s = 0.0
		_active.append(site)
		actor.variant = site.variant
		actor.activate_at(site.id, site.placement)
		starts_left -= 1
	# A lowered tier applies immediately.
	while _active.size() > max_active or active_credits() > max_credits:
		if not _release_worst(outranked, ""):
			break

func _release_worst(outranked: Array[Site], kind: String) -> bool:
	for i: int in range(outranked.size() - 1, -1, -1):
		if kind.is_empty() or outranked[i].kind == kind:
			_release(outranked[i])
			outranked.remove_at(i)
			return true
	return false

## Someone else freed an actor (they must not): forget it and shrink that pool.
func _drop_freed() -> void:
	for site: Site in _active.duplicate():
		if not is_instance_valid(site.actor):
			_release(site)
	for kind: String in _pools:
		var pool: Pool = _pools[kind]
		for i: int in range(pool.idle.size() - 1, -1, -1):
			if not is_instance_valid(pool.idle[i]):
				pool.idle.remove_at(i)
				pool.size -= 1
				_pool_size -= 1

static func _nearer(a: Site, b: Site) -> bool:
	if a.score == b.score:
		return a.id < b.id
	return a.score < b.score

static func _is_open(hours: Vector2, hour: float) -> bool:
	var h: float = fposmod(hour, 24.0)
	if hours.x <= hours.y:
		return h >= hours.x and h < hours.y
	return h >= hours.x or h < hours.y

func _release(site: Site) -> void:
	var at: int = _active.find(site)
	if at < 0:
		return
	_active.remove_at(at)
	var pool: Pool = _pools[site.kind]
	if is_instance_valid(site.actor):
		var was_busy: bool = _busy
		_busy = true
		site.actor.park()
		_busy = was_busy
		pool.idle.append(site.actor)
	else:
		pool.size -= 1
		_pool_size -= 1
	site.actor = null
	site.hidden_s = 0.0

func _park_all() -> void:
	for site: Site in _active.duplicate():
		_release(site)

func _exit_tree() -> void:
	_park_all()

## Observability for tests / future debug overlay, not a per-frame API.
func active_ids() -> Array[String]:
	var result: Array[String] = []
	for site: Site in _active:
		result.append(site.id)
	result.sort()
	return result

func active_credits() -> int:
	var total: int = 0
	for site: Site in _active:
		var pool: Pool = _pools[site.kind]
		total += pool.credits
	return total

func actor_for(id: String) -> AmbientActivityActor:
	var site: Site = _sites.get(id) as Site
	return site.actor if site != null and is_instance_valid(site.actor) else null

func registered_count() -> int:
	return _sites.size()

func pooled_count() -> int:
	return _pool_size
