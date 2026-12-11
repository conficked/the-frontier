extends Node
var names := ["", ""]
var channels: Array[AudioStreamPlayer] = []
var field := true

func _ready() -> void:
	for volume in [-5.2,-10.46]:
		var channel := AudioStreamPlayer.new()
		channel.volume_db = volume
		add_child(channel)
		channels.append(channel)

func request_loops(music: String, ambience: String) -> void:
	var requested := [music,ambience]
	for i in range(2):
		if names[i] == requested[i]: continue
		names[i] = requested[i]
		var stream := load("res://assets/ported/audio/"+requested[i]+".ogg") as AudioStreamOggVorbis
		stream.loop = true
		channels[i].stream = stream
		channels[i].play()

func set_field(value: bool) -> void:
	field = value
	for channel in channels: channel.stream_paused = not field

func _exit_tree() -> void:
	for channel in channels:
		channel.stop()
		channel.stream = null
