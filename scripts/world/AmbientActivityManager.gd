class_name AmbientActivityManager
extends Node3D
## World-local, opt-in scheduler. No autoload, scene hook, or gameplay changes in this foundation.
## Host prewarms pools on loading, seals them, registers streamed sites and calls advance().
## All APIs run on the main thread. Hooks must not call back into the manager.
const DEFAULT_BUDGET: AmbientActivityBudget = preload("res://data/ambient/default_budget.tres")

class Site:
	extends RefCounted
	var id: String
	var kind: String
	var chunk: String
	var placement: Transform3D
	var range_m: float
	var hours: Vector2
	var actor: AmbientActivityActor = null
	var hidden_s: float = 0.0
	var score: float = 0.0

class Pool:
	extends RefCounted
	var credits: int
	var actors: Array[AmbientActivityActor] = []
	var idle: Array[AmbientActivityActor] = []

@export var budget: AmbientActivityBudget = DEFAULT_BUDGET
var _sites: Dictionary = {}
var _pools: Dictionary = {}
var _pool_size: int = 0
var _sealed: bool = false
var _elapsed: float = 0.0
var _last_tier: int = -1

## Factory returns a fresh, unparented AmbientActivityActor. Only call during world loading.
## The factory can instantiate a preloaded scene or build a procedural actor.
func prepare_pool(kind: String, factory: Callable, capacity: int, credits: int = 1) -> bool:
	if _sealed or not is_inside_tree() or kind.is_empty() or _pools.has(kind):
		return false
	if not factory.is_valid() or capacity <= 0 or credits <= 0 or capacity > budget.pool_limit - _pool_size:
		return false
	var pool: Pool = Pool.new()
	pool.credits = credits
	for i: int in capacity:
		var product: Variant = factory.call()
		var actor: AmbientActivityActor = product as AmbientActivityActor if product is AmbientActivityActor else null
		if not is_instance_valid(actor) or actor.get_parent() != null or actor.is_inside_tree() or actor.is_queued_for_deletion():
			if product is Node and is_instance_valid(product):
				var wrong_node: Node = product as Node
				if wrong_node.get_parent() == null and not wrong_node.is_inside_tree():
					wrong_node.free()
			for created: AmbientActivityActor in pool.actors:
				created.free()
			return false
		actor.visible = false
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(actor)
		actor.park()
		pool.actors.append(actor)
		pool.idle.append(actor)
	_pools[kind] = pool
	_pool_size += capacity
	return true

## No actor creation after this point.
func seal() -> void:
	_sealed = true

## Placement is in world coordinates. Hours are [open, close), with midnight wrap;
## (0, 24) is always open; equal endpoints mean closed. IDs must be stable and unique.
func register_site(id: String, kind: String, chunk: String, placement: Transform3D,
		range_m: float, hours: Vector2 = Vector2(0.0, 24.0)) -> bool:
	if not _sealed or id.is_empty() or chunk.is_empty() or _sites.has(id) or not _pools.has(kind):
		return false
	if _sites.size() >= budget.site_limit or not placement.is_finite() or not is_finite(range_m) or range_m <= 0.0:
		return false
	if not hours.is_finite() or hours.x < 0.0 or hours.x >= 24.0 or hours.y < 0.0 or hours.y > 24.0:
		return false
	var site: Site = Site.new()
	site.id = id
	site.kind = kind
	site.chunk = chunk
	site.placement = placement
	site.range_m = range_m
	site.hours = hours
	_sites[id] = site
	return true

func unregister_site(id: String) -> bool:
	var site: Site = _sites.get(id) as Site
	if site == null:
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
## (0/1/2 = Low/Medium/High). Camera tests the site anchor, not occlusion. Null = distance only.
## At most one scheduling pass per frame; no catch-up burst following a hitch.
func advance(delta: float, player: Vector3, hour: float, tier: int, camera: Camera3D = null) -> void:
	if not _sealed or not is_finite(delta) or delta < 0.0:
		return
	var quality: int = clampi(tier, 0, 2)
	_elapsed += delta
	if _last_tier == quality and _elapsed < maxf(0.05, budget.update_seconds):
		return
	var visibility: Callable = Callable()
	if is_instance_valid(camera):
		visibility = Callable(camera, "is_position_in_frustum")
	reconcile(player, hour, quality, _elapsed, visibility)
	_elapsed = 0.0
	_last_tier = quality

## Single deterministic scheduling pass; also usable by headless tests with a visibility predicate.
## Visibility must be a side-effect-free positional predicate. Invalid callable = distance only.
func reconcile(player: Vector3, hour: float, tier: int, elapsed: float, visibility: Callable = Callable()) -> void:
	if not _sealed:
		return
	if not player.is_finite() or not is_finite(hour):
		_park_all()
		return
	var candidates: Array[Site] = []
	var dt: float = maxf(0.0, elapsed) if is_finite(elapsed) else 0.0
	for site: Site in _sites.values():
		var active: bool = site.actor != null
		var distance_sq: float = player.distance_squared_to(site.placement.origin)
		var radius: float = site.range_m + (maxf(0.0, budget.distance_hysteresis_m) if active else 0.0)
		if distance_sq > radius * radius or not _is_open(site.hours, hour):
			continue
		var in_view: bool = not visibility.is_valid() or bool(visibility.call(site.placement.origin))
		if in_view:
			site.hidden_s = 0.0
		else:
			if not active:
				continue
			site.hidden_s += dt
			if site.hidden_s >= maxf(0.0, budget.offscreen_grace_seconds):
				continue
		site.score = distance_sq * (clampf(budget.active_distance_weight, 0.1, 1.0) if active else 1.0)
		candidates.append(site)
	candidates.sort_custom(_nearer)
	var quality: int = clampi(tier, 0, 2)
	var max_active: int = maxi(0, budget.active_limits[quality])
	var credits_left: int = maxi(0, budget.credit_limits[quality])
	var selected: Dictionary = {}
	var per_kind: Dictionary = {}
	# Greedy selection obeys global count, weighted cost and prewarmed per-kind capacity.
	for site: Site in candidates:
		if selected.size() >= max_active:
			break
		var pool: Pool = _pools[site.kind] as Pool
		var used: int = int(per_kind.get(site.kind, 0))
		if pool.credits > credits_left or used >= pool.actors.size():
			continue
		selected[site.id] = true
		per_kind[site.kind] = used + 1
		credits_left -= pool.credits
	# Release first so a slot is available for reuse and the hard budget is never exceeded.
	for site: Site in _sites.values():
		if not selected.has(site.id):
			_release(site)
	var starts_left: int = maxi(0, budget.starts_per_update)
	for site: Site in candidates:
		if starts_left <= 0:
			break
		if selected.has(site.id) and site.actor == null:
			var pool: Pool = _pools[site.kind] as Pool
			if pool.idle.is_empty():
				continue
			var actor: AmbientActivityActor = pool.idle.pop_back()
			site.actor = actor
			site.hidden_s = 0.0
			actor.activate_at(site.id, site.placement)
			starts_left -= 1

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
	if site.actor == null:
		return
	var pool: Pool = _pools[site.kind] as Pool
	site.actor.park()
	pool.idle.append(site.actor)
	site.actor = null
	site.hidden_s = 0.0

func _park_all() -> void:
	for site: Site in _sites.values():
		_release(site)

## Observability for tests / future debug overlay, not a per-frame API.
func active_ids() -> Array[String]:
	var result: Array[String] = []
	for site: Site in _sites.values():
		if site.actor != null:
			result.append(site.id)
	result.sort()
	return result

func active_credits() -> int:
	var total: int = 0
	for site: Site in _sites.values():
		if site.actor != null:
			var pool: Pool = _pools[site.kind] as Pool
			total += pool.credits
	return total

func actor_for(id: String) -> AmbientActivityActor:
	var site: Site = _sites.get(id) as Site
	return site.actor if site != null else null

func registered_count() -> int:
	return _sites.size()

func pooled_count() -> int:
	return _pool_size
