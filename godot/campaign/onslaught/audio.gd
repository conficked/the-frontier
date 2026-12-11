extends Node

const Ctx = preload("res://campaign/onslaught/ctx.gd")

const VOICES := 24

var music_volume := 0.8
var sfx_volume := 0.9
var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _current_key := ""
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _streams := {}
var _last_played := {}
var _fade_tween: Tween
var _duck := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		p.finished.connect(_on_music_finished.bind(p))
		add_child(p)
		_music.append(p)
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)


func _on_music_finished(p: AudioStreamPlayer) -> void:
	if p == _music[_active] and _current_key != "":
		p.play()


func _target_db() -> float:
	return linear_to_db(maxf(music_volume * _duck, 0.0001))


func play_music(key: String, fade := 1.2) -> void:
	if key == _current_key:
		return
	_current_key = key
	var old := _music[_active]
	_active = 1 - _active
	var nxt := _music[_active]
	var stream: AudioStream = load(Ctx.assets.music_path(key))
	if stream is AudioStreamOggVorbis:
		stream.loop = key not in ["victory", "defeat", "prologue", "epilogue"]
	nxt.stream = stream
	nxt.volume_db = -40.0
	nxt.play()
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(nxt, "volume_db", _target_db(), fade)
	_fade_tween.tween_property(old, "volume_db", -80.0, fade)
	_fade_tween.chain().tween_callback(old.stop)


func stop_music(fade := 1.0) -> void:
	_current_key = ""
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_music[_active], "volume_db", -80.0, fade)
	_fade_tween.tween_callback(_music[_active].stop)


func set_duck(amount: float) -> void:
	_duck = amount
	if _music[_active].playing and (not _fade_tween or not _fade_tween.is_running()):
		_music[_active].volume_db = _target_db()


func refresh_volume() -> void:
	if _music[_active].playing:
		_music[_active].volume_db = _target_db()


func sfx(key: String, volume := 0.0, pitch := 1.0, jitter := 0.06, min_gap := 0.035) -> void:
	if sfx_volume <= 0.001 or not Ctx.assets.has_sfx(key):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(key, -1.0)) < min_gap:
		return
	_last_played[key] = now
	if not _streams.has(key):
		_streams[key] = load(Ctx.assets.sfx_path(key))
	var v := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	v.stream = _streams[key]
	v.volume_db = volume + linear_to_db(sfx_volume)
	v.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	v.play()
