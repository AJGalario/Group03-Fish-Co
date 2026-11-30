extends CoopBase

## Level 3: Twin Currents
## Cross-chamber: PlateTop opens GateBot, PlateBot opens GateTop.
## Scales with player count:
##   - 2 Players: 1 switch per tunnel (PlateTop -> GateBot, PlateBot -> GateTop), 2 fish on TeamPlate
##   - 3 Players: 1 switch per tunnel, all 3 fish on TeamPlate
##   - 4 Players: 2 switches per tunnel (PlateTop + PlateTop_B for GateBot, PlateBot + PlateBot_B for GateTop), all 4 fish on TeamPlate!
## TeamPlate triggers 3-second coordinated countdown to rush through FinalGate.

@export var countdown_duration: float = 3.0
@export var prompt_message: String = "SWIM TOGETHER!"

@onready var plate_top: PressurePlate = $PlateTop
@onready var plate_top_b: PressurePlate = get_node_or_null("PlateTop_B")
@onready var plate_bot: PressurePlate = $PlateBot
@onready var plate_bot_b: PressurePlate = get_node_or_null("PlateBot_B")
@onready var gate_top: CoralGate = $GateTop
@onready var gate_bot: CoralGate = $GateBot
@onready var team_plate: PressurePlate = $TeamPlate
@onready var final_gate: CoralGate = $FinalGate
@onready var coordinate_label: Label = get_node_or_null("CoordinateLabel")

var _countdown_tween: Tween

func _ready() -> void:
	super._ready()
	var p_count := maxi(2, GameManager.players.size())
	var need_paired_plates := (p_count >= 4)

	# Configure 4-player paired plates
	if plate_top_b:
		plate_top_b.visible = need_paired_plates
		plate_top_b.monitoring = need_paired_plates
		plate_top_b.monitorable = need_paired_plates
		plate_top_b.process_mode = Node.PROCESS_MODE_INHERIT if need_paired_plates else Node.PROCESS_MODE_DISABLED

	if plate_bot_b:
		plate_bot_b.visible = need_paired_plates
		plate_bot_b.monitoring = need_paired_plates
		plate_bot_b.monitorable = need_paired_plates
		plate_bot_b.process_mode = Node.PROCESS_MODE_INHERIT if need_paired_plates else Node.PROCESS_MODE_DISABLED

	# Connect tunnel plates
	if plate_top:
		plate_top.activated.connect(_update_tunnel_gates)
		plate_top.deactivated.connect(_update_tunnel_gates)
	if plate_top_b and need_paired_plates:
		plate_top_b.activated.connect(_update_tunnel_gates)
		plate_top_b.deactivated.connect(_update_tunnel_gates)

	if plate_bot:
		plate_bot.activated.connect(_update_tunnel_gates)
		plate_bot.deactivated.connect(_update_tunnel_gates)
	if plate_bot_b and need_paired_plates:
		plate_bot_b.activated.connect(_update_tunnel_gates)
		plate_bot_b.deactivated.connect(_update_tunnel_gates)

	if team_plate and final_gate:
		team_plate.required_count = p_count
		team_plate.activated.connect(_on_team_plate_activated)

	# Update level instructions
	if p_count >= 4:
		level_instruction = "4 PLAYERS: 2 fish per tunnel! Both fish must press switches together, then all 4 dash!"
	elif p_count == 3:
		level_instruction = "3 PLAYERS: Coordinate across tunnels to open gates, then all 3 gather on the team plate to dash!"
	else:
		level_instruction = "2 PLAYERS: Split into tunnels, press switches to open each other's gates, then gather at the team plate!"

	var hud_ref = get_node_or_null("HUD/CoopHUD") as CoopHUD
	if hud_ref:
		hud_ref.setup_level_info(level_number, level_title, level_instruction)

	# Start coordinate label hidden until triggered (visible in editor for designer placement)
	if coordinate_label:
		coordinate_label.modulate.a = 0.0
		coordinate_label.visible = false

	# Ensure gates start closed
	if gate_top:
		gate_top.close_gate()
	if gate_bot:
		gate_bot.close_gate()
	if final_gate:
		final_gate.close_gate()

func _update_tunnel_gates() -> void:
	var p_count := maxi(2, GameManager.players.size())

	# Top tunnel controls GateBot
	var top_ready := false
	if p_count < 4:
		top_ready = plate_top != null and plate_top.is_pressed
	else:
		top_ready = (plate_top != null and plate_top.is_pressed) and (plate_top_b != null and plate_top_b.is_pressed)

	if gate_bot:
		if top_ready:
			gate_bot.open_gate()
		else:
			gate_bot.close_gate()

	# Bottom tunnel controls GateTop
	var bot_ready := false
	if p_count < 4:
		bot_ready = plate_bot != null and plate_bot.is_pressed
	else:
		bot_ready = (plate_bot != null and plate_bot.is_pressed) and (plate_bot_b != null and plate_bot_b.is_pressed)

	if gate_top:
		if bot_ready:
			gate_top.open_gate()
		else:
			gate_top.close_gate()

func _on_team_plate_activated() -> void:
	if not final_gate:
		return
	final_gate.open_gate()

	if _countdown_tween and _countdown_tween.is_valid():
		_countdown_tween.kill()

	if coordinate_label:
		coordinate_label.visible = true
		coordinate_label.modulate.a = 0.0
		coordinate_label.text = "%s\n3" % prompt_message

	_countdown_tween = create_tween()
	# Fade in smoothly over 0.2s
	if coordinate_label:
		_countdown_tween.tween_property(coordinate_label, "modulate:a", 1.0, 0.2)

	# 3-second countdown: 3 -> 2 -> 1 -> Close
	_countdown_tween.tween_callback(func(): _update_label_text(3))
	_countdown_tween.tween_interval(1.0)
	_countdown_tween.tween_callback(func(): _update_label_text(2))
	_countdown_tween.tween_interval(1.0)
	_countdown_tween.tween_callback(func(): _update_label_text(1))
	_countdown_tween.tween_interval(1.0)
	_countdown_tween.tween_callback(func():
		_update_label_text(0)
		if final_gate and not (team_plate and team_plate.is_pressed):
			final_gate.close_gate()
	)
	# Fade out smoothly
	if coordinate_label:
		_countdown_tween.tween_property(coordinate_label, "modulate:a", 0.0, 0.4)
		_countdown_tween.tween_callback(func(): coordinate_label.visible = false)

func _update_label_text(seconds_left: int) -> void:
	if not coordinate_label:
		return
	if seconds_left > 0:
		coordinate_label.text = "%s\n%d" % [prompt_message, seconds_left]
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_countdown(false)
	else:
		coordinate_label.text = "GATE CLOSING!"
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_countdown(true)
