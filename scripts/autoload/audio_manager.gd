extends Node

const SOUND_PATHS: Dictionary = {
	"player_dash": "res://audio/sfx/player_dash.wav",
	"charger_dash": "res://audio/sfx/charger_dash.wav",
	"enemy_shoot": "res://audio/sfx/enemy_shoot.wav",
	"player_shoot": "res://audio/sfx/player_shoot.mp3",
	"shield_generate": "res://audio/sfx/shield_generate.wav",
	"sniper_warning": "res://audio/sfx/sniper_warning.wav",
	"sniper_shoot": "res://audio/sfx/sniper_shoot.wav"
}
var sound_cache: Dictionary = {}
var sfx_volume: float = 0.7
var max_simultaneous_sounds: int = 24
var music_player: AudioStreamPlayer
var music_volume: float = 0.5
var current_music: String = ""
func _ready() -> void:
	for sound_name in SOUND_PATHS:
		var path: String = SOUND_PATHS[sound_name]
		if ResourceLoader.exists(path):
			sound_cache[sound_name] = load(path)
			print("Loaded sound: ", sound_name)
		else:
			push_warning("Missing sound: " + path)

func play_sfx(sound_name: String, volume_db: float = 0.0, random_pitch: bool = false) -> void:
	if sfx_volume <= 0.0 or not sound_cache.has(sound_name):
		return
	if get_child_count() >= max_simultaneous_sounds:
		return
	var audio_player := AudioStreamPlayer.new()
	audio_player.stream = sound_cache[sound_name]
	audio_player.volume_db = linear_to_db(sfx_volume) + volume_db
	if random_pitch:
		audio_player.pitch_scale = randf_range(0.9, 1.1)
	add_child(audio_player)
	audio_player.finished.connect(audio_player.queue_free)
	audio_player.play()


func play_music(path: String) -> void:
	
	if not ResourceLoader.exists(path):
		push_warning("Music file not found: " + path)
		return

	if music_player == null:
		music_player = AudioStreamPlayer.new()
		add_child(music_player)

	if current_music == path and music_player.playing:
		return

	var stream := load(path) as AudioStream

	if stream == null:
		return

	if stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamMP3:
		stream.loop = true

	music_player.stream = stream
	music_player.volume_db = linear_to_db(
		maxf(music_volume, 0.0001)
	)
	music_player.play()
	current_music = path


func stop_music() -> void:
	if is_instance_valid(music_player):
		music_player.stop()

	current_music = ""


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)

	if is_instance_valid(music_player):
		music_player.volume_db = linear_to_db(
			maxf(music_volume, 0.0001)
		)

func play_boss_music(floor_number: int) -> void:
	var track_number: int = posmod(floor_number - 1, 3) + 1
	var path: String = "res://audio/music/boss%d.mp3" % track_number
	play_music(path)
