extends Control
class_name TrackMinimap

var _track_len: float = 9500.0
var _curve_seed: float = 1.0
var _curve_amp: float = 70.0
var _curve_style: int = 0
var _configured: bool = false

var _player_z: float = -4.0
var _player_lane: float = -3.8
var _player_yaw: float = 0.0
var _rivals_data: Array = []   # [{z, lane, color}]
var _police_data: Array = []   # [{z, lane}]
var _traffic_data: Array = []  # [{z, lane}]
var _blink_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure_track(level_cfg: Dictionary) -> void:
	_track_len = maxf(500.0, float(level_cfg.get("track_length", 9500.0)))
	_curve_seed = float(level_cfg.get("curve_seed", 1.37))
	_curve_amp = float(level_cfg.get("curve_amp", 72.0))
	_curve_style = int(level_cfg.get("curve_style", 0))
	_configured = true
	queue_redraw()

func update_cars(p_z: float, p_lane: float, p_yaw: float, rivals_arr: Array, police_arr: Array, dt: float, traffic_arr: Array = []) -> void:
	_player_z = p_z
	_player_lane = p_lane
	_player_yaw = p_yaw
	_rivals_data = rivals_arr
	_police_data = police_arr
	_traffic_data = traffic_arr
	_blink_t += dt
	queue_redraw()

func _world_to_radar(wx: float, wz: float, center_rx: float) -> Vector2:
	# Scrolling GPS Radar: shows 120m behind to 520m ahead of player!
	var view_behind := 120.0
	var view_ahead := 520.0
	var dz_ahead := _player_z - wz # positive = ahead of player
	var pad_top := 26.0
	var pad_bot := 10.0
	var h := maxf(40.0, size.y - pad_top - pad_bot)
	var frac_y := (dz_ahead + view_behind) / (view_ahead + view_behind)
	var py := pad_top + (1.0 - frac_y) * h

	# Horizontal scale: ~1.15 px per meter so realistic gentle turns look crystal-clear!
	var px := size.x * 0.5 + (wx - center_rx) * 0.95
	return Vector2(px, py)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Dark sleek GPS radar casing + cyan glowing border
	draw_rect(r, Color(0.03, 0.05, 0.09, 0.80), true)
	draw_rect(r.grow(-1.0), Color(0.16, 0.78, 1.0, 0.75), false, 2.0)
	draw_rect(Rect2(Vector2(2, 2), Vector2(size.x - 4, 22)), Color(0.06, 0.14, 0.24, 0.88), true)

	var font := ThemeDB.fallback_font
	if font != null:
		var rem_km := maxf(0.0, (_track_len + _player_z) / 1000.0)
		draw_string(font, Vector2(8, 17), "GPS RADAR", HORIZONTAL_ALIGNMENT_LEFT, 90, 11, Color(0.32, 0.92, 1.0))
		draw_string(font, Vector2(size.x - 56, 17), "%.1fkm" % rem_km, HORIZONTAL_ALIGNMENT_RIGHT, 50, 10, Color(1.0, 0.86, 0.32))

	if not _configured:
		return

	# Clip interior drawing cleanly inside radar box below header
	var clip_r := Rect2(Vector2(3, 24), Vector2(size.x - 6, size.y - 27))
	var center_rx := WorldBuilder.get_road_x(_player_z, _curve_seed, _curve_amp, _curve_style)

	# Sample local visible road stretch (-120m behind to +520m ahead)
	var pts := PackedVector2Array()
	var steps := 48
	for i in range(steps + 1):
		var f := float(i) / float(steps)
		var wz := (_player_z + 120.0) - f * 640.0
		if wz > 20.0 or wz < -_track_len - 40.0:
			continue
		var rx := WorldBuilder.get_road_x(wz, _curve_seed, _curve_amp, _curve_style)
		var mp := _world_to_radar(rx, wz, center_rx)
		mp.x = clampf(mp.x, clip_r.position.x + 8.0, clip_r.end.x - 8.0)
		mp.y = clampf(mp.y, clip_r.position.y, clip_r.end.y)
		pts.append(mp)

	if pts.size() >= 2:
		# Glowing cyan road edges + realistic slate highway fill + dashed center line!
		draw_polyline(pts, Color(0.14, 0.72, 0.95, 0.85), 24.0, true)
		draw_polyline(pts, Color(0.28, 0.33, 0.40, 0.96), 20.0, true)
		draw_polyline(pts, Color(0.95, 0.98, 1.0, 0.45), 1.6, true)

	# Draw Finish Line bar when within 520m ahead!
	if _player_z - (-_track_len) <= 520.0 and _player_z - (-_track_len) >= -120.0:
		var frx := WorldBuilder.get_road_x(-_track_len, _curve_seed, _curve_amp, _curve_style)
		var fp := _world_to_radar(frx, -_track_len, center_rx)
		if clip_r.has_point(fp):
			draw_line(fp + Vector2(-14, 0), fp + Vector2(14, 0), Color(1.0, 0.85, 0.12), 4.5)

	# Nearby Slow Civilian Traffic (subtle crisp light-grey dots)
	for td in _traffic_data:
		var tz: float = float(td.z)
		var tdz := _player_z - tz
		if tdz < -110.0 or tdz > 510.0:
			continue
		var tx := WorldBuilder.get_road_x(tz, _curve_seed, _curve_amp, _curve_style) + float(td.lane)
		var tmp := _world_to_radar(tx, tz, center_rx)
		tmp.x = clampf(tmp.x, clip_r.position.x + 6.0, clip_r.end.x - 6.0)
		if clip_r.has_point(tmp):
			draw_circle(tmp, 3.0, Color(0.84, 0.88, 0.92, 0.88))

	# Nearby Opponents (only those within radar range!)
	for rd in _rivals_data:
		var rz: float = float(rd.z)
		var dz := _player_z - rz
		if dz < -115.0 or dz > 510.0:
			continue
		var rx := WorldBuilder.get_road_x(rz, _curve_seed, _curve_amp, _curve_style) + float(rd.lane)
		var mp := _world_to_radar(rx, rz, center_rx)
		mp.x = clampf(mp.x, clip_r.position.x + 6.0, clip_r.end.x - 6.0)
		if clip_r.has_point(mp):
			var col: Color = rd.get("color", Color(1.0, 0.45, 0.18))
			draw_circle(mp, 4.6, Color(0.03, 0.04, 0.07, 0.95))
			draw_circle(mp, 3.4, col)

	# Nearby Police cars (flashing red/blue)
	var p_red := (int(_blink_t * 7.0) % 2 == 0)
	var p_col := Color(1.0, 0.16, 0.16) if p_red else Color(0.16, 0.56, 1.0)
	for pd in _police_data:
		var pz: float = float(pd.z)
		var dz := _player_z - pz
		if dz < -115.0 or dz > 510.0:
			continue
		var px := WorldBuilder.get_road_x(pz, _curve_seed, _curve_amp, _curve_style) + float(pd.lane)
		var mp := _world_to_radar(px, pz, center_rx)
		mp.x = clampf(mp.x, clip_r.position.x + 6.0, clip_r.end.x - 6.0)
		if clip_r.has_point(mp):
			draw_circle(mp, 5.2, Color(1, 1, 1, 0.95))
			draw_circle(mp, 3.8, p_col)

	# Player Chevron Arrow (drawn LAST on top near lower-center!)
	var pmp := _world_to_radar(center_rx + _player_lane, _player_z, center_rx)
	pmp.x = clampf(pmp.x, clip_r.position.x + 8.0, clip_r.end.x - 8.0)
	var tri := PackedVector2Array([
		pmp + Vector2(0, -8.5),
		pmp + Vector2(-6.2, 6.2),
		pmp + Vector2(0, 3.0),
		pmp + Vector2(6.2, 6.2)
	])
	draw_colored_polygon(tri, Color(1.0, 0.52, 0.08, 1.0))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(1.0, 1.0, 1.0, 0.98), 1.8, true)
