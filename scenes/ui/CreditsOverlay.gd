extends Control

signal credits_finished

const BUBBLE_TEXTURE := preload("res://assets/generated/ui_bubble.png")

@export var scroll_speed: float = 140.0
@export var loop_interval: float = 4.0

@onready var scroll_box: VBoxContainer = $ClipArea/ScrollBox
@onready var skip_hint: Label = $SkipHint
@onready var bubbles_layer: Control = $BubblesLayer

var _is_rolling: bool = false
var _scroll_y: float = 380.0
var _end_y: float = -1200.0
var _loop_pause_timer: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if bubbles_layer and BUBBLE_TEXTURE:
		UIHelpers.spawn_bubbles(bubbles_layer, BUBBLE_TEXTURE, 14, Vector2(1920, 1080))
	if skip_hint:
		var tw := create_tween().set_loops()
		tw.tween_property(skip_hint, "modulate:a", 0.35, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(skip_hint, "modulate:a", 0.95, 0.9).set_trans(Tween.TRANS_SINE)

func start_credits() -> void:
	visible = true
	z_index = 200
	move_to_front()
	modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(self, "modulate:a", 1.0, 0.3)

	_loop_pause_timer = 0.0
	if scroll_box:
		var view_h: float = get_viewport_rect().size.y
		if view_h <= 0.0:
			view_h = 1080.0
		_scroll_y = view_h * 0.32
		scroll_box.offset_top = _scroll_y
		scroll_box.position.y = _scroll_y
	_is_rolling = true

func _process(delta: float) -> void:
	if not visible or not _is_rolling or not scroll_box:
		return
	if _loop_pause_timer > 0.0:
		_loop_pause_timer -= delta
		if _loop_pause_timer <= 0.0:
			var view_h: float = get_viewport_rect().size.y
			if view_h <= 0.0:
				view_h = 1080.0
			_scroll_y = view_h * 0.88
			scroll_box.offset_top = _scroll_y
			scroll_box.position.y = _scroll_y
		return

	_scroll_y -= scroll_speed * delta
	scroll_box.position.y = _scroll_y
	var content_h: float = maxf(scroll_box.size.y, 1100.0)
	_end_y = -content_h - 60.0
	if _scroll_y <= _end_y:
		_loop_pause_timer = loop_interval

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if kc == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_credits()

func close_credits() -> void:
	if not visible:
		return
	_is_rolling = false
	var fade_out := create_tween()
	fade_out.tween_property(self, "modulate:a", 0.0, 0.25)
	fade_out.tween_callback(func():
		visible = false
		credits_finished.emit())
