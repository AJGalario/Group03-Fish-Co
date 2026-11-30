extends Control

## CoopCountdown — Visual countdown overlay with audio cues.

signal countdown_finished

@export var duration: int = 3
@onready var count_label: Label = get_node_or_null("CountLabel")

var _current_count: int = 3
var _timer: Timer

func _ready() -> void:
	if not count_label:
		count_label = Label.new()
		count_label.name = "CountLabel"
		count_label.set_anchors_preset(PRESET_CENTER)
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 72)
		count_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		add_child(count_label)

func start_countdown(seconds: int = 3) -> void:
	_current_count = seconds
	visible = true
	_tick()

func _tick() -> void:
	if _current_count > 0:
		if count_label:
			count_label.text = str(_current_count)
			var tw = create_tween()
			tw.tween_property(count_label, "scale", Vector2(1.3, 1.3), 0.1)
			tw.tween_property(count_label, "scale", Vector2(1.0, 1.0), 0.2)
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_countdown(false)
		_current_count -= 1
		get_tree().create_timer(1.0).timeout.connect(_tick)
	else:
		if count_label:
			count_label.text = "GO!"
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_countdown(true)
		await get_tree().create_timer(0.6).timeout
		visible = false
		countdown_finished.emit()
