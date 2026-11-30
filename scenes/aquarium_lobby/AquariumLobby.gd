extends Control

# Aquarium Lobby - the two-player home tank.
# Redesigned with the shared UI system: ocean backdrop, rising bubbles,
# two clearly identified player fish, and styled mode buttons.

const BUBBLE_TEXTURE := preload("res://assets/generated/ui_bubble.png")
const LobbyFishScript := preload("res://scenes/aquarium_lobby/LobbyFish.gd")

@onready var settings_modal: Control = $SettingsLayer/MatchSettingsDialog
@onready var game_settings_menu: Control = $SettingsLayer/GameSettingsMenu
@onready var game_settings_btn: Button = $HUD/GameSettingsBtn
@onready var fish_container: Node2D = $FishContainer
@onready var player_count_label: Label = $HUD/TopBar/StatusLabel
@onready var bottom_bar: HBoxContainer = $HUD/BottomBar
@onready var vs_btn: Button = $HUD/BottomBar/VsBtn
@onready var coop_btn: Button = $HUD/BottomBar/CoopBtn
@onready var settings_btn: Button = $HUD/BottomBar/SettingsBtn
@onready var back_btn: Button = $HUD/BackBtn
@onready var leave_dialog: CanvasLayer = $LeaveDialogLayer
@onready var stay_btn: Button = $LeaveDialogLayer/DialogBox/VBox/Buttons/StayBtn
@onready var leave_btn: Button = $LeaveDialogLayer/DialogBox/VBox/Buttons/LeaveBtn
@onready var leaderboard: LobbyLeaderboard = $HUD/LobbyLeaderboard

var humans_btn: Button = null

func _ready() -> void:
	if GameManager.players.size() < 2:
		GameManager.setup_local_players(2)

	if settings_modal:
		settings_modal.config_saved.connect(_on_config_saved)
		settings_modal.visible = false
	if game_settings_btn and game_settings_menu:
		game_settings_btn.pressed.connect(func(): game_settings_menu.open_settings())

	if back_btn and leave_dialog:
		back_btn.pressed.connect(func(): leave_dialog.visible = true)
	if stay_btn and leave_dialog:
		stay_btn.pressed.connect(func(): leave_dialog.visible = false)
	if leave_btn:
		leave_btn.pressed.connect(_on_leave_to_menu)

	_add_human_count_button()

	vs_btn.pressed.connect(_on_vs_mode_pressed)
	coop_btn.pressed.connect(_on_coop_mode_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)

	_build_ambience()
	_populate_initial_fishes()
	_refresh_lobby_ui()

func _add_human_count_button() -> void:
	if bottom_bar == null:
		return
	humans_btn = Button.new()
	humans_btn.custom_minimum_size = Vector2(240, 64)
	humans_btn.pressed.connect(_on_humans_btn_pressed)
	bottom_bar.add_child(humans_btn)
	bottom_bar.move_child(humans_btn, 0)

func _build_ambience() -> void:
	# Authentic pet-shop display tank backdrop with subtle theme tint & bubbles
	var tint: Color = GameManager.match_config.get_bg_color() if GameManager.match_config else Color(0.05, 0.2, 0.34)
	tint.a = 0.16
	UIHelpers.build_aquarium_backdrop(self, tint, 14)

	var title_lbl: Label = get_node_or_null("HUD/TopBar/Title")
	if title_lbl:
		title_lbl.text = "FISH CO. PET SHOP — DISPLAY TANK"

func _populate_initial_fishes() -> void:
	for child in fish_container.get_children():
		child.queue_free()

	var count: int = GameManager.players.size()
	var span_left: float = 360.0
	var span_right: float = 1560.0
	for i in range(count):
		var pd: PlayerData = GameManager.players[i]
		var t: float = float(i) / float(maxi(1, count - 1)) if count > 1 else 0.5
		var spawn_x: float = lerpf(span_left, span_right, t)
		var spawn_y: float = 480.0 + (80.0 if i % 2 == 0 else -40.0)
		_spawn_player_fish(pd, Vector2(spawn_x, spawn_y))

func _spawn_player_fish(pd: PlayerData, spawn_pos: Vector2) -> void:
	var fish: CharacterBody2D = CharacterBody2D.new()
	fish.set_script(LobbyFishScript)
	fish.player_id = pd.player_id
	fish.is_bot = pd.is_bot
	fish.player_name = pd.player_name
	fish.player_color = pd.get_color()
	fish_container.add_child(fish)
	fish.drop_into_tank(spawn_pos)

func _refresh_lobby_ui() -> void:
	if humans_btn:
		humans_btn.text = "Humans: %dP" % GameManager.human_player_count
	if player_count_label:
		var total_p: int = GameManager.players.size()
		var bot_p: int = 0
		for pd in GameManager.players:
			if pd.is_bot:
				bot_p += 1
		var human_p: int = total_p - bot_p
		player_count_label.text = "%d fish ready (%dH / %dB)  |  Theme: %s  |  Round length: %ds" % [
			total_p,
			human_p,
			bot_p,
			MatchConfig.THEME_NAMES.get(GameManager.match_config.background_theme, "Ocean"),
			int(GameManager.match_config.round_time)
		]
	if leaderboard:
		leaderboard.refresh_leaderboard()

func _on_leave_to_menu() -> void:
	if SceneLoader:
		SceneLoader.change_scene("res://scenes/main_menu/MainMenu.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/main_menu/MainMenu.tscn")

func _on_humans_btn_pressed() -> void:
	var next_humans: int = (GameManager.human_player_count % 4) + 1
	GameManager.setup_local_players(next_humans)
	_populate_initial_fishes()
	_refresh_lobby_ui()

func _on_config_saved() -> void:
	GameManager.setup_local_players()
	_populate_initial_fishes()
	_refresh_lobby_ui()

func _on_settings_pressed() -> void:
	if settings_modal:
		settings_modal.open_settings()

# --- Game Mode Starters (2-4P guarded) ---

func _on_vs_mode_pressed() -> void:
	if GameManager.players.size() < 2:
		player_count_label.text = "VS MODE NEEDS AT LEAST 2 PLAYERS!"
		push_warning("AquariumLobby: VS mode blocked - fewer than 2 players initialized")
		return
	GameManager.start_game_loop(GameManager.GameCategory.VS)

func _on_coop_mode_pressed() -> void:
	if GameManager.players.size() < 2:
		player_count_label.text = "CO-OP NEEDS AT LEAST 2 PLAYERS!"
		push_warning("AquariumLobby: Co-op blocked - fewer than 2 players initialized")
		return
	SceneLoader.change_scene("res://scenes/coop/CoopLevelSelect.tscn")
