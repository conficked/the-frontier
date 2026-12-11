extends Node

const AUDIO_ROOT := "res://assets/ported/audio/"
const COMBAT_TRACK := "battle_theme.ogg"
const FIELD_TRACK := "forest_theme.ogg"
const AMBIENCE := {
	"castle refuge": "camp_ambience.wav",
	"frontier woodland": "forest_night_ambience.ogg",
	"ravine causeway": "forest_night_ambience.ogg",
	"dusk ruins": "forest_night_ambience.ogg",
	"root caverns": "cave_ambience.ogg",
	"sunken catacombs": "interior_night_ambience.ogg",
	"frozen ruins": "forest_night_ambience.ogg",
	"crystal highlands": "cave_ambience.ogg",
	"deepwood": "cave_ambience.ogg",
	"cinder dominion": "torch_loop.ogg",
}
const CUES := {
	"swing": [-16.0, ["sword_attack_1.ogg", "sword_attack_2.ogg", "sword_attack_3.ogg"]],
	"hit": [-15.0, ["sword_hit_1.ogg", "sword_hit_2.ogg", "sword_hit_3.ogg"]],
	"signal_bolt": [-18.0, ["fireball_1.ogg", "fireball_2.ogg"]],
	"bolt_impact": [-17.0, ["bow_hit_1.ogg", "bow_hit_2.ogg"]],
	"block": [-15.0, ["sword_block.ogg"]],
	"enemy_tell": [-17.0, ["bow_attack_1.ogg"]],
	"dodge": [-19.0, ["dirt_step_2.ogg"]],
	"perfect_dodge": [-16.0, ["spell_hit_1.ogg"]],
	"hurt": [-16.0, ["hurt.wav"]],
	"rest": [-20.0, ["chest_open.ogg"]],
	"checkpoint": [-19.0, ["door_open.ogg"]],
	"signal": [-17.0, ["arcane_wave.ogg"]],
	"death": [-15.0, ["spell_hit_1.ogg"]],
	"jump": [-23.0, ["jump_stone.ogg"]],
	"land": [-24.0, ["land_stone.ogg"]],
}
const VOICE_COUNT := 4

var music_track: String:
	get: return COMBAT_TRACK if in_boss_encounter else FIELD_TRACK
var ambience_track := ""
var region := ""
var in_boss_encounter := false
var loops: Dictionary = {}
var fades: Dictionary = {}
var streams: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0

func _ready() -> void:
	for index in range(VOICE_COUNT):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)

func set_region(region_id: String) -> void:
	var requested := region_id.strip_edges().to_lower()
	if requested == region or not AMBIENCE.has(requested):
		return
	region = requested
	if not loops.has(FIELD_TRACK):
		_fade_loop(FIELD_TRACK, -15.0, 1.6)
	var next_ambience: String = AMBIENCE[region]
	if next_ambience != ambience_track:
		if ambience_track != "":
			_fade_loop(ambience_track, -80.0, 1.6)
		ambience_track = next_ambience
		_fade_loop(ambience_track, -23.0, 1.6)
	if region == "castle refuge":
		set_boss_encounter(false)

func set_boss_encounter(active: bool) -> void:
	active = active and region != "" and region != "castle refuge"
	if in_boss_encounter == active:
		return
	in_boss_encounter = active
	_fade_loop(FIELD_TRACK, -80.0 if active else -15.0, 0.65)
	_fade_loop(COMBAT_TRACK, -16.0 if active else -80.0, 0.65)

func cue(event: String) -> void:
	if not CUES.has(event) or voices.is_empty():
		return
	var files: Array = CUES[event][1]
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % VOICE_COUNT
	voice.stop()
	voice.stream = _stream(files.pick_random())
	voice.volume_db = CUES[event][0]
	voice.pitch_scale = 0.72 if event == "death" else randf_range(0.97, 1.03)
	voice.play()

func _stream(filename: String) -> AudioStream:
	if not streams.has(filename):
		streams[filename] = load(AUDIO_ROOT + filename)
	return streams[filename]

func _fade_loop(filename: String, target_db: float, seconds: float) -> void:
	var player: AudioStreamPlayer = loops.get(filename)
	if player == null:
		player = AudioStreamPlayer.new()
		var stream := _stream(filename).duplicate() as AudioStream
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		elif stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		player.stream = stream
		player.volume_db = -80.0
		add_child(player)
		loops[filename] = player
		player.play()
	if fades.has(filename):
		fades[filename].kill()
	var tween := create_tween()
	fades[filename] = tween
	tween.tween_method(
		func(gain: float): player.volume_db = linear_to_db(gain),
		db_to_linear(player.volume_db),
		db_to_linear(target_db),
		seconds
	)
	tween.tween_callback(func():
		fades.erase(filename)
		if target_db <= -80.0 and filename != FIELD_TRACK:
			loops.erase(filename)
			player.stop()
			player.stream = null
			player.queue_free()
	)

func _exit_tree() -> void:
	for tween in fades.values():
		tween.kill()
	for player in loops.values() + voices:
		player.stop()
		player.stream = null
	fades.clear()
	loops.clear()
	streams.clear()
