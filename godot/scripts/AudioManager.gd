extends Node

var sfx_streams: Dictionary = {}
var loop_players: Dictionary = {}
var oneshot_pool: Array[AudioStreamPlayer] = []
var pool_idx: int = 0
var bgm_player: AudioStreamPlayer = null
var _bgm_target_db: float = -1.5
var _bgm_tween: Tween = null

const SFX_FILES := [
	"engine_v12", "engine_start", "nitro_roar", "rocket_launch", "explosion", "crash_metal",
	"fire_burn", "police_siren", "heli_rotor", "crowd_cheer", "garage_wrench",
	"paint_spray", "ui_click", "weapon_pickup", "jet_ignition", "launch_burnout",
	"gear_shift", "tire_screech", "brake_squeal", "bomb_whistle", "wind_rush",
	"countdown_beep", "victory_fanfare"
]

const LOOP_KEYS := ["engine_v12", "nitro_roar", "fire_burn", "police_siren", "heli_rotor", "wind_rush"]

func _ready() -> void:
	for name_key in SFX_FILES:
		var path := "res://assets/audio/%s.ogg" % name_key
		if ResourceLoader.exists(path):
			var st = load(path)
			if st:
				if st is AudioStreamOggVorbis and LOOP_KEYS.has(name_key):
					st.loop = true
				sfx_streams[name_key] = st

	for i in range(8):
		var p := AudioStreamPlayer.new()
		add_child(p)
		oneshot_pool.append(p)

	# Audible, Seamless Stereo Racing Menu BGM (plays continuously on Intro, Main Screen, Garage, Menus & Starting Grid!)
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "MenuBGMPlayer"
	var bgm_path := "res://assets/audio/bgm_suhaila_theme.ogg"
	if ResourceLoader.exists(bgm_path):
		var bgm_st = load(bgm_path)
		if bgm_st is AudioStreamOggVorbis:
			bgm_st.loop = true
		bgm_player.stream = bgm_st
	bgm_player.volume_db = _bgm_target_db
	add_child(bgm_player)
	if GameData.sound_enabled and bgm_player.stream != null:
		bgm_player.play()

	for loop_key in LOOP_KEYS:
		var lp := AudioStreamPlayer.new()
		if sfx_streams.has(loop_key):
			lp.stream = sfx_streams[loop_key]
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

func play_sfx(key: String, volume_db: float = -3.0, pitch: float = 1.0) -> void:
	if not GameData.sound_enabled:
		return
	if not sfx_streams.has(key):
		return
	var p: AudioStreamPlayer = oneshot_pool[pool_idx]
	pool_idx = (pool_idx + 1) % oneshot_pool.size()
	p.stream = sfx_streams[key]
	p.volume_db = clampf(volume_db, -40.0, 0.0)
	p.pitch_scale = clampf(pitch, 0.4, 2.5)
	p.play()

func update_loop(key: String, active: bool, volume_db: float = -6.0, pitch: float = 1.0) -> void:
	if not loop_players.has(key):
		return
	var lp: AudioStreamPlayer = loop_players[key]
	if not GameData.sound_enabled or not active:
		if lp.playing:
			lp.stop()
		return
	if is_nan(volume_db) or is_inf(volume_db):
		volume_db = -8.0
	if is_nan(pitch) or is_inf(pitch):
		pitch = 1.0
	var target_db := clampf(volume_db, -40.0, -1.0)
	var target_pitch := clampf(pitch, 0.45, 2.6)
	if absf(lp.volume_db - target_db) > 0.35:
		lp.volume_db = target_db
	if absf(lp.pitch_scale - target_pitch) > 0.025:
		lp.pitch_scale = target_pitch
	if not lp.playing and lp.stream != null:
		lp.volume_db = target_db
		lp.pitch_scale = target_pitch
		lp.play()

func stop_all_loops() -> void:
	for k in loop_players.keys():
		var lp: AudioStreamPlayer = loop_players[k]
		if lp.playing:
			lp.stop()

func set_bgm_muted(muted: bool) -> void:
	if bgm_player == null:
		return
	if muted:
		if _bgm_tween != null and _bgm_tween.is_valid():
			_bgm_tween.kill()
		bgm_player.stop()
	else:
		set_bgm_mode(false)

func set_bgm_mode(in_race: bool) -> void:
	_bgm_target_db = -14.5 if in_race else -1.5
	if bgm_player == null:
		return
	if GameData.sound_enabled and not bgm_player.playing and bgm_player.stream != null:
		bgm_player.volume_db = -20.0
		bgm_player.play()
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(bgm_player, "volume_db", _bgm_target_db, 1.0 if in_race else 0.75).set_trans(Tween.TRANS_SINE)
