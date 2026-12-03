class_name PlayerData
extends Resource

enum BotDifficulty { EASY, MEDIUM, HARD }

@export var player_id: int = 0          # 0-3
@export var peer_id: int = 1            # Network peer ID (1 is host / local)
@export var player_name: String = "Puffer"
@export var character_skin: int = 0     # legacy slot index (kept for networking)
## Chosen fish colour (index into SKIN_COLORS). -1 = use this player's default colour.
@export var skin_index: int = -1
@export var total_score: int = 0
@export var is_alive: bool = true
@export var is_local_controlled: bool = true

# Bot Configuration
@export var is_bot: bool = false
@export var bot_difficulty: BotDifficulty = BotDifficulty.MEDIUM

# Input and claiming configuration
@export var device_id: int = -1
@export var control_scheme: String = "" # "WASD", "ARROWS", "GAMEPAD", "IJKL", "NUMPAD"
@export var is_claimed: bool = false

# Oxygen/energy mechanics
@export var oxygen: float = 100.0

## Kept for any legacy code that still reads the old identity palette.
const PLAYER_COLORS: Array[Color] = [
	Color("#FFD166"), # P1: Gold / Yellow
	Color("#06D6A0"), # P2: Aquamarine / Mint
	Color("#118AB2"), # P3: Deep Ocean Cyan
	Color("#EF476F"), # P4: Coral Pink
]

## ── Fish colour skins ────────────────────────────────────────
## Fish_Sprite_Sheet_16.png holds 8 swim-cycle colour variants (4 frames each):
##   0 Blue, 1 Brown, 2 Lavender, 3 Pink   -> sheet row 1, columns 0/4/8/12
##   4 Purple, 5 Teal, 6 Orange, 7 Yellow  -> sheet row 9, columns 0/4/8/12
## (Rows 2 and 10 are the vertical "upright" poses - never use those for swimming,
##  that is what made Player 3 look inverted.)
const SKIN_COUNT: int = 8
const SKIN_NAMES: Array[String] = ["Blue", "Brown", "Lavender", "Pink", "Purple", "Teal", "Orange", "Yellow"]
const SKIN_COLORS: Array[Color] = [
	Color("#4D7CFF"), Color("#B07A5A"), Color("#8E8EE6"), Color("#F25CB0"),
	Color("#A35CE6"), Color("#3FE0C8"), Color("#F08A50"), Color("#FFD166"),
]
## Default colour per player slot: P1 yellow, P2 teal, P3 blue, P4 pink
## (closest to the old gold / mint / cyan / coral identity colours).
const DEFAULT_SKINS: Array[int] = [7, 5, 0, 3]

## First frame of the 4-frame swim cycle for a colour skin.
static func skin_base_frame(skin: int) -> int:
	var k: int = posmod(skin, SKIN_COUNT)
	var row: int = 1 if k < 4 else 9
	return row * 16 + (k % 4) * 4

func get_skin() -> int:
	if skin_index >= 0:
		return skin_index % SKIN_COUNT
	return DEFAULT_SKINS[player_id % DEFAULT_SKINS.size()]

func get_skin_frame() -> int:
	return skin_base_frame(get_skin())

func get_color() -> Color:
	return SKIN_COLORS[get_skin()]

func reset_for_round() -> void:
	is_alive = true
	oxygen = 100.0
