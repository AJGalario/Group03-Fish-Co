extends Node

enum GameCategory { COOP, VS }
enum GameState { MAIN_MENU, LOBBY_AQUARIUM, MINIGAME, ROUND_RESULTS, PODIUM }

var current_state: GameState = GameState.MAIN_MENU
var current_category: GameCategory = GameCategory.VS

# Match Configuration
var match_config: MatchConfig = MatchConfig.new()

# Array of PlayerData
var players: Array[PlayerData] = []
var human_player_count: int = 2
var current_round: int = 0
var coop_highest_unlocked_level: int = 1

# Colour (skin) chosen by each human in the lobby: player_id -> PlayerData skin index.
# Survives setup_local_players() rebuilds so a chosen colour is not lost.
var skin_choices: Dictionary = {}

# Last completed round summary (read by RoundResults)
var last_round_ranks: Array = []
var last_round_points: Dictionary = {}   # player_id -> points earned this round
var last_round_tie: bool = false

# --- SESSION CONFIGURATION ---
# Editor-configurable default number of minigames per VS session
@export var max_rounds: int = 5

# Optional override set via start_vs_session(rounds). -1 = use editor max_rounds.
var session_max_rounds_override: int = -1

# Effective round count for the current session (computed at session start)
var effective_rounds: int = 5

# Avoid immediately repeating the previous minigame when possible
var previous_minigame_scene: String = ""

# All possible VS Minigames
var all_vs_minigames: Array[String] = [
	"res://scenes/minigames/mg_typing_race/DirectionalCombo.tscn",
	"res://scenes/minigames/mg_flappy_fish/FlappyFish.tscn",
	"res://scenes/minigames/mg_debris_dash/DebrisDash.tscn",
	"res://scenes/minigames/mg_pellet_catch/PelletCatch.tscn",
	"res://scenes/minigames/mg_puffer_panic/PufferPanic.tscn",
	"res://scenes/minigames/mg_pellet_launch/PelletLaunch.tscn"
]

# Co-op uses CoopLevelSelect → Level scenes directly (not this queue)
var coop_minigames: Array[String] = []

# Randomized queue: no minigame repeats until the pool has been exhausted
var _shuffled_queue: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func setup_local_players(human_count: int = -1) -> void:
	if human_count >= 1:
		human_player_count = clampi(human_count, 1, 4)
	players.clear()
	var names = ["Bubbles", "Finley", "Nemo", "Grim"]

	# Human players (ensure at least 2 total players when combined with bots)
	var actual_humans: int = clampi(human_player_count, 1, 4)
	for i in range(actual_humans):
		var p = PlayerData.new()
		p.player_id = i
		p.peer_id = 1
		p.player_name = names[i % names.size()]
		p.character_skin = i
		p.skin_index = int(skin_choices.get(i, -1))
		p.is_local_controlled = true
		p.is_bot = false
		players.append(p)

	# Populate Bots according to match configuration (cap total at 4, min 2)
	var total_slots: int = 4
	var min_bots_needed: int = maxi(0, 2 - players.size())
	var bots_to_add: int = clampi(match_config.bot_count, min_bots_needed, total_slots - players.size())
	for b in range(bots_to_add):
		var bot_id = players.size()
		var bot = PlayerData.new()
		bot.player_id = bot_id
		bot.peer_id = 1
		bot.player_name = "Bot " + ["Angler", "Manta", "Sharky", "Barnaby"][b % 4]
		bot.character_skin = bot_id
		bot.is_local_controlled = false
		bot.is_bot = true
		bot.bot_difficulty = match_config.bot_difficulty
		players.append(bot)

# --- SESSION START ---

# Original entry point used by AquariumLobby buttons. Kept fully working.
func start_game_loop(category: GameCategory = GameCategory.VS) -> void:
	start_vs_session(-1, category)

# New session entry point with optional round-count override.
# rounds < 0  -> use the editor-configured max_rounds (default 5)
# rounds >= 0 -> override the configured round count for this session
func start_vs_session(rounds: int = -1, category: GameCategory = GameCategory.VS) -> void:
	current_category = category

	if rounds >= 0:
		session_max_rounds_override = rounds
	# else: keep whatever override was previously set (or -1 = editor default)

	effective_rounds = _get_effective_rounds()

	# Reset ALL session state so a new session never reuses stale data
	current_round = 0
	previous_minigame_scene = ""
	_shuffled_queue.clear()

	# Reset cumulative scores for a fresh session
	for p in players:
		p.total_score = 0

	_build_shuffled_queue()
	next_round()

func _get_effective_rounds() -> int:
	if session_max_rounds_override >= 0:
		return session_max_rounds_override
	return max_rounds

# --- MINIGAME SELECTION ---

# Shuffle the pool. The queue naturally prevents repeats until it is
# exhausted; when it runs out mid-session it is rebuilt and reshuffled.
func _build_shuffled_queue() -> void:
	var pool: Array = []
	if current_category == GameCategory.VS:
		if match_config.enabled_minigames.size() > 0:
			pool = match_config.enabled_minigames.duplicate()
		else:
			pool = all_vs_minigames.duplicate()
	else:
		pool = coop_minigames.duplicate()

	if pool.is_empty():
		push_error("GameManager: minigame pool is empty for category " + str(current_category))

	_shuffled_queue = []
	for scene_path in pool:
		_shuffled_queue.append(scene_path)
	_shuffled_queue.shuffle()

# --- ROUND PROGRESSION ---

# Order matters:
#   1. Completion check BEFORE anything else (never end the session early)
#   2. Pick a minigame
#   3. THEN increment the round counter
#   4. THEN load the scene
func next_round() -> void:
	# 1. Session complete? Show the podium. Exactly effective_rounds
	#    minigames will have been played at this point.
	if current_round >= effective_rounds:
		show_podium()
		return

	# 2. Keep the queue stocked
	if _shuffled_queue.is_empty():
		_build_shuffled_queue()

	if _shuffled_queue.is_empty():
		push_error("GameManager: no minigames available - cannot start round")
		show_podium()
		return

	# 3. Pick a minigame, avoiding an immediate repeat of the previous
	#    one when another choice exists.
	var chosen_scene: String = _shuffled_queue.pop_front()
	if chosen_scene == previous_minigame_scene and not _shuffled_queue.is_empty():
		var alternative: String = _shuffled_queue.pop_front()
		_shuffled_queue.append(chosen_scene)
		chosen_scene = alternative

	# 4. Increment the counter only now that a minigame is actually starting
	current_round += 1
	previous_minigame_scene = chosen_scene

	# 5. Load the minigame with animated loading screen & trivia
	if SceneLoader:
		SceneLoader.change_scene(chosen_scene)
	else:
		var load_error: int = get_tree().change_scene_to_file(chosen_scene)
		if load_error != OK:
			push_error("GameManager: failed to load minigame scene '" + chosen_scene + "' (error " + str(load_error) + ") - returning to lobby")
			# A failed load does not count as a played round
			current_round -= 1
			previous_minigame_scene = ""
			current_state = GameState.LOBBY_AQUARIUM
			get_tree().change_scene_to_file("res://scenes/aquarium_lobby/AquariumLobby.tscn")
			return

	current_state = GameState.MINIGAME

# --- SCORING AND ROUND COMPLETION ---

# Placement-based session scoring:
#   1st: 3 pts, 2nd: 2 pts, 3rd: 1 pt, 4th: 0 pts
#   Tie (2 players): 2 pts each
# The current_state check prevents a second completion signal from
# awarding points twice for the same round.
func complete_minigame(ranked_player_ids: Array, tie: bool = false) -> void:
	if current_state == GameState.ROUND_RESULTS:
		push_warning("GameManager: complete_minigame called twice for one round - ignoring duplicate")
		return

	current_state = GameState.ROUND_RESULTS
	last_round_ranks = ranked_player_ids.duplicate()
	last_round_points.clear()
	last_round_tie = tie

	if tie and ranked_player_ids.size() >= 2:
		for pid in ranked_player_ids:
			var pd: PlayerData = get_player_data(pid)
			if pd:
				pd.total_score += 2
				last_round_points[pid] = 2
	else:
		var points = [3, 2, 1, 0]
		for i in range(ranked_player_ids.size()):
			var pid = ranked_player_ids[i]
			var pd = get_player_data(pid)
			if pd:
				var pts: int = points[min(i, points.size() - 1)]
				pd.total_score += pts
				last_round_points[pid] = pts

	if SceneLoader:
		SceneLoader.change_scene("res://scenes/ui/RoundResults.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/ui/RoundResults.tscn")

func show_podium() -> void:
	current_state = GameState.PODIUM
	if SceneLoader:
		SceneLoader.change_scene("res://scenes/ui/Podium.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/ui/Podium.tscn")

func get_player_data(player_id: int) -> PlayerData:
	for p in players:
		if p.player_id == player_id:
			return p
	return null

# --- FISH COLOUR CUSTOMISATION ---

## Skin indices not currently worn by any player other than `except_pid`.
func get_available_skins(except_pid: int = -1) -> Array[int]:
	var taken: Array[int] = []
	for p in players:
		if p.player_id != except_pid:
			taken.append(p.get_skin())
	var free: Array[int] = []
	for k in range(PlayerData.SKIN_COUNT):
		if not taken.has(k):
			free.append(k)
	return free

## Moves a player to the next colour nobody else is using. Returns the new skin index.
func cycle_player_skin(pid: int) -> int:
	var pd: PlayerData = get_player_data(pid)
	if pd == null:
		return -1
	var free: Array[int] = get_available_skins(pid)
	if free.is_empty():
		return pd.get_skin()
	var current: int = pd.get_skin()
	var next_skin: int = free[0]
	for step in range(1, PlayerData.SKIN_COUNT + 1):
		var cand: int = (current + step) % PlayerData.SKIN_COUNT
		if free.has(cand):
			next_skin = cand
			break
	pd.skin_index = next_skin
	skin_choices[pid] = next_skin
	return next_skin
