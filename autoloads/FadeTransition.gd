extends Node

## FadeTransition — Smooth black fade-out / fade-in overlay across scene changes.

var _canvas: CanvasLayer
var _rect: ColorRect
var _tween: Tween = null
var _is_transitioning: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = CanvasLayer.new()
	_canvas.layer = 128
	add_child(_canvas)

	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	_canvas.add_child(_rect)

func fade_to_scene(target_path: String, fade_out_time: float = 0.45, fade_in_time: float = 0.5) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_rect.visible = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", 1.0, fade_out_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func():
		get_tree().change_scene_to_file(target_path)
	)
	_tween.tween_interval(0.08)
	_tween.tween_property(_rect, "color:a", 0.0, fade_in_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func():
		_rect.visible = false
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_transitioning = false
	)

func fade_in_from_black(duration: float = 0.5) -> void:
	_rect.visible = true
	_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func():
		_rect.visible = false
	)
