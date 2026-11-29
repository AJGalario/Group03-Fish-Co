extends MinigameBase

# Minigame 4: Fish Feed Frenzy (2-4P)
# Collect falling fish feed to score. Feed also fills a slap meter:
# a full meter unlocks a close-range tail slap that stuns nearby rivals for 1.5s.

const PelletScene = preload("res://scenes/minigames/mg_pellet_catch/FishPellet.tscn")

# --- SLAP METER ---
const SLAP_THRESHOLD: float = 10.0
const SLAP_COOLDOWN: float = 2.0
const STUN_DURATION: float = 1.5
const SLAP_RANGE: float = 240.0

var player_slap_meter: Dictionary = {}
var player_slap_cooldown: Dictionary = {}
var player_catches: Dictionary = {}
var slap_bars: Dictionary = {}        # player_id -> ProgressBar

# --- SPAWNING ---
const BASE_SPAWN_RATE: float = 0.35
const MIN_SPAWN_RATE: float = 0.15
var pellet_spawn_timer: float = 0.0
var pattern_timer: float = 0.0
var current_pattern: int = 0

@onready var catch_score_label: Label = $HUD/Margin/TopBar/CatchScoreLabel
@onready var slap_meter_1: ProgressBar = $HUD/Margin/TopBar/SlapMeter1
@onready var slap_meter_2: ProgressBar = $HUD/Margin/TopBar/SlapMeter2

func _ready() -> void:
	minigame_title = "Fish Feed Frenzy"
	minigame_instructions = "EAT THE FALLING FEED! FILL THE SLAP METER TO STUN NEARBY RIVALS!"
	minigame_controls_p1 = "WASD to swim, F to slap"
	minigame_controls_p2 = "Arrow Keys to swim, / to slap"
	round_time = 35.0
	super._ready()

	# The metered slap below owns the slap mechanic
	for child in get_children():
		if child is FishPlayer:
			child.slap_enabled = false

	for pd in GameManager.players:
		player_slap_meter[pd.player_id] = 0.0
		player_slap_cooldown[pd.player_id] = 0.0
		player_catches[pd.player_id] = 0

	_build_slap_bars()
	_update_catch_ui()
	_update_slap_ui()

func _build_slap_bars() -> void:
	if slap_meter_1:
		slap_meter_1.visible = false
	if slap_meter_2:
		slap_meter_2.visible = false

	var top_bar: HBoxContainer = get_node_or_null("HUD/Margin/TopBar")
	if top_bar == null:
		return

	var bars_row: HBoxContainer = HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 12)
	top_bar.add_child(bars_row)

	for pd in GameManager.players:
		var box: VBoxContainer = VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		bars_row.add_child(box)

		var lbl: Label = UIHelpers.make_sub_label("P%d SLAP" % (pd.player_id + 1), 14, pd.get_color())
		box.add_child(lbl)

		var bar: ProgressBar = UIHelpers.make_player_progress(14.0, pd.get_color())
		bar.custom_minimum_size = Vector2(90, 14)
		bar.value = 0.0
		box.add_child(bar)
		slap_bars[pd.player_id] = bar

func _process(delta: float) -> void:
	super._process(delta)
	if not is_active:
		return

	# Keep fish inside horizontal tank bounds so they never walk off-screen
	for child in get_children():
		if child is FishPlayer and not child.is_dead:
			child.global_position.x = clampf(child.global_position.x, 60.0, 1860.0)

	var progress: float = clampf((round_time - time_remaining) / round_time, 0.0, 1.0)
	var spawn_rate: float = BASE_SPAWN_RATE - (BASE_SPAWN_RATE - MIN_SPAWN_RATE) * progress

	pattern_timer += delta
	if pattern_timer >= 8.0:
		pattern_timer = 0.0
		current_pattern = (current_pattern + 1) % 3

	pellet_spawn_timer += delta
	if pellet_spawn_timer >= spawn_rate:
		pellet_spawn_timer = 0.0
		_spawn_pellet()

	for pid in player_slap_cooldown:
		if player_slap_cooldown[pid] > 0.0:
			player_slap_cooldown[pid] = maxf(0.0, player_slap_cooldown[pid] - delta)

	for pd in GameManager.players:
		var pid: int = pd.player_id
		if pd.is_bot:
			if player_slap_meter.get(pid, 0.0) >= SLAP_THRESHOLD and player_slap_cooldown.get(pid, 0.0) <= 0.0:
				var bot_fish: FishPlayer = _get_fish(pid)
				if bot_fish and _has_rival_near(bot_fish):
					_try_slap(pid)
		else:
			var slap_action: String = "p%d_slap" % (pid + 1)
			if InputMap.has_action(slap_action) and Input.is_action_just_pressed(slap_action):
				_try_slap(pid)

func _get_fish(player_id: int) -> FishPlayer:
	for child in get_children():
		if child is FishPlayer and child.player_id == player_id and not child.is_dead:
			return child
	return null

func _has_rival_near(source_fish: FishPlayer) -> bool:
	for child in get_children():
		if child is FishPlayer and child != source_fish and not child.is_dead:
			if source_fish.global_position.distance_to(child.global_position) <= SLAP_RANGE:
				return true
	return false

func _spawn_pellet() -> void:
	match current_pattern:
		0:
			_spawn_one(randf_range(160.0, 1760.0), 100.0)
		1:
			var cx: float = randf_range(350.0, 1570.0)
			for i in range(3):
				_spawn_one(cx + (i - 1) * 80.0, 100.0 + i * 30.0)
		2:
			var center: float = randf_range(400.0, 1520.0)
			_spawn_one(center - 75.0, 100.0)
			_spawn_one(center + 75.0, 100.0)

func _spawn_one(x: float, y: float) -> void:
	var pellet: FishPellet = PelletScene.instantiate() as FishPellet
	pellet.position = Vector2(x, y)
	pellet.pellet_eaten.connect(_on_pellet_eaten)
	add_child(pellet)

func _on_pellet_eaten(player_id: int, _pellet: FishPellet) -> void:
	if not player_catches.has(player_id):
		return
	player_catches[player_id] += 1
	player_slap_meter[player_id] = minf(SLAP_THRESHOLD, player_slap_meter[player_id] + 1.0)
	_update_catch_ui()
	_update_slap_ui()

func _try_slap(player_id: int) -> void:
	if not is_active or not player_slap_meter.has(player_id):
		return
	if player_slap_cooldown[player_id] > 0.0:
		return
	if player_slap_meter[player_id] < SLAP_THRESHOLD:
		return

	var slapper: FishPlayer = _get_fish(player_id)
	if slapper == null or slapper.is_stunned:
		return

	player_slap_meter[player_id] = 0.0
	player_slap_cooldown[player_id] = SLAP_COOLDOWN
	_update_slap_ui()

	# Visual slap pulse around slapper
	var visuals: Node2D = slapper.get_node_or_null("Visuals")
	if visuals:
		var base_sx: float = visuals.scale.x
		var tw: Tween = slapper.create_tween()
		tw.tween_property(visuals, "scale:x", base_sx * 1.45, 0.08)
		tw.tween_property(visuals, "scale:x", base_sx, 0.12)

	# Stun any living rival within slap range
	for child in get_children():
		if child is FishPlayer and child != slapper and not child.is_dead:
			if slapper.global_position.distance_to(child.global_position) <= SLAP_RANGE:
				child.apply_stun(STUN_DURATION)

func _update_catch_ui() -> void:
	if catch_score_label == null:
		return
	var parts: Array[String] = []
	for pd in GameManager.players:
		parts.append("P%d: %d" % [pd.player_id + 1, player_catches.get(pd.player_id, 0)])
	catch_score_label.text = "Feed: " + " | ".join(parts)

func _update_slap_ui() -> void:
	for pid in slap_bars:
		slap_bars[pid].value = player_slap_meter.get(pid, 0.0) / SLAP_THRESHOLD * 100.0

func finish_minigame() -> void:
	if not is_active:
		return
	is_active = false

	var sorted_pids: Array = player_catches.keys()
	sorted_pids.sort_custom(func(a: int, b: int) -> bool:
		return player_catches[a] > player_catches[b])

	var is_tie: bool = sorted_pids.size() >= 2 and player_catches[sorted_pids[0]] == player_catches[sorted_pids[1]]
	GameManager.call_deferred("complete_minigame", sorted_pids, is_tie)
