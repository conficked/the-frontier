extends Node
const Catalog = preload("res://content/campaign/campaign_catalog.gd")
const MUSIC_DB := -5.2
const AMBIENCE_DB := -10.46
const SILENT_DB := -80.0
const FADE_SECONDS := 0.35
var names := ["", ""]
var channels: Array[AudioStreamPlayer] = []
var music_channels: Array[AudioStreamPlayer] = []
var ambience: AudioStreamPlayer
var active_music := 0
var music_fade: Tween
var field := false

func _ready() -> void:
	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.volume_db = MUSIC_DB if i == 0 else SILENT_DB
		add_child(player)
		music_channels.append(player)
	ambience = AudioStreamPlayer.new()
	ambience.volume_db = AMBIENCE_DB
	add_child(ambience)
	channels = [music_channels[active_music], ambience]

func configure(events: Node) -> void:
	events.location_changed.connect(location)

func location(area_id: String, _anchor: String) -> void:
	field = area_id == Catalog.FRONTIER
	request_loops("AAPMusic01_Looped" if field else "forest_theme", "forest_night_ambience" if field else "")

func request_loops(music: String, ambience_name: String) -> void:
	request_music(music)
	request_ambience(ambience_name)

func request_music(name: String) -> void:
	if name == names[0]:
		return
	names[0] = name
	if music_fade != null and music_fade.is_valid():
		music_fade.kill()
	var playing: Array[int] = []
	for i in range(2):
		if music_channels[i].playing:
			playing.append(i)
	if name == "":
		for index in playing:
			music_fade = create_tween()
			music_fade.tween_property(music_channels[index], "volume_db", SILENT_DB, FADE_SECONDS)
			music_fade.tween_callback(_stop_music.bind(index))
		return
	var path := "res://assets/vendor-runtime/frontier-bundle/AAPP_Ogg/AAPP_Ogg/AAPMusic01_Looped.ogg" if name == "AAPMusic01_Looped" else "res://assets/ported/audio/" + name + ".ogg"
	var matching := -1
	for index in playing:
		if music_channels[index].stream != null and music_channels[index].stream.resource_path == path:
			matching = index
			break
	if matching >= 0:
		var other := 1 - matching
		active_music = matching
		channels[0] = music_channels[matching]
		music_fade = create_tween()
		music_fade.set_parallel(true)
		music_fade.tween_property(music_channels[matching], "volume_db", MUSIC_DB, FADE_SECONDS)
		if music_channels[other].playing:
			music_fade.tween_property(music_channels[other], "volume_db", SILENT_DB, FADE_SECONDS)
			music_fade.chain().tween_callback(_stop_music.bind(other))
		return
	var outgoing := active_music
	if playing.size() == 2 and music_channels[playing[1]].volume_db > music_channels[playing[0]].volume_db:
		outgoing = playing[1]
	elif playing.size() == 1:
		outgoing = playing[0]
	if playing.is_empty():
		var first_stream := load(path) as AudioStreamOggVorbis
		first_stream.loop = true
		music_channels[outgoing].stream = first_stream
		music_channels[outgoing].volume_db = MUSIC_DB
		music_channels[outgoing].play()
		active_music = outgoing
		channels[0] = music_channels[outgoing]
		return
	var incoming := 1 - outgoing
	_stop_music(incoming)
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	music_channels[incoming].stream = stream
	music_channels[incoming].volume_db = SILENT_DB
	music_channels[incoming].play()
	active_music = incoming
	channels[0] = music_channels[incoming]
	music_fade = create_tween()
	music_fade.set_parallel(true)
	music_fade.tween_property(music_channels[outgoing], "volume_db", SILENT_DB, FADE_SECONDS)
	music_fade.tween_property(music_channels[incoming], "volume_db", MUSIC_DB, FADE_SECONDS)
	music_fade.chain().tween_callback(_finish_music_fade.bind(outgoing, incoming))

func request_ambience(name: String) -> void:
	if name == names[1]:
		return
	names[1] = name
	ambience.stop()
	ambience.stream = null
	if name == "":
		return
	var stream := load("res://assets/ported/audio/" + name + ".ogg") as AudioStreamOggVorbis
	stream.loop = true
	ambience.stream = stream
	ambience.play()

func _finish_music_fade(outgoing: int, incoming: int) -> void:
	_stop_music(outgoing)
	music_channels[incoming].volume_db = MUSIC_DB

func _stop_music(index: int) -> void:
	music_channels[index].stop()
	music_channels[index].stream = null
	music_channels[index].volume_db = SILENT_DB

func _exit_tree() -> void:
	if music_fade != null and music_fade.is_valid():
		music_fade.kill()
	for channel in music_channels:
		channel.stop()
		channel.stream = null
	if ambience != null:
		ambience.stop()
		ambience.stream = null
	music_channels.clear()
	channels.clear()