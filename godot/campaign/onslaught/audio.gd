extends Node

const Ctx = preload("res://campaign/onslaught/ctx.gd")

const VOICES := 24
const HERO_ROOT := "res://assets/hero_sfx/"
const HERO_VOICES := 16
const HERO_BUS := "HeroSfx"
# class -> action -> [variants, max simultaneous, min gap s]. Mirrors compose_hero_sfx.py BANK.
const HERO_BANK := {
	"knight": {"attack1": [4, 2, 0.05], "attack2": [4, 2, 0.05], "attack3": [3, 2, 0.05], "shield_bash": [3, 1, 0.2], "aegis": [3, 1, 0.15]},
	"soldier": {"attack1": [4, 2, 0.05], "attack2": [4, 2, 0.05], "attack3": [3, 2, 0.05], "war_cry": [2, 1, 0.5], "javelins": [3, 1, 0.2]},
	"swordsman": {"attack1": [4, 2, 0.04], "attack2": [4, 2, 0.04], "attack3": [3, 2, 0.04], "whirlwind": [4, 3, 0.06], "flash_step": [3, 1, 0.15]},
	"armored_axeman": {"attack1": [4, 2, 0.06], "attack2": [4, 2, 0.06], "attack3": [3, 2, 0.06], "bloodlust": [2, 1, 0.5], "earthbreaker": [3, 1, 0.3]},
	"archer": {"attack": [6, 3, 0.06], "piercing_shot": [3, 1, 0.2], "arrow_rain": [2, 1, 0.5]},
	"wizard": {"attack": [6, 3, 0.07], "blink": [3, 1, 0.2], "cinder_nova": [3, 1, 0.3]},
	"priest": {"attack": [5, 3, 0.1], "smite": [3, 1, 0.3], "sanctuary": [2, 1, 0.5]},
}
# One cue per Hunter's Art, on the hero bus. Trims level-match the bank's RMS (compose_art_sfx.py manifest).
const ART_ROOT := "res://assets/art_sfx/"
const ART_BASE_DB := -3.0
const ART_TRIM_DB := {
	"knight": 0.0, "soldier": 0.0, "swordsman": 0.5, "armored_axeman": -2.0, "archer": 1.0, "wizard": 0.5, "priest": 1.5,
}
const IMPACT_ROOT := "res://assets/impact_sfx/"
const IMPACT_BUS := "ImpactSfx"
const IMPACT_MATERIALS := ["flesh", "armor", "spectral"]
const IMPACT_ATTACKS := ["blade", "axe", "pierce", "magic", "blunt"]
const IMPACT_VARIANTS := 3
const IMPACT_VOICES := 10
const IMPACT_KEY_CAP := 2
const IMPACT_KEY_GAP := 0.03
# Dense hits: at most IMPACT_BURST_MAX starts per IMPACT_BURST_WINDOW across all impacts.
const IMPACT_BURST_WINDOW := 0.1
const IMPACT_BURST_MAX := 4
# Bank is loudness-matched to bone_crack, so it shares bone_crack's -10 dB send; singles stay under the
# bus compressor threshold. Files that hit the 0.89 peak ceiling before reaching that loudness get trim.
const IMPACT_BASE_DB := -10.0
const IMPACT_TRIM_DB := {
	"armor_pierce": 3.0, "armor_blade_3": 2.0, "spectral_blade": 2.0, "spectral_pierce": 2.0, "flesh_blade": 1.5,
}
const IMPACT_FREE_VOICES := 4
const IMPACT_EXTRA_DUCK_DB := 3.0
const MUSIC_CACHE := 4

var music_volume := 0.8
var sfx_volume := 0.9
var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _current_key := ""
var _music_cache := {}
var _music_lru: Array[String] = []
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _streams := {}
var _last_played := {}
var _pitch_rng := RandomNumberGenerator.new()
var _fade_tween: Tween
var _duck := 1.0
var _hero_voices: Array[AudioStreamPlayer] = []
var _hero_next := 0
var _hero_streams := {}
var _hero_last_variant := {}
var _hero_last_time := {}
var _hero_owner := {}
var _impact_voices: Array[AudioStreamPlayer] = []
var _impact_streams := {}
var _impact_last_variant := {}
var _impact_last_time := {}
var _impact_owner := {}
var _impact_starts: Array[float] = []
var _impact_rng := RandomNumberGenerator.new()
var _art_voice: AudioStreamPlayer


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
	_ensure_hero_bus()
	for i in HERO_VOICES:
		var h := AudioStreamPlayer.new()
		h.bus = HERO_BUS
		add_child(h)
		_hero_voices.append(h)
	_art_voice = AudioStreamPlayer.new()
	_art_voice.bus = HERO_BUS
	add_child(_art_voice)
	_ensure_bus(IMPACT_BUS)
	for i in IMPACT_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = IMPACT_BUS
		add_child(p)
		_impact_voices.append(p)


# Dedicated bus so stacked hero layers glue under a compressor and never clip into Master.
func _ensure_hero_bus() -> void:
	_ensure_bus(HERO_BUS)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		push_error("Missing configured audio bus: %s" % bus_name)


func _on_music_finished(p: AudioStreamPlayer) -> void:
	if p == _music[_active] and _current_key not in ["", "epilogue"]:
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
	var stream := music_stream(key)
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


# Parsing a score's packets is a visible stall on single-threaded web builds, so the
# field prefetches the next region's track and the last few stay resident.
func music_stream(key: String) -> AudioStream:
	_music_lru.erase(key)
	_music_lru.append(key)
	if not _music_cache.has(key):
		_music_cache[key] = load(Ctx.assets.music_path(key))
		while _music_lru.size() > MUSIC_CACHE:
			_music_cache.erase(_music_lru.pop_front())
	return _music_cache[key]


func has_music_cached(key: String) -> bool:
	return _music_cache.has(key)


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
	v.pitch_scale = pitch * (1.0 + _pitch_rng.randf_range(-jitter, jitter))
	v.play()


func has_hero(cls: String, action: String) -> bool:
	return HERO_BANK.has(cls) and HERO_BANK[cls].has(action)


func hero_path(cls: String, action: String, variant: int) -> String:
	return HERO_ROOT + "%s/%s_%d.wav" % [cls, action, variant]


# Melee classes pass the combo stage; "attack" resolves to attack1..attack3 for them.
func hero(cls: String, action: String, stage := 1, volume := 0.0, pitch := 1.0) -> bool:
	if action == "attack" and not has_hero(cls, "attack"):
		action = "attack%d" % clampi(stage, 1, 3)
	if not has_hero(cls, action):
		return false
	if sfx_volume <= 0.001:
		return true
	var key := cls + "/" + action
	var spec: Array = HERO_BANK[cls][action]
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_hero_last_time.get(key, -1.0)) < float(spec[2]):
		return true
	var count: int = spec[0]
	var variant := _pitch_rng.randi_range(0, count - 1)
	if count > 1 and variant == int(_hero_last_variant.get(key, -1)):
		variant = (variant + 1 + _pitch_rng.randi_range(0, count - 2)) % count
	var stream := _hero_stream(cls, action, variant)
	if stream == null:
		return false
	_hero_last_variant[key] = variant
	_hero_last_time[key] = now
	var v := _hero_voice(key, int(spec[1]))
	_hero_owner[v] = key
	v.stream = stream
	v.volume_db = volume + linear_to_db(sfx_volume) + _pitch_rng.randf_range(-1.0, 0.5)
	v.pitch_scale = pitch * (1.0 + _pitch_rng.randf_range(-0.04, 0.04))
	v.play()
	return true


# Steal the oldest voice of the same action once its cap is reached, else round-robin.
func _hero_voice(key: String, cap: int) -> AudioStreamPlayer:
	var mine: Array[AudioStreamPlayer] = []
	for h in _hero_voices:
		if h.playing and _hero_owner.get(h, "") == key:
			mine.append(h)
	if mine.size() >= cap:
		var oldest := mine[0]
		for h in mine:
			if h.get_playback_position() > oldest.get_playback_position():
				oldest = h
		return oldest
	for i in HERO_VOICES:
		var h := _hero_voices[(_hero_next + i) % HERO_VOICES]
		if not h.playing:
			_hero_next = (_hero_next + i + 1) % HERO_VOICES
			return h
	var h2 := _hero_voices[_hero_next]
	_hero_next = (_hero_next + 1) % HERO_VOICES
	return h2


# Imported WAVs load as resources (and export); a fresh tree without an import pass reads raw PCM.
func _hero_stream(cls: String, action: String, variant: int) -> AudioStream:
	var path := hero_path(cls, action, variant)
	if _hero_streams.has(path):
		return _hero_streams[path]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
	elif FileAccess.file_exists(path):
		stream = AudioStreamWAV.load_from_file(path)
	_hero_streams[path] = stream
	return stream


func has_art(cls: String) -> bool:
	return ART_TRIM_DB.has(cls)


func art_path(cls: String) -> String:
	return ART_ROOT + "%s.wav" % cls


# Dedicated voice: a new art restarts it rather than stacking two multi-second cues.
func art(cls: String) -> bool:
	if not has_art(cls):
		return false
	if sfx_volume <= 0.001:
		return true
	var path := art_path(cls)
	if not _hero_streams.has(path):
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path)
		elif FileAccess.file_exists(path):
			stream = AudioStreamWAV.load_from_file(path)
		_hero_streams[path] = stream
	if _hero_streams[path] == null:
		return false
	_art_voice.stream = _hero_streams[path]
	_art_voice.volume_db = ART_BASE_DB + float(ART_TRIM_DB[cls]) + linear_to_db(sfx_volume)
	_art_voice.play()
	return true


func has_impact(material: String, attack: String) -> bool:
	return material in IMPACT_MATERIALS and attack in IMPACT_ATTACKS


func impact_path(material: String, attack: String, variant: int) -> String:
	return IMPACT_ROOT + "%s_%s_%d.wav" % [material, attack, variant]


# True when handled, including deliberate throttling, so callers don't fall back to generic hit sfx.
func impact(material: String, attack: String) -> bool:
	if not has_impact(material, attack):
		return false
	var key := material + "_" + attack
	var variant := _impact_rng.randi_range(1, IMPACT_VARIANTS)
	if variant == int(_impact_last_variant.get(key, -1)):
		variant = variant % IMPACT_VARIANTS + 1
	var stream := _impact_stream(material, attack, variant)
	if stream == null:
		return false
	if sfx_volume <= 0.001:
		return true
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_impact_last_time.get(key, -1.0)) < IMPACT_KEY_GAP:
		return true
	while not _impact_starts.is_empty() and now - _impact_starts[0] >= IMPACT_BURST_WINDOW:
		_impact_starts.pop_front()
	if _impact_starts.size() >= IMPACT_BURST_MAX:
		return true
	_impact_starts.append(now)
	_impact_last_variant[key] = variant
	_impact_last_time[key] = now
	var busy := 0
	for p in _impact_voices:
		if p.playing:
			busy += 1
	var v := _impact_voice(key)
	_impact_owner[v] = key
	v.stream = stream
	v.volume_db = impact_level_db(material, attack, variant, busy) + _impact_rng.randf_range(-0.75, 0.75)
	v.pitch_scale = 1.0 + _impact_rng.randf_range(-0.05, 0.05)
	v.play()
	return true


func impact_level_db(material: String, attack: String, variant: int, busy := 0) -> float:
	var key := material + "_" + attack
	var trim: float = IMPACT_TRIM_DB.get("%s_%d" % [key, variant], IMPACT_TRIM_DB.get(key, 0.0))
	var duck := IMPACT_EXTRA_DUCK_DB * maxi(busy - (IMPACT_FREE_VOICES - 1), 0)
	return IMPACT_BASE_DB + trim + linear_to_db(sfx_volume) - duck


func _impact_voice(key: String) -> AudioStreamPlayer:
	var mine: Array[AudioStreamPlayer] = []
	for p in _impact_voices:
		if p.playing and _impact_owner.get(p, "") == key:
			mine.append(p)
	var pool: Array[AudioStreamPlayer] = mine if mine.size() >= IMPACT_KEY_CAP else _impact_voices
	var best := pool[0]
	for p in pool:
		if not p.playing:
			return p
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best


func _impact_stream(material: String, attack: String, variant: int) -> AudioStream:
	var path := impact_path(material, attack, variant)
	if _impact_streams.has(path):
		return _impact_streams[path]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
	elif FileAccess.file_exists(path):
		stream = AudioStreamWAV.load_from_file(path)
	if stream != null:
		_impact_streams[path] = stream
	return stream
