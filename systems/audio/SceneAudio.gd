class_name SceneAudio
extends Node

## SceneAudio — Visual, editor-configurable audio and music controller for scenes.
## Add this node to any scene to visually configure its background music,
## underwater low-pass filters, reverb, and ambient sounds in the Godot Inspector.
## Automatically integrates with the global AudioManager autoload.

@export_group("Background Music (BGM)")
## The music track to play for this scene (drag & drop any .wav / .ogg file)
@export var bgm_stream: AudioStream = null

## Music volume level in decibels (-40dB = very quiet, 0dB = standard, +6dB = boosted)
@export_range(-40.0, 10.0, 0.5) var bgm_volume_db: float = 0.0

## Playback pitch scale (1.0 = normal, 0.8 = slow/deep, 1.2 = fast/energetic)
@export_range(0.5, 2.0, 0.05) var bgm_pitch: float = 1.0

## Duration of smooth crossfade transition in seconds
@export_range(0.0, 5.0, 0.1) var crossfade_time: float = 1.0

## Automatically play and apply these settings when the scene loads
@export var auto_play_on_ready: bool = true

@export_group("Audio Effects & Filters")
## Enable the underwater low-pass filter (muffles high frequencies for authentic underwater feel)
@export var enable_underwater_filter: bool = false

## Low-pass filter frequency cutoff in Hz (lower = more muffled, default = 1400 Hz)
@export_range(300.0, 8000.0, 50.0) var lowpass_cutoff_hz: float = 1400.0

## Enable aquarium / cave reverb effect
@export var enable_reverb: bool = false

## Reverb wet mix ratio (0.0 = no reverb, 1.0 = heavy echo, default = 0.25)
@export_range(0.0, 1.0, 0.05) var reverb_wet: float = 0.25

@export_group("Scene Ambience")
## Optional ambient environmental sound loop (e.g. bubbles, current flow)
@export var ambient_stream: AudioStream = null

## Ambient track volume level in decibels
@export_range(-40.0, 10.0, 0.5) var ambient_volume_db: float = -4.0

func _ready() -> void:
	if auto_play_on_ready:
		apply_audio()

## Applies this scene's audio configuration to the global AudioManager
func apply_audio() -> void:
	if Engine.is_editor_hint():
		return
	if has_node("/root/AudioManager"):
		var audio_mgr = get_node("/root/AudioManager")
		audio_mgr.apply_scene_audio(self)

## Helper to trigger a sound effect via AudioManager
func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sfx(stream, volume_db, pitch)

## Helper to trigger a bubble pop sound
func play_bubble() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_bubble_pop()

## Helper to trigger a splash sound
func play_splash() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_splash()

## Helper to trigger a slap sound
func play_slap() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_slap()

## Helper to trigger a victory sound
func play_victory() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_victory()
