extends Node3D
class_name RaceController

signal hud_updated(state: Dictionary)
signal race_finished(position: int, reward: float, time_sec: float)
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

# Controls
var joy_input: Vector2 = Vector2.ZERO
var touch_steer_dir: float = 0.0
var boost_pressed: bool = false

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
var _go_banner_t: float = 0.0
var _last_fire_ms: int = -1000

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

	track_root = Node3D.new()
	track_root.name = "TrackRoot"
	add_child(track_root)
	WorldBuilder.build_race_track(track_root, level_cfg)

	# Build Player Supercar
	var car_id := GameData.selected_car_id
	var st := GameData.get_car_state(car_id)
	var stats := GameData.get_car_stats(car_id)
	var paint: Dictionary = GameData.PAINT_PALETTE[int(st.color_idx) % GameData.PAINT_PALETTE.size()]
	player_car = CarBuilder.build_supercar(paint.primary, paint.accent, false, 1.0, int(st.body_kit), true)
	track_root.add_child(player_car)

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
	barrel_roll_timer = 0.0
	race_time = 0.0
	active_weapon = {}
	weapon_timer = 0.0
	weapon_cd = 0.0
	is_running = true
	is_paused = false
	is_finished = false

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
	AudioManager.stop_all_loops()
	rivals.clear()
	traffic_cars.clear()
	police_cars.clear()
	hurdles.clear()
	pickups.clear()
	projectiles.clear()
	explosions.clear()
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
	var rival_colors := [
		[Color(0.08, 0.35, 0.92), Color(0.2, 0.85, 1.0)],
		[Color(0.30, 0.85, 0.14), Color(0.1, 0.1, 0.12)],
		[Color(0.88, 0.12, 0.16), Color(1.0, 0.8, 0.1)],
		[Color(0.95, 0.65, 0.08), Color(0.12, 0.12, 0.15)],
		[Color(0.55, 0.15, 0.85), Color(0.95, 0.7, 1.0)],
		[Color(0.94, 0.95, 0.98), Color(0.1, 0.45, 0.95)],
		[Color(0.12, 0.75, 0.68), Color(0.9, 0.95, 1.0)],
		[Color(0.92, 0.25, 0.55), Color(0.15, 0.15, 0.18)],
		[Color(0.25, 0.28, 0.34), Color(1.0, 0.38, 0.05)]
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
			"speed": max_base_speed * randf_range(0.86, 0.98),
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
	var pool := GameData.get_weapons_for_level(int(level_cfg.level))
	var track_len: float = float(level_cfg.track_length)
	var count := 34
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(2.2, 2.2, 2.2)

	var mat_cache: Dictionary = {}
	var tex_cache: Dictionary = {}
	for i in range(count):
		var w: Dictionary = pool[i % pool.size()]
		var z := -150.0 - float(i) * ((track_len - 220.0) / float(maxi(1, count - 1)))
		var lane := 0.0 if i == 0 else (-5.8 + float((i * 3) % 5) * 2.9)
		var rx := WorldBuilder.get_road_x(z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))

		var p := Node3D.new()
		p.position = Vector3(rx + lane, 1.15, z)

		var eff_key: String = str(w.effect)
		if not tex_cache.has(eff_key):
			var tex_path := "res://assets/textures/weapon_crate_%s.png" % eff_key
			if not ResourceLoader.exists(tex_path):
				tex_path = "res://assets/textures/weapon_crate_turbo.png"
			tex_cache[eff_key] = load(tex_path) if ResourceLoader.exists(tex_path) else null

		if not mat_cache.has(eff_key):
			var mat := StandardMaterial3D.new()
			if tex_cache[eff_key] != null:
				mat.albedo_texture = tex_cache[eff_key]
			mat.albedo_color = Color(1, 1, 1)
			mat.emission_enabled = false # ZERO blinding bloom!
			mat.metallic = 0.28
			mat.roughness = 0.35
			mat_cache[eff_key] = mat

		var crate := MeshInstance3D.new()
		crate.visibility_range_end = 240.0
		crate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crate.mesh = crate_mesh
		crate.material_override = mat_cache[eff_key]
		p.add_child(crate)

		# HUGE camera-facing floating Weapon Sign ABOVE every crate (readable from 120m+!)
		if tex_cache[eff_key] != null:
			var sign_sp := Sprite3D.new()
			sign_sp.texture = tex_cache[eff_key]
			sign_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign_sp.shaded = false
			sign_sp.pixel_size = 0.0112
			sign_sp.visibility_range_end = 180.0
			sign_sp.position = Vector3(0, 2.85, 0)
			p.add_child(sign_sp)

		var lbl := Label3D.new()
		lbl.text = str(w.name).to_upper()
		lbl.font_size = 48
		lbl.modulate = Color(1.0, 0.96, 0.72)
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
	boost_pressed = held
	if held:
		trigger_power_booster()

func trigger_power_booster() -> void:
	if not is_running or is_paused or is_finished:
		return
	if nitro_fuel >= 18.0 and boost_timer <= 0.1:
		boost_timer = 10.0 # 3X speed for 10 seconds with fast gas drain
		AudioManager.play_sfx("jet_ignition", -2.0)
		emit_signal("toast_message", "3X POWER BOOSTER ENGAGED!", Color(0.25, 0.88, 1.0))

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
	var eff: String = str(active_weapon.get("effect", "rocket"))
	weapon_cd = 0.35

	match eff:
		"rocket":
			_fire_rocket()
		"wings":
			player_y = maxf(player_y, 4.2)
			_fire_rocket()
			emit_signal("toast_message", "SKY WINGS AERIAL STRIKE!", Color(0.25, 0.92, 1.0))
		"invisible":
			_do_speed_drain()
			_fire_rocket()
			emit_signal("toast_message", "PHANTOM EMP PULSE FIRED!", Color(0.62, 0.48, 1.0))
		"auto_align":
			boost_timer = maxf(boost_timer, 3.5)
			_fire_rocket()
			emit_signal("toast_message", "AUTO-ALIGN GUIDED STRIKE!", Color(0.18, 0.96, 1.0))
		"jump_second":
			_do_hyper_jump_to_second()
		"slow_mo":
			_do_speed_drain()
		"net_trap":
			_do_net_trap()
		"turbo":
			boost_timer = maxf(boost_timer, 5.0)
			AudioManager.play_sfx("jet_ignition", -3.0)
			emit_signal("toast_message", active_weapon.name.to_upper() + " SURGE!", Color(0.2, 0.95, 0.6))
		"repair":
			player_hp = minf(100.0, player_hp + 35.0)
			AudioManager.play_sfx("garage_wrench", -4.0)
			emit_signal("toast_message", "NANO REPAIR +35% HP!", Color(0.25, 1.0, 0.45))
		_:
			_fire_rocket()
		_:
			_fire_rocket()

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

func _spawn_explosion(pos: Vector3, scale_val: float = 1.0) -> void:
	if track_root == null or not is_instance_valid(track_root):
		return
	if explosions.size() >= MAX_EXPLOSIONS:
		var oldest = explosions.pop_front()
		if oldest != null and is_instance_valid(oldest.node):
			oldest.node.queue_free()
	AudioManager.play_sfx("explosion", -1.5, randf_range(0.88, 1.12))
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
		_update_finish_camera(delta)
		return

	if countdown_active:
		_step_countdown(delta)
		_update_player_transform(delta)
		_update_rivals_grid_positions()
		# Slight dramatic grid pan so player sees all 9 sleek rival supercars lined up ahead!
		AudioManager.update_loop("engine_v12", true, -11.0, 0.72 + sin(countdown_t * 6.0) * 0.04)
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
	steer = clampf(steer, -1.0, 1.0)

	# Auto-Align weapon steers smoothly around hurdles & centers on curves
	var is_auto_align: bool = (not active_weapon.is_empty() and active_weapon.effect == "auto_align")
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
	var boost_mult := 1.0
	if boost_pressed and nitro_fuel >= 10.0 and boost_timer <= 0.1:
		boost_timer = 10.0
	if boost_timer > 0.0 and nitro_fuel > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
		nitro_fuel = maxf(0.0, nitro_fuel - delta * 10.0) # 100% -> 0% in 10s
		boost_mult = 2.15 # Dramatic visual & gameplay surge (~3X feel in KM/H HUD!)
	else:
		boost_timer = 0.0
		nitro_fuel = minf(100.0, nitro_fuel + delta * 5.5)

	var target_spd := max_base_speed * boost_mult
	if throttle < -0.2:
		player_speed = lerpf(player_speed, 22.0, delta * 3.0)
	else:
		var accel_rate := 2.6 if boost_timer > 0.0 else (0.85 if race_time < 3.5 else 1.35)
		player_speed = lerpf(player_speed, target_spd, clampf(delta * accel_rate, 0.0, 1.0))

	player_z -= player_speed * delta
	var steer_spd := 24.0 * GameData.get_steer_multiplier()
	var curv := WorldBuilder.get_road_curvature(player_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var drift_push := 0.0 if is_auto_align else clampf(-curv * player_speed * 0.24, -8.5, 8.5)
	player_lane_x = clampf(player_lane_x + (steer * steer_spd + drift_push) * delta, -9.4, 9.4)

	# Sky Wings vertical flight altitude
	var is_flying: bool = (not active_weapon.is_empty() and active_weapon.effect == "wings")
	var target_y := 3.8 if is_flying else 0.0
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
	_update_targeting()
	_update_audio_loops()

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
		"biome": str(level_cfg.biome.name)
	})

func _update_player_transform(delta: float) -> void:
	if player_car == null:
		return
	var rx := WorldBuilder.get_road_x(player_z, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var rx_ahead := WorldBuilder.get_road_x(player_z - 12.0, float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
	var road_yaw := atan2(rx - rx_ahead, 12.0)

	player_car.position = Vector3(rx + player_lane_x, player_y, player_z)
	var roll := 0.0
	if barrel_roll_timer > 0.0:
		roll = (1.0 - barrel_roll_timer / 0.85) * TAU
	player_car.rotation = Vector3(0.0, road_yaw, roll)

	CarBuilder.spin_wheels(player_car, player_speed * delta * 2.4)

	# Scale twin rear jet flames dynamically
	var flames := player_car.get_node_or_null("Visual/JetFlames")
	if flames:
		var s := (1.55 + sin(_flash_t * 42.0) * 0.25) if boost_timer > 0.0 else (0.55 + (player_speed / max_base_speed) * 0.45)
		flames.scale = Vector3(1.0, 1.0, s)

	# Progressive damage visuals (smoke at <65% HP, fire at <45% HP)
	var smoke: Node3D = player_car.get_node_or_null("Visual/DamageSmoke")
	var fire: Node3D = player_car.get_node_or_null("Visual/DamageFire")
	if smoke:
		smoke.visible = (not countdown_active and player_hp < 68.0)
		if smoke.visible:
			smoke.scale = Vector3.ONE * (0.9 + sin(_flash_t * 14.0) * 0.16)
	if fire:
		fire.visible = (not countdown_active and player_hp < 45.0)
		if fire.visible:
			fire.scale = Vector3.ONE * (0.85 + absf(sin(_flash_t * 26.0)) * 0.35)

	# Smooth chase camera with FOV kick & shake
	if camera != null:
		var cam_offset := Vector3(sin(road_yaw) * 8.2, 3.15 + player_y * 0.35, cos(road_yaw) * 8.2)
		var shake_v := Vector3.ZERO
		if camera_shake > 0.0:
			camera_shake = maxf(0.0, camera_shake - delta * 1.8)
			shake_v = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * camera_shake * 0.55
		camera.global_position = camera.global_position.lerp(player_car.global_position + cam_offset + shake_v, clampf(delta * 10.0, 0.0, 1.0))
		camera.look_at(player_car.global_position + Vector3(-sin(road_yaw) * 14.0, 1.35, -cos(road_yaw) * 14.0), Vector3.UP)
		camera.fov = lerpf(camera.fov, 82.0 if boost_timer > 0.0 else 66.0, delta * 5.0)

func _update_rivals(delta: float) -> void:
	var is_ghost: bool = (not active_weapon.is_empty() and active_weapon.effect == "invisible")
	var is_flying: bool = (not active_weapon.is_empty() and active_weapon.effect == "wings")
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

		# Gentle rubber-banding for exciting close races
		var dz_to_p := float(r.z) - player_z
		if dz_to_p > 120.0:
			spd *= 1.18
		elif dz_to_p < -220.0:
			spd *= 0.88

		var r_accel := 0.82 if race_time < 3.5 else 1.45
		r.cur_speed = lerpf(float(r.get("cur_speed", 0.0)), spd, clampf(delta * r_accel, 0.0, 1.0))
		r.z -= float(r.cur_speed) * delta
		var rx := WorldBuilder.get_road_x(float(r.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		var ryaw := WorldBuilder.get_road_heading(float(r.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		r.node.position = Vector3(rx + float(r.lane_x), 0.0, float(r.z))
		r.node.rotation = Vector3(0.0, ryaw, 0.0)
		CarBuilder.spin_wheels(r.node, spd * delta * 2.2)

		# Collision with player
		if not is_ghost and not is_flying:
			if absf(float(r.z) - player_z) < 4.2 and absf(float(r.lane_x) - player_lane_x) < 2.0:
				_apply_player_damage(8.0, false)
				player_lane_x += (2.4 if player_lane_x >= float(r.lane_x) else -2.4)

func _update_police(delta: float) -> void:
	var red_on := (int(_flash_t * 8.0) % 2 == 0)
	var is_ghost: bool = (not active_weapon.is_empty() and active_weapon.effect == "invisible")
	var is_flying: bool = (not active_weapon.is_empty() and active_weapon.effect == "wings")

	for p in police_cars:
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
		if float(p.z) > desired_z + 20.0:
			spd *= 1.25
		elif float(p.z) < desired_z - 40.0:
			spd *= 0.85
		p.z -= spd * delta
		p.lane_x = lerpf(float(p.lane_x), player_lane_x, delta * 1.35)
		var rx := WorldBuilder.get_road_x(float(p.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		var pyaw := WorldBuilder.get_road_heading(float(p.z), float(level_cfg.curve_seed), float(level_cfg.curve_amp), int(level_cfg.get("curve_style", 0)))
		pc.position = Vector3(rx + float(p.lane_x), 0.0, float(p.z))
		pc.rotation = Vector3(0.0, pyaw, 0.0)
		CarBuilder.spin_wheels(pc, spd * delta * 2.2)

		if not is_ghost and not is_flying:
			if absf(float(p.z) - player_z) < 4.2 and absf(float(p.lane_x) - player_lane_x) < 2.1:
				_apply_player_damage(12.0, false)
				p.z += 16.0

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
	police_heli.position = police_heli.position.lerp(Vector3(hover_x, 14.5 + sin(_flash_t * 2.2) * 0.8, target_z), delta * 3.0)

	# Drop bombs onto the road ahead of player
	heli_bomb_cd -= delta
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
	var is_ghost: bool = (not active_weapon.is_empty() and active_weapon.effect == "invisible")
	var is_flying: bool = (not active_weapon.is_empty() and active_weapon.effect == "wings")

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
	emit_signal("toast_message", "WEAPON ACTIVE: " + str(w.name).to_upper() + " (20s)!", w.color)

	var roof = player_car.get_node_or_null("Visual/RoofLauncher")
	var wings = player_car.get_node_or_null("Visual/SkyWings")
	var eff: String = str(w.effect)
	if roof:
		roof.visible = (eff == "rocket")
	if wings:
		wings.visible = (eff == "wings")
	var show_aura := (eff != "rocket" and eff != "wings" and eff != "invisible")
	CarBuilder.set_energy_aura(player_car, show_aura, w.get("color", Color(0.2, 0.9, 1.0)))

	# IMMEDIATELY APPLY 3D WEAPON EFFECT ON PICKUP (no silent wait!)
	match eff:
		"invisible":
			CarBuilder.set_car_ghost_mode(player_car, true)
		"wings":
			player_y = maxf(player_y, 1.4)
		"jump_second":
			_do_hyper_jump_to_second()
		"rocket":
			_fire_rocket() # Immediately launches 1st homing rocket + arms FIRE button for rapid shots!
		"slow_mo":
			_do_speed_drain()
		"net_trap":
			_do_net_trap()
		"turbo":
			boost_timer = maxf(boost_timer, 6.0)
			AudioManager.play_sfx("jet_ignition", -2.0)
		"repair":
			player_hp = minf(100.0, player_hp + 40.0)
			AudioManager.play_sfx("garage_wrench", -2.0)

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

func _apply_player_damage(amount: float, barrel_roll: bool) -> void:
	player_hp = maxf(10.0, player_hp - amount)
	var st := GameData.get_car_state(GameData.selected_car_id)
	st.damage = minf(100.0, float(st.damage) + amount * 0.85)
	AudioManager.play_sfx("crash_metal", -2.0)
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
			continue
		if pr.is_bomb:
			pr.pos += pr.vel * delta
			pr.node.position = pr.pos
			if pr.pos.y <= 0.3:
				_spawn_explosion(pr.pos, 1.35)
				if pr.pos.distance_to(player_car.global_position) < 6.0:
					_apply_player_damage(22.0, true)
				pr.node.queue_free()
				continue
		else:
			if pr.target != null and is_instance_valid(pr.target):
				var raw_t: Vector3 = pr.target.global_position + Vector3(0, 1.0, 0) - pr.pos
				var to_t: Vector3 = raw_t.normalized() if raw_t.length_squared() > 0.001 else Vector3(0, 0, -1)
				pr.vel = pr.vel.lerp(to_t * (player_speed + 125.0), delta * 6.0)
			pr.pos += pr.vel * delta
			pr.node.position = pr.pos

			# Check hit on rivals, police, or helicopter
			var hit := false
			for r in rivals:
				if is_instance_valid(r.node) and pr.pos.distance_to(r.node.global_position + Vector3(0, 1.0, 0)) < 4.5:
					_spawn_explosion(r.node.global_position + Vector3(0, 1.2, 0), 1.4)
					r.ko_t = 4.5
					hit = true
					emit_signal("toast_message", "DIRECT HIT! " + str(r.name) + " BLASTED!", Color(1.0, 0.45, 0.1))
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

func _update_audio_loops() -> void:
	var rpm_pitch := clampf(0.75 + (player_speed / max_base_speed) * 1.35, 0.75, 2.35)
	AudioManager.update_loop("engine_v12", true, -8.0, rpm_pitch)
	AudioManager.update_loop("nitro_roar", boost_timer > 0.0, -4.0, 1.15)
	AudioManager.update_loop("fire_burn", player_hp < 45.0, -6.0, 1.0)
	AudioManager.update_loop("police_siren", police_cars.size() > 0, -11.0, 1.0)
	AudioManager.update_loop("heli_rotor", police_heli != null and is_instance_valid(police_heli), -9.0, 1.0)

func _compute_player_position() -> int:
	var pos := 1
	for r in rivals:
		if float(r.z) < player_z:
			pos += 1
	return pos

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
				_go_banner_t = 0.85
				AudioManager.set_bgm_mode(true)
				AudioManager.play_sfx("launch_burnout", -3.0)
				AudioManager.play_sfx("crowd_cheer", -3.0)
				emit_signal("countdown_updated", "GO!", Color(0.18, 1.0, 0.42), true)

func skip_countdown_now() -> void:
	countdown_active = false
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

func _spawn_civilian_traffic() -> void:
	# Fixed 10-car zero-leak slow civilian highway traffic pool (starts past -340m, staggered cleanly so overtaking is always fair!)
	var civ_colors := [
		Color(0.90, 0.92, 0.95), Color(0.68, 0.72, 0.78), Color(0.22, 0.34, 0.52),
		Color(0.92, 0.76, 0.14), Color(0.54, 0.16, 0.20), Color(0.32, 0.36, 0.40),
		Color(0.84, 0.86, 0.88), Color(0.18, 0.44, 0.38), Color(0.76, 0.48, 0.22), Color(0.45, 0.48, 0.54)
	]
	var lanes := [-7.4, -2.5, 2.5, 7.4]
	var cur_z := -350.0
	var style: int = int(level_cfg.get("curve_style", 0))
	for i in range(10):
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
		cur_z -= randf_range(95.0, 130.0)

func _update_civilian_traffic(delta: float) -> void:
	var is_ghost: bool = (not active_weapon.is_empty() and active_weapon.effect == "invisible")
	var is_flying: bool = (not active_weapon.is_empty() and active_weapon.effect == "wings")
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

		if not is_ghost and not is_flying and float(tc.hit_cd) <= 0.0:
			if absf(float(tc.z) - player_z) < 4.2 and absf(float(tc.lane_x) - player_lane_x) < 2.1:
				tc.hit_cd = 1.5
				_apply_player_damage(10.0, false)
				player_speed = maxf(24.0, player_speed * 0.72)
				player_lane_x = clampf(player_lane_x + (2.5 if player_lane_x >= float(tc.lane_x) else -2.5), -9.2, 9.2)
				tc.z -= 18.0
				emit_signal("toast_message", "TRAFFIC COLLISION! WEAVE AROUND SLOW CARS!", Color(1.0, 0.55, 0.15))

func _get_minimap_traffic() -> Array:
	var arr: Array = []
	for tc in traffic_cars:
		arr.append({"z": float(tc.z), "lane": float(tc.lane_x)})
	return arr
