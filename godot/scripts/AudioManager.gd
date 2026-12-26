extends Node

var sfx_streams: Dictionary = {}
var loop_players: Dictionary = {}
var oneshot_pool: Array[AudioStreamPlayer] = []
var pool_idx: int = 0
var bgm_player: AudioStreamPlayer = null
var _bgm_target_db: float = -6.0
var _bgm_tween: Tween = null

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
	# Startup / Loading / Menu BGM
	bgm_player = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/audio/bgm_suhaila_theme.wav"):
		var bgm_st = load("res://assets/audio/bgm_suhaila_theme.wav")
		if bgm_st is AudioStreamWAV:
			bgm_st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		bgm_player.stream = bgm_st
	bgm_player.volume_db = _bgm_target_db
	add_child(bgm_player)
	if GameData.sound_enabled and bgm_player.stream != null:
		bgm_player.play()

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
		if bgm_player and bgm_player.playing:
			bgm_player.stop()
	else:
		if bgm_player and not bgm_player.playing and bgm_player.stream != null:
			bgm_player.volume_db = _bgm_target_db
			bgm_player.play()

func play_sfx(key: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if not GameData.sound_enabled:
		return
	if not sfx_streams.has(key):
		return
	var p: AudioStreamPlayer = oneshot_pool[pool_idx]
	pool_idx = (pool_idx + 1) % oneshot_pool.size()
	p.stream = sfx_streams[key]
	p.volume_db = minf(volume_db, -2.5)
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
	lp.volume_db = minf(volume_db, -4.5)
	lp.pitch_scale = clampf(pitch, 0.4, 3.0)
	if not lp.playing and lp.stream != null:
		lp.play()

func stop_all_loops() -> void:
	for k in loop_players.keys():
		var lp: AudioStreamPlayer = loop_players[k]
		if lp.playing:
			lp.stop()

func set_bgm_mode(in_race: bool) -> void:
	_bgm_target_db = -24.0 if in_race else -6.0
	if bgm_player == null:
		return
	if GameData.sound_enabled and not bgm_player.playing and bgm_player.stream != null:
		bgm_player.volume_db = -30.0
		bgm_player.play()
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(bgm_player, "volume_db", _bgm_target_db, 1.05 if in_race else 0.85).set_trans(Tween.TRANS_SINE)
