extends Node3D
class_name RaceController

signal hud_updated(state: Dictionary)
signal race_finished(position: int, reward: float, time_sec: float)
signal car_burst_occurred(car_name: String, level: int)
signal boss_race_lost(reason: String, level: int) # v9.4.0 Levels 95-100: "busted" / "heli_bomb"
signal toast_message(msg: String, color: Color)
signal countdown_updated(text: String, color: Color, visible_on: bool)

var level_cfg: Dictionary = {}
var track_root: Node3D = null
var camera: Camera3D = null
var world_env: WorldEnvironment = null
var sun: DirectionalLight3D = null

# Player state
var player_car: Node3D = null
var player_z: float = -6.0
var prev_player_z: float = -6.0
var player_lane_x: float = 0.0
var player_y: float = 0.0
var player_speed: float = 0.0
var max_base_speed: float = 78.0
var player_hp: float = 100.0
var nitro_fuel: float = 100.0
var boost_timer: float = 0.0
var barrel_roll_timer: float = 0.0
var camera_shake: float = 0.0
var race_time: float = 0.0
var is_running: bool = false
var is_paused: bool = false
var is_finished: bool = false
var finish_cam_timer: float = 0.0
var is_starter_on_pro_level: bool = false
var starter_burst_warned: bool = false
var starter_burst_done: bool = false

# v9.4.0 Levels 95-100 Boss mechanics
var boss_level: bool = false
var busted_meter: float = 0.0
var busted_done: bool = false
var heli_bomb_burst_done: bool = false
var _boss_ram_hits: int = 0
var _shared_boss_ring_mat: StandardMaterial3D = null

# Controls
var joy_input: Vector2 = Vector2.ZERO
var touch_steer_dir: float = 0.0
var touch_brake_held: bool = false
var boost_pressed: bool = false
var drift_pressed: bool = false

# v10.7.0 Braking, Drift & 4-Camera State
const CAMERA_MODE_NAMES := ["REAR CHASE", "WIDE REAR", "ROOF / HOOD", "DASHBOARD"]
var camera_mode: int = 0
var is_braking: bool = false
var is_drifting: bool = false
var drift_angle: float = 0.0
var drift_intensity: float = 0.0
var current_steer: float = 0.0
var _drift_smoke_pool: Array = []
var _drift_smoke_idx: int = 0
var _skid_pool: Array = []
var _skid_idx: int = 0
var _drift_vfx_timer: float = 0.0
var _shared_smoke_mesh: SphereMesh = null
var _shared_smoke_mat: StandardMaterial3D = null
var _shared_skid_mesh: PlaneMesh = null
var _shared_skid_mat: StandardMaterial3D = null
var _shared_brake_mat: StandardMaterial3D = null
var _brake_light_l: MeshInstance3D = null
var _brake_light_r: MeshInstance3D = null

# Active Weapon
var active_weapon: Dictionary = {}
var weapon_timer: float = 0.0
var weapon_cd: float = 0.0
var locked_target_name: String = ""
var locked_target_node: Node3D = null

# Entities
var rivals: Array = []       # {node, z, lane_x, speed, hp, name, netted_t, slowed_t, ko_t}
var police_cars: Array = []  # {node, z, lane_x, speed, hp, ko_t}
var hurdles: Array = []      # {node, z, lane_x}
var pickups: Array = []      # {node, z, lane_x, weapon, collected}
var projectiles: Array = []  # {node, pos, vel, target, is_bomb, life}
var explosions: Array = []   # {node, life}
var traffic_cars: Array = [] # Fixed 10-car zero-leak civilian traffic pool!
const MAX_PROJECTILES := 10
const MAX_EXPLOSIONS := 6
var _shared_rkt_mesh: CylinderMesh = null
var _shared_rkt_mat: StandardMaterial3D = null
var _shared_trail_mesh: SphereMesh = null
var _shared_trail_mat: StandardMaterial3D = null
var _shared_exp_sphere: SphereMesh = null
var _shared_exp_ring: TorusMesh = null
var _shared_exp_mat: StandardMaterial3D = null
var _shared_bomb_mesh: SphereMesh = null
var _shared_bomb_mat: StandardMaterial3D = null
var _last_hb_sec: int = 0
var police_heli: Node3D = null
var heli_hp: float = 120.0
var heli_bomb_cd: float = 3.5

var _flash_t: float = 0.0
var countdown_active: bool = false
var countdown_t: float = 0.0
var _countdown_step: int = -1
var _post_go_boost_lock: float = 0.0
var _go_banner_t: float = 0.0
var _last_fire_ms: int = -1000
# v10.2.0 Need for Speed Audio State
var _current_gear: int = 1
var _virtual_rpm: float = 0.15
var _was_boosting: bool = false
var _backfire_flame_t: float = 0.0
var _last_horn_ms: int = -1000
var _last_near_miss_ms: int = -1000
var _last_traffic_honk_ms: int = -1000
var _police_chase_state: int = 0 # 0=none, 1=active, 2=escalated
var _prev_nearest_police_dist: float = 999.0
var _police_closing_vel: float = 0.0
var _nearest_police_dist: float = 999.0
var _car_side_rubbing: bool = false
var _last_steer_audio: float = 0.0
var _last_throttle_audio: float = 0.0
var _last_drift_audio: float = 0.0

func start_race(lvl: int, env_node: WorldEnvironment, sun_node: DirectionalLight3D, cam_node: Camera3D) -> void:
	if not GameData.is_level_unlocked(lvl):
		emit_signal("toast_message", "LOCKED! WIN LEVEL %d TO UNLOCK LEVEL %d!" % [GameData.unlocked_level, lvl], Color(1.0, 0.28, 0.22))
		return
	clear_race()
	_ensure_shared_vfx()
	_last_hb_sec = 0
	GameData.log_session_breadcrumb("RACE_START_L%d" % lvl)
	world_env = env_node
	sun = sun_node
	camera = cam_node
	level_cfg = GameData.get_level_config(lvl)

	WorldBuilder.setup_environment(world_env, sun, level_cfg.biome, GameData.graphics_quality)
	_apply_race_brightness_boost(level_cfg.biome)

	track_root = Node3D.new()
	track_root.name = "TrackRoot"
	add_child(track_root)
	WorldBuilder.build_race_track(track_root, level_cfg, GameData.graphics_quality)

	# Build Player Supercar
	var car_id := GameData.selected_car_id
	var st := GameData.get_car_state(car_id)
	var stats := GameData.get_car_stats(car_id)
	var paint: Dictionary = GameData.PAINT_PALETTE[int(st.color_idx) % GameData.PAINT_PALETTE.size()]
	var pc_meta := GameData.get_car_meta(car_id)
	player_car = CarBuilder.build_supercar(paint.primary, paint.accent, false, 1.0, int(st.body_kit), true, str(pc_meta.get("model", "sport")), int(pc_meta.get("spoiler", 0)))
	CarBuilder.set_headlight_beams(player_car, bool(level_cfg.biome.get("night", false)) or bool(level_cfg.biome.get("dusk", false)))
	track_root.add_child(player_car)
	_setup_player_brake_lights()
	_init_drift_vfx_pools()

	max_base_speed = 64.0 + float(stats.top_speed) * 0.42
	player_hp = clampf(100.0 - float(st.damage) * 0.65, 25.0, 100.0)
	player_z = -4.0
	prev_player_z = -4.0
	player_lane_x = -3.8
	player_y = 0.0
	player_speed = 0.0
	countdown_active = true
	countdown_t = 0.0
	_countdown_step = -1
	_go_banner_t = 0.0
	nitro_fuel = 100.0
	boost_timer = 0.0
	boost_pressed = false
	_was_boosting = false
	drift_pressed = false
	touch_brake_held = false
	is_braking = false
	is_drifting = false
	drift_angle = 0.0
	drift_intensity = 0.0
	current_steer = 0.0
	_drift_vfx_timer = 0.0
	camera_mode = clampi(GameData.camera_mode, 0, 3)
	_post_go_boost_lock = 0.0
	barrel_roll_timer = 0.0
	race_time = 0.0
	active_weapon = {}
	weapon_timer = 0.0
	weapon_cd = 0.0
	is_running = true
	is_paused = false
	is_finished = false
	# v9.4.0: tier gating every 5 levels from Level 11 (Cars 1-3 on L11-15, Car 4 on L16-20, ...)
	is_starter_on_pro_level = GameData.is_car_under_tier_for_level(GameData.get_car_index(car_id), int(level_cfg.level))
	boss_level = int(level_cfg.level) >= 95
	busted_meter = 0.0
	busted_done = false
	heli_bomb_burst_done = false
	_boss_ram_hits = 0
	starter_burst_warned = false
	starter_burst_done = false

	_spawn_rivals()
	_spawn_civilian_traffic()
	_spawn_hurdles()
	_spawn_weapon_pickups()
	if bool(level_cfg.has_police):
		_spawn_police()
	if bool(level_cfg.has_heli):
		_spawn_helicopter()

	_prewarm_vfx()
	_update_player_transform(0.016)
	# Snap camera cleanly onto the Starting Grid & trigger countdown step 0 ("3")!
	if camera != null and player_car != null:
		camera.global_position = player_car.global_position + Vector3(0.0, 3.6, 8.8)
		camera.look_at(player_car.global_position + Vector3(0.0, 1.35, -18.0), Vector3.UP)
		camera.fov = 66.0
	_update_rivals_grid_positions()
	AudioManager.play_sfx("crowd_cheer", -5.0)
	_step_countdown(0.0)

func clear_race() -> void:
	is_running = false
	is_finished = false
	_current_gear = 1
	_virtual_rpm = 0.15
	_was_boosting = false
	_backfire_flame_t = 0.0
	_police_chase_state = 0
	_prev_nearest_police_dist = 999.0
	_nearest_police_dist = 999.0
	_police_closing_vel = 0.0
	_car_side_rubbing = false
	AudioManager.set_race_music_intensity(false)
	AudioManager.stop_all_loops()
	rivals.clear()
	traffic_cars.clear()
	police_cars.clear()
	hurdles.clear()
	pickups.clear()
	dropped_traps.clear()
	shield_hits = 0
	projectiles.clear()
	explosions.clear()
	_drift_smoke_pool.clear()
	_skid_pool.clear()
	_drift_smoke_idx = 0
	_skid_idx = 0
	_brake_light_l = null
	_brake_light_r = null
	is_braking = false
	is_drifting = false
	drift_angle = 0.0
	drift_intensity = 0.0
	drift_pressed = false
	touch_brake_held = false
	police_heli = null
	player_car = null
	if track_root != null and is_instance_valid(track_root):
		if track_root.get_parent() == self:
			remove_child(track_root)
		track_root.free() # Synchronous free BEFORE next race allocates -> ZERO 2x RAM/VRAM overlap on Android!
		track_root = null
	if world_env != null and is_instance_valid(world_env):
		world_env.environment = null

func _spawn_rivals() -> void:
	# v10.4.0 Authentic Deep OEM Automotive Colors (zero cartoon/candy neon toy look!)
	var rival_colors := [
		[Color(0.62, 0.66, 0.71), Color(0.88, 0.24, 0.08)], # Deep Metallic Silver
		[Color(0.18, 0.20, 0.24), Color(0.95, 0.52, 0.08)], # Gunmetal Charcoal
		[Color(0.66, 0.04, 0.06), Color(0.96, 0.78, 0.16)], # Rosso Scuderia Dark Red
		[Color(0.04, 0.17, 0.46), Color(0.75, 0.82, 0.90)], # Sapphire Metallic Blue
		[Color(0.06, 0.07, 0.09), Color(0.92, 0.16, 0.10)], # Obsidian Black
		[Color(0.84, 0.86, 0.90), Color(0.12, 0.36, 0.78)], # Pearl White
		[Color(0.03, 0.22, 0.11), Color(0.92, 0.74, 0.18)], # British Racing Green
		[Color(0.56, 0.44, 0.28), Color(0.14, 0.14, 0.16)], # Champagne Bronze
		[Color(0.58, 0.24, 0.08), Color(0.16, 0.16, 0.18)]  # Burnished Copper
	]
	var names := ["NovaGT", "ApexKing", "ViperX", "TurboZ", "DesertFox", "CyberRacer", "DriftLord", "SkylinePro", "NitroQueen"]
	var count := 9
	for i in range(count):
		var col: Array = rival_colors[i % rival_colors.size()]
		var c := CarBuilder.build_fast_ai_car(col[0], col[1], false, 1.0)
		track_root.add_child(c)
		var slot := i + 1 # slot 0 is Player (Row 5 Left); slots 1..9 fill the exact 2x5 F1/GT grid ahead!
		var grid_row := int(slot / 2)
		var grid_col := slot % 2
		var lane := -3.8 if grid_col == 0 else 3.8
		var start_z := -4.0 - float(grid_row) * 10.0
		var r_name: String = GameData.mp_players[i] if (GameData.multiplayer_mode and i < GameData.mp_players.size()) else names[i]
		var tag := Label3D.new()
		tag.text = r_name
		tag.font_size = 44
		tag.modulate = Color(1.0, 0.96, 0.85)
		tag.outline_modulate = Color(0.02, 0.03, 0.06)
		tag.outline_size = 14
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(0, 2.05, 0)
		c.add_child(tag)
		rivals.append({
			"node": c,
			"z": start_z,
			"lane_x": lane,
			"speed": max_base_speed * (randf_range(1.06, 1.15) + float(int(level_cfg.level) - 95) * 0.015 if int(level_cfg.level) >= 95 else randf_range(0.86, 0.98)),
			"cur_speed": 0.0,
			"hp": 100.0,
			"name": r_name,
			"color": col[0],
			"netted_t": 0.0,
			"slowed_t": 0.0,
			"ko_t": 0.0
		})

func _spawn_police() -> void:
	var pmeta: Dictionary = level_cfg.police_meta
	var pcount := mini(4, 2 + int(level_cfg.police_tier / 3))
	if int(level_cfg.level) >= 95:
		pcount = 6 # v10.5.0 boss levels 95-100: 6 relentless SWAT interceptors
	for i in range(pcount):
		var pc := CarBuilder.build_fast_ai_car(Color(0.06, 0.07, 0.09), Color(0.95, 0.96, 0.98), true, float(pmeta.scale))
		track_root.add_child(pc)
		police_cars.append({
			"node": pc,
			"z": -45.0 - float(i) * 28.0,
			"lane_x": -5.0 + float(i) * 3.5,
			"speed": max_base_speed * float(pmeta.speed_mult),
			"hp": float(pmeta.hp),
			"ko_t": 0.0
		})

func _spawn_helicopter() -> void:
	police_heli = CarBuilder.build_police_helicopter()
	track_root.add_child(police_heli)
	heli_hp = 120.0
	heli_bomb_cd = 3.2

func _spawn_hurdles() -> void:
	var count: int = int(level_cfg.hurdle_count)
	var track_len: float = float(level_cfg.track_length)
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.96, 0.72, 0.05)
	bar_mat.metallic = 0.55
	bar_mat.roughness = 0.35

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.14, 0.16)
	dark_mat.metallic = 0.8
	dark_mat.roughness = 0.3

	var rng := RandomNumberGenerator.new()
	rng.seed = int(level_cfg.level) * 913
	for i in range(count):
		var z := -240.0 - float(i) * ((track_len - 500.0) / float(maxi(1, count)))
		var lane := rng.randf_range(-7.5, 7.5)
		var rx := WorldBuilder.get_road_x(z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		var h := Node3D.new()
		h.position = Vector3(rx + lane, 0.0, z)

		var block := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.4, 1.15, 0.85)
		block.mesh = bm
		block.material_override = bar_mat
		block.position = Vector3(0, 0.58, 0)
		block.visibility_range_end = 180.0
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(block)

		var base := MeshInstance3D.new()
		var bsm := BoxMesh.new()
		bsm.size = Vector3(3.6, 0.32, 1.1)
		base.mesh = bsm
		base.material_override = dark_mat
		base.position = Vector3(0, 0.16, 0)
		base.visibility_range_end = 180.0
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(base)

		var warn := Label3D.new()
		warn.text = "HAZARD"
		warn.font_size = 38
		warn.modulate = Color(1.0, 0.25, 0.15)
		warn.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		warn.position = Vector3(0, 1.75, 0)
		warn.visibility_range_end = 140.0
		h.add_child(warn)

		track_root.add_child(h)
		hurdles.append({"node": h, "z": z, "lane_x": lane})

func _spawn_weapon_pickups() -> void:
	var lvl := int(level_cfg.level)
	var pool := GameData.get_race_weapon_pool(lvl)
	var track_len: float = float(level_cfg.track_length)
	var count := 18 # 18 road crates per race, carrying >= 10 distinct weapon IDs

	# Build the crate sequence: shuffled pool bags, spotlight weapon first, never the same weapon twice in a row.
	var seq: Array = [GameData.get_spotlight_weapon(lvl)]
	var bag_no := 0
	while seq.size() < count:
		var bag: Array = pool.duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = lvl * 7919 + bag_no * 104729
		for i in range(bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = bag[i]; bag[i] = bag[j]; bag[j] = tmp
		for w in bag:
			if seq.size() >= count:
				break
			if str(seq[seq.size() - 1].id) == str(w.id):
				continue
			seq.append(w)
		bag_no += 1

	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(2.2, 2.2, 2.2)

	var mat_cache: Dictionary = {}
	var tex_cache: Dictionary = {}
	for i in range(count):
		var w: Dictionary = seq[i]
		var z := -150.0 - float(i) * ((track_len - 220.0) / float(maxi(1, count - 1)))
		var lane := 0.0 if i == 0 else (-5.8 + float((i * 3) % 5) * 2.9)
		var rx := WorldBuilder.get_road_x(z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))

		var p := Node3D.new()
		p.position = Vector3(rx + lane, 1.15, z)

		var eff_key: String = str(w.effect)
		var tex_key := eff_key
		if not tex_cache.has(eff_key):
			var tex_path := "res://assets/textures/weapon_crate_%s.png" % eff_key
			if not ResourceLoader.exists(tex_path):
				var cat := str(w.get("cat", "offensive"))
				var fallback := "rocket"
				if cat == "trap" or cat == "disrupt":
					fallback = "net_trap" if cat == "trap" else "slow_mo"
				elif cat == "mobility":
					fallback = "turbo"
				elif cat == "defensive" or cat == "utility":
					fallback = "invisible"
				tex_path = "res://assets/textures/weapon_crate_%s.png" % fallback
			tex_cache[eff_key] = load(tex_path) if ResourceLoader.exists(tex_path) else null

		var wid: String = str(w.id)
		if not mat_cache.has(wid):
			var mat := StandardMaterial3D.new()
			if tex_cache[eff_key] != null:
				mat.albedo_texture = tex_cache[eff_key]
			# Distinct per-weapon crate color badge!
			var wc: Color = w.color
			mat.albedo_color = Color(0.45 + wc.r * 0.55, 0.45 + wc.g * 0.55, 0.45 + wc.b * 0.55)
			mat.emission_enabled = false # ZERO blinding bloom!
			mat.metallic = 0.28
			mat.roughness = 0.35
			mat_cache[wid] = mat

		var crate := MeshInstance3D.new()
		crate.visibility_range_end = 240.0
		crate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crate.mesh = crate_mesh
		crate.material_override = mat_cache[wid]
		p.add_child(crate)

		# HUGE camera-facing floating Weapon Sign ABOVE every crate (readable from 120m+!)
		if tex_cache[eff_key] != null:
			var sign_sp := Sprite3D.new()
			sign_sp.texture = tex_cache[eff_key]
			sign_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign_sp.shaded = false
			sign_sp.modulate = w.color
			sign_sp.pixel_size = 0.0112
			sign_sp.visibility_range_end = 180.0
			sign_sp.position = Vector3(0, 2.85, 0)
			p.add_child(sign_sp)

		var lbl := Label3D.new()
		lbl.text = "[%s] %s" % [str(w.icon), str(w.name).to_upper()]
		lbl.font_size = 48
		lbl.modulate = Color(w.color).lerp(Color(1, 1, 1), 0.35)
		lbl.outline_modulate = Color(0.02, 0.03, 0.06)
		lbl.outline_size = 12
		lbl.visibility_range_end = 180.0
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 4.75, 0)
		p.add_child(lbl)

		track_root.add_child(p)
		pickups.append({"node": p, "z": z, "lane_x": lane, "weapon": w, "collected": false})

func _prewarm_vfx() -> void:
	if player_car != null:
		var f = player_car.get_node_or_null("Visual/DamageFire")
		var s = player_car.get_node_or_null("Visual/DamageSmoke")
		if f: f.visible = false
		if s: s.visible = false

func set_boost_held(held: bool) -> void:
	if not held:
		boost_pressed = false
		return
	# v10.5.0: NEVER latch boost during countdown or immediately upon GO! (fixes auto-booster bug)
	if not is_running or is_paused or is_finished or countdown_active or _post_go_boost_lock > 0.0:
		boost_pressed = false
		return
	boost_pressed = true
	trigger_power_booster()

func set_drift_held(held: bool) -> void:
	if not held:
		drift_pressed = false
		return
	if not is_running or is_paused or is_finished or countdown_active:
		drift_pressed = false
		return
	drift_pressed = true

func set_touch_brake_held(held: bool) -> void:
	touch_brake_held = held and is_running and (not is_paused) and (not is_finished)

func set_camera_mode(mode: int, show_toast: bool = true) -> int:
	camera_mode = clampi(mode, 0, 3)
	GameData.set_camera_mode(camera_mode)
	if show_toast:
		emit_signal("toast_message", "CAMERA: " + CAMERA_MODE_NAMES[camera_mode], Color(0.28, 0.94, 1.0))
	return camera_mode

func cycle_camera_mode() -> int:
	AudioManager.play_sfx("ui_click", -5.0, 1.08)
	return set_camera_mode((camera_mode + 1) % 4, true)

func _setup_player_brake_lights() -> void:
	if player_car == null:
		return
	if _shared_brake_mat == null:
		_shared_brake_mat = StandardMaterial3D.new()
		_shared_brake_mat.albedo_color = Color(1.0, 0.08, 0.04, 0.96)
		_shared_brake_mat.emission_enabled = true
		_shared_brake_mat.emission = Color(1.0, 0.06, 0.02)
		_shared_brake_mat.emission_energy_multiplier = 6.5
		_shared_brake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.13, 0.06)
	_brake_light_l = MeshInstance3D.new()
	_brake_light_l.mesh = bm
	_brake_light_l.material_override = _shared_brake_mat
	_brake_light_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brake_light_l.position = Vector3(-0.62, 0.62, 2.22)
	_brake_light_l.visible = false
	player_car.add_child(_brake_light_l)
	_brake_light_r = MeshInstance3D.new()
	_brake_light_r.mesh = bm
	_brake_light_r.material_override = _shared_brake_mat
	_brake_light_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brake_light_r.position = Vector3(0.62, 0.62, 2.22)
	_brake_light_r.visible = false
	player_car.add_child(_brake_light_r)

func _init_drift_vfx_pools() -> void:
	_drift_smoke_pool.clear()
	_skid_pool.clear()
	_drift_smoke_idx = 0
	_skid_idx = 0
	if track_root == null:
		return
	if _shared_smoke_mesh == null:
		_shared_smoke_mesh = SphereMesh.new()
		_shared_smoke_mesh.radius = 0.56
		_shared_smoke_mesh.height = 0.88
		_shared_smoke_mesh.radial_segments = 8
		_shared_smoke_mesh.rings = 5
	if _shared_smoke_mat == null:
		_shared_smoke_mat = StandardMaterial3D.new()
		_shared_smoke_mat.albedo_color = Color(0.92, 0.94, 0.96, 0.56)
		_shared_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if _shared_skid_mesh == null:
		_shared_skid_mesh = PlaneMesh.new()
		_shared_skid_mesh.size = Vector2(0.42, 2.55)
	if _shared_skid_mat == null:
		_shared_skid_mat = StandardMaterial3D.new()
		_shared_skid_mat.albedo_color = Color(0.03, 0.03, 0.04, 0.78)
		_shared_skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_skid_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for _i in range(24):
		var sm := MeshInstance3D.new()
		sm.mesh = _shared_smoke_mesh
		sm.material_override = _shared_smoke_mat
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sm.visible = false
		track_root.add_child(sm)
		_drift_smoke_pool.append({"node": sm, "life": 0.0, "max_life": 0.45, "vel": Vector3.ZERO})
	for _j in range(40):
		var sk := MeshInstance3D.new()
		sk.mesh = _shared_skid_mesh
		sk.material_override = _shared_skid_mat
		sk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sk.visible = false
		track_root.add_child(sk)
		_skid_pool.append({"node": sk, "life": 0.0})

func _emit_drift_tire_vfx(world_pos: Vector3, yaw_ang: float) -> void:
	if _drift_smoke_pool.size() > 0:
		var sd: Dictionary = _drift_smoke_pool[_drift_smoke_idx]
		_drift_smoke_idx = (_drift_smoke_idx + 1) % _drift_smoke_pool.size()
		var sn: MeshInstance3D = sd.node
		if is_instance_valid(sn):
			sn.position = world_pos + Vector3(randf_range(-0.14, 0.14), 0.16, randf_range(-0.14, 0.14))
			sn.scale = Vector3.ONE * randf_range(0.55, 0.85)
			sn.visible = true
			sd.life = 0.44
			sd.max_life = 0.44
			sd.vel = Vector3(randf_range(-0.9, 0.9), randf_range(1.1, 2.0), randf_range(0.6, 1.8))
	if _skid_pool.size() > 0:
		var kd: Dictionary = _skid_pool[_skid_idx]
		_skid_idx = (_skid_idx + 1) % _skid_pool.size()
		var kn: MeshInstance3D = kd.node
		if is_instance_valid(kn):
			kn.position = Vector3(world_pos.x, 0.035, world_pos.z)
			kn.rotation = Vector3(0.0, yaw_ang, 0.0)
			kn.visible = true
			kd.life = 2.6

func _update_drift_vfx_pools(delta: float) -> void:
	for sd in _drift_smoke_pool:
		if float(sd.life) > 0.0:
			sd.life = float(sd.life) - delta
			var sn: MeshInstance3D = sd.node
			if not is_instance_valid(sn):
				continue
			if float(sd.life) <= 0.0:
				sn.visible = false
			else:
				var p := 1.0 - (float(sd.life) / maxf(0.01, float(sd.max_life)))
				sn.position += Vector3(sd.vel) * delta
				var sc := lerpf(0.65, 2.15, p) * (1.0 - p * 0.35)
				sn.scale = Vector3.ONE * maxf(0.1, sc)
	for kd in _skid_pool:
		if float(kd.life) > 0.0:
			kd.life = float(kd.life) - delta
			var kn: MeshInstance3D = kd.node
			if not is_instance_valid(kn):
				continue
			if float(kd.life) <= 0.0 or kn.position.z > player_z + 24.0:
				kd.life = 0.0
				kn.visible = false

func trigger_power_booster() -> void:
	if not is_running or is_paused or is_finished or countdown_active or _post_go_boost_lock > 0.0:
		return
	if nitro_fuel >= 18.0 and boost_timer <= 0.1:
		boost_timer = 10.0 # 3X speed for 10 seconds with fast gas drain
		AudioManager.play_nitro_whoosh()
		AudioManager.play_sfx("jet_ignition", -3.0)
		emit_signal("toast_message", "3X POWER BOOSTER ENGAGED!", Color(0.25, 0.88, 1.0))

func trigger_horn() -> void:
	if not is_running or is_finished or is_paused:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_horn_ms < 220:
		return
	_last_horn_ms = now_ms
	AudioManager.play_player_horn()
	# Nearby civilian traffic reacts to horn!
	for tc in traffic_cars:
		var dz := player_z - float(tc.z)
		if dz > -8.0 and dz < 42.0 and absf(float(tc.lane_x) - player_lane_x) < 4.5:
			var push_dir := 1.0 if float(tc.lane_x) >= player_lane_x else -1.0
			tc.lane_x = clampf(float(tc.lane_x) + push_dir * 0.9, -8.2, 8.2)

func trigger_fire_action() -> void:
	if not is_running or is_paused or is_finished or countdown_active:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_fire_ms < 120:
		return
	_last_fire_ms = now_ms
	if active_weapon.is_empty():
		AudioManager.play_sfx("ui_click", -2.0, 0.72)
		emit_signal("toast_message", "NO WEAPON — DRIVE OVER ROAD CRATES!", Color(1.0, 0.78, 0.18))
		return
	if weapon_cd > 0.0:
		return
	weapon_cd = 0.45
	_execute_weapon(_mech())

func _fire_rocket() -> void:
	if player_car == null or not is_instance_valid(player_car) or track_root == null:
		return
	if projectiles.size() >= MAX_PROJECTILES:
		var oldest = projectiles.pop_front()
		if oldest != null and is_instance_valid(oldest.node):
			oldest.node.queue_free()
	AudioManager.play_sfx("rocket_launch", -2.0)
	var start_pos := player_car.global_position + Vector3(0, 1.35, -2.5)
	var target_node: Node3D = locked_target_node
	var dir := Vector3(0, 0, -1)
	if target_node != null and is_instance_valid(target_node):
		dir = (target_node.global_position + Vector3(0, 1.0, 0) - start_pos).normalized()

	var rkt := Node3D.new()
	rkt.position = start_pos
	var body := MeshInstance3D.new()
	body.mesh = _shared_rkt_mesh
	body.rotation_degrees = Vector3(90, 0, 0)
	body.material_override = _shared_rkt_mat
	rkt.add_child(body)

	# Lightweight zero-leak glowing smoke plume (no mid-race CPUParticles3D driver stall!)
	for ti in range(3):
		var puff := MeshInstance3D.new()
		puff.mesh = _shared_trail_mesh
		puff.material_override = _shared_trail_mat
		puff.position = Vector3(0, 0, 0.9 + float(ti) * 0.75)
		puff.scale = Vector3.ONE * (0.75 + float(ti) * 0.35)
		rkt.add_child(puff)

	track_root.add_child(rkt)
	projectiles.append({
		"node": rkt,
		"pos": start_pos,
		"vel": dir * (player_speed + 115.0),
		"target": target_node,
		"is_bomb": false,
		"life": 3.2
	})

func _do_hyper_jump_to_second() -> void:
	# Sort rivals ahead of player and catapult directly to 2nd place if below 2nd!
	var zs: Array = []
	for r in rivals:
		zs.append(float(r.z))
	zs.sort() # most negative z is 1st place
	if zs.size() >= 2 and player_z > zs[1]:
		player_z = zs[1] - 6.0
		player_y = 4.5
		AudioManager.play_sfx("jet_ignition", -2.0)
		emit_signal("toast_message", "HYPER JUMP -> 2ND PLACE!", Color(1.0, 0.85, 0.15))
	else:
		player_z -= 85.0
		player_y = 4.0
		emit_signal("toast_message", "HYPER JUMP BOOST!", Color(1.0, 0.85, 0.15))

func _do_speed_drain() -> void:
	AudioManager.play_sfx("explosion", -6.0, 1.4)
	for r in rivals:
		if absf(float(r.z) - player_z) < 160.0:
			r.slowed_t = 6.0
	for p in police_cars:
		if absf(float(p.z) - player_z) < 160.0:
			p.ko_t = 3.5
	emit_signal("toast_message", "SPEED DRAIN SHOCKWAVE! RIVALS SLOWED!", Color(0.15, 0.9, 1.0))

func _do_net_trap() -> void:
	AudioManager.play_sfx("weapon_pickup", -3.0, 0.7)
	var best = null
	var best_d := 140.0
	for r in rivals:
		var d := player_z - float(r.z)
		if d > 0.0 and d < best_d:
			best_d = d
			best = r
	if best != null:
		best.netted_t = 6.5
		var cage = best.node.get_node_or_null("Visual/NetCage")
		if cage:
			cage.visible = true
		emit_signal("toast_message", "NET TRAP LOCKED ON " + str(best.name) + "!", Color(0.95, 0.35, 0.9))

func _spawn_drift_puff(pos: Vector3, is_dust: bool) -> void:
	if track_root == null or not is_instance_valid(track_root) or explosions.size() >= MAX_EXPLOSIONS:
		return
	var puff := MeshInstance3D.new()
	puff.mesh = _shared_trail_mesh
	puff.material_override = _shared_trail_mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.position = pos + Vector3(randf_range(-0.65, 0.65), 0.0, randf_range(-0.2, 0.3))
	var sc := 0.85 if is_dust else 0.65
	puff.scale = Vector3.ONE * sc
	track_root.add_child(puff)
	explosions.append({"node": puff, "life": 0.34, "base_scale": sc})

func _spawn_explosion(pos: Vector3, scale_val: float = 1.0) -> void:
	if track_root == null or not is_instance_valid(track_root):
		return
	if explosions.size() >= MAX_EXPLOSIONS:
		var oldest = explosions.pop_front()
		if oldest != null and is_instance_valid(oldest.node):
			oldest.node.queue_free()
	AudioManager.play_explosion(scale_val)
	camera_shake = maxf(camera_shake, 0.65)
	var exp_node := Node3D.new()
	exp_node.position = pos
	exp_node.scale = Vector3.ONE * scale_val

	var core := MeshInstance3D.new()
	core.mesh = _shared_exp_sphere
	core.material_override = _shared_exp_mat
	exp_node.add_child(core)

	var ring := MeshInstance3D.new()
	ring.mesh = _shared_exp_ring
	ring.material_override = _shared_exp_mat
	exp_node.add_child(ring)

	track_root.add_child(exp_node)
	explosions.append({"node": exp_node, "life": 0.72, "base_scale": scale_val})

func _process(delta: float) -> void:
	if not is_running or is_paused:
		return

	_flash_t += delta
	if is_finished:
		_update_projectiles_and_explosions(delta)
		_update_finish_camera(delta)
		return

	if countdown_active:
		_step_countdown(delta)
		_update_player_transform(delta)
		_update_rivals_grid_positions()
		# Slight dramatic grid pan so player sees all 9 sleek rival supercars lined up ahead!
		AudioManager.update_engine_rpm(0.10 + absf(sin(countdown_t * 5.0)) * 0.08, 0.0, 0.0, true)
		if camera != null and player_car != null:
			camera.global_position = camera.global_position.lerp(Vector3(0.0, 3.85, 5.2), clampf(delta * 8.0, 0.0, 1.0))
			camera.look_at(Vector3(0.0, 1.4, -26.0), Vector3.UP)
		emit_signal("hud_updated", {
			"kmh": 0, "pos": _compute_player_position(), "total": rivals.size() + 1,
			"level": int(level_cfg.level), "biome": str(level_cfg.biome.name),
			"hp": player_hp, "nitro": nitro_fuel, "boosting": false,
			"progress": 0.0, "weapon": active_weapon, "weapon_timer": 0.0, "target_name": "", "player_z": player_z, "player_lane": player_lane_x, "player_yaw": 0.0, "minimap_rivals": _get_minimap_rivals(), "minimap_police": _get_minimap_police(), "minimap_traffic": _get_minimap_traffic()
		})
		return

	if _go_banner_t > 0.0:
		_go_banner_t -= delta
		if _go_banner_t <= 0.0:
			emit_signal("countdown_updated", "", Color.WHITE, false)

	race_time += delta
	if weapon_cd > 0.0:
		weapon_cd = maxf(0.0, weapon_cd - delta)
	if weapon_timer > 0.0:
		weapon_timer -= delta
		if weapon_timer <= 0.0:
			_clear_active_weapon()

	# Combine keyboard + virtual joystick input
	prev_player_z = player_z
	var steer := clampf(joy_input.x + touch_steer_dir, -1.0, 1.0)
	var throttle := -joy_input.y # up on joystick = positive throttle
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		throttle = 1.0
	elif Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		throttle = -0.8
	if Input.is_key_pressed(KEY_H):
		trigger_horn()
	steer = clampf(steer, -1.0, 1.0)

	# Auto-Align weapon steers smoothly around hurdles & centers on curves
	var is_auto_align: bool = (not active_weapon.is_empty() and _mech() == "auto_align")
	if is_auto_align:
		var target_lane := 0.0
		for h in hurdles:
			var dz := player_z - float(h.z)
			if dz > 0.0 and dz < 48.0 and absf(float(h.lane_x) - player_lane_x) < 3.6:
				target_lane = -5.5 if float(h.lane_x) >= 0.0 else 5.5
				break
		for tc in traffic_cars:
			var tdz := player_z - float(tc.z)
			if tdz > 0.0 and tdz < 55.0 and absf(float(tc.lane_x) - player_lane_x) < 3.4:
				target_lane = -6.0 if float(tc.lane_x) >= 0.0 else 6.0
				break
		steer = clampf((target_lane - player_lane_x) * 0.45, -1.0, 1.0)

	# Speed & 3X Power Booster (fast gas drain over 10s)
	if _post_go_boost_lock > 0.0:
		_post_go_boost_lock = maxf(0.0, _post_go_boost_lock - delta)
		boost_pressed = false
		boost_timer = 0.0
	var boost_mult := 1.0
	if boost_pressed and nitro_fuel >= 10.0 and boost_timer <= 0.1 and _post_go_boost_lock <= 0.0:
		boost_timer = 10.0
	var boosting_now := (boost_timer > 0.0 and nitro_fuel > 0.0)
	if boosting_now and not _was_boosting:
		AudioManager.play_nitro_whoosh()
	_was_boosting = boosting_now
	if boosting_now:
		boost_timer = maxf(0.0, boost_timer - delta)
		nitro_fuel = maxf(0.0, nitro_fuel - delta * 10.0) # 100% -> 0% in 10s
		boost_mult = 2.15 # Dramatic visual & gameplay surge (~3X feel in KM/H HUD!)
	else:
		boost_timer = 0.0
		nitro_fuel = minf(100.0, nitro_fuel + delta * 5.5)

	# v10.7.0 True Full-Stop Braking (0 KM/H) + High-Speed Drift / Powerslide Physics
	var kmh_now_phys := player_speed * (3.9 if boost_timer > 0.0 else 2.85)
	var brake_cmd := (throttle < -0.15) or touch_brake_held
	var drift_btn_held := drift_pressed or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SPACE)
	var brake_steer_drift := brake_cmd and absf(steer) > 0.35 and kmh_now_phys >= 85.0
	var btn_drift := drift_btn_held and absf(steer) > 0.15 and kmh_now_phys >= 75.0
	var straight_handbrake := drift_btn_held and absf(steer) <= 0.15

	is_drifting = (btn_drift or brake_steer_drift) and player_y < 0.35
	is_braking = brake_cmd and (not is_drifting)
	current_steer = steer

	var target_spd := max_base_speed * boost_mult
	if is_braking:
		# Full progressive braking all the way to exact 0.0 KM/H (zero auto-cruise floor!)
		boost_timer = 0.0
		var brake_decel := 44.0
		player_speed = maxf(0.0, player_speed - brake_decel * delta)
		if player_speed < 0.05:
			player_speed = 0.0
	elif is_drifting:
		# Controlled high-speed powerslide: keeps ~84% speed & recharges 3X booster (+4%/s)
		var drift_target := maxf(24.0, target_spd * 0.84)
		player_speed = lerpf(player_speed, drift_target, clampf(delta * 1.45, 0.0, 1.0))
		nitro_fuel = minf(100.0, nitro_fuel + delta * 4.0)
	elif straight_handbrake:
		# Handbrake scrub when holding DRIFT straight
		player_speed = maxf(0.0, player_speed - 26.0 * delta)
	else:
		var accel_rate := 2.6 if boost_timer > 0.0 else (0.85 if race_time < 3.5 else 1.35)
		player_speed = lerpf(player_speed, target_spd, clampf(delta * accel_rate, 0.0, 1.0))

	if is_drifting:
		var target_drift_ang := -steer * 0.42
		drift_angle = lerpf(drift_angle, target_drift_ang, clampf(delta * 7.5, 0.0, 1.0))
		drift_intensity = lerpf(drift_intensity, clampf(absf(steer) * 1.15, 0.48, 1.0), clampf(delta * 8.0, 0.0, 1.0))
	else:
		drift_angle = lerpf(drift_angle, 0.0, clampf(delta * 9.0, 0.0, 1.0))
		drift_intensity = lerpf(drift_intensity, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	player_z -= player_speed * delta
	var steer_spd := 24.0 * GameData.get_steer_multiplier() * (1.38 if is_drifting else 1.0)
	if player_speed < 0.5:
		steer_spd = 0.0
	elif player_speed < 8.0:
		steer_spd *= clampf(player_speed / 8.0, 0.15, 1.0)
	var curv := WorldBuilder.get_road_curvature(player_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var drift_push := 0.0 if (is_auto_align or player_speed < 1.0) else clampf(-curv * player_speed * 0.24, -8.5, 8.5)
	player_lane_x = clampf(player_lane_x + (steer * steer_spd + drift_push) * delta, -9.4, 9.4)
	_last_steer_audio = steer
	_last_throttle_audio = -1.0 if is_braking else throttle
	_last_drift_audio = drift_push
	_car_side_rubbing = false

	# Sky Wings vertical flight altitude
	var is_flying: bool = (not active_weapon.is_empty() and _is_flying_now())
	var target_y := 3.8 if is_flying else (2.4 if _mech() == "lowg" else 0.0)
	player_y = lerpf(player_y, target_y, delta * 4.5)

	if barrel_roll_timer > 0.0:
		barrel_roll_timer = maxf(0.0, barrel_roll_timer - delta)

	_update_player_transform(delta)
	var _hb_s := int(race_time) / 10
	if _hb_s > _last_hb_sec:
		_last_hb_sec = _hb_s
		GameData.log_session_breadcrumb("RACE_L%d_%dS" % [GameData.current_level, _hb_s * 10])
	_update_rivals(delta)
	_update_civilian_traffic(delta)
	_update_police(delta)
	_update_helicopter(delta)
	_update_pickups_and_hurdles(delta)
	_update_projectiles_and_explosions(delta)
	if is_finished:
		return # v9.4.0: helicopter bomb burst ended the race
	_update_dropped_traps(delta)
	_update_targeting()
	_update_audio_loops(delta)

	# v9.4.0 MANDATORY CAR TIER RULE (Levels 11-100, new tier every 5 levels):
	# Any car below the level's required tier CANNOT win even when fully upgraded — it overheats & BURSTS mid-race!
	var race_progress := clampf(-player_z / float(level_cfg.track_length), 0.0, 1.0)
	if is_starter_on_pro_level and not starter_burst_done:
		if (race_time >= 17.0 or race_progress >= 0.25):
			if not starter_burst_warned:
				starter_burst_warned = true
				var _rq := GameData.get_required_car_index_for_level(int(level_cfg.level))
				emit_signal("toast_message", "ENGINE OVERHEATING! Level %d requires Car %d (%s) or higher! UPDATE YOUR CAR MODEL!" % [int(level_cfg.level), _rq + 1, str(GameData.CAR_CATALOG[_rq].name)], Color(1.0, 0.22, 0.08))
				AudioManager.play_sfx("fire_burn", -1.5)
			player_hp = maxf(18.0, player_hp - delta * 18.0)
			camera_shake = maxf(camera_shake, 0.35)
		if race_time >= 22.0 or race_progress >= 0.35:
			_trigger_starter_car_burst()
			return

	# Check Finish Line
	if player_z <= -float(level_cfg.track_length):
		_on_finish_crossed()
		return

	# Emit HUD state
	var pos_rank := _compute_player_position()
	var kmh := int(round(player_speed * (3.9 if boost_timer > 0.0 else 2.85)))
	emit_signal("hud_updated", {
		"kmh": kmh,
		"pos": pos_rank,
		"total": rivals.size() + 1,
		"progress": clampf(-player_z / float(level_cfg.track_length), 0.0, 1.0),
		"hp": player_hp,
		"nitro": nitro_fuel,
		"boosting": boost_timer > 0.0,
		"weapon": active_weapon,
		"weapon_timer": weapon_timer,
		"target_name": locked_target_name,
		"level": int(level_cfg.level),
		"biome": str(level_cfg.biome.name),
		"busted": busted_meter,
		"boss": boss_level,
		"drifting": is_drifting,
		"drift_intensity": drift_intensity,
		"braking": is_braking,
		"steer": current_steer,
		"rpm": _virtual_rpm,
		"gear": (0 if player_speed < 0.5 else _current_gear),
		"cam_mode": camera_mode
	})

func _update_player_transform(delta: float) -> void:
	if player_car == null:
		return
	var rx := WorldBuilder.get_road_x(player_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var rx_ahead := WorldBuilder.get_road_x(player_z - 12.0, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var road_yaw := atan2(rx - rx_ahead, 12.0)

	# v10.1.0: Dynamic suspension micro-bounce + curb rumble + steering body roll & accel pitch!
	var spd_ratio := clampf(player_speed / maxf(1.0, max_base_speed), 0.0, 1.5)
	var on_curb := absf(player_lane_x) > 8.6
	var cur_steer := current_steer
	var susp_amp := (0.042 if on_curb else 0.014) * minf(1.0, spd_ratio)
	var susp_bounce := sin(_flash_t * (38.0 if on_curb else 22.0)) * susp_amp
	player_car.position = Vector3(rx + player_lane_x, player_y + maxf(0.0, susp_bounce), player_z)
	var roll_gain := 0.118 if is_drifting else 0.075
	var roll := clampf(-cur_steer * roll_gain * minf(1.0, spd_ratio), -0.13, 0.13)
	if barrel_roll_timer > 0.0:
		roll = (1.0 - barrel_roll_timer / 0.85) * TAU
	var pitch := (-0.038 if (is_braking and player_speed > 2.0) else (0.025 if boost_timer > 0.0 else 0.008 * spd_ratio))
	player_car.rotation = Vector3(pitch, road_yaw + drift_angle, roll)

	if _brake_light_l != null and is_instance_valid(_brake_light_l):
		_brake_light_l.visible = is_braking and (not countdown_active)
	if _brake_light_r != null and is_instance_valid(_brake_light_r):
		_brake_light_r.visible = is_braking and (not countdown_active)

	CarBuilder.spin_wheels(player_car, player_speed * delta * 2.4)
	# v10.7.0 Pooled Drift Tire Smoke & Asphalt Skid Marks (zero per-frame allocations, zero OOM!)
	_update_drift_vfx_pools(delta)
	if not countdown_active and player_y < 0.35 and player_speed > 18.0 and (is_drifting or drift_intensity > 0.28):
		_drift_vfx_timer += delta
		if _drift_vfx_timer >= 0.022:
			_drift_vfx_timer = 0.0
			var rear_l := player_car.to_global(Vector3(-0.82, 0.06, 1.48))
			var rear_r := player_car.to_global(Vector3(0.82, 0.06, 1.48))
			_emit_drift_tire_vfx(rear_l, road_yaw + drift_angle)
			_emit_drift_tire_vfx(rear_r, road_yaw + drift_angle)
	elif not countdown_active and player_speed > 28.0 and (absf(cur_steer) > 0.55 or on_curb) and int(_flash_t * 14.0) != int((_flash_t - delta) * 14.0):
		_spawn_drift_puff(player_car.position + Vector3(0.0, 0.18, 2.05), on_curb)

	# v10.4.0/v10.7.0: Speed & Boost Driven Exhaust Flames — ZERO fire when stopped, on grid, coasting, or braking!
	_backfire_flame_t = maxf(0.0, _backfire_flame_t - delta)
	var flames := player_car.get_node_or_null("Visual/JetFlames")
	if flames:
		if countdown_active or player_speed < 8.0 or is_braking:
			flames.visible = false
			flames.scale = Vector3.ZERO
		elif boost_timer > 0.0 and player_speed > 15.0:
			flames.visible = true
			var s := clampf(0.95 + (player_speed / maxf(10.0, max_base_speed)) * 0.65 + sin(_flash_t * 42.0) * 0.22, 0.80, 1.95)
			flames.scale = Vector3(1.0, 1.0, s)
		elif _backfire_flame_t > 0.0 and player_speed > 52.0:
			flames.visible = true
			var bf := clampf((_backfire_flame_t / 0.14) * 0.82, 0.18, 0.85)
			flames.scale = Vector3(0.78, 0.78, bf)
		else:
			flames.visible = false
			flames.scale = Vector3.ZERO

	# Progressive damage visuals (smoke at <65% HP, fire at <45% HP)
	var smoke: Node3D = player_car.get_node_or_null("Visual/DamageSmoke")
	var fire: Node3D = player_car.get_node_or_null("Visual/DamageFire")
	if smoke:
		smoke.visible = (not countdown_active and player_hp < 68.0 and camera_mode < 2)
		if smoke.visible:
			smoke.scale = Vector3.ONE * (0.9 + sin(_flash_t * 14.0) * 0.16)
	if fire:
		fire.visible = (not countdown_active and player_hp < 45.0 and camera_mode < 2)
		if fire.visible:
			fire.scale = Vector3.ONE * (0.85 + absf(sin(_flash_t * 26.0)) * 0.35)

	# v10.7.0 4 Live In-Race Camera Angles (0=REAR CHASE, 1=WIDE REAR, 2=ROOF/HOOD, 3=DASHBOARD)
	if camera != null:
		var shake_v := Vector3.ZERO
		if camera_shake > 0.0:
			camera_shake = maxf(0.0, camera_shake - delta * 1.8)
			var shake_scale := 0.22 if camera_mode >= 2 else 0.55
			shake_v = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * camera_shake * shake_scale
		var fwd := Vector3(-sin(road_yaw), 0.0, -cos(road_yaw))
		var back := Vector3(sin(road_yaw), 0.0, cos(road_yaw))
		var target_pos := player_car.global_position + back * 8.2 + Vector3(0.0, 3.15 + player_y * 0.35, 0.0)
		var look_pos := player_car.global_position + fwd * 14.0 + Vector3(0.0, 1.35, 0.0)
		var follow_rate := 10.0
		var target_fov := clampf(62.0 + spd_ratio * 12.0, 62.0, 74.0)
		if boost_timer > 0.0:
			target_fov = 76.0
		match camera_mode:
			1:
				# WIDE REAR: sweeping cinematic highway & police/traffic visibility
				target_pos = player_car.global_position + back * 11.4 + Vector3(0.0, 4.50 + player_y * 0.35, 0.0)
				look_pos = player_car.global_position + fwd * 18.0 + Vector3(0.0, 1.20, 0.0)
				follow_rate = 9.5
				target_fov = clampf(69.0 + spd_ratio * 11.0, 69.0, 81.0)
				if boost_timer > 0.0:
					target_fov = 83.0
			2:
				# ROOF / HOOD: mounted above windshield looking cleanly forward over glossy supercar hood
				target_pos = player_car.to_global(Vector3(0.0, 1.30, -0.14))
				look_pos = player_car.global_position + fwd * 28.0 + Vector3(0.0, 0.82, 0.0)
				follow_rate = 24.0
				target_fov = clampf(68.0 + spd_ratio * 10.0, 68.0, 78.0)
				if boost_timer > 0.0:
					target_fov = 82.0
			3:
				# DASHBOARD: immersive driver cockpit eye-level forward view (paired with CockpitDashOverlay)
				target_pos = player_car.to_global(Vector3(0.0, 1.22, -0.78))
				look_pos = player_car.global_position + fwd * 36.0 + Vector3(0.0, 1.02, 0.0)
				follow_rate = 28.0
				target_fov = clampf(66.0 + spd_ratio * 10.0, 66.0, 76.0)
				if boost_timer > 0.0:
					target_fov = 80.0
		camera.global_position = camera.global_position.lerp(target_pos + shake_v, clampf(delta * follow_rate, 0.0, 1.0))
		camera.look_at(look_pos, Vector3.UP)
		camera.fov = lerpf(camera.fov, target_fov, delta * 5.0)

func _update_rivals(delta: float) -> void:
	var is_ghost: bool = (not active_weapon.is_empty() and _is_ghost_now())
	var is_flying: bool = (not active_weapon.is_empty() and _is_flying_now())
	for r in rivals:
		var spd := float(r.speed)
		if float(r.ko_t) > 0.0:
			r.ko_t -= delta
			spd *= 0.2
		elif float(r.netted_t) > 0.0:
			r.netted_t -= delta
			spd *= 0.35
			if float(r.netted_t) <= 0.0:
				var cage = r.node.get_node_or_null("Visual/NetCage")
				if cage:
					cage.visible = false
		elif float(r.slowed_t) > 0.0:
			r.slowed_t -= delta
			spd *= 0.45
		if float(r.get("acid_t", 0.0)) > 0.0:
			r["acid_t"] = float(r.acid_t) - delta
			spd *= 0.62

		# Gentle rubber-banding for exciting close races
		var dz_to_p := float(r.z) - player_z
		if boss_level:
			# v10.5.0 Levels 95-100 EXTREME BOSS RIVALS: relentless overtaking & tight pack pressure
			if dz_to_p > 55.0:
				spd *= 1.28
			elif dz_to_p < -180.0:
				spd *= 0.97
		else:
			if dz_to_p > 120.0:
				spd *= 1.18
			elif dz_to_p < -220.0:
				spd *= 0.88

		var r_accel := (1.25 if race_time < 3.5 else 2.15) if boss_level else (0.82 if race_time < 3.5 else 1.45)
		r.cur_speed = lerpf(float(r.get("cur_speed", 0.0)), spd, clampf(delta * r_accel, 0.0, 1.0))
		r.z -= float(r.cur_speed) * delta
		var rx := WorldBuilder.get_road_x(float(r.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		var ryaw := WorldBuilder.get_road_heading(float(r.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		r.node.position = Vector3(rx + float(r.lane_x), 0.0, float(r.z))
		r.node.rotation = Vector3(0.0, ryaw, 0.0)
		CarBuilder.spin_wheels(r.node, spd * delta * 2.2)

		# High-speed Near-Miss Doppler Whoosh when passing rival closely!
		var kmh_now := player_speed * (3.9 if boost_timer > 0.0 else 2.85)
		if kmh_now > 140.0 and prev_player_z > float(r.z) and player_z <= float(r.z):
			var lat_d := float(r.lane_x) - player_lane_x
			if absf(lat_d) >= 2.0 and absf(lat_d) <= 4.8:
				var now_nm := Time.get_ticks_msec()
				if now_nm - _last_near_miss_ms > 420:
					_last_near_miss_ms = now_nm
					AudioManager.play_near_miss(1.0 if lat_d > 0.0 else -1.0, kmh_now)

		# Side-by-side car rubbing scrape detection
		if not is_ghost and not is_flying and absf(float(r.z) - player_z) < 4.8 and absf(float(r.lane_x) - player_lane_x) < 2.65:
			_car_side_rubbing = true

		# Collision with player
		if not is_ghost and not is_flying:
			if absf(float(r.z) - player_z) < 4.2 and absf(float(r.lane_x) - player_lane_x) < 2.0:
				if _mech() == "ram":
					_push_side(r, 6.0)
					r.slowed_t = 3.0
					AudioManager.play_collision(maxf(35.0, player_speed))
					continue
				_apply_player_damage(8.0, false, maxf(18.0, absf(player_speed - spd) * 1.45 + 16.0))
				player_lane_x += (2.4 if player_lane_x >= float(r.lane_x) else -2.4)

func _update_police(delta: float) -> void:
	var red_on := (int(_flash_t * 8.0) % 2 == 0)
	var is_ghost: bool = (not active_weapon.is_empty() and _is_ghost_now())
	var is_flying: bool = (not active_weapon.is_empty() and _is_flying_now())

	var _pi := -1
	var best_pol_dist := 999.0
	for p in police_cars:
		_pi += 1
		var pc: Node3D = p.node
		var rl = pc.get_node_or_null("Visual/PoliceLightbar/RedLamp")
		var bl = pc.get_node_or_null("Visual/PoliceLightbar/BlueLamp")
		if rl and bl:
			rl.visible = red_on
			bl.visible = not red_on

		if float(p.ko_t) > 0.0:
			p.ko_t -= delta
			continue

		# Chase player aggressively
		var desired_z := player_z - 12.0
		var spd := float(p.speed)
		if boss_level:
			# v9.4.0 boss: pursuit speed matches/exceeds the player's cruise so police catch up, flank & box in
			var slot_z: float = player_z + float([2.0, 2.0, -5.0, 7.0, -1.0][_pi % 5])
			if float(p.z) > slot_z + 2.5:
				spd = maxf(spd, maxf(max_base_speed * 1.22, player_speed * 1.16))
			elif float(p.z) < slot_z - 5.5:
				spd = minf(spd, player_speed * 0.95)
			else:
				spd = maxf(player_speed, max_base_speed * 1.05)
		elif float(p.z) > desired_z + 20.0:
			spd *= 1.25
		elif float(p.z) < desired_z - 40.0:
			spd *= 0.85
		p.z -= spd * delta
		if boss_level:
			var flank: float = float([3.1, -3.1, 0.0, 5.6, -5.6][_pi % 5])
			var tgt_lane := player_lane_x + (flank if absf(float(p.z) - player_z) < 22.0 else 0.0)
			p.lane_x = lerpf(float(p.lane_x), clampf(tgt_lane, -8.8, 8.8), delta * 2.65)
		else:
			p.lane_x = lerpf(float(p.lane_x), player_lane_x, delta * 1.35)
		var rx := WorldBuilder.get_road_x(float(p.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		var pyaw := WorldBuilder.get_road_heading(float(p.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		pc.position = Vector3(rx + float(p.lane_x), 0.0, float(p.z))
		pc.rotation = Vector3(0.0, pyaw, 0.0)
		CarBuilder.spin_wheels(pc, spd * delta * 2.2)

		var p_dz := float(p.z) - player_z
		var p_dx := float(p.lane_x) - player_lane_x
		best_pol_dist = minf(best_pol_dist, sqrt(p_dz * p_dz + p_dx * p_dx))
		if not is_ghost and not is_flying and absf(p_dz) < 4.8 and absf(p_dx) < 2.7:
			_car_side_rubbing = true

		if not is_ghost and not is_flying:
			if absf(p_dz) < 4.2 and absf(p_dx) < 2.1:
				_apply_player_damage(12.0, false, maxf(40.0, player_speed * 0.95))
				if boss_level:
					# Boss rams slow the player hard and keep the interceptor alongside (boxing in)
					player_speed *= 0.70
					_boss_ram_hits += 1
					p.z += 5.0
				else:
					p.z += 16.0
			elif boss_level and absf(float(p.z) - player_z) < 12.0 and absf(float(p.lane_x) - player_lane_x) < 5.5:
				# Aggressive side pressure while flanking close (brutal on L95-100)
				player_speed = maxf(16.0, player_speed - delta * 13.5)

	# v10.2.0 Doppler Police Siren & Radio Dispatch state machine
	if police_cars.size() > 0 and best_pol_dist < 900.0:
		if _prev_nearest_police_dist < 900.0 and delta > 0.0001:
			_police_closing_vel = lerpf(_police_closing_vel, (_prev_nearest_police_dist - best_pol_dist) / delta, clampf(delta * 6.0, 0.0, 1.0))
		_prev_nearest_police_dist = best_pol_dist
		_nearest_police_dist = best_pol_dist
		if _police_chase_state == 0 and best_pol_dist < 68.0:
			_police_chase_state = 1
			AudioManager.play_police_radio("start")
		elif _police_chase_state == 1 and (best_pol_dist < 18.0 or busted_meter > 22.0):
			_police_chase_state = 2
			AudioManager.play_police_radio("escalate")
		elif _police_chase_state >= 1 and best_pol_dist > 105.0:
			_police_chase_state = 0
			AudioManager.play_police_radio("escape")
	else:
		_nearest_police_dist = 999.0
		_police_closing_vel = 0.0

	if boss_level and not is_finished:
		_update_boss_busted(delta)

func _update_helicopter(delta: float) -> void:
	if police_heli == null or not is_instance_valid(police_heli):
		return
	var mr := police_heli.get_node_or_null("MainRotor")
	var tr := police_heli.get_node_or_null("TailRotor")
	if mr:
		mr.rotate_y(delta * 26.0)
	if tr:
		tr.rotate_x(delta * 32.0)

	var target_z := player_z - 38.0
	var rx := WorldBuilder.get_road_x(target_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var hover_x := rx + sin(_flash_t * 1.4) * 6.5
	if boss_level:
		# v9.4.0 boss: track tightly above the player's current & predicted lane
		target_z = player_z - 30.0
		rx = WorldBuilder.get_road_x(target_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		hover_x = rx + player_lane_x
	police_heli.position = police_heli.position.lerp(Vector3(hover_x, 14.5 + sin(_flash_t * 2.2) * 0.8, target_z), delta * (5.0 if boss_level else 3.0))

	# Drop bombs onto the road ahead of player
	heli_bomb_cd -= delta
	if heli_bomb_cd <= 0.0 and boss_level:
		var lvl_b := int(level_cfg.level)
		heli_bomb_cd = randf_range(0.78, 1.10) if lvl_b >= 98 else randf_range(0.98, 1.35)
		AudioManager.play_sfx("bomb_whistle", -4.0)
		_drop_boss_heli_bomb(0.0, 0.0)
		_drop_boss_heli_bomb(3.5 if player_lane_x <= 0.0 else -3.5, 5.5)
		if lvl_b >= 98:
			# v10.5.0 L98-100: 3-bomb lethal staggered carpet barrage across highway lanes!
			_drop_boss_heli_bomb(-3.8 if player_lane_x <= 0.0 else 3.8, 10.5)
		return
	if heli_bomb_cd <= 0.0:
		heli_bomb_cd = 3.8
		AudioManager.play_sfx("bomb_whistle", -5.0)
		var bomb := MeshInstance3D.new()
		bomb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.mesh = _shared_bomb_mesh
		bomb.material_override = _shared_bomb_mat
		bomb.position = police_heli.position - Vector3(0, 1.5, 0)
		track_root.add_child(bomb)
		projectiles.append({
			"node": bomb,
			"pos": bomb.position,
			"vel": Vector3(0, -14.0, 0),
			"target": null,
			"is_bomb": true,
			"life": 3.0
		})

func _update_pickups_and_hurdles(delta: float) -> void:
	var is_ghost: bool = (not active_weapon.is_empty() and _is_ghost_now())
	var is_flying: bool = (not active_weapon.is_empty() and _is_flying_now())

	var z_min := minf(prev_player_z, player_z) - 4.0
	var z_max := maxf(prev_player_z, player_z) + 4.0

	for pk in pickups:
		if pk.collected:
			continue
		if pk.node.get_child_count() > 0:
			pk.node.get_child(0).rotate_y(delta * 1.8)
		var pk_z: float = float(pk.z)
		if pk_z >= z_min and pk_z <= z_max and absf(float(pk.lane_x) - player_lane_x) <= 4.2:
			pk.collected = true
			pk.node.visible = false
			_equip_weapon(pk.weapon)

	for h in hurdles:
		if is_ghost or is_flying:
			continue
		var hz: float = float(h.z)
		if hz >= z_min + 0.6 and hz <= z_max - 0.6 and absf(float(h.lane_x) - player_lane_x) < 2.6:
			# INDESTRUCTIBLE HURDLE: does NOT break! Deals heavy damage + 360 barrel roll flip!
			_apply_player_damage(20.0, true)
			player_speed *= 0.55
			player_z -= 5.5

func _equip_weapon(w: Dictionary) -> void:
	_clear_active_weapon()
	active_weapon = w
	weapon_timer = 20.0
	weapon_cd = 0.0
	AudioManager.play_sfx("weapon_pickup", 0.0)
	var spec: String = str(w.get("specialty", ""))
	emit_signal("toast_message", "%s — %s" % [str(w.name).to_upper(), spec], w.color)

	var roof = player_car.get_node_or_null("Visual/RoofLauncher")
	var wings = player_car.get_node_or_null("Visual/SkyWings")
	var eff: String = str(w.get("mechanic", w.effect))
	if roof:
		roof.visible = (eff == "rocket")
	if wings:
		wings.visible = (eff == "wings")
	var show_aura := (eff != "rocket" and eff != "wings" and eff != "invisible")
	CarBuilder.set_energy_aura(player_car, show_aura, w.get("color", Color(0.2, 0.9, 1.0)))

	if eff == "invisible" or eff == "stasis":
		CarBuilder.set_car_ghost_mode(player_car, true)
	elif eff == "wings":
		player_y = maxf(player_y, 1.4)
	# IMMEDIATELY APPLY THE WEAPON'S UNIQUE EFFECT ON PICKUP
	_execute_weapon(eff)

func _clear_active_weapon() -> void:
	if player_car != null and is_instance_valid(player_car):
		var roof = player_car.get_node_or_null("Visual/RoofLauncher")
		var wings = player_car.get_node_or_null("Visual/SkyWings")
		if roof:
			roof.visible = false
		if wings:
			wings.visible = false
		CarBuilder.set_car_ghost_mode(player_car, false)
		CarBuilder.set_energy_aura(player_car, false)
	active_weapon = {}
	weapon_timer = 0.0

func _apply_player_damage(amount: float, barrel_roll: bool, impact_speed: float = -1.0) -> void:
	var m := _mech()
	if m == "stasis":
		return
	if shield_hits > 0:
		shield_hits -= 1
		emit_signal("toast_message", "TITANIUM SHIELD ABSORBED HIT! (%d LEFT)" % shield_hits, Color(0.8, 0.85, 0.95))
		return
	if m == "mirror":
		for p in _police_within(30.0):
			p.ko_t = 4.0
		for r in _cars_within(14.0):
			r.ko_t = 3.0
		emit_signal("toast_message", "MIRROR REFLECTOR BOUNCED THE ATTACK BACK!", Color(0.9, 0.92, 1.0))
		return
	player_hp = maxf(10.0, player_hp - amount)
	var st := GameData.get_car_state(GameData.selected_car_id)
	st.damage = minf(100.0, float(st.damage) + amount * 0.85)
	var eff_impact := impact_speed if impact_speed >= 0.0 else (64.0 if barrel_roll else clampf(player_speed * 0.85, 16.0, 75.0))
	AudioManager.play_collision(eff_impact)
	camera_shake = 0.85
	if barrel_roll and barrel_roll_timer <= 0.0:
		barrel_roll_timer = 0.85
		emit_signal("toast_message", "HEAVY IMPACT! CAR DAMAGED — REPAIR IN GARAGE!", Color(1.0, 0.32, 0.15))

func _update_projectiles_and_explosions(delta: float) -> void:
	var keep_proj: Array = []
	for pr in projectiles:
		pr.life -= delta
		if pr.life <= 0.0 or not is_instance_valid(pr.node):
			if is_instance_valid(pr.node):
				pr.node.queue_free()
			var rg = pr.get("ring", null)
			if rg != null and is_instance_valid(rg):
				rg.queue_free()
			continue
		if pr.is_bomb:
			pr.pos += pr.vel * delta
			pr.node.position = pr.pos
			if bool(pr.get("boss_bomb", false)):
				var ring = pr.get("ring", null)
				if ring != null and is_instance_valid(ring):
					var pulse := 1.0 + sin(_flash_t * 11.0) * 0.10
					var rs := float(pr.get("blast", 6.8)) / 3.0
					ring.scale = Vector3(rs * pulse, 1.0, rs * pulse)
			if pr.pos.y <= 0.3:
				var is_boss_bomb := bool(pr.get("boss_bomb", false))
				_spawn_explosion(pr.pos, 1.9 if is_boss_bomb else 1.35)
				if is_boss_bomb:
					var ring2 = pr.get("ring", null)
					if ring2 != null and is_instance_valid(ring2):
						ring2.queue_free()
					var hd := 999.0
					if player_car != null and is_instance_valid(player_car):
						hd = Vector2(pr.pos.x - player_car.global_position.x, pr.pos.z - player_car.global_position.z).length()
					var prot := _is_ghost_now() or _mech() == "wings" or player_y > 2.2
					if hd <= float(pr.get("blast", 6.8)) and not prot and not is_finished:
						pr.node.queue_free()
						projectiles = keep_proj
						_trigger_heli_bomb_burst()
						return
				elif pr.pos.distance_to(player_car.global_position) < 6.0:
					_apply_player_damage(22.0, true)
				pr.node.queue_free()
				continue
		else:
			if pr.target != null and is_instance_valid(pr.target):
				var raw_t: Vector3 = pr.target.global_position + Vector3(0, 1.0, 0) - pr.pos
				var to_t: Vector3 = raw_t.normalized() if raw_t.length_squared() > 0.001 else Vector3(0, 0, -1)
				pr.vel = pr.vel.lerp(to_t * (player_speed + 125.0), delta * float(pr.get("homing", 6.0)))
			pr.pos += pr.vel * delta
			pr.node.position = pr.pos

			# Check hit on rivals, police, or helicopter
			var hit := false
			for r in rivals:
				if is_instance_valid(r.node) and pr.pos.distance_to(r.node.global_position + Vector3(0, 1.0, 0)) < 4.5:
					_spawn_explosion(r.node.global_position + Vector3(0, 1.2, 0), 1.4)
					r.ko_t = float(pr.get("ko", 4.5))
					if float(pr.get("aoe", 0.0)) > 0.0:
						for r2 in rivals:
							if r2 != r and absf(float(r2.z) - float(r.z)) < float(pr.aoe) and absf(float(r2.lane_x) - float(r.lane_x)) < float(pr.aoe):
								r2.ko_t = 3.5
					hit = true
					emit_signal("toast_message", "DIRECT HIT! " + str(r.name) + " BLASTED!", Color(1.0, 0.45, 0.1))
					if int(pr.get("bounces", 0)) > 0:
						var nxt: Node3D = null
						var nd := 1e9
						for r3 in rivals:
							if r3 != r and float(r3.ko_t) <= 0.0:
								var dd := absf(float(r3.z) - float(r.z))
								if dd < nd and dd < 120.0:
									nd = dd
									nxt = r3.node
						if nxt != null:
							pr.bounces = int(pr.bounces) - 1
							pr.target = nxt
							hit = false
					break
			if not hit:
				for tc in traffic_cars:
					if is_instance_valid(tc.node) and pr.pos.distance_to(tc.node.global_position + Vector3(0, 1.0, 0)) < 4.5:
						_spawn_explosion(tc.node.global_position + Vector3(0, 1.1, 0), 1.2)
						tc.z = player_z - randf_range(380.0, 560.0)
						hit = true
						emit_signal("toast_message", "TRAFFIC CLEARED!", Color(1.0, 0.65, 0.2))
						break
			if not hit:
				for p in police_cars:
					if is_instance_valid(p.node) and pr.pos.distance_to(p.node.global_position + Vector3(0, 1.0, 0)) < 4.8:
						_spawn_explosion(p.node.global_position + Vector3(0, 1.2, 0), 1.5)
						p.ko_t = 6.0
						hit = true
						emit_signal("toast_message", "POLICE INTERCEPTOR DESTROYED!", Color(0.2, 0.75, 1.0))
						break
			if not hit and police_heli != null and is_instance_valid(police_heli):
				if pr.pos.distance_to(police_heli.global_position) < 6.5:
					_spawn_explosion(police_heli.global_position, 2.2)
					heli_hp -= 65.0
					hit = true
					if heli_hp <= 0.0:
						police_heli.queue_free()
						police_heli = null
						emit_signal("toast_message", "POLICE HELICOPTER SHOT DOWN!", Color(1.0, 0.8, 0.1))
			if hit:
				pr.node.queue_free()
				continue
		keep_proj.append(pr)
	projectiles = keep_proj

	var keep_exp: Array = []
	for e in explosions:
		e.life -= delta
		if e.life <= 0.0 or not is_instance_valid(e.node):
			if is_instance_valid(e.node):
				e.node.queue_free()
		else:
			e.node.scale = Vector3.ONE * (1.0 + (0.85 - e.life) * 1.4)
			keep_exp.append(e)
	explosions = keep_exp

func _update_targeting() -> void:
	locked_target_node = null
	locked_target_name = ""
	var best_d := 155.0
	if police_heli != null and is_instance_valid(police_heli):
		locked_target_node = police_heli
		locked_target_name = "POLICE HELICOPTER [AIR]"
		best_d = 95.0
	for p in police_cars:
		if float(p.ko_t) > 0.0:
			continue
		var d := player_z - float(p.z)
		if d > 4.0 and d < best_d:
			best_d = d
			locked_target_node = p.node
			locked_target_name = "POLICE INTERCEPTOR"
	for r in rivals:
		if float(r.ko_t) > 0.0:
			continue
		var d := player_z - float(r.z)
		if d > 4.0 and d < best_d:
			best_d = d
			locked_target_node = r.node
			locked_target_name = str(r.name)

func _update_audio_loops(delta: float = 0.016) -> void:
	# 1. Virtual 6-speed gearbox & layered V10/V12 RPM blending
	var spd_ratio := clampf(player_speed / maxf(10.0, max_base_speed), 0.0, 1.85)
	var target_gear := clampi(int(floor(spd_ratio * 3.85)) + 1, 1, 6)
	if target_gear > _current_gear and player_speed > 16.0:
		_current_gear = target_gear
		AudioManager.play_gear_shift(true) # crisp turbo blow-off valve!
		if player_speed > 52.0:
			_backfire_flame_t = 0.14
	elif target_gear < _current_gear:
		_current_gear = target_gear
		AudioManager.play_gear_shift(false) # punchy exhaust backfire pop!
		if player_speed > 52.0:
			_backfire_flame_t = 0.14

	var gear_low := float(_current_gear - 1) / 3.85
	var gear_span := 1.0 / 3.85
	var gear_prog := clampf((spd_ratio - gear_low) / maxf(0.05, gear_span), 0.0, 1.0)
	var target_rpm := clampf(0.24 + gear_prog * 0.72 + (0.14 if boost_timer > 0.0 else 0.0), 0.12, 1.0)
	_virtual_rpm = lerpf(_virtual_rpm, target_rpm, clampf(delta * 10.0, 0.0, 1.0))
	AudioManager.update_engine_rpm(_virtual_rpm, _last_throttle_audio, spd_ratio, true)

	# 2. Drift / Asphalt Tire Screech vs. Off-Track Gravel/Grass Shoulder
	var is_airborne := player_y > 0.35
	var off_track := (absf(player_lane_x) > 8.2) and (not is_airborne) and player_speed > 14.0
	var slip_amt := clampf(absf(_last_steer_audio) * 0.75 + absf(_last_drift_audio) * 0.14 + (0.65 if is_braking else 0.0) + drift_intensity * 0.95, 0.0, 1.5)
	var screeching := (not off_track) and (not is_airborne) and player_speed > 24.0 and slip_amt > 0.52
	if screeching:
		var sc_db := lerpf(-15.0, -4.5, clampf((slip_amt - 0.52) * 1.15, 0.0, 1.0))
		var sc_pitch := clampf(0.86 + spd_ratio * 0.28 + slip_amt * 0.10, 0.85, 1.38)
		AudioManager.update_loop("tire_screech_loop", true, sc_db, sc_pitch)
	else:
		AudioManager.update_loop("tire_screech_loop", false)

	if off_track:
		var gr_db := lerpf(-13.0, -4.0, clampf(spd_ratio * 0.85, 0.0, 1.0))
		AudioManager.update_loop("offtrack_gravel_loop", true, gr_db, clampf(0.85 + spd_ratio * 0.35, 0.85, 1.45))
	else:
		AudioManager.update_loop("offtrack_gravel_loop", false)

	# 3. Continuous Metallic Guardrail / Car-to-Car Grinding Scrape
	var rail_rub := (absf(player_lane_x) >= 9.15) and (not is_airborne) and player_speed > 16.0
	var scraping := (rail_rub or _car_side_rubbing) and player_speed > 14.0
	AudioManager.update_loop("metal_scrape_loop", scraping, -5.5, clampf(0.88 + spd_ratio * 0.32, 0.85, 1.40))

	# 4. Nitro, Damage Fire, Doppler Police Siren, Helicopter Rotor & Dynamic Race Music Intensity
	AudioManager.update_loop("nitro_roar", boost_timer > 0.0, -4.5, 1.18)
	AudioManager.update_loop("fire_burn", player_hp < 45.0, -6.5, 1.0)
	AudioManager.update_police_siren(police_cars.size() > 0, _nearest_police_dist, _police_closing_vel)
	AudioManager.update_loop("heli_rotor", police_heli != null and is_instance_valid(police_heli), -9.0, 1.0)
	AudioManager.set_race_music_intensity(boost_timer > 0.0 or _police_chase_state >= 1)

func _compute_player_position() -> int:
	var pos := 1
	for r in rivals:
		if float(r.z) < player_z:
			pos += 1
	return pos

# ===================== v9.4.0 LEVELS 95-100 BOSS MECHANICS =====================
func _drop_boss_heli_bomb(lane_offset: float, extra_height: float) -> void:
	if track_root == null or police_heli == null:
		return
	var lvl_b := int(level_cfg.level)
	var blast := 8.8 if lvl_b >= 98 else 8.0
	var land_z := player_z - player_speed * (0.95 + extra_height / 14.0) - 4.0
	var rx := WorldBuilder.get_road_x(land_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var bomb := MeshInstance3D.new()
	bomb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bomb.mesh = _shared_bomb_mesh
	bomb.material_override = _shared_bomb_mat
	bomb.position = Vector3(rx + clampf(player_lane_x + lane_offset, -9.0, 9.0), police_heli.position.y - 1.5 + extra_height, land_z)
	track_root.add_child(bomb)
	var ring := MeshInstance3D.new()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.mesh = _shared_exp_ring # reuse pre-allocated shared torus
	ring.material_override = _shared_boss_ring_mat if _shared_boss_ring_mat != null else _shared_exp_mat
	ring.position = Vector3(bomb.position.x, 0.12, land_z)
	ring.scale = Vector3(blast / 3.0, 1.0, blast / 3.0)
	track_root.add_child(ring)
	projectiles.append({
		"node": bomb,
		"pos": bomb.position,
		"vel": Vector3(0, -14.0, 0),
		"target": null,
		"is_bomb": true,
		"life": 4.0,
		"boss_bomb": true,
		"ring": ring,
		"blast": blast
	})

func _update_boss_busted(delta: float) -> void:
	if busted_done:
		return
	var flanked := false
	var pinned := false
	var nearest := 9999.0
	for p in police_cars:
		if float(p.ko_t) > 0.0:
			continue
		var dz := absf(float(p.z) - player_z)
		var dx := absf(float(p.lane_x) - player_lane_x)
		nearest = minf(nearest, sqrt(dz * dz + dx * dx))
		if dz < 12.0 and dx < 5.5:
			flanked = true
			if dz < 6.5 and dx < 3.4:
				pinned = true
	var safe := _is_ghost_now() or _is_flying_now()
	if flanked and not safe:
		if pinned or player_speed < 50.0 or _boss_ram_hits >= 2:
			busted_meter += 52.0 * delta
		else:
			busted_meter += 26.0 * delta
	elif nearest > 18.0:
		busted_meter -= 8.0 * delta
		_boss_ram_hits = 0
	busted_meter = clampf(busted_meter, 0.0, 100.0)
	if busted_meter >= 100.0:
		_trigger_busted()

func _trigger_busted() -> void:
	busted_done = true
	is_finished = true
	finish_cam_timer = 0.0
	player_speed = 0.0
	camera_shake = 1.2
	AudioManager.stop_all_loops()
	AudioManager.play_sfx("police_siren", 0.0)
	AudioManager.play_sfx("brake_squeal", -1.0)
	if player_car != null:
		var smk: Node3D = player_car.get_node_or_null("Visual/DamageSmoke")
		if smk != null:
			smk.visible = true
	GameData.races += 1
	GameData.save_game()
	emit_signal("boss_race_lost", "busted", int(level_cfg.level))

func _trigger_heli_bomb_burst() -> void:
	heli_bomb_burst_done = true
	is_finished = true
	finish_cam_timer = 0.0
	player_hp = 0.0
	player_speed = 0.0
	camera_shake = 2.0
	AudioManager.stop_all_loops()
	AudioManager.play_sfx("explosion", 0.0)
	AudioManager.play_sfx("crash_metal", -1.0)
	if player_car != null:
		var pp := player_car.global_position
		_spawn_explosion(pp + Vector3(0.0, 1.0, 0.0), 2.6)
		_spawn_explosion(pp + Vector3(-1.3, 0.8, -1.2), 1.9)
		_spawn_explosion(pp + Vector3(1.3, 1.2, 0.8), 1.7)
		player_car.rotation_degrees = Vector3(16.0, 30.0, 34.0)
		player_car.position.y += 0.35
		var fire: Node3D = player_car.get_node_or_null("Visual/DamageFire")
		var smoke: Node3D = player_car.get_node_or_null("Visual/DamageSmoke")
		if fire != null:
			fire.visible = true
		if smoke != null:
			smoke.visible = true
	var st := GameData.get_car_state(GameData.selected_car_id)
	st["damage"] = 100.0
	GameData.races += 1
	GameData.save_game()
	emit_signal("boss_race_lost", "heli_bomb", int(level_cfg.level))

func trigger_starter_burst_now() -> void:
	if is_starter_on_pro_level and not starter_burst_done:
		_trigger_starter_car_burst()

func _trigger_starter_car_burst() -> void:
	starter_burst_done = true
	is_finished = true
	finish_cam_timer = 0.0
	player_hp = 0.0
	player_speed = 0.0
	camera_shake = 1.8
	AudioManager.stop_all_loops()
	AudioManager.play_sfx("explosion", 0.0)
	AudioManager.play_sfx("crash_metal", -1.0)
	if player_car != null:
		var p := player_car.global_position
		_spawn_explosion(p + Vector3(0.0, 1.0, 0.0), 2.4)
		_spawn_explosion(p + Vector3(-1.3, 0.8, -1.2), 1.8)
		_spawn_explosion(p + Vector3(1.3, 1.2, 0.8), 1.6)
		player_car.rotation_degrees = Vector3(14.0, 26.0, 28.0)
		player_car.position.y += 0.35
		var fire: Node3D = player_car.get_node_or_null("Visual/DamageFire")
		var smoke: Node3D = player_car.get_node_or_null("Visual/DamageSmoke")
		if fire != null:
			fire.visible = true
		if smoke != null:
			smoke.visible = true
	var st := GameData.get_car_state(GameData.selected_car_id)
	st["damage"] = 100.0
	GameData.races += 1
	GameData.save_game()
	var cmeta := GameData.get_car_meta(GameData.selected_car_id)
	emit_signal("car_burst_occurred", str(cmeta.name), int(level_cfg.level))

func _on_finish_crossed() -> void:
	is_finished = true
	finish_cam_timer = 0.0
	AudioManager.stop_all_loops()
	AudioManager.play_sfx("crowd_cheer", -1.5)
	var pos := _compute_player_position()
	var reward := GameData.complete_level(int(level_cfg.level), pos)
	emit_signal("race_finished", pos, reward, race_time)

func _update_finish_camera(delta: float) -> void:
	finish_cam_timer += delta
	if camera != null and player_car != null:
		var ang := finish_cam_timer * 0.45 + 0.65
		var target := player_car.global_position + Vector3(0, 1.2, 0)
		camera.global_position = target + Vector3(sin(ang) * 7.2, 2.4, cos(ang) * 7.2)
		camera.look_at(target, Vector3.UP)

# Used by automated visual verification to capture a cinematic action combat shot
func setup_action_showcase() -> void:
	skip_countdown_now()
	boost_timer = 8.0
	player_speed = max_base_speed * 2.0
	if police_cars.is_empty():
		_spawn_police()
	if police_heli == null:
		_spawn_helicopter()
	# Place rivals, police, helicopter, rockets & explosion right in front of player!
	var base_z := player_z
	var rx := WorldBuilder.get_road_x(base_z - 22.0, float(level_cfg.curve_seed), float(level_cfg.curve_amp))
	if rivals.size() >= 2:
		rivals[0].z = base_z - 22.0; rivals[0].lane_x = -2.2
		rivals[1].z = base_z - 28.0; rivals[1].lane_x = 2.6
	if police_cars.size() >= 2:
		police_cars[0].z = base_z - 16.0; police_cars[0].lane_x = 6.2
		police_cars[1].z = base_z - 34.0; police_cars[1].lane_x = 5.4
	if police_heli != null:
		police_heli.position = Vector3(rx + 3.2, 8.2, base_z - 28.0)
	_equip_weapon(GameData.weapons[0])
	_fire_rocket()
	_spawn_explosion(Vector3(rx + 2.8, 2.2, base_z - 26.0), 1.9)
	_update_player_transform(0.016)
	_update_rivals(0.016)
	_update_police(0.016)

func _update_rivals_grid_positions() -> void:
	for r in rivals:
		var rx := WorldBuilder.get_road_x(float(r.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		r.node.position = Vector3(rx + float(r.lane_x), 0.0, float(r.z))

func _step_countdown(delta: float) -> void:
	countdown_t += delta
	var step := 0
	if countdown_t >= 3.65:
		step = 4
	elif countdown_t >= 2.85:
		step = 3
	elif countdown_t >= 1.90:
		step = 2
	elif countdown_t >= 0.95:
		step = 1
	else:
		step = 0

	if step != _countdown_step:
		_countdown_step = step
		match step:
			0:
				AudioManager.play_sfx("countdown_beep", -2.0, 0.88)
				emit_signal("countdown_updated", "3", Color(1.0, 0.22, 0.20), true)
			1:
				AudioManager.play_sfx("countdown_beep", -2.0, 0.96)
				emit_signal("countdown_updated", "2", Color(1.0, 0.56, 0.10), true)
			2:
				AudioManager.play_sfx("countdown_beep", -1.5, 1.06)
				emit_signal("countdown_updated", "1", Color(1.0, 0.88, 0.14), true)
			3:
				AudioManager.play_sfx("countdown_beep", -1.0, 1.24)
				emit_signal("countdown_updated", "READY...", Color(0.18, 0.92, 1.0), true)
			4:
				countdown_active = false
				boost_pressed = false
				boost_timer = 0.0
				_was_boosting = false
				_post_go_boost_lock = 0.18
				_go_banner_t = 0.85
				AudioManager.set_bgm_mode(true)
				AudioManager.play_sfx("launch_burnout", -3.0)
				AudioManager.play_sfx("crowd_cheer", -3.0)
				emit_signal("countdown_updated", "GO!", Color(0.18, 1.0, 0.42), true)

func skip_countdown_now() -> void:
	countdown_active = false
	AudioManager.set_bgm_mode(true)
	_go_banner_t = 0.0
	emit_signal("countdown_updated", "", Color.WHITE, false)
	player_speed = max_base_speed * 0.82
	for r in rivals:
		r.cur_speed = float(r.speed)

func _get_minimap_rivals() -> Array:
	var arr: Array = []
	for r in rivals:
		arr.append({"z": float(r.z), "lane": float(r.lane_x), "color": r.get("color", Color(1.0, 0.45, 0.18))})
	return arr

func _get_minimap_police() -> Array:
	var arr: Array = []
	for p in police_cars:
		arr.append({"z": float(p.z), "lane": float(p.lane_x)})
	return arr

func _ensure_shared_vfx() -> void:
	if _shared_rkt_mesh != null:
		return
	_shared_rkt_mesh = CylinderMesh.new(); _shared_rkt_mesh.top_radius = 0.08; _shared_rkt_mesh.bottom_radius = 0.14; _shared_rkt_mesh.height = 1.45; _shared_rkt_mesh.radial_segments = 8
	_shared_rkt_mat = StandardMaterial3D.new()
	_shared_rkt_mat.albedo_color = Color(1.0, 0.35, 0.1); _shared_rkt_mat.emission_enabled = true; _shared_rkt_mat.emission = Color(1.0, 0.55, 0.1); _shared_rkt_mat.emission_energy_multiplier = 3.5
	_shared_trail_mesh = SphereMesh.new(); _shared_trail_mesh.radius = 0.34; _shared_trail_mesh.height = 0.68; _shared_trail_mesh.radial_segments = 8; _shared_trail_mesh.rings = 4
	_shared_trail_mat = StandardMaterial3D.new()
	_shared_trail_mat.albedo_color = Color(0.95, 0.96, 0.98, 0.68); _shared_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _shared_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_exp_sphere = SphereMesh.new(); _shared_exp_sphere.radius = 2.4; _shared_exp_sphere.height = 4.8; _shared_exp_sphere.radial_segments = 10; _shared_exp_sphere.rings = 6
	_shared_exp_ring = TorusMesh.new(); _shared_exp_ring.inner_radius = 2.2; _shared_exp_ring.outer_radius = 3.0; _shared_exp_ring.rings = 12; _shared_exp_ring.ring_segments = 8
	_shared_exp_mat = StandardMaterial3D.new()
	_shared_exp_mat.albedo_color = Color(1.0, 0.52, 0.08, 0.90); _shared_exp_mat.emission_enabled = true; _shared_exp_mat.emission = Color(1.0, 0.45, 0.04); _shared_exp_mat.emission_energy_multiplier = 5.0
	_shared_exp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _shared_exp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _shared_exp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_bomb_mesh = SphereMesh.new(); _shared_bomb_mesh.radius = 0.55; _shared_bomb_mesh.height = 1.1; _shared_bomb_mesh.radial_segments = 8; _shared_bomb_mesh.rings = 5
	_shared_bomb_mat = StandardMaterial3D.new(); _shared_bomb_mat.albedo_color = Color(1.0, 0.18, 0.05); _shared_bomb_mat.emission_enabled = true; _shared_bomb_mat.emission = Color(1.0, 0.25, 0.05); _shared_bomb_mat.emission_energy_multiplier = 4.0
	_shared_boss_ring_mat = StandardMaterial3D.new()
	_shared_boss_ring_mat.albedo_color = Color(1.0, 0.08, 0.05, 0.85)
	_shared_boss_ring_mat.emission_enabled = true
	_shared_boss_ring_mat.emission = Color(1.0, 0.05, 0.02)
	_shared_boss_ring_mat.emission_energy_multiplier = 4.0
	_shared_boss_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_boss_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _spawn_civilian_traffic() -> void:
	# Fixed 10-car zero-leak slow civilian highway traffic pool (starts past -340m, staggered cleanly so overtaking is always fair!)
	var civ_colors := [
		Color(0.82, 0.85, 0.88), Color(0.58, 0.62, 0.67), Color(0.14, 0.22, 0.36),
		Color(0.48, 0.42, 0.32), Color(0.46, 0.10, 0.14), Color(0.22, 0.24, 0.28),
		Color(0.74, 0.77, 0.80), Color(0.12, 0.28, 0.24), Color(0.52, 0.32, 0.18), Color(0.34, 0.37, 0.42)
	]
	var lanes := [-7.4, -2.5, 2.5, 7.4]
	var cur_z := -350.0
	var style: int = int(level_cfg.get("curve_style", 0))
	var t_count := 16 if boss_level else 10
	for i in range(t_count):
		var c := CarBuilder.build_civilian_traffic_car(civ_colors[i % civ_colors.size()], i)
		var lane: float = lanes[(i * 3 + 1) % lanes.size()]
		var rx := WorldBuilder.get_road_x(cur_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), style)
		var yaw := WorldBuilder.get_road_heading(cur_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), style)
		c.position = Vector3(rx + lane, 0.0, cur_z)
		c.rotation = Vector3(0.0, yaw, 0.0)
		track_root.add_child(c)
		traffic_cars.append({
			"node": c,
			"z": cur_z,
			"lane_x": lane,
			"speed": randf_range(16.0, 25.5), # 58-92 KM/H slow civilian highway cruise!
			"hit_cd": 0.0
		})
		cur_z -= randf_range(62.0, 88.0) if boss_level else randf_range(95.0, 130.0)

func _update_civilian_traffic(delta: float) -> void:
	var is_ghost: bool = (not active_weapon.is_empty() and _is_ghost_now())
	var is_flying: bool = (not active_weapon.is_empty() and _is_flying_now())
	var style: int = int(level_cfg.get("curve_style", 0))
	var track_len: float = float(level_cfg.track_length)
	var lanes := [-7.4, -2.5, 2.5, 7.4]

	for tc in traffic_cars:
		if not is_instance_valid(tc.node):
			continue
		if float(tc.hit_cd) > 0.0:
			tc.hit_cd = maxf(0.0, float(tc.hit_cd) - delta)
		tc.z -= float(tc.speed) * delta

		# Recycle smoothly 340m-560m ahead of player (ZERO dynamic allocation/freeing mid-race!)
		if float(tc.z) > player_z + 45.0 and player_z > -track_len + 420.0:
			var farthest_z := player_z - 340.0
			for other in traffic_cars:
				if float(other.z) < farthest_z:
					farthest_z = float(other.z)
			tc.z = minf(player_z - 340.0, farthest_z - randf_range(95.0, 130.0))
			tc.lane_x = lanes[randi() % lanes.size()]

		var rx := WorldBuilder.get_road_x(float(tc.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), style)
		var yaw := WorldBuilder.get_road_heading(float(tc.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), style)
		tc.node.position = Vector3(rx + float(tc.lane_x), 0.0, float(tc.z))
		tc.node.rotation = Vector3(0.0, yaw, 0.0)

		# AI Traffic Honk when player swerves close in front/approaching!
		var t_dz := player_z - float(tc.z)
		var t_lat := float(tc.lane_x) - player_lane_x
		if t_dz > 3.0 and t_dz < 24.0 and absf(t_lat) < 2.9 and absf(_last_steer_audio) > 0.25:
			var now_th := Time.get_ticks_msec()
			if now_th - _last_traffic_honk_ms > 900:
				_last_traffic_honk_ms = now_th
				AudioManager.play_traffic_honk(1.0 if t_lat > 0.0 else -1.0)

		# High-speed Near-Miss Doppler Whoosh when blasting past civilian traffic!
		var t_kmh := player_speed * (3.9 if boost_timer > 0.0 else 2.85)
		if t_kmh > 140.0 and prev_player_z > float(tc.z) and player_z <= float(tc.z):
			if absf(t_lat) >= 2.0 and absf(t_lat) <= 4.8:
				var now_tnm := Time.get_ticks_msec()
				if now_tnm - _last_near_miss_ms > 420:
					_last_near_miss_ms = now_tnm
					AudioManager.play_near_miss(1.0 if t_lat > 0.0 else -1.0, t_kmh)

		if not is_ghost and not is_flying and float(tc.hit_cd) <= 0.0:
			if absf(float(tc.z) - player_z) < 4.2 and absf(float(tc.lane_x) - player_lane_x) < 2.1:
				tc.hit_cd = 1.5
				_apply_player_damage(10.0, false, maxf(24.0, absf(player_speed - float(tc.speed)) * 1.35))
				player_speed = maxf(24.0, player_speed * 0.72)
				player_lane_x = clampf(player_lane_x + (2.5 if player_lane_x >= float(tc.lane_x) else -2.5), -9.2, 9.2)
				tc.z -= 18.0
				emit_signal("toast_message", "TRAFFIC COLLISION! WEAVE AROUND SLOW CARS!", Color(1.0, 0.55, 0.15))

func _get_minimap_traffic() -> Array:
	var arr: Array = []
	for tc in traffic_cars:
		arr.append({"z": float(tc.z), "lane": float(tc.lane_x)})
	return arr


# ---------------- v9.1.0 WEAPON ARSENAL STATE ----------------
var dropped_traps: Array = []   # {node, z, lane_x, kind, life, radius, arm}
var shield_hits: int = 0
var cash_bonus_total: float = 0.0
var _trap_mesh_cache: Dictionary = {}
const MAX_TRAPS := 9

func _mech() -> String:
	if active_weapon.is_empty():
		return ""
	return str(active_weapon.get("mechanic", active_weapon.get("effect", "")))

func _is_ghost_now() -> bool:
	var m := _mech()
	return m == "invisible" or m == "stasis"

func _is_flying_now() -> bool:
	var m := _mech()
	return m == "wings" or (m == "lowg" and player_y > 1.0)

func _road_pos(z: float, lane: float, y: float = 0.0) -> Vector3:
	var rx := WorldBuilder.get_road_x(z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	return Vector3(rx + lane, y, z)

func _wname() -> String:
	return str(active_weapon.get("name", "WEAPON")).to_upper()

func _rivals_ahead(max_d: float, lane_tol: float = 99.0) -> Array:
	var out: Array = []
	for r in rivals:
		var d := player_z - float(r.z)
		if d > 0.0 and d < max_d and absf(float(r.lane_x) - player_lane_x) <= lane_tol:
			out.append(r)
	out.sort_custom(func(a, b): return float(a.z) > float(b.z))
	return out

func _cars_within(radius: float) -> Array:
	var out: Array = []
	for r in rivals:
		if absf(float(r.z) - player_z) < radius:
			out.append(r)
	return out

func _police_within(radius: float) -> Array:
	var out: Array = []
	for p in police_cars:
		if absf(float(p.z) - player_z) < radius:
			out.append(p)
	return out

func _push_side(car: Dictionary, force: float) -> void:
	var dir := 1.0 if float(car.lane_x) >= player_lane_x else -1.0
	if absf(float(car.lane_x) - player_lane_x) < 0.4:
		dir = 1.0 if randf() > 0.5 else -1.0
	car.lane_x = clampf(float(car.lane_x) + dir * force, -9.0, 9.0)

func _spawn_shot(offset_x: float, target: Node3D, speed_bonus: float, kind: String, dmg_ko: float, aoe: float, homing: float, tint: Color) -> void:
	if track_root == null or not is_instance_valid(track_root):
		return
	if projectiles.size() >= MAX_PROJECTILES + 4:
		var oldest = projectiles.pop_front()
		if oldest != null and is_instance_valid(oldest.node):
			oldest.node.queue_free()
	var start_pos := player_car.global_position + Vector3(offset_x, 1.25, -2.5)
	var dir := Vector3(0, 0, -1)
	if target != null and is_instance_valid(target):
		dir = (target.global_position + Vector3(0, 1.0, 0) - start_pos).normalized()
	var rkt := Node3D.new()
	rkt.position = start_pos
	var body := MeshInstance3D.new()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "saw" or kind == "shell":
		body.mesh = _shared_trail_mesh
		body.scale = Vector3.ONE * (1.6 if kind == "saw" else 1.2)
	else:
		body.mesh = _shared_rkt_mesh
		body.rotation_degrees = Vector3(90, 0, 0)
		body.scale = Vector3.ONE * (0.6 if kind == "micro" else 1.0)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = tint
	bm.metallic = 0.6
	bm.roughness = 0.3
	body.material_override = bm if kind != "rocket" else _shared_rkt_mat
	rkt.add_child(body)
	track_root.add_child(rkt)
	projectiles.append({
		"node": rkt, "pos": start_pos, "vel": dir * (player_speed + speed_bonus), "target": target,
		"is_bomb": false, "life": 3.2, "kind": kind, "ko": dmg_ko, "aoe": aoe, "homing": homing, "bounces": 3 if kind == "saw" else 0
	})

func _beam_hit(car: Dictionary, ko_time: float, label: String) -> void:
	car.ko_t = maxf(float(car.get("ko_t", 0.0)), ko_time)
	if car.has("node") and is_instance_valid(car.node):
		_spawn_explosion(car.node.global_position + Vector3(0, 1.1, 0), 1.1)

func _fire_beam(lane_tol: float, reach: float, ko_time: float, pierce: bool, arc: bool) -> int:
	var hits := 0
	var tint: Color = active_weapon.get("color", Color(0.4, 0.85, 1.0))
	var beam := MeshInstance3D.new()
	var bmsh := BoxMesh.new()
	bmsh.size = Vector3(0.35 if not arc else 7.0, 0.35, reach)
	beam.mesh = bmsh
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = tint
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = _road_pos(player_z - reach * 0.5, player_lane_x, 1.0)
	track_root.add_child(beam)
	explosions.append({"node": beam, "life": 0.28, "base_scale": 1.0})
	AudioManager.play_sfx("rocket_launch", -3.0, 1.6)
	var targets: Array = []
	for r in rivals:
		var d := player_z - float(r.z)
		if d > 0.0 and d < reach and (arc or absf(float(r.lane_x) - player_lane_x) <= lane_tol):
			targets.append(r)
	for p in police_cars:
		var d := player_z - float(p.z)
		if d > 0.0 and d < reach and (arc or absf(float(p.lane_x) - player_lane_x) <= lane_tol):
			targets.append(p)
	targets.sort_custom(func(a, b): return float(a.z) > float(b.z))
	for t in targets:
		_beam_hit(t, ko_time, "")
		hits += 1
		if not pierce:
			break
	if police_heli != null and is_instance_valid(police_heli) and player_z - police_heli.position.z < reach:
		heli_hp -= 45.0
		_spawn_explosion(police_heli.global_position, 1.6)
		if heli_hp <= 0.0:
			police_heli.queue_free()
			police_heli = null
	return hits

func _drop_trap(kind: String, lane: float, back: float, life: float, radius: float) -> void:
	if track_root == null or not is_instance_valid(track_root):
		return
	if dropped_traps.size() >= MAX_TRAPS:
		var old = dropped_traps.pop_front()
		if old != null and is_instance_valid(old.node):
			old.node.queue_free()
	var z := player_z + back
	var n := MeshInstance3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var col: Color = active_weapon.get("color", Color(0.8, 0.8, 0.8))
	if not _trap_mesh_cache.has(kind):
		var m: Mesh
		if kind == "mine" or kind == "emp_mine" or kind == "gravity":
			var sm := SphereMesh.new(); sm.radius = 0.55; sm.height = 0.8; m = sm
		elif kind == "decoy" or kind == "smoke":
			var sm2 := SphereMesh.new(); sm2.radius = 1.6; sm2.height = 2.6; m = sm2
		else:
			var bx := BoxMesh.new(); bx.size = Vector3(3.6 if kind != "caltrop" else 17.0, 0.18, 1.6); m = bx
		var mt := StandardMaterial3D.new()
		mt.albedo_color = col
		if kind == "smoke" or kind == "decoy":
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mt.albedo_color = Color(col.r, col.g, col.b, 0.45)
		_trap_mesh_cache[kind] = [m, mt]
	var pair: Array = _trap_mesh_cache[kind]
	n.mesh = pair[0]
	n.material_override = pair[1]
	n.position = _road_pos(z, lane, 1.3 if (kind == "smoke" or kind == "decoy") else 0.12)
	track_root.add_child(n)
	dropped_traps.append({"node": n, "z": z, "lane_x": lane, "kind": kind, "life": life, "radius": radius, "arm": 0.35})

func _update_dropped_traps(delta: float) -> void:
	var keep: Array = []
	for t in dropped_traps:
		t.life -= delta
		t.arm -= delta
		if t.life <= 0.0 or not is_instance_valid(t.node):
			if is_instance_valid(t.node):
				t.node.queue_free()
			continue
		if t.kind == "smoke" or t.kind == "decoy":
			t.node.rotate_y(delta * 2.0)
		var consumed := false
		if t.arm <= 0.0:
			var chasers: Array = []
			for r in rivals:
				chasers.append(r)
			for p in police_cars:
				chasers.append(p)
			for c in chasers:
				var dz := absf(float(c.z) - float(t.z))
				var dl := absf(float(c.lane_x) - float(t.lane_x))
				var wide: bool = t.kind == "caltrop" or t.kind == "gravity" or t.kind == "smoke"
				if dz < 4.5 and (wide or dl < float(t.radius)):
					match str(t.kind):
						"oil":
							c.slowed_t = 4.0
							_push_side(c, 4.5)
						"spikes":
							c.ko_t = 5.0
						"mine":
							c.ko_t = 6.0
							_spawn_explosion(_road_pos(float(t.z), float(t.lane_x), 0.8), 1.6)
							consumed = true
						"glue":
							c.netted_t = 5.5
						"smoke":
							c.slowed_t = 4.5
							_push_side(c, 3.5)
						"caltrop":
							c.slowed_t = 5.0
						"emp_mine":
							c.ko_t = 7.0 if not c.has("name") else 4.5
							_spawn_explosion(_road_pos(float(t.z), float(t.lane_x), 0.8), 1.3)
							consumed = true
						"decoy":
							if not c.has("name"):
								c.ko_t = 6.0
								c.lane_x = float(t.lane_x)
							else:
								c.slowed_t = 2.0
						"gravity":
							c.slowed_t = 4.0
							c.lane_x = lerpf(float(c.lane_x), float(t.lane_x), 0.6)
							c.z += 10.0
		if consumed:
			if is_instance_valid(t.node):
				t.node.queue_free()
			continue
		keep.append(t)
	dropped_traps = keep

# Executes the equipped weapon's unique mechanic. Returns nothing; each mechanic is distinct.
func _execute_weapon(m: String) -> void:
	var col: Color = active_weapon.get("color", Color(1, 0.5, 0.2))
	var tgt: Node3D = locked_target_node
	match m:
		"rocket":
			_fire_rocket()
		"twin":
			AudioManager.play_sfx("rocket_launch", -2.0)
			_spawn_shot(-1.3, tgt, 120.0, "micro", 4.5, 0.0, 7.0, col)
			_spawn_shot(1.3, tgt, 120.0, "micro", 4.5, 0.0, 7.0, col)
			emit_signal("toast_message", "TWIN SIDEWINDERS AWAY!", col)
		"swarm":
			AudioManager.play_sfx("rocket_launch", -2.0)
			var ahead := _rivals_ahead(220.0)
			for i in range(4):
				var tnode: Node3D = tgt
				if ahead.size() > 0:
					tnode = ahead[i % ahead.size()].node
				_spawn_shot(-1.8 + float(i) * 1.2, tnode, 100.0 + float(i) * 6.0, "micro", 3.5, 0.0, 4.0, col)
			emit_signal("toast_message", "SWARM POD: 4 MICRO-MISSILES LAUNCHED!", col)
		"railgun":
			var h := _fire_beam(1.8, 260.0, 5.0, true, false)
			emit_signal("toast_message", "PLASMA RAILGUN PIERCED %d CARS!" % h, col)
		"laser":
			var h2 := _fire_beam(9.0, 120.0, 3.8, true, true)
			emit_signal("toast_message", "LASER CUTTER SWEPT %d CARS!" % h2, col)
		"gatling":
			AudioManager.play_sfx("rocket_launch", -4.0, 1.8)
			for i in range(6):
				_spawn_shot(randf_range(-0.6, 0.6), tgt, 150.0 + float(i) * 8.0, "micro", 1.6, 0.0, 9.0, col)
			emit_signal("toast_message", "VULCAN GATLING BURST!", col)
		"rotary":
			AudioManager.play_sfx("rocket_launch", -3.0, 0.8)
			for i in range(3):
				_spawn_shot(-1.2 + float(i) * 1.2, tgt, 95.0, "shell", 4.0, 9.0, 3.0, col)
			emit_signal("toast_message", "ROTARY CANNON: 3 HEAVY SHELLS!", col)
		"cryo":
			var a := _rivals_ahead(170.0)
			if a.size() > 0:
				a[0].ko_t = 6.0
				a[0].slowed_t = 9.0
				_spawn_explosion(a[0].node.global_position + Vector3(0, 1.0, 0), 1.0)
				emit_signal("toast_message", "CRYO CANNON FROZE " + str(a[0].name) + "!", col)
			else:
				for p in _police_within(120.0):
					p.ko_t = 5.0
				emit_signal("toast_message", "CRYO CANNON FROZE THE PURSUIT!", col)
		"frost_nova":
			for r in _cars_within(70.0):
				r.ko_t = 4.5
				r.slowed_t = 7.0
			for p in _police_within(70.0):
				p.ko_t = 4.5
			_spawn_explosion(player_car.global_position, 2.4)
			emit_signal("toast_message", "FROST NOVA! ALL NEARBY CARS FROZEN!", col)
		"emp":
			for r in _cars_within(130.0):
				r.slowed_t = 7.0
			for p in _police_within(150.0):
				p.ko_t = 5.0
			_spawn_explosion(player_car.global_position, 2.0)
			emit_signal("toast_message", "EMP DISRUPTOR! BOOSTERS DISABLED!", col)
		"tesla":
			var chained := 0
			var cands := _cars_within(150.0)
			cands.sort_custom(func(a, b): return absf(float(a.z) - player_z) < absf(float(b.z) - player_z))
			for r in cands:
				if chained >= 3:
					break
				r.ko_t = 4.0
				_spawn_explosion(r.node.global_position + Vector3(0, 1.2, 0), 0.9)
				chained += 1
			emit_signal("toast_message", "TESLA CHAIN ZAPPED %d RIVALS!" % chained, col)
		"harpoon":
			var leader = null
			for r in rivals:
				if leader == null or float(r.z) < float(leader.z):
					leader = r
			if leader != null:
				leader.z = minf(player_z - 10.0, float(leader.z) + 90.0) if float(leader.z) < player_z else float(leader.z) + 40.0
				leader.slowed_t = 4.0
				emit_signal("toast_message", "HARPOON YANKED LEADER " + str(leader.name) + " BACK!", col)
		"gravity":
			_drop_trap("gravity", player_lane_x, 22.0, 12.0, 9.0)
			emit_signal("toast_message", "GRAVITY WELL DROPPED BEHIND!", col)
		"sonic":
			for r in _cars_within(60.0):
				_push_side(r, 6.0)
				r.slowed_t = 2.5
			for p in _police_within(60.0):
				_push_side(p, 6.0)
			camera_shake = 1.0
			_spawn_explosion(player_car.global_position, 2.2)
			emit_signal("toast_message", "SONIC BOOM! CARS BLASTED SIDEWAYS!", col)
		"shock_ram":
			for r in _rivals_ahead(55.0):
				_push_side(r, 7.0)
				r.slowed_t = 3.0
			player_speed = minf(player_speed * 1.15, max_base_speed * 2.0)
			emit_signal("toast_message", "SHOCKWAVE RAM! CARS AHEAD SHOVED ASIDE!", col)
		"thunder":
			for r in _cars_within(40.0):
				r.ko_t = 3.5
			for p in _police_within(45.0):
				p.ko_t = 3.5
			camera_shake = 1.2
			_spawn_explosion(player_car.global_position, 1.8)
			emit_signal("toast_message", "THUNDER CLAP! CLOSE CARS STUNNED!", col)
		"oil":
			_drop_trap("oil", player_lane_x, 9.0, 16.0, 2.6)
			emit_signal("toast_message", "OIL SLICK DROPPED!", col)
		"spikes":
			_drop_trap("spikes", player_lane_x, 9.0, 16.0, 2.8)
			emit_signal("toast_message", "SPIKE STRIP DROPPED!", col)
		"mine":
			for lx in [-3.0, 0.0, 3.0]:
				_drop_trap("mine", clampf(player_lane_x + lx, -8.5, 8.5), 10.0 + absf(lx), 20.0, 2.2)
			emit_signal("toast_message", "LANDMINE CLUSTER DROPPED!", col)
		"glue":
			_drop_trap("glue", player_lane_x, 9.0, 16.0, 3.0)
			emit_signal("toast_message", "GLUE TAR DROPPED!", col)
		"smoke":
			_drop_trap("smoke", player_lane_x, 12.0, 14.0, 9.0)
			emit_signal("toast_message", "SMOKE SCREEN DEPLOYED!", col)
		"caltrop":
			_drop_trap("caltrop", 0.0, 10.0, 16.0, 10.0)
			emit_signal("toast_message", "CALTROPS SCATTERED ACROSS ALL LANES!", col)
		"emp_mine":
			_drop_trap("emp_mine", player_lane_x, 10.0, 20.0, 3.2)
			emit_signal("toast_message", "EMP MINE ARMED BEHIND!", col)
		"decoy":
			_drop_trap("decoy", -player_lane_x, 14.0, 14.0, 6.0)
			emit_signal("toast_message", "HOLO DECOY DEPLOYED! POLICE LURED AWAY!", col)
		"blink":
			player_z -= 140.0
			_spawn_explosion(player_car.global_position, 1.2)
			AudioManager.play_sfx("jet_ignition", -2.0)
			emit_signal("toast_message", "PHASE BLINK! +140m TELEPORT DASH!", col)
		"lowg":
			player_y = 3.2
			emit_signal("toast_message", "LOW-G HOP!", col)
		"nitro":
			boost_timer = maxf(boost_timer, 6.0)
			nitro_fuel = 100.0
			player_speed = maxf(player_speed, max_base_speed * 1.6)
			AudioManager.play_sfx("jet_ignition", -2.0)
			emit_signal("toast_message", "NITRO SURGE! +100% BOOST!", col)
		"slipstream":
			var a := _rivals_ahead(200.0)
			boost_timer = maxf(boost_timer, 4.0)
			if a.size() > 0:
				a[0].slowed_t = 4.0
				player_z = lerpf(player_z, float(a[0].z), 0.45)
				emit_signal("toast_message", "SLIPSTREAM! SPEED STOLEN FROM " + str(a[0].name) + "!", col)
			else:
				emit_signal("toast_message", "SLIPSTREAM SURGE!", col)
		"time_freeze":
			for r in _cars_within(180.0):
				r.ko_t = 3.0
			for p in _police_within(180.0):
				p.ko_t = 3.0
			emit_signal("toast_message", "TIME FREEZE! NEARBY CARS HALTED!", col)
		"vortex":
			for r in _cars_within(110.0):
				r.lane_x = clampf(-float(r.lane_x) + randf_range(-2.0, 2.0), -9.0, 9.0)
				r.slowed_t = 4.0
			emit_signal("toast_message", "VORTEX PULL! RIVALS SPUN OFF-LINE!", col)
		"shield":
			shield_hits = 3
			emit_signal("toast_message", "TITANIUM SHIELD: 3 HITS ABSORBED!", col)
		"mirror":
			emit_signal("toast_message", "MIRROR REFLECTOR ACTIVE!", col)
		"repair":
			player_hp = minf(100.0, player_hp + 35.0)
			AudioManager.play_sfx("garage_wrench", -3.0)
			emit_signal("toast_message", "NANO AUTO-REPAIR +35% HP!", col)
		"cash":
			GameData.money += 500.0
			cash_bonus_total += 500.0
			emit_signal("toast_message", "CASH MAGNET! +$500 BONUS!", col)
		"ram":
			emit_signal("toast_message", "GHOST RAM ARMOR ACTIVE!", col)
		"flame":
			var burned := 0
			for r in _rivals_ahead(32.0, 4.5):
				r.ko_t = 3.5
				r.slowed_t = 6.0
				burned += 1
			_spawn_explosion(_road_pos(player_z - 16.0, player_lane_x, 0.8), 1.5)
			emit_signal("toast_message", "FLAME JET BURNED %d RIVALS!" % burned, col)
		"acid":
			var a := _rivals_ahead(150.0)
			if a.size() > 0:
				a[0]["acid_t"] = 10.0
				_spawn_explosion(a[0].node.global_position + Vector3(0, 1.0, 0), 1.0)
				emit_signal("toast_message", "ACID MORTAR CORRODING " + str(a[0].name) + "!", col)
			else:
				emit_signal("toast_message", "ACID MORTAR FIRED!", col)
		"cluster":
			var lanes := [-5.0, 0.0, 5.0]
			var idx := 0
			for lx in lanes:
				var bz: float = player_z - 45.0 - float(idx) * 12.0
				_spawn_explosion(_road_pos(bz, lx, 0.8), 1.7)
				for r in rivals:
					if absf(float(r.z) - bz) < 14.0 and absf(float(r.lane_x) - lx) < 3.2:
						r.ko_t = 4.5
				for p in police_cars:
					if absf(float(p.z) - bz) < 14.0:
						p.ko_t = 4.5
				idx += 1
			emit_signal("toast_message", "CLUSTER BOMB: 3 BLASTS!", col)
		"saw":
			var a := _rivals_ahead(200.0)
			_spawn_shot(0.0, a[0].node if a.size() > 0 else tgt, 110.0, "saw", 3.5, 0.0, 8.0, col)
			emit_signal("toast_message", "SAWBLADE DISC LAUNCHED!", col)
		"shotgun":
			var hits := 0
			for r in _rivals_ahead(60.0, 8.5):
				r.ko_t = 3.0
				_push_side(r, 2.5)
				hits += 1
			for p in police_cars:
				var d := player_z - float(p.z)
				if d > -50.0 and d < 60.0:
					p.ko_t = 3.0
			_spawn_explosion(_road_pos(player_z - 25.0, player_lane_x, 0.8), 2.0)
			emit_signal("toast_message", "SCATTER SHOTGUN HIT %d CARS!" % hits, col)
		"flash":
			for r in _cars_within(120.0):
				r.slowed_t = 5.0
				r.lane_x = clampf(float(r.lane_x) + randf_range(-5.0, 5.0), -9.0, 9.0)
			for p in _police_within(120.0):
				p.ko_t = 2.5
			emit_signal("toast_message", "FLASHBANG! AI BLINDED & SWERVING!", col)
		"rear_flame":
			var burned := 0
			for r in rivals:
				var d := float(r.z) - player_z
				if d > 0.0 and d < 40.0:
					r.ko_t = 3.5
					burned += 1
			for p in police_cars:
				var d := float(p.z) - player_z
				if d > -5.0 and d < 45.0:
					p.ko_t = 5.0
					burned += 1
			_spawn_explosion(_road_pos(player_z + 14.0, player_lane_x, 0.8), 1.6)
			emit_signal("toast_message", "REAR FLAMER BURNED %d CHASERS!" % burned, col)
		"repulsor":
			for r in _cars_within(50.0):
				_push_side(r, 8.0)
				r.z += (6.0 if float(r.z) > player_z else -6.0)
			for p in _police_within(50.0):
				_push_side(p, 8.0)
				p.z += 14.0
			emit_signal("toast_message", "MAGNET REPULSOR! CARS PUSHED AWAY!", col)
		"siphon":
			var n := 0
			for r in _cars_within(120.0):
				r.slowed_t = 3.0
				n += 1
			nitro_fuel = minf(100.0, nitro_fuel + 25.0 + float(n) * 10.0)
			emit_signal("toast_message", "NITRO SIPHON! NITRO REFILLED!", col)
		"overdrive":
			boost_timer = maxf(boost_timer, 10.0)
			nitro_fuel = maxf(nitro_fuel, 60.0)
			AudioManager.play_sfx("jet_ignition", -2.0)
			emit_signal("toast_message", "OVERDRIVE CORE ENGAGED!", col)
		"seismic":
			for r in _rivals_ahead(80.0):
				r.ko_t = 3.0
				r.z -= 12.0
			camera_shake = 1.3
			_spawn_explosion(_road_pos(player_z - 30.0, player_lane_x, 0.5), 2.3)
			emit_signal("toast_message", "SEISMIC SLAM! CARS AHEAD LAUNCHED!", col)
		"photon":
			var far = null
			for r in rivals:
				var d := player_z - float(r.z)
				if d > 0.0 and d < 420.0 and (far == null or float(r.z) < float(far.z)):
					far = r
			if far != null:
				far.ko_t = 6.0
				_spawn_explosion(far.node.global_position + Vector3(0, 1.0, 0), 1.3)
				emit_signal("toast_message", "PHOTON LANCE SNIPED " + str(far.name) + "!", col)
			elif police_heli != null and is_instance_valid(police_heli):
				heli_hp -= 70.0
				emit_signal("toast_message", "PHOTON LANCE HIT THE HELICOPTER!", col)
			else:
				emit_signal("toast_message", "PHOTON LANCE FIRED!", col)
		"stasis":
			emit_signal("toast_message", "STASIS BUBBLE ACTIVE!", col)
		"nova":
			for r in _cars_within(90.0):
				r.ko_t = 5.5
				_push_side(r, 4.0)
			for p in _police_within(110.0):
				p.ko_t = 6.5
			if police_heli != null and is_instance_valid(police_heli):
				heli_hp -= 60.0
				if heli_hp <= 0.0:
					police_heli.queue_free()
					police_heli = null
			camera_shake = 1.4
			_spawn_explosion(player_car.global_position, 3.2)
			emit_signal("toast_message", "BLACKSWAN NOVA! EVERY CAR AROUND KNOCKED OUT!", col)
		"jump_second":
			_do_hyper_jump_to_second()
		"slow_mo":
			_do_speed_drain()
		"net_trap":
			_do_net_trap()
		"wings":
			player_y = maxf(player_y, 4.2)
			_fire_rocket()
			emit_signal("toast_message", "SKY WINGS AERIAL STRIKE!", col)
		"invisible":
			_do_speed_drain()
			_fire_rocket()
			emit_signal("toast_message", "PHANTOM PULSE FIRED!", col)
		"auto_align":
			boost_timer = maxf(boost_timer, 3.5)
			_fire_rocket()
			emit_signal("toast_message", "AUTO-ALIGN GUIDED STRIKE!", col)
		_:
			_fire_rocket()

# v10.1.0: Crisp HD in-race lighting (preserves ULTRA shadows/glow on flagship/desktop, zero FBOs on LOW/MEDIUM/HIGH/budget!)
func _apply_race_brightness_boost(biome: Dictionary) -> void:
	var is_ultra: bool = (GameData.graphics_quality == "ULTRA") and (not GameData.is_budget_android())
	if world_env != null and is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		var bname := str(biome.get("name", "")).to_lower()
		var dark := bool(biome.get("night", false)) or bname.contains("dusk") or bname.contains("sunset") or bname.contains("rain") or bname.contains("storm")
		env.tonemap_exposure = 1.12 if dark else 1.02
		var floor_amb := 0.72 if dark else 0.58
		env.ambient_light_energy = maxf(env.ambient_light_energy, floor_amb)
		env.adjustment_enabled = false
		env.glow_enabled = is_ultra
	if sun != null and is_instance_valid(sun):
		var dark_sun := bool(biome.get("night", false))
		sun.light_energy = maxf(sun.light_energy * 1.08, 0.92 if dark_sun else 1.55)
		sun.shadow_enabled = is_ultra
