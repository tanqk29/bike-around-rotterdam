class_name Sounds
extends Node
## Every sound in the game. The .wav files are made by tools/city/make_sounds.py.

@export var bike: Bike

## 0 = silent, 1 = full.
var effects_volume := 0.8
var music_volume := 0.45
## How hard it rains, 0 to 1. Set by weather.gd.
var rain := 0.0

var _loops := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	effects_volume = SaveGame.read("effects_volume", effects_volume)
	music_volume = SaveGame.read("music_volume", music_volume)
	for sound: String in ["city", "wind", "tyres", "bricks", "music", "rain"]:
		var wav: AudioStreamWAV = load("res://sounds/%s.wav" % sound)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		var player := AudioStreamPlayer.new()
		player.stream = wav
		player.volume_db = -80.0
		add_child(player)
		player.play()
		_loops[sound] = player


func _process(delta: float) -> void:
	var rolling := clampf(absf(bike.speed) / 7.0, 0.0, 1.2) if bike.is_ridden else 0.0
	var on_bricks := 1.0 if bike.on_bricks else 0.0
	_loops["tyres"].pitch_scale = 0.7 + rolling * 0.5
	_loops["bricks"].pitch_scale = 0.55 + rolling * 0.55
	_fade("city", 0.5 * effects_volume, delta)
	_fade("rain", rain * 0.45 * effects_volume, delta)
	_fade("wind", (0.05 + rolling * rolling * 0.4) * effects_volume, delta)
	_fade("tyres", rolling * 0.32 * (1.0 - on_bricks * 0.4) * effects_volume, delta)
	_fade("bricks", rolling * on_bricks * 0.4 * effects_volume, delta)
	_fade("music", music_volume * 0.6, delta)


func play(sound: String, volume := 1.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load("res://sounds/%s.wav" % sound)
	player.volume_db = linear_to_db(maxf(volume * effects_volume, 0.0001))
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _fade(sound: String, loudness: float, delta: float) -> void:
	var player: AudioStreamPlayer = _loops[sound]
	var now := db_to_linear(player.volume_db)
	player.volume_db = linear_to_db(maxf(lerpf(now, loudness, 1.0 - exp(-6.0 * delta)), 0.0001))
