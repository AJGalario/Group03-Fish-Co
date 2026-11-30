class_name LobbyLeaderboard
extends Control

## Fish-Themed Translucent Leaderboard for Aquarium Lobby
## Placed at center-right of screen after matches.
## Uses Bubble Font and non-intrusive aquatic styling.

var bubble_font: Font = null
var _is_collapsed: bool = false

@onready var panel_container: PanelContainer = $PanelContainer
@onready var player_list: VBoxContainer = $PanelContainer/Margin/VBox/PlayerList
@onready var round_info_label: Label = $PanelContainer/Margin/VBox/RoundInfo
@onready var header_title: Label = $PanelContainer/Margin/VBox/Header/Title
@onready var toggle_btn: Button = $PanelContainer/Margin/VBox/Header/ToggleBtn
@onready var mini_bubble_btn: Button = $MiniBubbleBtn

func _ready() -> void:
	if ResourceLoader.exists("res://assets/fonts/BubbleFont.ttf"):
		bubble_font = load("res://assets/fonts/BubbleFont.ttf")

	_apply_bubble_font_to_tree(self)
	_setup_styles()

	if toggle_btn:
		toggle_btn.pressed.connect(_toggle_collapsed)
	if mini_bubble_btn:
		mini_bubble_btn.pressed.connect(_toggle_collapsed)
		mini_bubble_btn.visible = false

	refresh_leaderboard()

func _setup_styles() -> void:
	if not panel_container:
		return

	# Transparent aquatic stylebox
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.12, 0.22, 0.48) # Translucent ocean glass
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.border_color = Color(0.35, 0.88, 0.98, 0.55) # Soft glowing cyan border
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_right = 18
	sb.corner_radius_bottom_left = 18
	sb.shadow_color = Color(0.0, 0.05, 0.15, 0.3)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	panel_container.add_theme_stylebox_override("panel", sb)

func _apply_bubble_font_to_tree(node: Node) -> void:
	if not bubble_font:
		return
	if node is Label:
		node.add_theme_font_override("font", bubble_font)
	elif node is Button:
		node.add_theme_font_override("font", bubble_font)
	for child in node.get_children():
		_apply_bubble_font_to_tree(child)

func has_match_data() -> bool:
	if GameManager.current_round > 0:
		return true
	if GameManager.last_round_points.size() > 0:
		return true
	for p in GameManager.players:
		if p.total_score > 0:
			return true
	return false

func refresh_leaderboard() -> void:
	var show_board = has_match_data()
	visible = show_board
	if not show_board:
		return

	if not player_list:
		return

	for child in player_list.get_children():
		child.queue_free()

	# Sort players descending by total_score
	var sorted_players: Array[PlayerData] = Array(GameManager.players.duplicate(), TYPE_OBJECT, "PlayerData", null)
	sorted_players.sort_custom(func(a: PlayerData, b: PlayerData): return a.total_score > b.total_score)

	var medals := ["🥇", "🥈", "🥉", "4️⃣"]

	for i in range(sorted_players.size()):
		var pd: PlayerData = sorted_players[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		# Rank medal
		var rank_lbl := Label.new()
		rank_lbl.text = medals[i] if i < medals.size() else "%d." % (i + 1)
		rank_lbl.custom_minimum_size = Vector2(30, 24)
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_lbl.add_theme_font_size_override("font_size", 18)
		if bubble_font:
			rank_lbl.add_theme_font_override("font", bubble_font)
		row.add_child(rank_lbl)

		# Fish color indicator pill
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = pd.get_color()
		row.add_child(dot)

		# Player name
		var name_lbl := Label.new()
		var display_name := pd.player_name
		if pd.is_bot:
			display_name = "[BOT] " + display_name
		name_lbl.text = display_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_color_override("font_color", pd.get_color().lerp(Color.WHITE, 0.5))
		name_lbl.add_theme_font_size_override("font_size", 17)
		if bubble_font:
			name_lbl.add_theme_font_override("font", bubble_font)
		row.add_child(name_lbl)

		# Last round points change (if any)
		if GameManager.last_round_points.has(pd.player_id):
			var round_pts: int = GameManager.last_round_points[pd.player_id]
			if round_pts > 0:
				var delta_lbl := Label.new()
				delta_lbl.text = "+%d" % round_pts
				delta_lbl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.6, 0.85))
				delta_lbl.add_theme_font_size_override("font_size", 14)
				if bubble_font:
					delta_lbl.add_theme_font_override("font", bubble_font)
				row.add_child(delta_lbl)

		# Total score
		var score_lbl := Label.new()
		score_lbl.text = "%d pts" % pd.total_score
		score_lbl.custom_minimum_size = Vector2(65, 24)
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		score_lbl.add_theme_font_size_override("font_size", 17)
		if bubble_font:
			score_lbl.add_theme_font_override("font", bubble_font)
		row.add_child(score_lbl)

		player_list.add_child(row)

	if round_info_label:
		if GameManager.effective_rounds > 0 and GameManager.current_round > 0:
			round_info_label.text = "Round %d / %d  •  VS Mode" % [GameManager.current_round, GameManager.effective_rounds]
		else:
			round_info_label.text = "Latest Match Results"
		if bubble_font:
			round_info_label.add_theme_font_override("font", bubble_font)

func _toggle_collapsed() -> void:
	_is_collapsed = not _is_collapsed
	if panel_container:
		panel_container.visible = not _is_collapsed
	if mini_bubble_btn:
		mini_bubble_btn.visible = _is_collapsed
