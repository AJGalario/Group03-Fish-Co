extends MinigameBase

# Minigame 3: Debris Dash (2-4P)
# Survive the underwater debris field for the full round.
# Players are clamped inside the visible tank so nobody phases off-screen,
# and targeted/wall waves punish top/bottom edge camping.

const DebrisScene = preload("res://scenes/minigames/mg_debris_dash/SinkingDebris.tscn")

@export var round_duration: float = 60.0

# --- ARENA BOUNDS (inside 1920x1080 below top HUD bar) ---
const ARENA_MIN_X: float = 70.0
const ARENA_MAX_X: float = 1850.0
const ARENA_MIN_Y: float = 115.0
const ARENA_MAX_Y: float = 1020.0

# --- PROGRESSIVE DIFFICULTY CURVES ---
const SPEED_START: float = 210.0
const SPEED_END: float = 440.0
const INTERVAL_START: float = 1.05
const INTERVAL_END: float = 0.80   # was 0.45 - slower spawns at the end
const PATTERN_MID_UNLOCK: float = 0.20
const PATTERN_LATE_UNLOCK: float = 0.60   # was 0.45
const DOUBLE_SPAWN_CHANCE_LATE: float = 0.10   # was 0.40

var debris_timer: float = 0.0
var pattern_timer: float = 0.0
var current_pattern: int = 0
var scroll_distance: float = 0.0
var player_distance: Dictionary = {}   # player_id -> distance survived (px)
var speed_multiplier: float = 1.0

@onready var world_container: Node2D = $WorldContainer

func _ready() -> void:
	minigame_title = "Debris Dash"
	minigame_instructions = "SURVIVE THE DEBRIS FIELD! DODGE EVERYTHING - LONGEST SURVIVAL WINS!"
	minigame_controls_p1 = "WASD to swim"
	minigame_controls_p2 = "Arrow Keys to swim"
	round_time = round_duration
	end_round_on_last_survivor = false
	super._ready()

func setup_players() -> void:
	super.setup_players()
	for child in get_children():
		if child is FishPlayer:
			child.zero_gravity = true
			child.base_speed = 460.0
			player_distance[child.player_id] = 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if not is_active:
		return

	var progress: float = clampf(1.0 - time_remaining / round_time, 0.0, 1.0)
	var adjusted_speed: float = lerpf(SPEED_START, SPEED_END, progress)
	var adjusted_interval: float = lerpf(INTERVAL_START, INTERVAL_END, progress)
	speed_multiplier = adjusted_speed / SPEED_START

	world_container.position.x -= adjusted_speed * delta
	scroll_distance += adjusted_speed * delta

	# Keep all living fish inside the visible viewport and record survival score
	for child in get_children():
		if child is FishPlayer and not child.is_dead:
			child.global_position.x = clampf(child.global_position.x, ARENA_MIN_X, ARENA_MAX_X)
			child.global_position.y = clampf(child.global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)
			# Swimming further right earns a slight tiebreaker edge
			player_distance[child.player_id] = scroll_distance + child.global_position.x

	debris_timer += delta
	if debris_timer >= adjusted_interval:
		debris_timer = 0.0
		_spawn_debris_wave(progress)

	pattern_timer += delta
	if pattern_timer >= lerpf(2.8, 2.3, progress):   # was 1.5 at the end
		pattern_timer = 0.0
		current_pattern = _pick_pattern(progress)

func _pick_pattern(progress: float) -> int:
	var pool: Array = [0, 1]
	if progress >= PATTERN_MID_UNLOCK:
		pool.append(2)
	if progress >= PATTERN_LATE_UNLOCK:
		# Late game favours the lighter patterns (single / drifter); the
		# full-height gate wall (4) is now only an occasional mid-game surprise.
		pool.append(3)
		pool.append(0)
	elif progress >= PATTERN_MID_UNLOCK:
		pool.append(4)
	return pool[randi() % pool.size()]

func _random_living_fish_y() -> float:
	var ys: Array[float] = []
	for child in get_children():
		if child is FishPlayer and not child.is_dead:
			ys.append(child.global_position.y)
	if ys.is_empty():
		return randf_range(ARENA_MIN_Y, ARENA_MAX_Y)
	return clampf(ys.pick_random() + randf_range(-40.0, 40.0), ARENA_MIN_Y, ARENA_MAX_Y)

func _spawn_debris_wave(progress: float) -> void:
	_spawn_debris_scene()
	if progress >= PATTERN_LATE_UNLOCK and randf() < DOUBLE_SPAWN_CHANCE_LATE:
		_spawn_debris_scene()

func _spawn_debris_scene() -> void:
	var spawn_x: float = 2020.0 - world_container.position.x

	match current_pattern:
		0:
			# Targeted or full-height single debris (punishes top/bottom camping)
			var debris: SinkingDebris = DebrisScene.instantiate() as SinkingDebris
			var y_pos: float = _random_living_fish_y() if randf() < 0.55 else randf_range(ARENA_MIN_Y, ARENA_MAX_Y)
			debris.position = Vector2(spawn_x, y_pos)
			world_container.add_child(debris)
		1:
			# Horizontal row of three across the full arena height
			var row_y: float = _random_living_fish_y() if randf() < 0.45 else randf_range(ARENA_MIN_Y, ARENA_MAX_Y)
			for i in range(3):
				var d: SinkingDebris = DebrisScene.instantiate() as SinkingDebris
				d.position = Vector2(spawn_x + i * 130.0, row_y)
				world_container.add_child(d)
		2:
			# Diagonal staircase covering top to bottom
			var start_y: float = randf_range(ARENA_MIN_Y + 40.0, ARENA_MAX_Y - 40.0)
			var step: float = 110.0 if randf() < 0.5 else -110.0
			for i in range(4):
				var d: SinkingDebris = DebrisScene.instantiate() as SinkingDebris
				d.position = Vector2(spawn_x + i * 135.0, clampf(start_y + step * i, ARENA_MIN_Y, ARENA_MAX_Y))
				world_container.add_child(d)
		3:
			# Drifting hazard - bobs up and down across full vertical range
			var d: SinkingDebris = DebrisScene.instantiate() as SinkingDebris
			d.position = Vector2(spawn_x, randf_range(ARENA_MIN_Y + 80.0, ARENA_MAX_Y - 80.0))
			d.drift_direction = -1.0 if randf() < 0.5 else 1.0
			d.drift_speed = randf_range(75.0, 150.0)
			d.drift_range = randf_range(140.0, 260.0)
			world_container.add_child(d)
		4:
			# Vertical gate wall with 2 open swim-through slots (blocks edge-hugging)
			var lanes: int = 7
			var gap_a: int = randi() % lanes
			var gap_b: int = (gap_a + 2 + (randi() % 3)) % lanes
			var gap_c: int = (gap_a + gap_b + 3) % lanes   # third gap = easier to read
			var lane_step: float = (ARENA_MAX_Y - ARENA_MIN_Y) / float(lanes - 1)
			for i in range(lanes):
				if i == gap_a or i == gap_b or i == gap_c:
					continue
				var d: SinkingDebris = DebrisScene.instantiate() as SinkingDebris
				d.position = Vector2(spawn_x, ARENA_MIN_Y + i * lane_step)
				world_container.add_child(d)

func finish_minigame() -> void:
	if not is_active:
		return
	is_active = false

	var survivors: Array = surviving_player_ids.duplicate()
	survivors.sort_custom(func(a: int, b: int) -> bool:
		return player_distance.get(a, 0.0) > player_distance.get(b, 0.0))

	var final_rank: Array = []
	for pid in survivors:
		final_rank.append(pid)
	var reversed_eliminations: Array = eliminated_order.duplicate()
	reversed_eliminations.reverse()
	for pid in reversed_eliminations:
		final_rank.append(pid)

	var is_tie: bool = eliminated_order.is_empty() and survivors.size() >= 2 \
		and is_equal_approx(player_distance.get(survivors[0], 0.0), player_distance.get(survivors[1], 0.0))

	GameManager.call_deferred("complete_minigame", final_rank, is_tie)
