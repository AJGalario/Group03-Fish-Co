extends Control

# Fish Co. Main Menu — Pet Shop Exterior & Opening Zoom Intro
# Starts outside the "FISH CO." pet shop with live fish swimming in the
# display window, then zooms straight through the glass into the aquarium!

const BUBBLE_TEXTURE := preload("res://assets/generated/ui_bubble.png")
const SHOP_EXTERIOR := preload("res://assets/generated/pet_shop_exterior.png")
const FISH_SHEET := preload("res://entities/fish/Fish_Sprite_Sheet_16.png")
const SETTINGS_SCENE := preload("res://scenes/ui/SettingsMenu.tscn")
const CREDITS_SCENE := preload("res://scenes/ui/CreditsOverlay.tscn")

# Center of the glowing display aquarium window inside pet_shop_exterior.png (1920x1080)
const WINDOW_CENTER := Vector2(1130.0, 585.0)
const WINDOW_BOUNDS := Rect2(815.0, 430.0, 630.0, 290.0)

var _shop_stage: Control
var _title_box: VBoxContainer
var _menu_panel: PanelContainer
var _footer_lbl: Label
var _flash_rect: ColorRect
var _settings_menu: Control = null
var _credits_overlay: Control = null
var _window_fishes: Array[Dictionary] = []
var _is_entering: bool = false

func _ready() -> void:
	var fishco_theme: Theme = load("res://ui/theme/FishCoTheme.tres")
	self.theme = fishco_theme
	_build_shop_backdrop()
	_build_title()
	_build_buttons()
	_play_opening_establishing_shot()

func _build_shop_backdrop() -> void:
	# Dark framing behind the shop stage during initial zoom-in settle
	var base_bg: ColorRect = ColorRect.new()
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_bg.color = Color(0.03, 0.08, 0.14, 1.0)
	add_child(base_bg)

	_shop_stage = Control.new()
	_shop_stage.size = Vector2(1920, 1080)
	_shop_stage.pivot_offset = WINDOW_CENTER
	add_child(_shop_stage)

	var bg: TextureRect = TextureRect.new()
	bg.texture = SHOP_EXTERIOR
	bg.size = Vector2(1920, 1080)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_shop_stage.add_child(bg)

	# Tiny preview fish swimming inside the storefront's display aquarium
	var fish_layer: Control = Control.new()
	fish_layer.position = WINDOW_BOUNDS.position
	fish_layer.size = WINDOW_BOUNDS.size
	fish_layer.clip_contents = true
	fish_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_stage.add_child(fish_layer)

	if BUBBLE_TEXTURE:
		UIHelpers.spawn_bubbles(fish_layer, BUBBLE_TEXTURE, 6, WINDOW_BOUNDS.size)

	for i in range(4):
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = FISH_SHEET
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.hframes = 16
		sp.vframes = 24
		sp.frame = PlayerData.skin_base_frame(PlayerData.DEFAULT_SKINS[i % PlayerData.DEFAULT_SKINS.size()])
		sp.modulate = Color.WHITE
		var sc: float = randf_range(1.6, 2.1)
		var dir: float = 1.0 if i % 2 == 0 else -1.0
		sp.scale = Vector2(-sc if dir > 0 else sc, sc)
		sp.position = Vector2(randf_range(70.0, WINDOW_BOUNDS.size.x - 70.0), randf_range(70.0, WINDOW_BOUNDS.size.y - 60.0))
		fish_layer.add_child(sp)
		_window_fishes.append({
			"sprite": sp,
			"vx": dir * randf_range(55.0, 95.0),
			"base_y": sp.position.y,
			"phase": randf() * TAU,
			"row": PlayerData.skin_base_frame(PlayerData.DEFAULT_SKINS[i % PlayerData.DEFAULT_SKINS.size()]),
			"scale": sc
		})

func _process(delta: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	for entry in _window_fishes:
		var sp: Sprite2D = entry["sprite"]
		if not is_instance_valid(sp):
			continue
		sp.position.x += entry["vx"] * delta
		sp.position.y = entry["base_y"] + sin(t * 2.5 + entry["phase"]) * 10.0
		sp.frame = entry["row"] + (int(t * 6.0) % 4)
		if sp.position.x > WINDOW_BOUNDS.size.x - 45.0:
			entry["vx"] = -absf(entry["vx"])
		elif sp.position.x < 45.0:
			entry["vx"] = absf(entry["vx"])
		var sc: float = entry["scale"]
		sp.scale.x = -sc if entry["vx"] > 0.0 else sc

func _build_title() -> void:
	_title_box = VBoxContainer.new()
	_title_box.position = Vector2(50, 40)
	_title_box.custom_minimum_size = Vector2(680, 0)
	_title_box.add_theme_constant_override("separation", 6)
	add_child(_title_box)

	var badge: PanelContainer = PanelContainer.new()
	_title_box.add_child(badge)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	badge.add_child(bv)

	var title: Label = UIHelpers.make_title_label("FISH CO.", 76)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bv.add_child(title)

	var subtitle: Label = UIHelpers.make_sub_label("THE ADOPTION FRENZY", 30, UIHelpers.P1_COLOR)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bv.add_child(subtitle)

	var tagline: Label = UIHelpers.make_sub_label("Outswim rival tankmates in the pet shop to get adopted by a family or swim as allies and solve through puzzles!", 20, UIHelpers.MIST)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.custom_minimum_size = Vector2(600, 0)
	bv.add_child(tagline)

	UIHelpers.float_node(_title_box, 6.0, 2.8)

func _build_buttons() -> void:
	_menu_panel = PanelContainer.new()
	_menu_panel.position = Vector2(50, 320)
	add_child(_menu_panel)

	var menu_box: VBoxContainer = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 14)
	_menu_panel.add_child(menu_box)

	var play_btn: Button = Button.new()
	play_btn.text = "ENTER AQUARIUM"
	play_btn.custom_minimum_size = Vector2(360, 72)
	play_btn.add_theme_font_size_override("font_size", 30)
	play_btn.pressed.connect(_on_enter_aquarium_pressed)
	menu_box.add_child(play_btn)

	var settings_btn: Button = Button.new()
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(360, 56)
	settings_btn.pressed.connect(_on_settings_pressed)
	menu_box.add_child(settings_btn)

	var credits_btn: Button = Button.new()
	credits_btn.text = "Credits"
	credits_btn.custom_minimum_size = Vector2(360, 56)
	credits_btn.pressed.connect(_on_credits_pressed)
	menu_box.add_child(credits_btn)

	var quit_btn: Button = Button.new()
	quit_btn.text = "Quit"
	quit_btn.custom_minimum_size = Vector2(360, 56)
	quit_btn.pressed.connect(_on_quit_pressed)
	menu_box.add_child(quit_btn)

	_footer_lbl = UIHelpers.make_sub_label("2–4 Players Local  •  Fight for the Adoption Net!", 20, UIHelpers.CREAM)
	_footer_lbl.add_theme_color_override("font_shadow_color", Color(0, 0.1, 0.18, 0.9))
	_footer_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_footer_lbl.anchor_left = 0.5
	_footer_lbl.anchor_right = 0.5
	_footer_lbl.anchor_top = 1.0
	_footer_lbl.anchor_bottom = 1.0
	_footer_lbl.offset_left = -400
	_footer_lbl.offset_right = 400
	_footer_lbl.offset_top = -54
	_footer_lbl.offset_bottom = -18
	add_child(_footer_lbl)

	# Black transition fade overlay used during the glass-entry zoom
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	if SETTINGS_SCENE:
		_settings_menu = SETTINGS_SCENE.instantiate()
		_settings_menu.visible = false
		add_child(_settings_menu)

	if CREDITS_SCENE:
		_credits_overlay = CREDITS_SCENE.instantiate()
		_credits_overlay.visible = false
		add_child(_credits_overlay)

func _play_opening_establishing_shot() -> void:
	# Smoothly glide in from outside the pet shop to frame the storefront
	_shop_stage.scale = Vector2(0.88, 0.88)
	_shop_stage.modulate.a = 0.0
	_title_box.modulate.a = 0.0
	_menu_panel.modulate.a = 0.0

	var intro_tw: Tween = create_tween()
	intro_tw.set_parallel(true)
	intro_tw.tween_property(_shop_stage, "scale", Vector2.ONE, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro_tw.tween_property(_shop_stage, "modulate:a", 1.0, 0.65)
	intro_tw.tween_property(_title_box, "modulate:a", 1.0, 0.7).set_delay(0.35)
	intro_tw.tween_property(_menu_panel, "modulate:a", 1.0, 0.7).set_delay(0.45)

func _on_enter_aquarium_pressed() -> void:
	if _is_entering:
		return
	_is_entering = true
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_door_chime()
	GameManager.setup_local_players()
	_zoom_into_aquarium("res://scenes/aquarium_lobby/AquariumLobby.tscn")

func _on_settings_pressed() -> void:
	if _is_entering:
		return
	if _settings_menu and _settings_menu.has_method("open_settings"):
		_settings_menu.open_settings()

func _on_credits_pressed() -> void:
	if _is_entering:
		return
	if _credits_overlay and _credits_overlay.has_method("start_credits"):
		_credits_overlay.start_credits()

func _zoom_into_aquarium(target_scene: String) -> void:
	# Fade UI chrome and zoom camera straight through the storefront aquarium window, fading smoothly to black
	var zoom_tw: Tween = create_tween()
	zoom_tw.set_parallel(true)
	zoom_tw.tween_property(_title_box, "modulate:a", 0.0, 0.25)
	zoom_tw.tween_property(_menu_panel, "modulate:a", 0.0, 0.25)
	zoom_tw.tween_property(_footer_lbl, "modulate:a", 0.0, 0.2)
	zoom_tw.tween_property(_shop_stage, "scale", Vector2(3.15, 3.15), 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	zoom_tw.tween_property(_flash_rect, "color:a", 1.0, 0.55).set_delay(0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	zoom_tw.chain().tween_callback(func():
		get_tree().change_scene_to_file(target_scene)
		if has_node("/root/FadeTransition"):
			get_node("/root/FadeTransition").fade_in_from_black(0.55))

func _on_quit_pressed() -> void:
	get_tree().quit()
