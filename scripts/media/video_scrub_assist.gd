# SPDX-License-Identifier: GPL-3.0-or-later
class_name VideoScrubAssist
extends Node

# Some realtime video backends do not decode a newly-seeked frame while the
# VideoStreamPlayer is paused. This tiny controller gives conventional scrubbers
# a short muted decode pulse, then restores the exact pre-scrub play/pause state.
# It owns no media policy and never changes the selected Resource/variant.
const DEFAULT_PULSE_MSEC: int = 80
const SCRUB_MUTE_DB: float = -80.0

var _player: VideoStreamPlayer
var _session_active: bool = false
var _restore_playing: bool = false
var _restore_paused: bool = true
var _restore_volume_db: float = 0.0
var _pulse_until_msec: int = 0
var _finish_after_pulse: bool = false


func _ready() -> void:
	set_process(false)


func bind_player(player: VideoStreamPlayer) -> void:
	cancel()
	_player = player


func begin() -> bool:
	if _player == null or _player.stream == null:
		return false
	_session_active = true
	_restore_playing = _player.is_playing()
	_restore_paused = _player.paused if _restore_playing else true
	_restore_volume_db = _player.volume_db
	_finish_after_pulse = false
	return true


func preview(seconds: float) -> bool:
	if _player == null or _player.stream == null:
		return false
	if not _session_active and not begin():
		return false
	var target: float = maxf(0.0, seconds)
	if not _player.is_playing():
		_player.play()
	_player.volume_db = SCRUB_MUTE_DB
	_player.paused = false
	_player.stream_position = target
	_pulse_until_msec = Time.get_ticks_msec() + DEFAULT_PULSE_MSEC
	_finish_after_pulse = false
	set_process(true)
	return true


func commit(seconds: float) -> bool:
	if _player == null or _player.stream == null:
		clear()
		return false
	if not _session_active and not begin():
		return false
	if not preview(seconds):
		return false
	_session_active = false
	if _restore_playing and not _restore_paused:
		# Playback was live before scrubbing: resume immediately from the chosen
		# frame instead of inserting an artificial post-drag pause.
		_player.volume_db = _restore_volume_db
		_player.paused = false
		_pulse_until_msec = 0
		_finish_after_pulse = false
		set_process(false)
	else:
		# A paused player needs a tiny decode window so the final frame is visible.
		_finish_after_pulse = true
	return true


func cancel() -> void:
	var owns_scrub_state: bool = _session_active or _finish_after_pulse or _pulse_until_msec > 0
	if _player != null and owns_scrub_state:
		_player.volume_db = _restore_volume_db
		if _restore_playing:
			_player.paused = _restore_paused
		elif _player.is_playing():
			_player.paused = true
	clear()


func clear() -> void:
	_session_active = false
	_finish_after_pulse = false
	_pulse_until_msec = 0
	set_process(false)


func _process(_delta: float) -> void:
	if _player == null or _player.stream == null:
		clear()
		return
	if _pulse_until_msec <= 0 or Time.get_ticks_msec() < _pulse_until_msec:
		return
	_player.paused = true
	_player.volume_db = _restore_volume_db
	_pulse_until_msec = 0
	if _finish_after_pulse:
		_finish_after_pulse = false
	set_process(false)
