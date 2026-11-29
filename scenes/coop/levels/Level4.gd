extends CoopBase

## Level 4: Synchronized Swarm
## Dynamically scales challenge based on active player count:
##   - 2 Players: 2 Sync Plates (1 ceiling, 1 floor) open MidGate.
##                1 Pearl (1 pusher) -> 1 Socket unlocks BOTH doors!
##   - 3 Players: 3 Sync Plates (2 ceiling, 1 floor) open MidGate.
##                1 Pearl (3 pushers) -> 1 Socket unlocks BOTH doors!
##   - 4 Players: 4 Sync Plates (2 ceiling, 2 floor) synchronized simultaneously to open MidGate!
##                2 Pearls (2 pushers each) -> BOTH Sockets filled to unlock BOTH doors!
## Dodge the patrolling Octopus & Squid enemies to escape!

@onready var sync_plate_1: PressurePlate = $SyncPlate1
@onready var sync_plate_2: PressurePlate = $SyncPlate2
@onready var sync_plate_3: PressurePlate = get_node_or_null("SyncPlate3")
@onready var sync_plate_4: PressurePlate = get_node_or_null("SyncPlate4")
@onready var mid_gate: CoralGate = $MidGate
@onready var push_pearl: PushPearl = $PushPearl
@onready var push_pearl_2: PushPearl = get_node_or_null("PushPearl2")
@onready var clam_socket: ClamSocket = $ClamSocket
@onready var clam_socket_2: ClamSocket = get_node_or_null("ClamSocket2")
@onready var final_gate: CoralGate = $FinalGate

var _sockets_filled: Dictionary = {}
var _socket_unlocked: bool = false

func _ready() -> void:
	super._ready()
	var p_count := maxi(2, GameManager.players.size())

	# Configure Sync Plates based on player count
	var need_plate_3 := (p_count >= 3)
	var need_plate_4 := (p_count >= 4)

	if sync_plate_3:
		sync_plate_3.visible = need_plate_3
		sync_plate_3.monitoring = need_plate_3
		sync_plate_3.monitorable = need_plate_3
		sync_plate_3.process_mode = Node.PROCESS_MODE_INHERIT if need_plate_3 else Node.PROCESS_MODE_DISABLED

	if sync_plate_4:
		sync_plate_4.visible = need_plate_4
		sync_plate_4.monitoring = need_plate_4
		sync_plate_4.monitorable = need_plate_4
		sync_plate_4.process_mode = Node.PROCESS_MODE_INHERIT if need_plate_4 else Node.PROCESS_MODE_DISABLED

	# Connect Sync Plates
	if sync_plate_1:
		sync_plate_1.activated.connect(_check_sync)
		sync_plate_1.deactivated.connect(_check_sync)
	if sync_plate_2:
		sync_plate_2.activated.connect(_check_sync)
		sync_plate_2.deactivated.connect(_check_sync)
	if sync_plate_3 and need_plate_3:
		sync_plate_3.activated.connect(_check_sync)
		sync_plate_3.deactivated.connect(_check_sync)
	if sync_plate_4 and need_plate_4:
		sync_plate_4.activated.connect(_check_sync)
		sync_plate_4.deactivated.connect(_check_sync)

	# Configure Pearls & Sockets
	var need_second_pearl := (p_count >= 4)

	if push_pearl:
		if p_count >= 4:
			push_pearl.min_pushers = 2
		elif p_count == 3:
			push_pearl.min_pushers = 3
		else:
			push_pearl.min_pushers = 1

	if push_pearl_2:
		push_pearl_2.min_pushers = 2
		push_pearl_2.visible = need_second_pearl
		push_pearl_2.process_mode = Node.PROCESS_MODE_INHERIT if need_second_pearl else Node.PROCESS_MODE_DISABLED

	if clam_socket:
		clam_socket.socket_activated.connect(_on_socket_activated)

	if clam_socket_2:
		clam_socket_2.visible = need_second_pearl
		clam_socket_2.monitoring = need_second_pearl
		clam_socket_2.monitorable = need_second_pearl
		clam_socket_2.process_mode = Node.PROCESS_MODE_INHERIT if need_second_pearl else Node.PROCESS_MODE_DISABLED
		if need_second_pearl:
			clam_socket_2.socket_activated.connect(_on_socket_activated)

	# Ensure gates start closed
	if mid_gate:
		mid_gate.close_gate()
	if final_gate:
		final_gate.close_gate()

	# Update level instructions
	if p_count >= 4:
		level_instruction = "4 PLAYERS: Synchronize all 4 buttons! Then push TWO pearls (2 fish each) into BOTH basins!"
	elif p_count == 3:
		level_instruction = "3 PLAYERS: Synchronize all 3 buttons simultaneously, then all 3 push the heavy pearl!"
	else:
		level_instruction = "2 PLAYERS: Press both sync buttons simultaneously, then push the pearl into the clam basin!"

	var hud_ref = get_node_or_null("HUD/CoopHUD") as CoopHUD
	if hud_ref:
		hud_ref.setup_level_info(level_number, level_title, level_instruction)

func _check_sync() -> void:
	if _socket_unlocked:
		return
	if not mid_gate:
		return

	var p_count := maxi(2, GameManager.players.size())
	var s1 := sync_plate_1 != null and sync_plate_1.is_pressed
	var s2 := sync_plate_2 != null and sync_plate_2.is_pressed
	var s3 := sync_plate_3 != null and sync_plate_3.is_pressed
	var s4 := sync_plate_4 != null and sync_plate_4.is_pressed

	var all_sync := false
	if p_count >= 4:
		all_sync = s1 and s2 and s3 and s4
	elif p_count == 3:
		all_sync = s1 and s2 and s3
	else:
		all_sync = s1 and s2

	if all_sync:
		mid_gate.open_gate()
	else:
		mid_gate.close_gate()

func _on_socket_activated(sock_id: String) -> void:
	_sockets_filled[sock_id] = true
	var p_count := maxi(2, GameManager.players.size())

	var puzzle_complete := false
	if p_count >= 4:
		puzzle_complete = _sockets_filled.size() >= 2
	else:
		puzzle_complete = true

	if puzzle_complete:
		_socket_unlocked = true
		if mid_gate:
			mid_gate.open_gate()
		if final_gate:
			final_gate.open_gate()
