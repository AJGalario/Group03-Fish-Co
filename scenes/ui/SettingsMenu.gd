extends Control

signal settings_closed

@onready var master_slider: HSlider = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/MasterBox/MasterSlider
@onready var master_val: Label = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/MasterBox/MasterVal
@onready var music_slider: HSlider = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/MusicBox/MusicSlider
@onready var music_val: Label = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/MusicBox/MusicVal
@onready var sfx_slider: HSlider = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/SfxBox/SfxSlider
@onready var sfx_val: Label = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/SfxBox/SfxVal
@onready var brightness_slider: HSlider = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/BrightBox/BrightSlider
@onready var brightness_val: Label = $Panel/Margin/VBox/Tabs/AudioDisplay/Grid/BrightBox/BrightVal

@onready var player_option: OptionButton = $Panel/Margin/VBox/Tabs/Controls/PlayerRow/PlayerOption
@onready var reset_controls_btn: Button = $Panel/Margin/VBox/Tabs/Controls/PlayerRow/ResetControlsBtn
@onready var controls_grid: GridContainer = $Panel/Margin/VBox/Tabs/Controls/Scroll/ControlsGrid
@onready var rebind_hint: Label = $Panel/Margin/VBox/Tabs/Controls/RebindHint

@onready var reset_all_btn: Button = $Panel/Margin/VBox/Footer/ResetAllBtn
@onready var close_btn: Button = $Panel/Margin/VBox/Footer/CloseBtn

var _selected_player_id: int = 0
var _listening_action: String = ""
var _listening_btn: Button = null
var _action_buttons: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if master_slider:
		master_slider.value_changed.connect(func(v: float):
			SettingsManager.set_bus_volume("Master", v / 100.0)
			_update_value_labels())
	if music_slider:
		music_slider.value_changed.connect(func(v: float):
			SettingsManager.set_bus_volume("Music", v / 100.0)
			_update_value_labels())
	if sfx_slider:
		sfx_slider.value_changed.connect(func(v: float):
			SettingsManager.set_bus_volume("SFX", v / 100.0)
			_update_value_labels())
	if brightness_slider:
		brightness_slider.value_changed.connect(func(v: float):
			SettingsManager.set_brightness(v / 100.0)
			_update_value_labels())

	if player_option:
		player_option.clear()
		player_option.add_item("Player 1 (Bubbles)", 0)
		player_option.add_item("Player 2 (Finley)", 1)
		player_option.add_item("Player 3 (Nemo)", 2)
		player_option.add_item("Player 4 (Grim)", 3)
		player_option.item_selected.connect(func(idx: int):
			_cancel_rebind()
			_selected_player_id = idx
			_rebuild_controls_grid())

	if reset_controls_btn:
		reset_controls_btn.pressed.connect(func():
			_cancel_rebind()
			SettingsManager.reset_controls_to_default()
			_rebuild_controls_grid()
			if rebind_hint:
				rebind_hint.text = "Controls restored to default!")

	if reset_all_btn:
		reset_all_btn.pressed.connect(func():
			_cancel_rebind()
			SettingsManager.reset_all_to_default()
			_sync_from_manager()
			_rebuild_controls_grid()
			if rebind_hint:
				rebind_hint.text = "All settings restored to default!")

	if close_btn:
		close_btn.pressed.connect(_on_close_pressed)

	_sync_from_manager()
	_rebuild_controls_grid()

func open_settings() -> void:
	_cancel_rebind()
	_sync_from_manager()
	_rebuild_controls_grid()
	visible = true

func _sync_from_manager() -> void:
	if master_slider:
		master_slider.set_value_no_signal(SettingsManager.master_volume * 100.0)
	if music_slider:
		music_slider.set_value_no_signal(SettingsManager.music_volume * 100.0)
	if sfx_slider:
		sfx_slider.set_value_no_signal(SettingsManager.sfx_volume * 100.0)
	if brightness_slider:
		brightness_slider.set_value_no_signal(SettingsManager.brightness * 100.0)
	_update_value_labels()

func _update_value_labels() -> void:
	if master_val and master_slider:
		master_val.text = "%d%%" % int(round(master_slider.value))
	if music_val and music_slider:
		music_val.text = "%d%%" % int(round(music_slider.value))
	if sfx_val and sfx_slider:
		sfx_val.text = "%d%%" % int(round(sfx_slider.value))
	if brightness_val and brightness_slider:
		brightness_val.text = "%d%%" % int(round(brightness_slider.value))

func _rebuild_controls_grid() -> void:
	if not controls_grid:
		return
	for child in controls_grid.get_children():
		child.queue_free()
	_action_buttons.clear()

	var prefix := "p%d_" % (_selected_player_id + 1)
	for act in SettingsManager.PLAYER_ACTIONS:
		var full_action := prefix + act
		if not InputMap.has_action(full_action):
			continue

		var lbl := Label.new()
		lbl.text = SettingsManager.ACTION_LABELS.get(act, act.capitalize())
		lbl.custom_minimum_size = Vector2(260, 44)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 20)
		controls_grid.add_child(lbl)

		var btn := Button.new()
		btn.text = SettingsManager.get_action_display_text(full_action)
		btn.custom_minimum_size = Vector2(240, 44)
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(_start_rebind.bind(full_action, btn))
		controls_grid.add_child(btn)
		_action_buttons[full_action] = btn

func _start_rebind(full_action: String, btn: Button) -> void:
	_cancel_rebind()
	_listening_action = full_action
	_listening_btn = btn
	btn.text = "Press a key... (Esc to cancel)"
	if rebind_hint:
		rebind_hint.text = "Listening for new key for %s..." % full_action

func _cancel_rebind() -> void:
	if _listening_btn and is_instance_valid(_listening_btn) and _listening_action != "":
		_listening_btn.text = SettingsManager.get_action_display_text(_listening_action)
	_listening_action = ""
	_listening_btn = null

func _input(event: InputEvent) -> void:
	if not visible or _listening_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var kc: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if kc == KEY_ESCAPE:
			_cancel_rebind()
			if rebind_hint:
				rebind_hint.text = "Key rebind cancelled."
			return
		SettingsManager.set_action_key(_listening_action, event)
		SettingsManager.save_settings()
		if _listening_btn and is_instance_valid(_listening_btn):
			_listening_btn.text = SettingsManager.get_action_display_text(_listening_action)
		if rebind_hint:
			rebind_hint.text = "Bound %s to %s!" % [_listening_action, SettingsManager.get_action_display_text(_listening_action)]
		_listening_action = ""
		_listening_btn = null

func _on_close_pressed() -> void:
	_cancel_rebind()
	SettingsManager.save_settings()
	visible = false
	settings_closed.emit()
