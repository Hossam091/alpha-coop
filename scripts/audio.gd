extends Node
## Sound: real recordings (CC0, see audio/sfx/LICENSES.md), played through a
## small pool of players so a burst of hits never cuts itself off.
##
## 0 mutes, - and = change the volume (M already restarts the run). Both are
## remembered between runs, and a short line on screen says what changed, so a
## key press is never a guess.

const SOUNDS: Dictionary = {
	"swing": "res://audio/sfx/swing.ogg",
	"hit": "res://audio/sfx/hit.ogg",
	"hit_heavy": "res://audio/sfx/hit_heavy.ogg",
	"beam": "res://audio/sfx/beam.ogg",
	"charge": "res://audio/sfx/charge.ogg",
	"pickup": "res://audio/sfx/pickup.ogg",
	"arrow_hit": "res://audio/sfx/arrow_hit.ogg",
	"scream": "res://audio/sfx/scream.ogg",
	"wave": "res://audio/sfx/wave_start.ogg",
	"boss": "res://audio/sfx/boss.ogg",
	"death": "res://audio/sfx/death_bell.ogg",
}
## ALPHA's own files, kept out of the repository (audio/custom/README.md).
## Loaded when they are present, otherwise the CC0 library sound plays instead.
const CUSTOM: Dictionary = {
	"scream": "res://audio/custom/scream_death.mp3",
	"beam": "res://audio/custom/beam.mp3",
	"punch1": "res://audio/custom/punch_1.mp3",
	"punch2": "res://audio/custom/punch_2.mp3",
	"punch3": "res://audio/custom/punch_3.mp3",
	"punch4": "res://audio/custom/punch_4.mp3",
}
## When a custom file is missing the game plays the CC0 library sound instead,
## so a clone of the repository still has a punch to hear.
const CUSTOM_FALLBACK: Dictionary = {
	"punch1": "hit",
	"punch2": "hit",
	"punch3": "hit",
	"punch4": "hit_heavy",
}
## The death scream is a long recording, so it is mixed rather than cut: quieter
## than the other effects, tail faded near its end, and crossfaded into the next
## one when deaths land close together.
const SCREAM_DB: float = -9.0
const SCREAM_TAIL: float = 0.9
const SCREAM_CROSSFADE: float = 0.35
const SCREAM_MIN_GAP: float = 1.2
## Voice lines: ALPHA's own clips in audio/custom/voice/ (not in the repository).
## The character says one every so often; with no files there the game is silent
## on this channel and nothing errors.
const VOICE_DIR: String = "res://audio/custom/voice/"
const VOICE_GAP_MIN: float = 25.0
const VOICE_GAP_MAX: float = 45.0
const VOICE_DB: float = -10.0
## A skipped turn comes back quickly rather than waiting a whole interval: in a
## dense wave a death scream is sounding most of the time, and a full-interval
## wait would silence the character for the whole run.
const VOICE_RETRY_MIN: float = 2.0
const VOICE_RETRY_MAX: float = 4.0
## In a dense wave a death scream is sounding almost without a gap. If the
## character has been held back this long, the next turn goes ahead and the
## scream is ducked under the line instead of the line being lost.
const VOICE_FORCE_AFTER: float = 60.0
const SCREAM_DUCK_DB: float = -8.0
const MUSIC: String = "res://audio/sfx/music_dungeon.ogg"
const MUSIC_BASE_DB: float = -19.0
## One loop, mixed per place: the cave and the void sit lower and slower than
## the open desert, so the same bed does not sound identical everywhere.
const MOOD_PITCH: Array = [1.0, 0.97, 0.92, 0.95, 0.88]
const MOOD_DB: Array = [0.0, -1.0, -3.0, -2.0, -4.0]
const VOICES: int = 10
const MIN_GAP: float = 0.03
const SETTINGS_PATH: String = "user://audio.cfg"
const NOTICE_TIME: float = 1.4

static var instance: Node = null

var muted: bool = false
var volume_db: float = -4.0

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_time: Dictionary = {}
var _music: AudioStreamPlayer = null
var _scream_players: Array[AudioStreamPlayer] = []
var _scream_fade: Array[float] = [0.0, 0.0]
var _scream_current: AudioStreamPlayer = null
## Time since the current scream started, counted in game time so the mix does
## not depend on the audio device reporting playback position.
var _scream_elapsed: float = 0.0
var _voice_player: AudioStreamPlayer = null
var _voice_streams: Array[AudioStream] = []
var _voice_wait: float = 0.0
var _voice_last: int = -1
var _voice_active: bool = false
var _voice_busy: float = 0.0
var _wave_busy: float = 0.0
var voice_count: int = 0
var voice_skips: int = 0
var _voice_blocked_for: float = 0.0
var _mood: int = 0
var _notice: Label = null
var _notice_left: float = 0.0

func _ready() -> void:
	instance = self
	_load_settings()
	for key in SOUNDS:
		var stream: AudioStream = load(String(SOUNDS[key]))
		if stream != null:
			_streams[key] = stream
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for i in 2:
		var scream := AudioStreamPlayer.new()
		scream.name = "Scream%d" % i
		add_child(scream)
		_scream_players.append(scream)
	_build_voices()
	for key in CUSTOM:
		var path: String = String(CUSTOM[key])
		if ResourceLoader.exists(path):
			var custom_stream: AudioStream = load(path)
			if custom_stream != null:
				_streams[key] = custom_stream
				continue
		var fallback: String = String(CUSTOM_FALLBACK.get(key, ""))
		if fallback != "" and _streams.has(fallback):
			_streams[key] = _streams[fallback]
	_build_music()
	_build_notice()

func _build_music() -> void:
	var stream: AudioStream = load(MUSIC)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.stream = stream
	add_child(_music)
	_apply_music_levels()
	_music.play()

## The place decides how the loop is mixed.
static func set_mood(index: int) -> void:
	if instance != null:
		instance.mood(index)

func mood(index: int) -> void:
	_mood = clampi(index, 0, MOOD_DB.size() - 1)
	_apply_music_levels()

func _apply_music_levels() -> void:
	if _music == null:
		return
	_music.pitch_scale = float(MOOD_PITCH[_mood])
	if muted:
		_music.volume_db = -80.0
	else:
		_music.volume_db = volume_db + MUSIC_BASE_DB + float(MOOD_DB[_mood])

func _build_voices() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "Voice"
	add_child(_voice_player)
	var dir := DirAccess.open(VOICE_DIR)
	if dir == null:
		return
	var names: Array = []
	for file_name in dir.get_files():
		var lower: String = file_name.to_lower()
		if lower.ends_with(".import") or lower.ends_with(".uid"):
			continue
		if lower.ends_with(".mp3") or lower.ends_with(".ogg") or lower.ends_with(".wav"):
			names.append(file_name)
	names.sort()
	for file_name in names:
		var stream: AudioStream = load(VOICE_DIR + String(file_name))
		if stream != null:
			_voice_streams.append(stream)

## The world turns the voice on when a run starts and off when it ends, so the
## character does not talk over the title screen or after game over.
static func set_voice_active(active: bool) -> void:
	if instance != null:
		instance.voice_active(active)

func voice_active(active: bool) -> void:
	if active == _voice_active:
		return
	_voice_active = active
	if active:
		_voice_wait = randf_range(VOICE_GAP_MIN, VOICE_GAP_MAX)
	elif _voice_player != null:
		_voice_player.stop()
		_voice_busy = 0.0

## One line at a time, never the same twice in a row, and it gives way to the
## wave stinger and the death scream instead of talking over them.
func _update_voices(delta: float) -> void:
	if _wave_busy > 0.0:
		_wave_busy = maxf(0.0, _wave_busy - delta)
	if _voice_busy > 0.0:
		_voice_busy = maxf(0.0, _voice_busy - delta)
	if _scream_sounding() or _wave_busy > 0.0:
		_voice_blocked_for += delta
	else:
		_voice_blocked_for = 0.0
	if not _voice_active or _voice_streams.is_empty() or _voice_player == null:
		return
	_voice_wait -= delta
	if _voice_wait > 0.0:
		return
	_voice_wait = randf_range(VOICE_GAP_MIN, VOICE_GAP_MAX)
	var hard_block: bool = muted or _voice_busy > 0.0
	var soft_block: bool = _scream_sounding() or _wave_busy > 0.0
	if hard_block or (soft_block and _voice_blocked_for < VOICE_FORCE_AFTER):
		voice_skips += 1
		_voice_wait = randf_range(VOICE_RETRY_MIN, VOICE_RETRY_MAX)
		return
	var index: int = randi() % _voice_streams.size()
	if _voice_streams.size() > 1 and index == _voice_last:
		index = (index + 1) % _voice_streams.size()
	_voice_last = index
	_voice_player.stream = _voice_streams[index]
	_voice_player.volume_db = volume_db + VOICE_DB
	_voice_busy = _voice_streams[index].get_length()
	_voice_player.play()
	voice_count += 1
	_voice_blocked_for = 0.0

## Every caller goes through this, so a scene with no sound node (a bare test
## scene) still runs.
static func play_sound(sound_name: String, pitch: float = 1.0, volume_offset: float = 0.0) -> void:
	if instance != null:
		instance.play(sound_name, pitch, volume_offset)

func play(sound_name: String, pitch: float = 1.0, volume_offset: float = 0.0) -> void:
	if muted or not _streams.has(sound_name):
		return
	if sound_name == "scream":
		_play_scream(pitch)
		return
	if sound_name == "wave":
		_wave_busy = maxf(_wave_busy, _streams["wave"].get_length())
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - float(_last_time.get(sound_name, -100.0)) < MIN_GAP:
		return
	_last_time[sound_name] = now
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[sound_name]
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = volume_db + volume_offset
	player.play()

## One long scream at a time: a death close behind another one crossfades the
## old tail out instead of stacking a second copy on top of it.
func _play_scream(pitch: float) -> void:
	if _scream_players.is_empty():
		return
	if _scream_sounding() and _scream_elapsed < SCREAM_MIN_GAP:
		return
	var next_player: AudioStreamPlayer = _scream_players[0] if _scream_current != _scream_players[0] else _scream_players[1]
	var index: int = _scream_players.find(next_player)
	var previous: AudioStreamPlayer = _scream_current
	next_player.stream = _streams["scream"]
	next_player.pitch_scale = clampf(pitch, 0.85, 1.15)
	next_player.volume_db = volume_db + SCREAM_DB
	_scream_fade[index] = 0.0
	_scream_elapsed = 0.0
	next_player.play()
	_scream_current = next_player
	if previous != null and previous.playing:
		_scream_fade[_scream_players.find(previous)] = SCREAM_CROSSFADE

## A voice line is quieter than the effects, so the scream steps back while the
## character speaks rather than the two fighting each other.
func _scream_duck() -> float:
	return SCREAM_DUCK_DB if _voice_busy > 0.0 else 0.0

## Counted in game time: an audio device can take a moment to report a finished
## stream, and the mix must not depend on that.
func _scream_sounding() -> bool:
	if _scream_current == null or _scream_current.stream == null:
		return false
	return _scream_elapsed < _scream_current.stream.get_length()

func _update_scream(delta: float) -> void:
	for i in _scream_players.size():
		var player: AudioStreamPlayer = _scream_players[i]
		if _scream_fade[i] > 0.0:
			_scream_fade[i] = maxf(0.0, _scream_fade[i] - delta)
			if player.playing:
				player.volume_db = volume_db + SCREAM_DB + _scream_duck() - 30.0 * (1.0 - _scream_fade[i] / SCREAM_CROSSFADE)
	if _scream_current == null or _scream_current.stream == null:
		return
	if not _scream_sounding():
		return
	_scream_elapsed += delta
	if _scream_fade[_scream_players.find(_scream_current)] > 0.0:
		return
	var length: float = _scream_current.stream.get_length()
	var left: float = length - _scream_elapsed
	if left < SCREAM_TAIL:
		var factor: float = clampf(left / SCREAM_TAIL, 0.001, 1.0)
		_scream_current.volume_db = volume_db + SCREAM_DB + _scream_duck() + linear_to_db(factor)
	else:
		_scream_current.volume_db = volume_db + SCREAM_DB + _scream_duck()

func toggle_mute() -> void:
	muted = not muted
	if muted:
		for player in _scream_players:
			player.stop()
		if _voice_player != null:
			_voice_player.stop()
	_apply_music_levels()
	_save_settings()
	_show_notice("sound off" if muted else "sound on")

func change_volume(step: float) -> void:
	volume_db = clampf(volume_db + step, -40.0, 6.0)
	_apply_music_levels()
	if _voice_player != null:
		_voice_player.volume_db = volume_db + VOICE_DB
	_save_settings()
	_show_notice("volume %d" % int(volume_db))

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_0:
			toggle_mute()
		KEY_MINUS:
			change_volume(-4.0)
		KEY_EQUAL:
			change_volume(4.0)

func _process(delta: float) -> void:
	_update_scream(delta)
	_update_voices(delta)
	if _notice_left <= 0.0:
		return
	_notice_left -= delta
	if _notice_left <= 0.0 and _notice != null:
		_notice.visible = false

func _build_notice() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SoundNotice"
	layer.layer = 40
	add_child(layer)
	_notice = Label.new()
	_notice.visible = false
	_notice.position = Vector2(24.0, 570.0)
	_notice.add_theme_font_size_override("font_size", 20)
	_notice.add_theme_color_override("font_color", Color(0.95, 0.94, 0.91))
	_notice.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.85))
	_notice.add_theme_constant_override("outline_size", 4)
	layer.add_child(_notice)

func _show_notice(text: String) -> void:
	if _notice == null:
		return
	_notice.text = text
	_notice.visible = true
	_notice_left = NOTICE_TIME

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		muted = bool(config.get_value("sound", "muted", muted))
		volume_db = float(config.get_value("sound", "volume_db", volume_db))

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("sound", "muted", muted)
	config.set_value("sound", "volume_db", volume_db)
	config.save(SETTINGS_PATH)
