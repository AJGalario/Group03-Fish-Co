class_name SinkingDebris
extends Area2D

## On-screen width of the debris sprite in pixels.
@export var sprite_px: float = 76.0
## Leave at 0 to get a random shape-based spin; set a value to override it.
@export var rot_speed: float = 0.0

# Drift movement: set drift_direction to a non-zero value to make this
# piece bob/drift vertically while the world scrolls it horizontally.
@export var drift_direction: float = 0.0
@export var drift_speed: float = 0.0
@export var drift_range: float = 0.0

var _drift_origin_y: float = 0.0
var _drift_phase: float = 0.0

func _ready() -> void:
	_build_visual()
	body_entered.connect(_on_body_entered)
	_drift_origin_y = position.y
	_drift_phase = randf() * TAU

## Picks a random junk item (boot, bottle, crate, ...) and sizes the hitbox to it.
func _build_visual() -> void:
	var item: Dictionary = SpriteLib.pick_debris_item()
	var sprite: Sprite2D = SpriteLib.make_debris_sprite(item, sprite_px)
	sprite.name = "Visual"
	add_child(sprite)

	var shape_node: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if shape_node and shape_node.shape is CircleShape2D:
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = sprite_px * 0.5 * float(item["radius"])
		shape_node.shape = circle

	# Spin speed/direction follows the item's shape (slender items whip around,
	# blocky ones turn slowly). An explicit rot_speed still wins.
	if is_zero_approx(rot_speed):
		rot_speed = SpriteLib.debris_spin(item)
	rotation = randf() * TAU

func _physics_process(delta: float) -> void:
	rotation += rot_speed * delta
	if drift_direction != 0.0 and drift_speed > 0.0:
		_drift_phase += drift_speed * delta / maxf(1.0, drift_range) * TAU
		position.y = _drift_origin_y + drift_direction * drift_range * sin(_drift_phase)
	# Free once scrolled completely off the left edge of the viewport
	if global_position.x < -160.0:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body is FishPlayer:
		body.die("Crushed by sinking submarine debris!")
