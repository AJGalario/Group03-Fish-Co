extends Node

## AudioManager — Global Autoload Singleton for Fish-Co.
## Handles persistent BGM crossfading, SFX playback pooling,
## ambient loops, and real-time audio effects (underwater lowpass filter & reverb).

# Preloaded Music Tracks
const MUSIC_MENU: String = "res://bg music/Menu.wav"
const MUSIC_LOBBY: String = "res://bg music/Lobby Music.wav"
const MUSIC_COOP: String = "res://bg music/puzzles.wav"
const MUSIC_MINIGAME: String = "res://bg music/MiniGames.wav"
const MUSIC_RESULTS: String = "res://bg music/miniGame.wav"

# Preloaded Sound Effects
const SFX_BUBBLE_POP: String = "res://assets/audio/sfx/bubble_pop.wav"
const SFX_BUTTON_CLICK: String = "res://assets/audio/sfx/button_click.wav"
const SFX_SPLASH: String = "res://assets/audio/sfx/splash.wav"
const SFX_SLAP: String = "res://assets/audio/sfx/slap.wav"
const SFX_COUNTDOWN_BEEP: String = "res://assets/audio/sfx/countdown_beep.wav"
const SFX_COUNTDOWN_GO: String = "res://assets/audio/sfx/countdown_go.wav"
const SFX_VICTORY: String = "res://assets/audio/sfx/victory.wav"

# Internal Audio Players
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _current_bgm_player: AudioStreamPlayer = null
var _current_stream_path: String = ""
var _bgm_tween: Tween = null

var _ambient_player: AudioStreamPlayer
var _ambient_tween: Tween = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_size: int = 12
var _sfx_index: int = 0

# Loaded audio cache
var _stream_cache: Dictionary = {}

# Current active scene audio override (if any scene has SceneAudio node)
var current_scene_audio: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()
	_create_audio_players()
	_preload_common_sounds()
	get_tree().node_added.connect(_on_node_added)

func _setup_audio_buses() -> void:
	# Ensure standard buses exist if not defined in project default_bus_layout
	_ensure_bus("Music", "Master")
	_ensure_bus("SFX", "Master")
	_ensure_bus("Ambience", "Master")

func _ensure_bus(bus_name: String, send_to: String) -> int:
	var idx = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, send_to)
	return idx

func _create_audio_players() -> void:
	# BGM crossfade players
	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.bus = "Music"
	_bgm_a.name = "BgmPlayerA"
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.bus = "Music"
	_bgm_b.name = "BgmPlayerB"
	add_child(_bgm_b)

	# Ambient loop player
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = "Ambience"
	_ambient_player.name = "AmbientPlayer"
	add_child(_ambient_player)

	# SFX Player Pool
	for i in range(_sfx_pool_size):
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_pool.append(p)

func _preload_common_sounds() -> void:
	for path in [
		SFX_BUBBLE_POP, SFX_BUTTON_CLICK, SFX_SPLASH, SFX_SLAP,
		SFX_COUNTDOWN_BEEP, SFX_COUNTDOWN_GO, SFX_VICTORY
	]:
		if ResourceLoader.exists(path):
			_stream_cache[path] = load(path)

func get_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	if ResourceLoader.exists(path):
		var stream = load(path)
		_stream_cache[path] = stream
		return stream
	return null

# ==============================================================================
# MUSIC CONTROLS (With smooth crossfading)
# ==============================================================================

func play_music(stream_or_path: Variant, crossfade_time: float = 1.0, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = null
	var path_key: String = ""

	if stream_or_path is String:
		path_key = stream_or_path
		stream = get_stream(stream_or_path)
	elif stream_or_path is AudioStream:
		stream = stream_or_path
		path_key = stream.resource_path if stream.resource_path != "" else str(stream.get_instance_id())

	if not stream:
		return

	# If the same stream is already playing on the active player, just adjust volume/pitch
	if _current_bgm_player and _current_bgm_player.playing and _current_stream_path == path_key:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_current_bgm_player, "volume_db", volume_db, crossfade_time)
		tw.tween_property(_current_bgm_player, "pitch_scale", pitch, crossfade_time)
		return

	var next_player: AudioStreamPlayer = _bgm_b if _current_bgm_player == _bgm_a else _bgm_a
	var prev_player: AudioStreamPlayer = _current_bgm_player

	next_player.stream = stream
	next_player.volume_db = -60.0
	next_player.pitch_scale = pitch
	next_player.play()

	_current_bgm_player = next_player
	_current_stream_path = path_key

	if _bgm_tween:
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.set_parallel(true)
	_bgm_tween.tween_property(next_player, "volume_db", volume_db, crossfade_time).set_trans(Tween.TRANS_SINE)

	if prev_player and prev_player.playing:
		_bgm_tween.tween_property(prev_player, "volume_db", -60.0, crossfade_time).set_trans(Tween.TRANS_SINE)
		_bgm_tween.chain().tween_callback(prev_player.stop)

func stop_music(fade_time: float = 1.0) -> void:
	if not _current_bgm_player or not _current_bgm_player.playing:
		return
	if _bgm_tween:
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_current_bgm_player, "volume_db", -60.0, fade_time)
	_bgm_tween.tween_callback(_current_bgm_player.stop)
	_current_stream_path = ""

# ==============================================================================
# AMBIENCE CONTROLS
# ==============================================================================

func play_ambience(stream_or_path: Variant, volume_db: float = -4.0, fade_time: float = 1.0) -> void:
	var stream: AudioStream = stream_or_path if stream_or_path is AudioStream else get_stream(str(stream_or_path))
	if not stream:
		return

	if _ambient_player.playing and _ambient_player.stream == stream:
		return

	_ambient_player.stream = stream
	_ambient_player.volume_db = -60.0
	_ambient_player.play()

	if _ambient_tween:
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.tween_property(_ambient_player, "volume_db", volume_db, fade_time)

func stop_ambience(fade_time: float = 1.0) -> void:
	if not _ambient_player.playing:
		return
	if _ambient_tween:
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.tween_property(_ambient_player, "volume_db", -60.0, fade_time)
	_ambient_tween.tween_callback(_ambient_player.stop)

# ==============================================================================
# SFX PLAYBACK POOL & PRESETS
# ==============================================================================

func play_sfx(stream_or_path: Variant, volume_db: float = 0.0, pitch_scale: float = 1.0, pitch_jitter: float = 0.05) -> AudioStreamPlayer:
	var stream: AudioStream = stream_or_path if stream_or_path is AudioStream else get_stream(str(stream_or_path))
	if not stream:
		return null

	var player = _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_pool.size()

	player.stop()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(0.4, pitch_scale + randf_range(-pitch_jitter, pitch_jitter))
	player.play()
	return player

func play_bubble_pop(volume_db: float = 0.0) -> void:
	play_sfx(SFX_BUBBLE_POP, volume_db, 1.0, 0.12)

func play_button_click(volume_db: float = 0.0) -> void:
	play_sfx(SFX_BUTTON_CLICK, volume_db, 1.0, 0.06)

func play_splash(volume_db: float = 0.0) -> void:
	play_sfx(SFX_SPLASH, volume_db, 1.0, 0.08)

func play_slap(volume_db: float = 0.0) -> void:
	play_sfx(SFX_SLAP, volume_db, 1.0, 0.1)

func play_countdown(is_go: bool = false) -> void:
	if is_go:
		play_sfx(SFX_COUNTDOWN_GO, 2.0, 1.0, 0.0)
	else:
		play_sfx(SFX_COUNTDOWN_BEEP, 0.0, 1.0, 0.0)

func play_victory() -> void:
	play_sfx(SFX_VICTORY, 2.0, 1.0, 0.0)

# ==============================================================================
# AUDIO EFFECTS & FILTERS (Underwater & Reverb)
# ==============================================================================

func set_underwater_filter(enabled: bool, cutoff_hz: float = 1400.0) -> void:
	var music_idx = AudioServer.get_bus_index("Music")
	if music_idx != -1:
		for i in range(AudioServer.get_bus_effect_count(music_idx)):
			var fx = AudioServer.get_bus_effect(music_idx, i)
			if fx is AudioEffectLowPassFilter:
				AudioServer.set_bus_effect_enabled(music_idx, i, enabled)
				fx.cutoff_hz = cutoff_hz

func set_reverb(enabled: bool, wet: float = 0.25) -> void:
	var music_idx = AudioServer.get_bus_index("Music")
	if music_idx != -1:
		for i in range(AudioServer.get_bus_effect_count(music_idx)):
			var fx = AudioServer.get_bus_effect(music_idx, i)
			if fx is AudioEffectReverb:
				AudioServer.set_bus_effect_enabled(music_idx, i, enabled)
				fx.wet = wet

# ==============================================================================
# SCENE REGISTRATION & AUTO-DETECTION
# ==============================================================================

func apply_scene_audio(scene_audio_node: Node) -> void:
	current_scene_audio = scene_audio_node

	if "bgm_stream" in scene_audio_node and scene_audio_node.bgm_stream:
		var vol = scene_audio_node.bgm_volume_db if "bgm_volume_db" in scene_audio_node else 0.0
		var pitch = scene_audio_node.bgm_pitch if "bgm_pitch" in scene_audio_node else 1.0
		var fade = scene_audio_node.crossfade_time if "crossfade_time" in scene_audio_node else 1.0
		play_music(scene_audio_node.bgm_stream, fade, vol, pitch)

	if "enable_underwater_filter" in scene_audio_node:
		var cutoff = scene_audio_node.lowpass_cutoff_hz if "lowpass_cutoff_hz" in scene_audio_node else 1400.0
		set_underwater_filter(scene_audio_node.enable_underwater_filter, cutoff)

	if "enable_reverb" in scene_audio_node:
		var wet = scene_audio_node.reverb_wet if "reverb_wet" in scene_audio_node else 0.25
		set_reverb(scene_audio_node.enable_reverb, wet)

	if "ambient_stream" in scene_audio_node and scene_audio_node.ambient_stream:
		var amb_vol = scene_audio_node.ambient_volume_db if "ambient_volume_db" in scene_audio_node else -4.0
		play_ambience(scene_audio_node.ambient_stream, amb_vol)
	else:
		stop_ambience(0.5)

func _on_node_added(node: Node) -> void:
	# Automatically wire button click sounds to all UI buttons for rich polish
	if node is Button:
		if not node.pressed.is_connected(play_button_click):
			node.pressed.connect(play_button_click)

	# Auto-detect root scenes if no SceneAudio node has handled them
	if node == get_tree().current_scene:
		call_deferred("_auto_detect_scene_audio", node)

func _auto_detect_scene_audio(scene: Node) -> void:
	if not scene:
		return
	# If this scene has a child SceneAudio, let that child configure everything
	for child in scene.get_children():
		if child.get_script() and "SceneAudio" in child.get_script().resource_path:
			return

	var path_lower = scene.scene_file_path.to_lower()
	if "mainmenu" in path_lower or "menu" in path_lower:
		play_music(MUSIC_MENU, 1.2, 0.0)
		set_underwater_filter(false)
	elif "aquariumlobby" in path_lower or "lobby" in path_lower:
		play_music(MUSIC_LOBBY, 1.2, 0.0)
		set_underwater_filter(false)
	elif "coop" in path_lower or "level" in path_lower:
		play_music(MUSIC_COOP, 1.0, 0.0)
		set_underwater_filter(true, 1800.0)
	elif "minigame" in path_lower or "mg_" in path_lower or "pellet" in path_lower:
		play_music(MUSIC_MINIGAME, 0.8, 0.0)
		set_underwater_filter(false)
	elif "podium" in path_lower or "roundresults" in path_lower:
		play_music(MUSIC_RESULTS, 0.8, 0.0)
		set_underwater_filter(false)
