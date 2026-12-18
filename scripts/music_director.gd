extends Node

const MENU_TRACK := "res://assets/sounds/Dungeon Area.wav"
const FLOOR_TRACKS := [
	"res://assets/sounds/Cave Area Alternate.wav",
	"res://assets/sounds/Sewers Area.wav",
	"res://assets/sounds/Water Area.wav",
]
const BOSS_TRACKS := [
	"res://assets/sounds/Volcanic Area.wav",
	"res://assets/sounds/Crystal Area.wav",
	"res://assets/sounds/Factory Area.wav",
]
const FADE_TIME := 1.2

var players: Array[AudioStreamPlayer] = []
var track_paths: Array[String] = ["", ""]
var gains: Array[float] = [0.0, 0.0]
var active_slot := -1
var current_track := ""
var fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for slot in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		add_child(player)
		players.append(player)
		set_gain(slot, 0.0)


func play_menu() -> void:
	play_track(MENU_TRACK)


func play_floor(number: int, position: float = 0.0) -> void:
	play_track(FLOOR_TRACKS[number - 1], position)


func play_boss(number: int) -> void:
	play_track(BOSS_TRACKS[number - 1])


func floor_position(number: int) -> float:
	var slot := track_paths.find(FLOOR_TRACKS[number - 1])
	if slot == -1 or not players[slot].playing:
		return 0.0
	return players[slot].get_playback_position()


func play_track(path: String, position: float = 0.0) -> void:
	if current_track == path:
		return
	var slot := track_paths.find(path)
	if slot == -1:
		var track := load(path) as AudioStreamWAV
		if track == null:
			return
		track = track.duplicate() as AudioStreamWAV
		track.loop_begin = 0
		track.loop_end = roundi(track.get_length() * track.mix_rate)
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		slot = 1 if active_slot == 0 else 0
		if active_slot == -1 and gains[0] > gains[1]:
			slot = 1
		players[slot].stop()
		players[slot].stream = track
		track_paths[slot] = path
		set_gain(slot, 0.0)
		players[slot].play(fposmod(position, maxf(track.get_length(), 0.001)))
	current_track = path
	fade_to(slot)


func stop_music() -> void:
	if current_track.is_empty():
		return
	current_track = ""
	fade_to(-1)


func fade_to(next_slot: int) -> void:
	if fade != null and fade.is_valid():
		fade.kill()
	active_slot = next_slot
	var start := gains.duplicate()
	fade = create_tween()
	fade.tween_method(func(amount: float) -> void:
		for slot in range(players.size()):
			var goal := 1.0 if slot == next_slot else 0.0
			set_gain(slot, sqrt(lerpf(start[slot] * start[slot], goal, amount))),
		0.0, 1.0, FADE_TIME)
	fade.tween_callback(func() -> void:
		for slot in range(players.size()):
			if slot != next_slot:
				players[slot].stop()
				players[slot].stream = null
				track_paths[slot] = "")


func set_gain(slot: int, gain: float) -> void:
	gains[slot] = gain
	players[slot].volume_db = linear_to_db(maxf(gain, 0.0001))
