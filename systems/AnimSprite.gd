class_name AnimSprite
extends Sprite2D

## AnimSprite - a Sprite2D that loops through a single-row sprite strip.
## Used for the octopus / squid / turtle creature sprites (48x48 frames).

var fps: float = 7.0
var frame_total: int = 1
var _t: float = 0.0

func setup(tex: Texture2D, frames: int, p_fps: float, p_scale: float) -> AnimSprite:
	texture = tex
	hframes = maxi(1, frames)
	vframes = 1
	frame_total = maxi(1, frames)
	fps = p_fps
	scale = Vector2(p_scale, p_scale)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = randf() * float(frame_total) / maxf(fps, 0.01)  # desync neighbours
	return self

func _process(delta: float) -> void:
	if frame_total <= 1:
		return
	_t += delta
	frame = int(_t * fps) % frame_total
