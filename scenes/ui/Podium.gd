extends Control

# THE ADOPTION CEREMONY — The Grand Finale!
# Sequence: standings & family reveal -> net dips into the tank ->
# winning fish is gently scooped up toward the family's carrier bowl ->
# confetti burst & Official Adoption Certificate!

const BUBBLE_TEXTURE := preload("res://assets/generated/ui_bubble.png")
const CEREMONY_BG := preload("res://assets/generated/adoption_ceremony_bg.png")
const NET_TEXTURE := preload("res://assets/generated/aquarium_net.png")
const FISH_SHEET := preload("res://entities/fish/Fish_Sprite_Sheet_16.png")

var winners: Array[PlayerData] = []
var stage_label: Label = null
var cert_panel: PanelContainer = null
var cert_title: Label = null
var cert_body: Label = null
var net_sprite: Sprite2D = null
var fish_sprites: Array[Sprite2D] = []
var confetti_layer: Control = null

func _ready() -> void:
	if GameManager.players.size() < 2:
		GameManager.setup_local_players(2)
		GameManager.players[0].total_score = 12
		GameManager.players[1].total_score = 9

	var fishco_theme: Theme = load("res://ui/theme/FishCoTheme.tres")
	self.theme = fishco_theme
	_build_scene()
	_run_ceremony()

func _build_scene() -> void:
	# Illustrated pet-shop family viewing backdrop
	var bg: TextureRect = TextureRect.new()
	bg.texture = CEREMONY_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.z_index = -20
	add_child(bg)

	var bubbles: Control = Control.new()
	bubbles.set_anchors_preset(Control.PRESET_FULL_RECT)
	bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubbles.z_index = -10
	add_child(bubbles)
	if BUBBLE_TEXTURE:
		UIHelpers.spawn_bubbles(bubbles, BUBBLE_TEXTURE, 12, Vector2(1920, 1080))

	confetti_layer = Control.new()
	confetti_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	confetti_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	confetti_layer.z_index = 20
	add_child(confetti_layer)

	# Top Banner
	var banner: PanelContainer = PanelContainer.new()
	banner.position = Vector2(460, 26)
	banner.custom_minimum_size = Vector2(1000, 0)
	add_child(banner)
	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	banner.add_child(bv)

	var title: Label = UIHelpers.make_title_label("THE ADOPTION CEREMONY", 48)
	bv.add_child(title)
	stage_label = UIHelpers.make_sub_label("A family has stepped up to the display tank...", 24, UIHelpers.P1_COLOR)
	stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(stage_label)

	# Compute sorted standings & winner(s)
	var sorted_players: Array = GameManager.players.duplicate()
	sorted_players.sort_custom(func(a: PlayerData, b: PlayerData) -> bool:
		return a.total_score > b.total_score)

	winners.clear()
	if not sorted_players.is_empty():
		var top_score: int = sorted_players[0].total_score
		for p in sorted_players:
			if p.total_score == top_score:
				winners.append(p)

	# Left Card: Final Standings
	var standings: PanelContainer = PanelContainer.new()
	standings.position = Vector2(48, 220)
	standings.custom_minimum_size = Vector2(390, 0)
	add_child(standings)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	standings.add_child(sv)
	sv.add_child(UIHelpers.make_sub_label("FINAL STANDINGS", 26, UIHelpers.CYAN))

	for i in range(sorted_players.size()):
		var p: PlayerData = sorted_players[i]
		var rank_prefix: String = "#%d " % (i + 1)
		sv.add_child(UIHelpers.make_score_chip(rank_prefix + p.player_name, p.total_score, p.get_color()))

	# Right Card: Official Adoption Certificate (revealed at climax)
	cert_panel = PanelContainer.new()
	cert_panel.position = Vector2(1460, 220)
	cert_panel.custom_minimum_size = Vector2(410, 0)
	cert_panel.modulate.a = 0.0
	add_child(cert_panel)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	cert_panel.add_child(cv)
	cv.add_child(UIHelpers.make_sub_label("OFFICIAL ADOPTION PAPERS", 20, UIHelpers.P1_COLOR))
	cert_title = UIHelpers.make_title_label("ADOPTED!", 34)
	cv.add_child(cert_title)
	cert_body = UIHelpers.make_sub_label("", 20, UIHelpers.CREAM)
	cert_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cert_body.custom_minimum_size = Vector2(350, 0)
	cv.add_child(cert_body)

	# Winning fish swimming in the center-bottom display water
	fish_sprites.clear()
	for i in range(winners.size()):
		var w: PlayerData = winners[i]
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = FISH_SHEET
		sp.hframes = 16
		sp.vframes = 24
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.frame = (w.player_id % 4) * 16
		sp.scale = Vector2(-5.5, 5.5)  # face right toward the family's fishbowl
		sp.modulate = w.get_color().lerp(Color.WHITE, 0.3)
		var offset_x: float = (i - (winners.size() - 1) * 0.5) * 110.0
		sp.position = Vector2(960.0 + offset_x, 830.0)
		sp.z_index = 4
		add_child(sp)
		fish_sprites.append(sp)

	# Aquarium scoop net (clean transparent PNG)
	net_sprite = Sprite2D.new()
	net_sprite.texture = NET_TEXTURE
	net_sprite.scale = Vector2(0.58, 0.58)
	net_sprite.position = Vector2(960.0, -320.0)
	net_sprite.z_index = 5
	add_child(net_sprite)

	# Bottom navigation buttons
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	btn_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btn_row.anchor_left = 0.5
	btn_row.anchor_right = 0.5
	btn_row.anchor_top = 1.0
	btn_row.anchor_bottom = 1.0
	btn_row.offset_left = -350
	btn_row.offset_right = 350
	btn_row.offset_top = -98
	btn_row.offset_bottom = -28
	add_child(btn_row)

	var lobby_btn: Button = Button.new()
	lobby_btn.text = "Back to Aquarium"
	lobby_btn.custom_minimum_size = Vector2(320, 62)
	lobby_btn.pressed.connect(_on_aquarium_pressed)
	btn_row.add_child(lobby_btn)

	var menu_btn: Button = Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.custom_minimum_size = Vector2(280, 62)
	menu_btn.pressed.connect(_on_menu_pressed)
	btn_row.add_child(menu_btn)

func _process(_delta: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	for i in range(fish_sprites.size()):
		var sp: Sprite2D = fish_sprites[i]
		if is_instance_valid(sp):
			var row: int = (winners[i].player_id % 4) * 16
			sp.frame = row + (int(t * 7.0) % 4)

func _run_ceremony() -> void:
	if winners.is_empty():
		stage_label.text = "The display tank stands quiet..."
		return

	var names: Array[String] = []
	for w in winners:
		names.append(w.player_name)
	var winner_names: String = " & ".join(names)
	var top_pts: int = winners[0].total_score
	var is_tie: bool = winners.size() > 1

	cert_title.text = ("DOUBLE ADOPTION!" if is_tie else "%s ADOPTED!" % winner_names.to_upper())
	cert_title.add_theme_color_override("font_color", winners[0].get_color())
	cert_body.text = "Adopted by the Miller Family!\n\nGrand Prix Score: %d pts\nNew Home: Luxury Coral Fish Palace" % top_pts

	# Gentle idle swim before the scoop
	for sp in fish_sprites:
		var bob: Tween = sp.create_tween().set_loops(2)
		bob.tween_property(sp, "position:y", sp.position.y - 18.0, 0.6).set_trans(Tween.TRANS_SINE)
		bob.tween_property(sp, "position:y", sp.position.y, 0.6).set_trans(Tween.TRANS_SINE)

	var ceremony: Tween = create_tween()

	# 1. Family picks the winner(s)
	stage_label.text = "The family points excitedly at %s (%d pts)!" % [winner_names, top_pts]
	ceremony.tween_interval(1.6)

	# 2. Net lowers into the display tank behind/around the winning fish
	ceremony.tween_callback(func():
		stage_label.text = "The shopkeeper dips the net into the tank..."
		var net_tw: Tween = create_tween()
		net_tw.set_parallel(true)
		net_tw.tween_property(net_sprite, "position:y", 615.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		net_tw.tween_property(net_sprite, "rotation", -0.08, 1.1).set_trans(Tween.TRANS_SINE))
	ceremony.tween_interval(1.25)

	# 3. Fish swims into the scoop hoop and is lifted out toward the carrier bowl!
	ceremony.tween_callback(func():
		stage_label.text = "%s is gently scooped up toward the luxury bowl!" % winner_names
		var lift: Tween = create_tween()
		lift.set_parallel(true)
		lift.tween_property(net_sprite, "position", Vector2(595.0, 285.0), 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		lift.tween_property(net_sprite, "rotation", 0.14, 1.15)
		for i in range(fish_sprites.size()):
			var sp: Sprite2D = fish_sprites[i]
			var offset_x: float = (i - (fish_sprites.size() - 1) * 0.5) * 40.0
			lift.tween_property(sp, "position", Vector2(595.0 + offset_x, 485.0), 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			lift.tween_property(sp, "scale", Vector2(-4.2, 4.2), 1.15))
	ceremony.tween_interval(1.2)

	# 4. Celebration! Confetti + Official Adoption Certificate reveal
	ceremony.tween_callback(func():
		stage_label.text = "CONGRATULATIONS %s! GOING HOME TO A LUXURY FISH PALACE!" % winner_names.to_upper()
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_adoption_victory()
		_spawn_confetti()
		var cert_tw: Tween = create_tween()
		cert_tw.tween_property(cert_panel, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for sp in fish_sprites:
			var happy: Tween = sp.create_tween().set_loops(4)
			happy.tween_property(sp, "rotation", 0.28, 0.18)
			happy.tween_property(sp, "rotation", -0.28, 0.18))

func _spawn_confetti() -> void:
	var colors: Array[Color] = [
		UIHelpers.P1_COLOR, UIHelpers.P2_COLOR, UIHelpers.CYAN,
		UIHelpers.CORAL, UIHelpers.GREEN, Color.WHITE
	]
	for i in range(55):
		var c: ColorRect = ColorRect.new()
		c.size = Vector2(randf_range(10.0, 18.0), randf_range(14.0, 24.0))
		c.color = colors[i % colors.size()]
		c.position = Vector2(randf_range(80.0, 1840.0), randf_range(-160.0, -20.0))
		c.rotation = randf() * TAU
		confetti_layer.add_child(c)
		var fall_time: float = randf_range(2.2, 4.2)
		var tw: Tween = c.create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "position:y", 1120.0, fall_time).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(c, "position:x", c.position.x + randf_range(-160.0, 160.0), fall_time)
		tw.tween_property(c, "rotation", c.rotation + randf_range(-8.0, 8.0), fall_time)
		tw.tween_property(c, "modulate:a", 0.0, 0.6).set_delay(fall_time - 0.6)
		tw.chain().tween_callback(c.queue_free)

func _on_menu_pressed() -> void:
	GameManager.current_state = GameManager.GameState.MAIN_MENU
	if SceneLoader:
		SceneLoader.change_scene("res://scenes/main_menu/MainMenu.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/main_menu/MainMenu.tscn")

func _on_aquarium_pressed() -> void:
	GameManager.current_state = GameManager.GameState.LOBBY_AQUARIUM
	if SceneLoader:
		SceneLoader.change_scene("res://scenes/aquarium_lobby/AquariumLobby.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/aquarium_lobby/AquariumLobby.tscn")
