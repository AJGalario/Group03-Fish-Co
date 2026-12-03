extends MinigameBase

# Minigame 5: Puffer Panic (2-4P Competitive Edition)
# Eat pellets to inflate; biggest pufferfish when time expires wins.
# Competitive Punishment System:
#   - Press Action / Slap to SPINE-DASH forward!
#   - Dashing into a rival (or bumping while >= 12 size larger) POPS them:
#     they deflate, get knocked away, spill golden pellets, and you steal +5 size!
# Hazards: sharp coral, bouncing debris, and a patrolling Sea Urchin.

const FoodScene = preload("res://scenes/minigames/mg_puffer_panic/PufferFood.tscn")

# --- INFLATION & COMBAT ---
const START_INFLATION: float = 12.0
const MAX_INFLATION: float = 100.0
const FOOD_INFLATION: float = 8.0
const GOLDEN_FOOD_INFLATION: float = 14.0
const CORAL_DEFLATION: float = 15.0
const DEBRIS_DEFLATION: float = 10.0
const BASH_DEFLATION: float = 14.0
const BASH_STEAL_BONUS: float = 5.0
const IMMUNITY_TIME: float = 1.15
const SPEED_PENALTY_MAX: float = 0.40

const DASH_COOLDOWN: float = 1.35
const DASH_DURATION: float = 0.22
const DASH_SPEED_BOOST: float = 520.0
const SIZE_BULLY_THRESHOLD: float = 14.0

var inflation: Dictionary = {}        # player_id -> float
var immunity_timer: Dictionary = {}   # player_id -> float
var dash_cooldown: Dictionary = {}    # player_id -> float
var dash_timer: Dictionary = {}       # player_id -> float
var dash_dir: Dictionary = {}         # player_id -> Vector2
var inflation_bars: Dictionary = {}   # player_id -> ProgressBar
var dash_labels: Dictionary = {}      # player_id -> Label
var food_count: int = 0
const TARGET_FOOD_ON_SCREEN: int = 7

var hazard_corals: Array = []
var hazard_debris: Array = []
var hazard_currents: Array = []
var ride_turtles: Array = []   # decorative turtles drifting inside the current zones
var urchin_hazard: Area2D = null
var urchin_dir: Vector2 = Vector2(1, 0.45)

@onready var hazard_container: Node2D = $HazardContainer
@onready var food_container: Node2D = $FoodContainer

func _ready() -> void:
	minigame_title = "Puffer Panic"
	minigame_instructions = "EAT TO INFLATE! PRESS SLAP / ACTION TO SPINE-DASH RIVALS & STEAL THEIR SIZE!"
	minigame_controls_p1 = "WASD to swim, SPACE / F to Spine-Dash"
	minigame_controls_p2 = "Arrows to swim, ENTER / / to Spine-Dash"
	round_time = 40.0
	end_round_on_last_survivor = false
	super._ready()

	for pd in GameManager.players:
		var pid: int = pd.player_id
		inflation[pid] = START_INFLATION
		immunity_timer[pid] = 0.0
		dash_cooldown[pid] = 0.0
		dash_timer[pid] = 0.0
		dash_dir[pid] = Vector2.RIGHT

	_build_hazards()
	_build_size_ui()
	_update_size_ui()

func setup_players() -> void:
	super.setup_players()
	for child in get_children():
		if child is FishPlayer:
			child.zero_gravity = true
			child.base_speed = 460.0
			child.slap_enabled = false

func _process(delta: float) -> void:
	super._process(delta)
	if not is_active:
		return

	# Immunity & Dash timers
	for pid in immunity_timer:
		if immunity_timer[pid] > 0.0:
			immunity_timer[pid] = maxf(0.0, immunity_timer[pid] - delta)
			if immunity_timer[pid] == 0.0:
				_set_fish_tint(pid, Color.WHITE)

	var dash_ui_dirty: bool = false
	for pd in GameManager.players:
		var pid: int = pd.player_id
		if dash_cooldown.get(pid, 0.0) > 0.0:
			dash_cooldown[pid] = maxf(0.0, dash_cooldown[pid] - delta)
			if dash_cooldown[pid] == 0.0:
				dash_ui_dirty = true
		if dash_timer.get(pid, 0.0) > 0.0:
			dash_timer[pid] = maxf(0.0, dash_timer[pid] - delta)

		if pd.is_bot:
			if dash_cooldown.get(pid, 0.0) <= 0.0:
				var bot_fish: FishPlayer = _get_fish(pid)
				if bot_fish and _should_bot_dash(bot_fish):
					_trigger_spine_dash(pid)
					dash_ui_dirty = true
		else:
			var slap_action: String = "p%d_slap" % (pid + 1)
			var act_action: String = "p%d_action" % (pid + 1)
			var pressed: bool = (InputMap.has_action(slap_action) and Input.is_action_just_pressed(slap_action)) \
				or (InputMap.has_action(act_action) and Input.is_action_just_pressed(act_action))
			if pressed:
				_trigger_spine_dash(pid)
				dash_ui_dirty = true

	if dash_ui_dirty:
		_update_size_ui()

	# Keep the arena stocked with food (contested golden pellets spawn near center hazards)
	if food_count < TARGET_FOOD_ON_SCREEN:
		_spawn_food(randf() < 0.28)

func _get_fish(pid: int) -> FishPlayer:
	for child in get_children():
		if child is FishPlayer and child.player_id == pid and not child.is_dead:
			return child
	return null

func _should_bot_dash(bot_fish: FishPlayer) -> bool:
	for child in get_children():
		if child is FishPlayer and child != bot_fish and not child.is_dead:
			if bot_fish.global_position.distance_to(child.global_position) <= 190.0:
				return true
	return false

func _trigger_spine_dash(pid: int) -> void:
	if dash_cooldown.get(pid, 0.0) > 0.0:
		return
	var fish: FishPlayer = _get_fish(pid)
	if fish == null:
		return

	var dir: Vector2 = fish.velocity.normalized()
	if dir.length_squared() < 0.1:
		var visuals: Node2D = fish.get_node_or_null("Visuals")
		var facing_right: bool = visuals != null and visuals.scale.x < 0.0
		dir = Vector2.RIGHT if facing_right else Vector2.LEFT

	dash_dir[pid] = dir
	dash_timer[pid] = DASH_DURATION
	dash_cooldown[pid] = DASH_COOLDOWN
	fish.velocity = dir * (fish.base_speed + DASH_SPEED_BOOST)

	# Visual spine burst around the dashing puffer
	var visuals: Node2D = fish.get_node_or_null("Visuals")
	if visuals:
		var rest: float = fish.body_scale
		var sign_x: float = 1.0 if visuals.scale.x >= 0.0 else -1.0
		var tw: Tween = fish.create_tween()
		tw.tween_property(visuals, "scale", Vector2(sign_x * rest * 1.32, rest * 1.32), 0.08)
		tw.tween_property(visuals, "scale", Vector2(sign_x * rest, rest), 0.16)
	_spawn_popup(fish.global_position, "SPIKE DASH!", UIHelpers.CYAN)

func _set_fish_tint(pid: int, color: Color) -> void:
	for child in get_children():
		if child is FishPlayer and child.player_id == pid:
			child.modulate = color

# --- FOOD ---

func _spawn_food(is_golden: bool = false, at_pos: Vector2 = Vector2.INF) -> void:
	var food: Area2D = FoodScene.instantiate()
	if at_pos != Vector2.INF:
		food.position = Vector2(clampf(at_pos.x, 140.0, 1780.0), clampf(at_pos.y, 140.0, 920.0))
	elif is_golden:
		# High-value golden pellets spawn near the contested middle
		food.position = Vector2(randf_range(520.0, 1400.0), randf_range(240.0, 820.0))
	else:
		food.position = Vector2(randf_range(150.0, 1770.0), randf_range(150.0, 900.0))

	food.set_meta("is_golden", is_golden)
	if is_golden:
		food.modulate = Color(1.35, 1.1, 0.6, 1.0)   # brighter, warmer coin
		food.scale = Vector2(1.45, 1.45)

	food.body_entered.connect(_on_food_eaten.bind(food))
	food.tree_exited.connect(_on_food_removed)
	food_container.add_child(food)
	food_count += 1

func _on_food_removed() -> void:
	food_count -= 1

func _on_food_eaten(body: Node2D, food: Area2D) -> void:
	if not (body is FishPlayer) or not inflation.has(body.player_id):
		return
	var is_gold: bool = food.get_meta("is_golden", false)
	var gain: float = GOLDEN_FOOD_INFLATION if is_gold else FOOD_INFLATION
	inflation[body.player_id] = minf(MAX_INFLATION, inflation[body.player_id] + gain)
	_apply_size(body.player_id)
	_update_size_ui()
	if is_gold:
		_spawn_popup(body.global_position, "+%d GOLD!" % int(gain), UIHelpers.P1_COLOR)
	food.queue_free()

func _apply_size(pid: int) -> void:
	for child in get_children():
		if child is FishPlayer and child.player_id == pid:
			var t: float = inflation[pid] / MAX_INFLATION
			var target_scale: float = 1.0 + t * 1.4  # 1x -> 2.4x (Sprite already 3x)
			child.set_body_scale(target_scale)
			child.base_speed = 460.0 * (1.0 - SPEED_PENALTY_MAX * t)

# --- HAZARDS ---

func _build_hazards() -> void:
	# 3 red octopuses guarding the arena (were red coral squares)
	var octo_positions: Array = [Vector2(960, 190), Vector2(320, 930), Vector2(1600, 930)]
	for pos in octo_positions:
		var octo: AnimSprite = SpriteLib.make_creature(SpriteLib.Creature.OCTOPUS, 1.9)
		octo.name = "Creature"
		var coral: Area2D = _make_hazard_body(Vector2(60, 66), Color(0.9, 0.3, 0.25), false, octo)
		coral.position = pos
		coral.body_entered.connect(_on_coral_hit)
		hazard_container.add_child(coral)
		hazard_corals.append(coral)

	# 2 drifting pieces of junk that float across the arena and knock fish back
	# (were brown rock squares) - random object, spins according to its shape
	for i in range(2):
		var item: Dictionary = SpriteLib.pick_debris_item()
		var junk: Sprite2D = SpriteLib.make_debris_sprite(item, 70.0)
		junk.name = "Junk"
		var hit: float = 70.0 * float(item["radius"])
		var debris: Area2D = _make_hazard_body(Vector2(hit, hit), Color(0.45, 0.4, 0.35), false, junk)
		debris.position = Vector2(randf_range(400.0, 1500.0), randf_range(250.0, 800.0))
		debris.set_meta("drift", Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * randf_range(80.0, 140.0))
		debris.set_meta("spin", SpriteLib.debris_spin(item))
		debris.body_entered.connect(_on_debris_hit.bind(debris))
		hazard_container.add_child(debris)
		hazard_debris.append(debris)

	# Patrolling central purple squid that keeps players moving (was the purple urchin square)
	var squid: AnimSprite = SpriteLib.make_creature(SpriteLib.Creature.SQUID, 2.2)
	squid.name = "Creature"
	urchin_hazard = _make_hazard_body(Vector2(46, 70), Color(0.68, 0.2, 0.68), false, squid)
	urchin_hazard.position = Vector2(960, 540)
	urchin_hazard.body_entered.connect(_on_urchin_hit)
	hazard_container.add_child(urchin_hazard)

	# 2 water current zones that push fish sideways
	for i in range(2):
		var current: Area2D = _make_hazard_body(Vector2(260, 420), Color(0.3, 0.6, 0.9, 0.18), true)
		current.position = Vector2(500.0 + i * 900.0, 540.0)
		var push_x: float = 1.0 if i == 0 else -1.0
		current.set_meta("push_dir", Vector2(push_x, 0.0))
		current.set_meta("push_strength", 160.0)
		hazard_container.add_child(current)
		hazard_currents.append(current)

		# Green turtles ride the currents (purely visual - they never hurt anyone)
		for t in range(2):
			var turtle: AnimSprite = SpriteLib.make_creature(SpriteLib.Creature.TURTLE, 1.6)
			turtle.position = Vector2(randf_range(-110.0, 110.0), -90.0 + t * 180.0 + randf_range(-30.0, 30.0))
			turtle.flip_h = push_x < 0.0
			turtle.set_meta("dir", push_x)
			turtle.set_meta("speed", randf_range(45.0, 80.0))
			current.add_child(turtle)
			ride_turtles.append(turtle)

func _make_hazard_body(shape_size: Vector2, color: Color, sensor_only: bool = false, visual_node: Node2D = null) -> Area2D:
	var area: Area2D = Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = shape_size
	shape.shape = rect
	area.add_child(shape)
	if visual_node != null:
		area.add_child(visual_node)
	else:
		# Plain tinted rectangle (used by the translucent current zones)
		var visual: ColorRect = ColorRect.new()
		visual.position = -shape_size / 2.0
		visual.size = shape_size
		visual.color = color
		visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(visual)
	if sensor_only:
		area.monitoring = true
	return area

func _on_coral_hit(body: Node2D) -> void:
	_apply_hazard_deflate(body, CORAL_DEFLATION, _nearest_coral_position(body.global_position), 95.0)

func _on_debris_hit(body: Node2D, debris: Area2D) -> void:
	_apply_hazard_deflate(body, DEBRIS_DEFLATION, debris.global_position, 115.0)

func _on_urchin_hit(body: Node2D) -> void:
	if urchin_hazard:
		_apply_hazard_deflate(body, CORAL_DEFLATION, urchin_hazard.global_position, 130.0)

func _apply_hazard_deflate(body: Node2D, amount: float, source_pos: Vector2, knockback_px: float, spill_pellets: bool = false) -> void:
	if not (body is FishPlayer):
		return
	var pid: int = body.player_id
	if not inflation.has(pid) or immunity_timer[pid] > 0.0:
		return

	immunity_timer[pid] = IMMUNITY_TIME
	var lost: float = minf(inflation[pid] - START_INFLATION, amount)
	inflation[pid] = maxf(START_INFLATION, inflation[pid] - amount)
	_apply_size(pid)
	_update_size_ui()

	var away: Vector2 = (body.global_position - source_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2(0, -1)
	body.position += away * knockback_px

	if spill_pellets and lost >= 4.0:
		for i in range(2):
			var offset: Vector2 = Vector2(randf_range(-90.0, 90.0), randf_range(-90.0, 90.0))
			_spawn_food(true, body.global_position + offset)

	_set_fish_tint(pid, Color(1.0, 0.4, 0.4))
	var visuals: Node2D = body.get_node_or_null("Visuals")
	if visuals:
		var target_y: float = body.body_scale
		var tween: Tween = body.create_tween()
		tween.tween_property(visuals, "scale:y", target_y * 0.72, 0.1)
		tween.tween_property(visuals, "scale:y", target_y, 0.22)
	_spawn_popup(body.global_position, "-%d" % int(amount), UIHelpers.CORAL)

func _nearest_coral_position(from: Vector2) -> Vector2:
	var nearest: Vector2 = Vector2(960, 540)
	var best: float = INF
	for coral in hazard_corals:
		var d: float = coral.global_position.distance_squared_to(from)
		if d < best:
			best = d
			nearest = coral.global_position
	return nearest

func _physics_process(delta: float) -> void:
	if not is_active:
		return

	# Maintain Spine-Dash momentum
	var fishes: Array[FishPlayer] = []
	for child in get_children():
		if child is FishPlayer and not child.is_dead:
			fishes.append(child)
			var pid: int = child.player_id
			if dash_timer.get(pid, 0.0) > 0.0:
				child.velocity = dash_dir.get(pid, Vector2.RIGHT) * (child.base_speed + DASH_SPEED_BOOST)

	# Player-vs-Player Spine Bash / Size Bully collisions
	for i in range(fishes.size()):
		for j in range(i + 1, fishes.size()):
			var a: FishPlayer = fishes[i]
			var b: FishPlayer = fishes[j]
			var hit_dist: float = (a.body_scale + b.body_scale) * 32.0
			if a.global_position.distance_to(b.global_position) <= hit_dist:
				_resolve_pvp_bump(a, b)

	# Drift debris chunks
	for debris in hazard_debris:
		var drift: Vector2 = debris.get_meta("drift", Vector2.ZERO)
		debris.position += drift * delta
		debris.rotation += float(debris.get_meta("spin", 1.0)) * delta
		if debris.position.x < 120.0 or debris.position.x > 1800.0:
			drift.x = -drift.x
			debris.set_meta("drift", drift)
		if debris.position.y < 120.0 or debris.position.y > 960.0:
			drift.y = -drift.y
			debris.set_meta("drift", drift)

	# Patrol central Sea Urchin
	if urchin_hazard:
		urchin_hazard.position += urchin_dir * 165.0 * delta
		var squid_sprite: Sprite2D = urchin_hazard.get_node_or_null("Creature")
		if squid_sprite:
			squid_sprite.flip_h = urchin_dir.x > 0.0
		if urchin_hazard.position.x < 340.0 or urchin_hazard.position.x > 1580.0:
			urchin_dir.x = -urchin_dir.x
		if urchin_hazard.position.y < 230.0 or urchin_hazard.position.y > 850.0:
			urchin_dir.y = -urchin_dir.y

	# Turtles cruise along with their current and wrap around inside its zone
	for turtle in ride_turtles:
		if is_instance_valid(turtle):
			turtle.position.x += float(turtle.get_meta("dir", 1.0)) * float(turtle.get_meta("speed", 50.0)) * delta
			if turtle.position.x > 150.0:
				turtle.position.x = -150.0
			elif turtle.position.x < -150.0:
				turtle.position.x = 150.0

	# Water currents
	for current in hazard_currents:
		for body in current.get_overlapping_bodies():
			if body is FishPlayer:
				var push_dir: Vector2 = current.get_meta("push_dir", Vector2.ZERO)
				var push_strength: float = current.get_meta("push_strength", 0.0)
				body.position += push_dir * push_strength * delta

	# Keep fish inside the arena
	for child in fishes:
		child.position.x = clampf(child.position.x, 120.0, 1800.0)
		child.position.y = clampf(child.position.y, 120.0, 960.0)

func _resolve_pvp_bump(a: FishPlayer, b: FishPlayer) -> void:
	var a_dashing: bool = dash_timer.get(a.player_id, 0.0) > 0.0
	var b_dashing: bool = dash_timer.get(b.player_id, 0.0) > 0.0
	var a_inf: float = inflation.get(a.player_id, START_INFLATION)
	var b_inf: float = inflation.get(b.player_id, START_INFLATION)

	var attacker: FishPlayer = null
	var victim: FishPlayer = null

	if a_dashing and not b_dashing:
		attacker = a
		victim = b
	elif b_dashing and not a_dashing:
		attacker = b
		victim = a
	elif a_inf >= b_inf + SIZE_BULLY_THRESHOLD:
		attacker = a
		victim = b
	elif b_inf >= a_inf + SIZE_BULLY_THRESHOLD:
		attacker = b
		victim = a
	else:
		# Equal bump: gentle bounce apart
		var sep: Vector2 = (b.global_position - a.global_position).normalized()
		if sep == Vector2.ZERO:
			sep = Vector2.RIGHT
		a.position -= sep * 22.0
		b.position += sep * 22.0
		return

	if immunity_timer.get(victim.player_id, 0.0) > 0.0:
		return

	_apply_hazard_deflate(victim, BASH_DEFLATION, attacker.global_position, 145.0, true)
	inflation[attacker.player_id] = minf(MAX_INFLATION, inflation[attacker.player_id] + BASH_STEAL_BONUS)
	_apply_size(attacker.player_id)
	_update_size_ui()
	_spawn_popup(attacker.global_position, "POP! +%d" % int(BASH_STEAL_BONUS), UIHelpers.GREEN)

func _spawn_popup(pos: Vector2, text: String, color: Color) -> void:
	var lbl: Label = UIHelpers.make_title_label(text, 22)
	lbl.add_theme_color_override("font_color", color)
	lbl.position = pos + Vector2(-80, -70)
	lbl.custom_minimum_size = Vector2(160, 28)
	lbl.z_index = 25
	add_child(lbl)
	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 40.0, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)

# --- SCORING ---

func finish_minigame() -> void:
	if not is_active:
		return
	is_active = false

	var pids: Array = inflation.keys()
	pids.sort_custom(func(a: int, b: int) -> bool:
		return inflation[a] > inflation[b])
	var ranked: Array = []
	for pid in pids:
		ranked.append(pid)

	var is_tie: bool = pids.size() >= 2 and is_equal_approx(inflation[pids[0]], inflation[pids[1]])
	GameManager.call_deferred("complete_minigame", ranked, is_tie)

func _build_size_ui() -> void:
	var bar1: ProgressBar = get_node_or_null("HUD/Margin/TopBar/InflationBar1")
	var bar2: ProgressBar = get_node_or_null("HUD/Margin/TopBar/InflationBar2")
	if bar1:
		bar1.visible = false
	if bar2:
		bar2.visible = false

	var top_bar: HBoxContainer = get_node_or_null("HUD/Margin/TopBar")
	if top_bar == null:
		return

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	top_bar.add_child(row)

	for pd in GameManager.players:
		var box: VBoxContainer = VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		row.add_child(box)

		var lbl: Label = UIHelpers.make_sub_label("P%d: %d" % [pd.player_id + 1, int(START_INFLATION)], 14, pd.get_color())
		box.add_child(lbl)
		dash_labels[pd.player_id] = lbl

		var bar: ProgressBar = UIHelpers.make_player_progress(16.0, pd.get_color())
		bar.custom_minimum_size = Vector2(125, 16)
		bar.max_value = MAX_INFLATION
		bar.value = START_INFLATION
		box.add_child(bar)
		inflation_bars[pd.player_id] = bar

func _update_size_ui() -> void:
	for pid in inflation_bars:
		var inf_val: float = inflation.get(pid, 0.0)
		inflation_bars[pid].value = inf_val
		if dash_labels.has(pid):
			var ready_tag: String = "⚡DASH" if dash_cooldown.get(pid, 0.0) <= 0.0 else "..."
			dash_labels[pid].text = "P%d %d (%s)" % [pid + 1, int(inf_val), ready_tag]
