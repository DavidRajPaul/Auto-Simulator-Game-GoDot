extends Node
## Synthetic scheduler benchmark (bare actors, no meshes); not a gameplay frame-time measurement.
## godot --headless --path . --fixed-fps 60 res://tests/probe_ambient_scale.tscn

const PASSES: int = 400
const KINDS: Array[String] = ["tea", "parotta", "coconut", "flowers"]

func _ready() -> void:
	_run.call_deferred()

func _make() -> AmbientActivityActor:
	return AmbientActivityActor.new()

func _run() -> void:
	for count: int in [100, 500, 1000]:
		for crowded: bool in [false, true]:
			var before: int = int(Performance.get_monitor(Performance.MEMORY_STATIC))
			var m: AmbientActivityManager = AmbientActivityManager.new()
			m.budget = m.budget.duplicate() as AmbientActivityBudget
			m.budget.site_limit = 4096
			add_child(m)
			for kind: String in KINDS:
				m.prepare_pool(kind, _make, 3)
			m.seal()
			# Crowded: every site inside the activation radius at once. Else a 40 m grid.
			var side: int = ceili(sqrt(count))
			var gap: float = 0.5 if crowded else 40.0
			for i: int in count:
				var at: Vector3 = Vector3((i % side) * gap, 0.0, int(i / float(side)) * gap)
				m.register_site("s%04d" % i, KINDS[i % KINDS.size()], "c%d" % (i % 9), Transform3D(Basis.IDENTITY, at), 60.0)
			var kept: int = int(Performance.get_monitor(Performance.MEMORY_STATIC)) - before
			var total: int = 0
			var worst: int = 0
			var most: int = 0
			for p: int in PASSES:
				# Fast, jerky movement across the field, with a quality change every 50 passes.
				var eye: Vector3 = Vector3(fposmod(p * 7.3, side * gap), 0.0, fposmod(p * 3.1, side * gap))
				var t: int = Time.get_ticks_usec()
				m.reconcile(eye, 12.0, int(p / 50.0) % 3, 0.25)
				var took: int = Time.get_ticks_usec() - t
				total += took
				worst = maxi(worst, took)
				most = maxi(most, m.active_ids().size())
			var churn: int = Time.get_ticks_usec()
			for c: int in 9:
				m.unregister_chunk("c%d" % c)
			churn = Time.get_ticks_usec() - churn
			print("%4d %s: pass mean %.3f ms, worst %.3f ms, max active %d, pooled %d, sites %.0f KB, unload 9 chunks %.1f ms" % [
				count, "all in range" if crowded else "spread      ", total / 1000.0 / PASSES, worst / 1000.0,
				most, m.pooled_count(), kept / 1024.0, churn / 1000.0])
			m.free()
	get_tree().quit()
