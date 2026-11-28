extends Control

# Round Results - winner announcement, per-player performance, points
# earned this round, and the animated cumulative scoreboard.

const BUBBLE_TEXTURE := preload("res://assets/generated/ui_bubble.png")

var last_round_data: Dictionary = {}

@onready var scores_container: VBoxContainer = $Center/VBox/ScoresContainer

func _ready() -> void:
	var theme: Theme = load("res://ui/theme/FishCoTheme.tres")
	self.theme = theme
	_build_ambience()
	_build_header()
	render_scores()
	_build_next_button()

func _build_ambience() -> void:
	UIHelpers.build_aquarium_backdrop(self, Color(0.02, 0.12, 0.22, 0.35), 10)

func _build_header() -> void:
	var header: Label = UIHelpers.make_title_label(
		"ROUND %d RESULTS" % maxi(1, GameManager.current_round), 64)
	header.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header.anchor_left = 0.5
	header.anchor_right = 0.5
	header.offset_left = -500
	header.offset_right = 500
	header.offset_top = 60
	add_child(header)

func render_scores() -> void:
	for child in scores_container.get_children():
		child.queue_free()

	# Announce the actual winner(s) of this round (using GameManager.last_round_ranks),
	# then display cumulative standings sorted by total_score.
	if GameManager.last_round_tie:
		var t: Label = UIHelpers.make_sub_label("IT'S A TIE THIS ROUND!", 34, UIHelpers.ORANGE)
		scores_container.add_child(t)
	elif not GameManager.last_round_ranks.is_empty():
		var round_winner: PlayerData = GameManager.get_player_data(GameManager.last_round_ranks[0])
		if round_winner:
			var w_color: Color = round_winner.get_color()
			var crown: Label = UIHelpers.make_title_label("%s WINS THE ROUND!" % round_winner.player_name.to_upper(), 40)
			crown.add_theme_color_override("font_color", w_color)
			scores_container.add_child(crown)

	# Cumulative scoreboard with player colors and points earned this round
	var sorted_players: Array = GameManager.players.duplicate()
	sorted_players.sort_custom(func(a: PlayerData, b: PlayerData) -> bool:
		return a.total_score > b.total_score)

	for p in sorted_players:
		var p_color: Color = p.get_color()
		var chip: HBoxContainer = UIHelpers.make_score_chip(p.player_name, p.total_score, p_color)
		var gained: int = GameManager.last_round_points.get(p.player_id, 0)
		if gained > 0:
			var delta_lbl: Label = UIHelpers.make_sub_label("(+%d)" % gained, 22, UIHelpers.GREEN)
			chip.add_child(delta_lbl)
		scores_container.add_child(chip)
		# Animate the chip sliding in
		chip.modulate.a = 0.0
		var tw: Tween = chip.create_tween()
		tw.tween_interval(0.15 * scores_container.get_child_count())
		tw.tween_property(chip, "modulate:a", 1.0, 0.3)

func _build_next_button() -> void:
	var next_btn: Button = Button.new()
	next_btn.text = "NEXT ROUND" if GameManager.current_round < GameManager.effective_rounds else "FINAL RESULTS"
	next_btn.custom_minimum_size = Vector2(360, 72)
	next_btn.add_theme_font_size_override("font_size", 30)
	next_btn.pressed.connect(_on_next_pressed)
	next_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	next_btn.anchor_left = 0.5
	next_btn.anchor_right = 0.5
	next_btn.anchor_top = 1.0
	next_btn.anchor_bottom = 1.0
	next_btn.offset_left = -180
	next_btn.offset_right = 180
	next_btn.offset_top = -130
	next_btn.offset_bottom = -58
	add_child(next_btn)

func _on_next_pressed() -> void:
	GameManager.next_round()
