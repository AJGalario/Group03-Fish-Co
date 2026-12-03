class_name SpriteLib
extends RefCounted

## SpriteLib - one place that knows where the real sprites live, so minigames
## can swap their placeholder squares for art without copy-pasting paths.
##
##  * Coin      -> fishing_icon_pack/objects.png (gold coin cell)
##  * Creatures -> octopus-jellyfish-shark-and-turtle pack (Walk.png strips)
##  * Debris    -> junk items from objects.png, each with a shape-based spin

const OBJECTS_SHEET: Texture2D = preload("res://assets/fishing_icon_pack/objects.png")
const CREATURE_DIR: String = "res://assets/octopus-jellyfish-shark-and-turtle-free-sprite-pixel-art/"
const CELL: int = 32

# Creature kinds -> folder number in the pack, walk-strip frame count, animation fps
enum Creature { SQUID, TURTLE, OCTOPUS }
const CREATURE_INFO: Dictionary = {
	Creature.SQUID:   {"set": 1, "frames": 4, "fps": 6.0},   # purple squid
	Creature.TURTLE:  {"set": 2, "frames": 6, "fps": 6.0},   # green turtle
	Creature.OCTOPUS: {"set": 6, "frames": 6, "fps": 7.0},   # red octopus
}

# Debris catalogue: grid cell in objects.png + how it should tumble.
#   spin   = base angular speed in rad/s (sign is randomised per instance)
#   radius = hitbox radius as a fraction of the sprite's half-size
# Slender items (log, bottle, twig, fishbone) whip around fast, compact round
# things (barrel, plate, lifebuoy) roll at a steady pace, blocky/heavy things
# (crates, hat) turn lazily.
const DEBRIS_ITEMS: Array[Dictionary] = [
	{"name": "fishbone",  "col": 3, "row": 0, "spin": 2.4, "radius": 0.62},
	{"name": "twig",      "col": 4, "row": 0, "spin": 2.6, "radius": 0.60},
	{"name": "hat",       "col": 0, "row": 1, "spin": 1.0, "radius": 0.78},
	{"name": "boot",      "col": 1, "row": 1, "spin": 1.5, "radius": 0.70},
	{"name": "litter",    "col": 2, "row": 1, "spin": 1.4, "radius": 0.72},
	{"name": "gear",      "col": 3, "row": 1, "spin": 1.8, "radius": 0.72},
	{"name": "log",       "col": 4, "row": 1, "spin": 2.2, "radius": 0.62},
	{"name": "bottle",    "col": 0, "row": 2, "spin": 2.5, "radius": 0.60},
	{"name": "plate",     "col": 3, "row": 2, "spin": 1.7, "radius": 0.72},
	{"name": "barrel",    "col": 4, "row": 2, "spin": 1.6, "radius": 0.74},
	{"name": "crate_dk",  "col": 0, "row": 3, "spin": 1.0, "radius": 0.76},
	{"name": "crate",     "col": 1, "row": 3, "spin": 0.9, "radius": 0.78},
	{"name": "lifebuoy",  "col": 3, "row": 3, "spin": 1.9, "radius": 0.74},
	{"name": "duck",      "col": 4, "row": 3, "spin": 1.2, "radius": 0.70},
]

static func object_texture(col: int, row: int) -> AtlasTexture:
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = OBJECTS_SHEET
	at.region = Rect2(col * CELL, row * CELL, CELL, CELL)
	return at

## Gold coin sprite, `px` pixels wide on screen.
static func make_coin(px: float = 40.0) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = object_texture(2, 2)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2.ONE * (px / float(CELL))
	return sp

## Animated creature (octopus / squid / turtle). `sprite_scale` multiplies the 48px frame.
static func make_creature(kind: int, sprite_scale: float = 2.0) -> AnimSprite:
	var info: Dictionary = CREATURE_INFO[kind]
	var tex: Texture2D = load("%s%d/Walk.png" % [CREATURE_DIR, int(info["set"])])
	var sp: AnimSprite = AnimSprite.new()
	return sp.setup(tex, int(info["frames"]), float(info["fps"]), sprite_scale)

static func pick_debris_item() -> Dictionary:
	return DEBRIS_ITEMS[randi() % DEBRIS_ITEMS.size()]

## Sprite for a debris catalogue entry, `px` pixels wide on screen.
static func make_debris_sprite(item: Dictionary, px: float) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = object_texture(int(item["col"]), int(item["row"]))
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2.ONE * (px / float(CELL))
	return sp

## Randomised signed spin speed for a debris entry.
static func debris_spin(item: Dictionary) -> float:
	var s: float = float(item["spin"]) * randf_range(0.85, 1.15)
	return s if randf() < 0.5 else -s
