class_name AmbientActivityBudget
extends Resource
## Conservative, provisional budgets. Credits are relative costs, NOT measured draw calls.
@export var active_limits: Vector3i = Vector3i(1, 2, 3)
@export var credit_limits: Vector3i = Vector3i(2, 4, 6)
@export_range(0.05, 2.0) var update_seconds: float = 0.25
@export_range(0.0, 3.0) var offscreen_grace_seconds: float = 0.75
@export_range(0.0, 20.0) var distance_hysteresis_m: float = 5.0
@export_range(0.1, 1.0) var active_distance_weight: float = 0.8
@export_range(0, 16) var starts_per_update: int = 1
@export_range(1, 64) var pool_limit: int = 12
@export_range(1, 4096) var site_limit: int = 512
