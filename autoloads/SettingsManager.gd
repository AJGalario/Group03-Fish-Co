extends Node

## SettingsManager — Persistent Volume, Brightness, and Custom Control Bindings.
## Saves to user://settings.cfg and snapshots project InputMap defaults on startup.

const SETTINGS_PATH := "user://settings.cfg"

const PLAYER_ACTIONS: Array[String] = ["up", "down", "left", "right", "jump", "slap"]
const ACTION_LABELS: Dictionary = {
	"up": "Move Up",
	"down": "Move Down",
	"left": "Move Left",
	"right": "Move Right",
	"jump": "Jump / Swim Boost",
	"slap": "Tail Slap / Action"
}

var master_volume: float = 1.0
var music_volume: float = 1.0
var sfx_volume: float = 1.0
var brightness: float = 1.0

# Default InputMap snapshot: action_name -> Array[InputEvent]
var _default_bindings: Dictionary = {}

# Global brightness overlay
var _brightness_layer: CanvasLayer
var _dark_rect: ColorRect
var _bright_rect: ColorRect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_snapshot_default_controls()
	_build_brightness_overlay()
	load_settings()

func _snapshot_default_controls() -> void:
	_default_bindings.clear()
	for pid in range(4):
		var prefix := "p%d_" % (pid + 1)
		for act in PLAYER_ACTIONS:
			var full_action := prefix + act
			if InputMap.has_action(full_action):
				var evs: Array[InputEvent] = []
				for ev in InputMap.action_get_events(full_action):
					evs.append(ev.duplicate())
				_default_bindings[full_action] = evs

func _build_brightness_overlay() -> void:
	_brightness_layer = CanvasLayer.new()
	_brightness_layer.layer = 120
	add_child(_brightness_layer)

	_dark_rect = ColorRect.new()
	_dark_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark_rect.visible = false
	_brightness_layer.add_child(_dark_rect)

	_bright_rect = ColorRect.new()
	_bright_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bright_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_bright_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_bright_rect.material = add_mat
	_bright_rect.visible = false
	_brightness_layer.add_child(_bright_rect)

func set_bus_volume(bus_name: String, linear_val: float) -> void:
	linear_val = clampf(linear_val, 0.0, 1.0)
	match bus_name:
		"Master": master_volume = linear_val
		"Music": music_volume = linear_val
		"SFX": sfx_volume = linear_val

	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		if linear_val <= 0.001:
			AudioServer.set_bus_mute(idx, true)
		else:
			AudioServer.set_bus_mute(idx, false)
			AudioServer.set_bus_volume_db(idx, linear_to_db(linear_val))

func set_brightness(val: float) -> void:
	brightness = clampf(val, 0.5, 1.5)
	if brightness < 0.995:
		_dark_rect.visible = true
		_dark_rect.color = Color(0.0, 0.0, 0.0, (1.0 - brightness) * 1.1)
		_bright_rect.visible = false
	elif brightness > 1.005:
		_dark_rect.visible = false
		_bright_rect.visible = true
		_bright_rect.color = Color(1.0, 1.0, 1.0, (brightness - 1.0) * 0.45)
	else:
		_dark_rect.visible = false
		_bright_rect.visible = false

func set_action_key(action_name: String, event: InputEvent) -> void:
	if not InputMap.has_action(action_name):
		return
	# Keep existing joypad bindings if replacing a keyboard key, or vice versa
	var kept: Array[InputEvent] = []
	var is_key := event is InputEventKey
	for ev in InputMap.action_get_events(action_name):
		if is_key and not (ev is InputEventKey):
			kept.append(ev)
		elif not is_key and (ev is InputEventKey):
			kept.append(ev)
	InputMap.action_erase_events(action_name)
	for ev in kept:
		InputMap.action_add_event(action_name, ev)
	InputMap.action_add_event(action_name, event.duplicate())

func get_action_display_text(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "Unassigned"
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var keycode: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			return OS.get_keycode_string(keycode)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton:
			return "Pad Btn %d" % ev.button_index
	return "Unassigned"

func reset_controls_to_default() -> void:
	for action_name in _default_bindings.keys():
		if InputMap.has_action(action_name):
			InputMap.action_erase_events(action_name)
			for ev in _default_bindings[action_name]:
				InputMap.action_add_event(action_name, ev.duplicate())
	save_settings()

func reset_all_to_default() -> void:
	set_bus_volume("Master", 1.0)
	set_bus_volume("Music", 1.0)
	set_bus_volume("SFX", 1.0)
	set_brightness(1.0)
	reset_controls_to_default()

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("display", "brightness", brightness)

	for pid in range(4):
		var prefix := "p%d_" % (pid + 1)
		for act in PLAYER_ACTIONS:
			var full_action := prefix + act
			if InputMap.has_action(full_action):
				for ev in InputMap.action_get_events(full_action):
					if ev is InputEventKey:
						var kc: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
						cfg.set_value("controls", full_action, kc)
						break

	cfg.save(SETTINGS_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err != OK:
		set_bus_volume("Master", 1.0)
		set_bus_volume("Music", 1.0)
		set_bus_volume("SFX", 1.0)
		set_brightness(1.0)
		return

	set_bus_volume("Master", float(cfg.get_value("audio", "master", 1.0)))
	set_bus_volume("Music", float(cfg.get_value("audio", "music", 1.0)))
	set_bus_volume("SFX", float(cfg.get_value("audio", "sfx", 1.0)))
	set_brightness(float(cfg.get_value("display", "brightness", 1.0)))

	if cfg.has_section("controls"):
		for full_action in cfg.get_section_keys("controls"):
			var kc := int(cfg.get_value("controls", full_action, 0))
			if kc > 0 and InputMap.has_action(full_action):
				var ev := InputEventKey.new()
				ev.physical_keycode = kc
				ev.keycode = kc
				set_action_key(full_action, ev)
