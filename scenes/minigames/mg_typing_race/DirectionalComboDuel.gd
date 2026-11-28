extends MinigameBase

# Minigame 1: Directional Combo Duel (boxing edition, 2-4P)
# Fish punch rivals when 4-key directional combos are completed.
# Health bars replace scores - last fish standing (or highest HP at timeout) wins.

const SEQUENCE_LENGTH: int = 4
const STARTING_HEALTH: int = 30
const DAMAGE_PER_COMBO: int = 2
const ERROR_PENALTY: int = 1
const ERROR_FLASH_TIME: float = 0.25

var patterns: Dictionary = {}         # player_id -> Array[String]
var input_buffers: Dictionary = {}    # player_id -> Array[String]
var health: Dictionary = {}           # player_id -> int
var error_timers: Dictionary = {}     # player_id -> float
var bot_timers: Dictionary = {}       # player_id -> float

var fish_nodes: Dictionary = {}       # player_id -> FishPlayer
var fish_base_pos: Dictionary = {}    # player_id -> Vector2

# --- UI STATE ---
var duel_ui_root: HBoxContainer = null
var duel_panels: Dictionary = {}          # player_id -> PlayerPanel
var duel_health_bars: Dictionary = {}     # player_id -> ProgressBar
var duel_health_labels: Dictionary = {}   # player_id -> Label
var duel_keycaps: Dictionary = {}         # player_id -> Array[Keycap]

func _ready() -> void:
	minigame_title = "Directional Combo Duel"
	minigame_instructions = "LAND 4-KEY COMBOS TO PUNCH RIVALS! LAST FISH STANDING WINS!"
	minigame_controls_p1 = "WASD to enter sequences"
	minigame_controls_p2 = "Arrow Keys to enter sequences"
	round_time = 35.0
	end_round_on_last_survivor = true
	super._ready()

	_init_duel_state()
	_build_duel_interface()
	for pd in GameManager.players:
		generate_new_sequence(pd.player_id)
	_update_boxing_ui()
	# Keep duel HUD hidden while intro overlay & countdown are active
	if duel_ui_root:
		duel_ui_root.visible = false

func _on_gameplay_started() -> void:
	if duel_ui_root:
		duel_ui_root.visible = true

func _init_duel_state() -> void:
	patterns.clear()
	input_buffers.clear()
	health.clear()
	error_timers.clear()
	bot_timers.clear()
	for pd in GameManager.players:
		var pid: int = pd.player_id
		patterns[pid] = []
		input_buffers[pid] = []
		health[pid] = STARTING_HEALTH
		error_timers[pid] = 0.0
		bot_timers[pid] = _bot_step_interval(pd.bot_difficulty)

func setup_players() -> void:
	super.setup_players()
	fish_nodes.clear()
	fish_base_pos.clear()

	var fish_list: Array[FishPlayer] = []
	for child in get_children():
		if child is FishPlayer:
			fish_list.append(child)

	var count: int = fish_list.size()
	var left_x: float = 540.0 if count == 2 else 360.0
	var right_x: float = 1380.0 if count == 2 else 1560.0

	for i in range(count):
		var fish: FishPlayer = fish_list[i]
		fish.set_physics_process(false)
		var t: float = float(i) / float(maxi(1, count - 1)) if count > 1 else 0.5
		var target_pos: Vector2 = Vector2(lerpf(left_x, right_x, t), 680.0)
		fish.global_position = target_pos
		fish_nodes[fish.player_id] = fish
		fish_base_pos[fish.player_id] = target_pos

		# FishSprite inside FishPlayer.tscn is already 3x, so 1.6 -> ~4.8x total closeup
		fish.set_body_scale(1.6)
		# Face inward toward the center of the arena (sprite art faces left natively)
		var face_right: bool = target_pos.x < 960.0
		var visuals: Node2D = fish.get_node_or_null("Visuals")
		if visuals:
			visuals.scale.x = (-1.6 if face_right else 1.6)

		var bob: Tween = fish.create_tween()
		bob.set_loops()
		bob.tween_property(fish, "position:y", target_pos.y - 18.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(fish, "position:y", target_pos.y, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# --- INTERFACE CONSTRUCTION ---

func _build_duel_interface() -> void:
	if hud == null:
		return

	duel_panels.clear()
	duel_health_bars.clear()
	duel_health_labels.clear()
	duel_keycaps.clear()

	duel_ui_root = HBoxContainer.new()
	duel_ui_root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	duel_ui_root.offset_top = 110.0
	duel_ui_root.offset_bottom = 360.0
	duel_ui_root.offset_left = 40.0
	duel_ui_root.offset_right = -40.0
	duel_ui_root.alignment = BoxContainer.ALIGNMENT_CENTER
	duel_ui_root.add_theme_constant_override("separation", 24)
	duel_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(duel_ui_root)

	var cap_size: int = 64 if GameManager.players.size() <= 2 else 52
	var bar_width: float = 320.0 if GameManager.players.size() <= 2 else 250.0

	for pd in GameManager.players:
		var pid: int = pd.player_id
		var p_color: Color = pd.get_color()
		var panel_title: String = ("BOT %d - %s" % [pid + 1, pd.player_name]) if pd.is_bot else ("P%d - %s" % [pid + 1, pd.player_name])
		var panel: PlayerPanel = PlayerPanel.new(panel_title, p_color)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		duel_ui_root.add_child(panel)

		var health_bar: ProgressBar = UIHelpers.make_player_progress(26.0, UIHelpers.GREEN)
		health_bar.custom_minimum_size = Vector2(bar_width, 26.0)
		health_bar.min_value = 0
		health_bar.max_value = STARTING_HEALTH
		health_bar.value = STARTING_HEALTH
		panel.content.add_child(health_bar)
		duel_health_bars[pid] = health_bar

		var health_val_lbl: Label = UIHelpers.make_sub_label("%d / %d HP" % [STARTING_HEALTH, STARTING_HEALTH], 20, UIHelpers.CREAM)
		panel.content.add_child(health_val_lbl)
		duel_health_labels[pid] = health_val_lbl

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.content.add_child(row)

		var caps: Array = []
		for i in range(SEQUENCE_LENGTH):
			var cap: Keycap = Keycap.new("?", cap_size)
			row.add_child(cap)
			caps.append(cap)
		duel_keycaps[pid] = caps
		duel_panels[pid] = panel

func _legend_for(player_id: int, direction: String) -> String:
	var table: Dictionary = InputManager.get_direction_legends(player_id)
	return table.get(direction, "?")

# --- GAMEPLAY ---

func _process(delta: float) -> void:
	super._process(delta)
	if not is_active:
		return

	# Keep fish parked for idle/punch tweens instead of falling under gravity
	for pid in fish_nodes:
		var f: FishPlayer = fish_nodes[pid]
		if is_instance_valid(f):
			f.set_physics_process(false)

	var ui_dirty: bool = false
	for pd in GameManager.players:
		var pid: int = pd.player_id
		if health.get(pid, 0) <= 0:
			continue

		if error_timers.get(pid, 0.0) > 0.0:
			error_timers[pid] = maxf(0.0, error_timers[pid] - delta)
			if error_timers[pid] == 0.0:
				ui_dirty = true

		if pd.is_bot:
			_process_bot_combo(pd, delta)
		else:
			_poll_player_input(pid)

	if ui_dirty:
		_update_boxing_ui()

func _bot_step_interval(diff: PlayerData.BotDifficulty) -> float:
	match diff:
		PlayerData.BotDifficulty.EASY:
			return randf_range(0.55, 0.90)
		PlayerData.BotDifficulty.HARD:
			return randf_range(0.24, 0.42)
		_:
			return randf_range(0.38, 0.62)

func _process_bot_combo(pd: PlayerData, delta: float) -> void:
	var pid: int = pd.player_id
	bot_timers[pid] = bot_timers.get(pid, 0.5) - delta
	if bot_timers[pid] > 0.0:
		return
	bot_timers[pid] = _bot_step_interval(pd.bot_difficulty)

	var pattern: Array = patterns.get(pid, [])
	var buffer: Array = input_buffers.get(pid, [])
	if buffer.size() >= pattern.size() or pattern.is_empty():
		return

	var mistake_chance: float = 0.16 if pd.bot_difficulty == PlayerData.BotDifficulty.EASY else (0.08 if pd.bot_difficulty == PlayerData.BotDifficulty.MEDIUM else 0.03)
	var expected: String = pattern[buffer.size()]
	if randf() < mistake_chance:
		var wrong_dirs: Array[String] = ["Up", "Left", "Down", "Right"]
		wrong_dirs.erase(expected)
		_on_direction_input(pid, wrong_dirs.pick_random())
	else:
		_on_direction_input(pid, expected)

func _poll_player_input(player_id: int) -> void:
	var prefix: String = "p%d_" % (player_id + 1)
	var dirs: Array[String] = ["up", "left", "down", "right"]
	for dir_name in dirs:
		var action_name: String = prefix + dir_name
		if InputMap.has_action(action_name) and Input.is_action_just_pressed(action_name):
			_on_direction_input(player_id, dir_name.capitalize())

func _on_direction_input(player_id: int, dir_name: String) -> void:
	if not is_active or health.get(player_id, 0) <= 0:
		return
	var buffer: Array = input_buffers[player_id]
	var pattern: Array = patterns[player_id]

	if buffer.size() >= pattern.size():
		return
	if dir_name == pattern[buffer.size()]:
		buffer.append(dir_name)
		if buffer.size() >= pattern.size():
			_on_sequence_complete(player_id)
		else:
			_update_boxing_ui()
	else:
		buffer.clear()
		health[player_id] = maxi(0, health[player_id] - ERROR_PENALTY)
		error_timers[player_id] = ERROR_FLASH_TIME
		_play_hit_feedback(player_id, ERROR_PENALTY, "MISS -%d" % ERROR_PENALTY)
		if health[player_id] <= 0:
			_eliminate_player(player_id)
		_update_boxing_ui()
		_check_round_end()

func _on_sequence_complete(player_id: int) -> void:
	var target_pid: int = _pick_target_opponent(player_id)
	if target_pid != -1:
		health[target_pid] = maxi(0, health[target_pid] - DAMAGE_PER_COMBO)
		_play_punch_animation(player_id, target_pid)
		if health[target_pid] <= 0:
			_eliminate_player(target_pid)

	input_buffers[player_id].clear()
	generate_new_sequence(player_id)
	_update_boxing_ui()
	_check_round_end()

func _pick_target_opponent(attacker_id: int) -> int:
	var best_pid: int = -1
	var best_hp: int = -1
	for pd in GameManager.players:
		var pid: int = pd.player_id
		if pid == attacker_id:
			continue
		var hp: int = health.get(pid, 0)
		if hp > best_hp and hp > 0:
			best_hp = hp
			best_pid = pid
	return best_pid

func _eliminate_player(player_id: int) -> void:
	if player_id in surviving_player_ids:
		surviving_player_ids.erase(player_id)
	if not eliminated_order.has(player_id):
		eliminated_order.append(player_id)
	var fish: FishPlayer = fish_nodes.get(player_id, null)
	if is_instance_valid(fish):
		fish.is_dead = true
		var tw: Tween = fish.create_tween()
		tw.tween_property(fish, "modulate:a", 0.25, 0.35)
		tw.parallel().tween_property(fish, "rotation", PI * 0.5, 0.35)

func _check_round_end() -> void:
	if surviving_player_ids.size() <= 1:
		finish_minigame()

func _play_punch_animation(attacker_id: int, target_id: int) -> void:
	var attacker: FishPlayer = fish_nodes.get(attacker_id, null)
	var target: FishPlayer = fish_nodes.get(target_id, null)
	if is_instance_valid(attacker) and is_instance_valid(target):
		var start_pos: Vector2 = fish_base_pos.get(attacker_id, attacker.global_position)
		var strike_pos: Vector2 = target.global_position + Vector2(signf(start_pos.x - target.global_position.x) * 90.0, 0.0)
		var visuals: Node2D = attacker.get_node_or_null("Visuals")
		if visuals:
			var face_right: bool = target.global_position.x > start_pos.x
			visuals.scale.x = (-1.6 if face_right else 1.6)

		# Dash strike across to the target, then snap back
		var lunge: Tween = attacker.create_tween()
		lunge.tween_property(attacker, "position", start_pos + Vector2(-signf(target.global_position.x - start_pos.x) * 28.0, 0.0), 0.06)
		lunge.tween_property(attacker, "position", strike_pos, 0.10).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		lunge.tween_callback(func():
			_spawn_punch_burst(target.global_position)
			_play_hit_feedback(target_id, DAMAGE_PER_COMBO, "POW! -%d" % DAMAGE_PER_COMBO)
			if health.get(target_id, 0) <= 0:
				_eliminate_player(target_id))
		lunge.tween_property(attacker, "position", start_pos, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		_play_hit_feedback(target_id, DAMAGE_PER_COMBO, "-%d" % DAMAGE_PER_COMBO)

func _spawn_punch_burst(at_pos: Vector2) -> void:
	for i in range(8):
		var spark: ColorRect = ColorRect.new()
		spark.size = Vector2(14, 14)
		spark.position = at_pos - Vector2(7, 7)
		spark.color = Color(1.0, 0.9, 0.25) if i % 2 == 0 else Color(0.4, 0.95, 1.0)
		spark.z_index = 20
		add_child(spark)
		var angle: float = i * (TAU / 8.0) + randf_range(-0.2, 0.2)
		var dist: float = randf_range(55.0, 110.0)
		var tw: Tween = spark.create_tween()
		tw.set_parallel(true)
		tw.tween_property(spark, "position", at_pos + Vector2(cos(angle), sin(angle)) * dist, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(spark, "scale", Vector2(0.2, 0.2), 0.25)
		tw.tween_property(spark, "modulate:a", 0.0, 0.26)
		tw.chain().tween_callback(spark.queue_free)

func _play_hit_feedback(target_id: int, dmg: int = 2, label_text: String = "-2") -> void:
	var target: FishPlayer = fish_nodes.get(target_id, null)
	if not is_instance_valid(target):
		return
	var base_pos: Vector2 = fish_base_pos.get(target_id, target.global_position)
	var knock_x: float = 32.0 if base_pos.x >= 960.0 else -32.0
	var flash: Tween = target.create_tween()
	flash.tween_property(target, "modulate", Color(1.0, 0.3, 0.3, 1.0), 0.06)
	flash.parallel().tween_property(target, "position:x", base_pos.x + knock_x, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash.parallel().tween_property(target, "rotation", -0.25 if knock_x < 0 else 0.25, 0.07)
	flash.tween_property(target, "modulate", Color.WHITE, 0.18)
	flash.parallel().tween_property(target, "position:x", base_pos.x, 0.16)
	flash.parallel().tween_property(target, "rotation", 0.0, 0.16)

	var popup: Label = UIHelpers.make_title_label(label_text, 34 if dmg >= 2 else 24)
	popup.add_theme_color_override("font_color", UIHelpers.CORAL if dmg >= 2 else UIHelpers.ORANGE)
	popup.position = base_pos + Vector2(-90, -130)
	popup.custom_minimum_size = Vector2(180, 40)
	popup.z_index = 25
	add_child(popup)
	var ptw: Tween = popup.create_tween()
	ptw.set_parallel(true)
	ptw.tween_property(popup, "position:y", popup.position.y - 55.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ptw.tween_property(popup, "modulate:a", 0.0, 0.55)
	ptw.chain().tween_callback(popup.queue_free)

func generate_new_sequence(player_id: int) -> void:
	var dirs: Array[String] = ["Up", "Left", "Down", "Right"]
	var pattern: Array[String] = []
	for i in range(SEQUENCE_LENGTH):
		pattern.append(dirs[randi() % dirs.size()])
	patterns[player_id] = pattern

# --- UI UPDATES ---

func _update_boxing_ui() -> void:
	for pd in GameManager.players:
		var pid: int = pd.player_id
		_update_player_keycaps(pid, patterns.get(pid, []), input_buffers.get(pid, []))
		var hp: int = health.get(pid, 0)
		if duel_health_bars.has(pid):
			duel_health_bars[pid].value = hp
		if duel_health_labels.has(pid):
			duel_health_labels[pid].text = "KO!" if hp <= 0 else "%d / %d HP" % [hp, STARTING_HEALTH]

func _update_player_keycaps(player_id: int, pattern: Array, buffer: Array) -> void:
	if not duel_keycaps.has(player_id):
		return
	var caps: Array = duel_keycaps[player_id]
	var flashing: bool = error_timers.get(player_id, 0.0) > 0.0
	var is_ko: bool = health.get(player_id, 0) <= 0
	for i in range(caps.size()):
		var cap: Keycap = caps[i]
		if i < pattern.size():
			cap.set_legend(_legend_for(player_id, pattern[i]))
		if is_ko:
			cap.set_state("error")
		elif flashing and i == buffer.size():
			cap.set_state("error")
		elif i < buffer.size():
			cap.set_state("completed")
		elif i == buffer.size():
			cap.set_state("highlighted")
		else:
			cap.set_state("normal")

func finish_minigame() -> void:
	if not is_active:
		return
	is_active = false

	# Rank survivors by highest remaining HP descending, then eliminated players
	# in reverse elimination order (last knocked out ranks higher).
	var survivors: Array = surviving_player_ids.duplicate()
	survivors.sort_custom(func(a: int, b: int) -> bool:
		return health.get(a, 0) > health.get(b, 0))

	var final_rank: Array = []
	for pid in survivors:
		final_rank.append(pid)
	var reversed_eliminations: Array = eliminated_order.duplicate()
	reversed_eliminations.reverse()
	for pid in reversed_eliminations:
		if not final_rank.has(pid):
			final_rank.append(pid)

	var is_tie: bool = false
	if survivors.size() >= 2 and eliminated_order.is_empty():
		var top_hp: int = health.get(survivors[0], 0)
		var all_same: bool = true
		for pid in survivors:
			if health.get(pid, 0) != top_hp:
				all_same = false
				break
		is_tie = all_same

	GameManager.call_deferred("complete_minigame", final_rank, is_tie)
