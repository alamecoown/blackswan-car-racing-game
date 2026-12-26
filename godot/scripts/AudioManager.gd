extends Node

var sfx_streams: Dictionary = {}
var loop_players: Dictionary = {}
var oneshot_pool: Array[AudioStreamPlayer] = []
var pool_idx: int = 0

const SFX_FILES := [
	"engine_v12", "nitro_roar", "rocket_launch", "explosion", "crash_metal",
	"fire_burn", "police_siren", "heli_rotor", "crowd_cheer", "garage_wrench",
	"paint_spray", "ui_click", "weapon_pickup", "jet_ignition", "launch_burnout",
	"gear_shift", "tire_screech", "brake_squeal", "bomb_whistle", "wind_rush"
]

func _ready() -> void:
	for name_key in SFX_FILES:
		var path := "res://assets/audio/%s.wav" % name_key
		if ResourceLoader.exists(path):
			var st = load(path)
			if st:
				sfx_streams[name_key] = st
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		oneshot_pool.append(p)
	for loop_key in ["engine_v12", "nitro_roar", "fire_burn", "police_siren", "heli_rotor", "wind_rush"]:
		var lp := AudioStreamPlayer.new()
		if sfx_streams.has(loop_key):
			var stream: AudioStream = sfx_streams[loop_key]
			if stream is AudioStreamWAV:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			lp.stream = stream
		lp.volume_db = -80.0
		add_child(lp)
		loop_players[loop_key] = lp

func set_sound_enabled(enabled: bool) -> void:
	GameData.sound_enabled = enabled
	GameData.save_game()
	if not enabled:
		stop_all_loops()

func play_sfx(key: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if not GameData.sound_enabled:
		return
	if not sfx_streams.has(key):
		return
	var p: AudioStreamPlayer = oneshot_pool[pool_idx]
	pool_idx = (pool_idx + 1) % oneshot_pool.size()
	p.stream = sfx_streams[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

func update_loop(key: String, active: bool, volume_db: float = -8.0, pitch: float = 1.0) -> void:
	if not loop_players.has(key):
		return
	var lp: AudioStreamPlayer = loop_players[key]
	if not GameData.sound_enabled or not active:
		if lp.playing:
			lp.stop()
		return
	lp.volume_db = volume_db
	lp.pitch_scale = clampf(pitch, 0.4, 3.0)
	if not lp.playing and lp.stream != null:
		lp.play()

func stop_all_loops() -> void:
	for k in loop_players.keys():
		var lp: AudioStreamPlayer = loop_players[k]
		if lp.playing:
			lp.stop()
