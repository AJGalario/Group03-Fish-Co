class_name LobbyFish
extends CharacterBody2D

## ─────────────────────────────────────────────────────────────
##  LobbyFish — per-player fish in the Aquarium Lobby.
##
##  HUMAN players:  Move freely in all 6 directions so they can
##                  identify themselves ("Move to claim!").
##                  Movement auto-detects and confirms input layout.
##  BOT players:    Wander autonomously in 6 directions.
## ─────────────────────────────────────────────────────────────

var player_id    : int    = 0
var is_bot       : bool   = false
var player_name  : String = "Fish"
var player_color : Color  = Color.WHITE

const HUMAN_SPEED : float = 340.0
const BOT_SPEED   : float = 90.0

var tank_left   : float = 60.0
var tank_right  : float = 1860.0
var tank_top    : float = 60.0
var tank_bottom : float = 880.0

var _bot_target   : Vector2 = Vector2.ZERO
var _bot_timer    : float   = 0.0
var _home_x       : float   = 0.0

var _input_prefix : String  = "p1_"
var _has_claimed  : bool    = false
var _customizing  : bool    = false   # true while the fish re-enters with its new colour

## A human fish that swims above this y has left the top of the screen -> change colour.
const EXIT_TOP_Y  : float = -50.0

var _sprite       : Sprite2D
var _name_label   : Label
var _tip_label    : Label
var _badge_label  : Label
var _bg_rect      : ColorRect

const SKIN_ROW_OFFSETS : Array[int] = [0, 16, 32, 48]
const SKIN_DIR_MULT    : Array[float] = [1.0, 1.0, 1.0, 1.0]  # every swim row faces the same way now

func _ready() -> void:
	_input_prefix = "p%d_" % (player_id + 1)
	_bot_target   = position
	_home_x       = position.x
	_build_visuals()
	if is_bot:
		_pick_bot_target()

func _build_visuals() -> void:
	# Add physics collision shape for proper CharacterBody2D physics
	var col = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 24.0
	col.shape = shape
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture        = load("res://entities/fish/Fish_Sprite_Sheet_16.png")
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.hframes        = 16
	_sprite.vframes        = 24
	var dm: float = SKIN_DIR_MULT[player_id % SKIN_DIR_MULT.size()]
	_sprite.frame          = _skin_base()
	_sprite.scale          = Vector2(2.8 * dm, 2.8)
	_sprite.modulate       = Color.WHITE
	add_child(_sprite)

	_bg_rect = ColorRect.new()
	_bg_rect.size                   = Vector2(140, 28)
	_bg_rect.position               = Vector2(-70, -68)
	_bg_rect.color                  = Color(player_color.r, player_color.g, player_color.b, 0.45)
	add_child(_bg_rect)

	_name_label                     = Label.new()
	_name_label.text                = player_name
	_name_label.position            = Vector2(-70, -68)
	_name_label.custom_minimum_size = Vector2(140, 28)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color.WHITE)
	add_child(_name_label)

	if is_bot:
		_badge_label                     = Label.new()
		_badge_label.text                = "🤖 BOT"
		_badge_label.position            = Vector2(-40, -94)
		_badge_label.custom_minimum_size = Vector2(80, 22)
		_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_badge_label.add_theme_font_size_override("font_size", 12)
		_badge_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		add_child(_badge_label)
	else:
		_tip_label                       = Label.new()
		_tip_label.text                  = "▶ MOVE TO CLAIM!"
		_tip_label.position              = Vector2(-80, -94)
		_tip_label.custom_minimum_size   = Vector2(160, 22)
		_tip_label.horizontal_alignment  = HORIZONTAL_ALIGNMENT_CENTER
		_tip_label.add_theme_font_size_override("font_size", 11)
		_tip_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.75))
		add_child(_tip_label)
		_pulse_tip()

func drop_into_tank(target_pos: Vector2) -> void:
	position = Vector2(target_pos.x, -80.0)
	var tw = create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", target_pos.y, 0.75)
	tw.tween_callback(func():
		# Gentle bounce on entry
		var b_tw = create_tween()
		b_tw.set_trans(Tween.TRANS_SINE)
		b_tw.tween_property(self, "position:y", target_pos.y - 25.0, 0.25)
		b_tw.tween_property(self, "position:y", target_pos.y, 0.25)
	)

func _physics_process(delta: float) -> void:
	if _customizing:
		# Re-entry tween owns the position; just keep the swim animation going.
		velocity = Vector2.ZERO
		_animate_swim()
		return

	if is_bot:
		_process_bot(delta)
	else:
		_process_human(delta)

	position.x = clampf(position.x, tank_left,  tank_right)
	# Humans may swim up and out of the screen to trigger the colour change;
	# bots stay inside the tank.
	var min_y : float = tank_top if is_bot else EXIT_TOP_Y - 20.0
	position.y = clampf(position.y, min_y, tank_bottom)

	move_and_slide()
	_animate_swim()

	if not is_bot and position.y <= EXIT_TOP_Y:
		_change_colour()

func _process_human(delta: float) -> void:
	var move_x : float = Input.get_axis(_input_prefix + "left",  _input_prefix + "right")
	var move_y : float = Input.get_axis(_input_prefix + "up",    _input_prefix + "down")

	if Input.is_action_pressed(_input_prefix + "jump"):
		move_y = -1.0

	var dir : Vector2 = Vector2(move_x, move_y)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()

	velocity = lerp(velocity, dir * HUMAN_SPEED, 0.22)

	if dir.length_squared() > 0.05:
		if not _has_claimed:
			_has_claimed = true
			_on_player_claimed()

	if move_x != 0.0 and _sprite:
		var dm: float = SKIN_DIR_MULT[player_id % SKIN_DIR_MULT.size()]
		_sprite.scale.x = (-2.8 if move_x > 0.0 else 2.8) * dm

func _on_player_claimed() -> void:
	var scheme_name = "WASD"
	if InputManager:
		scheme_name = InputManager.get_control_scheme(player_id)
		InputManager.set_player_claimed_scheme(player_id, scheme_name, InputManager.get_device_index(player_id))

	if _tip_label:
		_tip_label.text = "✓ CLAIMED (%s)\n↑ swim off the top to change colour" % scheme_name
		_tip_label.position = Vector2(-110, -112)
		_tip_label.custom_minimum_size = Vector2(220, 22)
		_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tip_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		var tw = create_tween()
		tw.tween_interval(4.0)
		tw.tween_property(_tip_label, "modulate:a", 0.0, 0.4)

func _process_bot(delta: float) -> void:
	_bot_timer -= delta
	if _bot_timer <= 0.0:
		_pick_bot_target()

	var dir : Vector2 = (_bot_target - position)
	if dir.length_squared() < 400.0:
		_pick_bot_target()
		dir = (_bot_target - position)

	if dir.length_squared() > 1.0:
		dir = dir.normalized()

	velocity = lerp(velocity, dir * BOT_SPEED, 0.08)

	if dir.x != 0.0 and _sprite:
		var dm: float = SKIN_DIR_MULT[player_id % SKIN_DIR_MULT.size()]
		_sprite.scale.x = (-2.8 if dir.x > 0.0 else 2.8) * dm

func _pick_bot_target() -> void:
	var half_w : float = 220.0
	var half_h : float = 180.0
	_bot_target = Vector2(
		clampf(_home_x + randf_range(-half_w, half_w), tank_left  + 40.0, tank_right  - 40.0),
		clampf(
			(tank_top + tank_bottom) * 0.5 + randf_range(-half_h, half_h),
			tank_top  + 40.0,
			tank_bottom - 40.0
		)
	)
	_bot_timer = randf_range(1.8, 3.4)

func _animate_swim() -> void:
	if not _sprite:
		return
	var speed_sq : float = velocity.length_squared()
	var base     : int   = _skin_base()

	if speed_sq > 200.0:
		_sprite.frame = base + (int(Time.get_ticks_msec() / 140) % 4)
	else:
		_sprite.frame = base

func _pulse_tip() -> void:
	if not _tip_label:
		return
	var t : Tween = create_tween().set_loops()
	t.tween_property(_tip_label, "modulate:a", 0.2, 0.7).set_trans(Tween.TRANS_SINE)
	t.tween_property(_tip_label, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)


# ─────────────────────────────────────────────────────────────
#  Colour customisation: swim up off the top of the screen and the
#  fish comes back down in the next colour nobody else is wearing.
# ─────────────────────────────────────────────────────────────

func _skin_base() -> int:
	var pd: PlayerData = GameManager.get_player_data(player_id)
	return pd.get_skin_frame() if pd else PlayerData.skin_base_frame(PlayerData.DEFAULT_SKINS[player_id % PlayerData.DEFAULT_SKINS.size()])

func _change_colour() -> void:
	if _customizing or is_bot:
		return
	_customizing = true

	var new_skin : int = GameManager.cycle_player_skin(player_id)
	var pd : PlayerData = GameManager.get_player_data(player_id)
	if pd:
		player_color = pd.get_color()
	if _sprite:
		_sprite.frame = _skin_base()
	if _bg_rect:
		_bg_rect.color = Color(player_color.r, player_color.g, player_color.b, 0.45)

	_show_colour_popup(PlayerData.SKIN_NAMES[new_skin] if new_skin >= 0 else "")

	# Let the rest of the lobby (leaderboard dots etc.) pick up the new colour.
	var lobby := get_tree().current_scene
	if lobby and lobby.has_method("_refresh_lobby_ui"):
		lobby.call("_refresh_lobby_ui")

	# Come back in from the top of the tank.
	velocity = Vector2.ZERO
	drop_into_tank(Vector2(position.x, clampf(360.0, tank_top + 40.0, tank_bottom - 40.0)))
	get_tree().create_timer(1.3).timeout.connect(func(): _customizing = false)

func _show_colour_popup(colour_name: String) -> void:
	if colour_name == "":
		return
	var lbl := Label.new()
	lbl.text = "NEW COLOUR: %s" % colour_name.to_upper()
	lbl.position = Vector2(-90, -120)
	lbl.custom_minimum_size = Vector2(180, 22)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", player_color.lerp(Color.WHITE, 0.4))
	add_child(lbl)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(lbl.queue_free)
