extends Control
class_name TrackMinimap

var _track_pts: PackedVector2Array = PackedVector2Array()
var _track_len: float = 9500.0
var _curve_seed: float = 1.0
var _curve_amp: float = 70.0
var _curve_style: int = 0
var _style_name: String = "COASTAL BENDS"

var _min_x: float = -100.0
var _max_x: float = 100.0
var _player_z: float = 0.0
var _player_lane: float = 0.0
var _player_yaw: float = 0.0
var _rivals_data: Array = []   # [{z, lane, color}]
var _police_data: Array = []   # [{z, lane}]
var _blink_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure_track(level_cfg: Dictionary) -> void:
	_track_len = maxf(500.0, float(level_cfg.get("track_length", 9500.0)))
	_curve_seed = float(level_cfg.get("curve_seed", 1.37))
	_curve_amp = float(level_cfg.get("curve_amp", 72.0))
	_curve_style = int(level_cfg.get("curve_style", 0))
	_style_name = str(level_cfg.get("curve_style_name", "COASTAL BENDS")).to_upper()

	# Sample actual curved track centerline from z=0 to z=-track_len
	var samples := 120
	var raw_x: Array[float] = []
	_min_x = 1e9
	_max_x = -1e9
	for i in range(samples + 1):
		var frac := float(i) / float(samples)
		var z := -frac * _track_len
		var rx := WorldBuilder.get_road_x(z, _curve_seed, _curve_amp, _curve_style)
		raw_x.append(rx)
		_min_x = minf(_min_x, rx)
		_max_x = maxf(_max_x, rx)

	# Ensure comfortable horizontal range so gentle and sharp tracks both look crisp
	var span := maxf(80.0, _max_x - _min_x)
	var mid := (_min_x + _max_x) * 0.5
	_min_x = mid - span * 0.58
	_max_x = mid + span * 0.58

	_track_pts = PackedVector2Array()
	for i in range(samples + 1):
		var frac := float(i) / float(samples)
		_track_pts.append(_world_to_map(raw_x[i], -frac * _track_len))
	queue_redraw()

func update_cars(p_z: float, p_lane: float, p_yaw: float, rivals_arr: Array, police_arr: Array, dt: float) -> void:
	_player_z = p_z
	_player_lane = p_lane
	_player_yaw = p_yaw
	_rivals_data = rivals_arr
	_police_data = police_arr
	_blink_t += dt
	queue_redraw()

func _world_to_map(wx: float, wz: float) -> Vector2:
	var pad_x := 18.0
	var pad_top := 30.0
	var pad_bot := 16.0
	var w := maxf(40.0, size.x - pad_x * 2.0)
	var h := maxf(40.0, size.y - pad_top - pad_bot)
	var nx := clampf((wx - _min_x) / maxf(1.0, _max_x - _min_x), 0.0, 1.0)
	var nz := clampf(-wz / _track_len, 0.0, 1.0)
	# Bottom = Start (z=0), Top = Finish (z=-track_len)
	return Vector2(pad_x + nx * w, pad_top + (1.0 - nz) * h)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Sleek dark semi-transparent HUD frame + glowing cyan/amber motorsport border
	draw_rect(r, Color(0.03, 0.05, 0.09, 0.78), true)
	draw_rect(r.grow(-1.0), Color(0.16, 0.78, 1.0, 0.72), false, 2.0)
	draw_rect(Rect2(Vector2(2, 2), Vector2(size.x - 4, 22)), Color(0.06, 0.14, 0.24, 0.85), true)

	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(8, 17), "TRACK MAP", HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, 11, Color(0.32, 0.90, 1.0))

	if _track_pts.size() < 2:
		return

	# Rebuild mapped points dynamically in case layout resized
	var pts := PackedVector2Array()
	var samples := 90
	for i in range(samples + 1):
		var frac := float(i) / float(samples)
		var z := -frac * _track_len
		var rx := WorldBuilder.get_road_x(z, _curve_seed, _curve_amp, _curve_style)
		pts.append(_world_to_map(rx, z))

	# Track road outer glow/casing + weathered slate road center ribbon
	draw_polyline(pts, Color(0.08, 0.28, 0.42, 0.92), 9.0, true)
	draw_polyline(pts, Color(0.62, 0.72, 0.82, 0.95), 5.0, true)
	draw_polyline(pts, Color(0.95, 0.98, 1.0, 0.45), 1.4, true)

	# Start marker (bottom, emerald green) & Finish marker (top, checkered gold)
	var start_pt := pts[0]
	var finish_pt := pts[pts.size() - 1]
	draw_line(start_pt + Vector2(-8, 0), start_pt + Vector2(8, 0), Color(0.18, 0.95, 0.45), 3.0)
	draw_circle(finish_pt, 5.5, Color(1.0, 0.82, 0.12))
	draw_circle(finish_pt, 3.0, Color(0.08, 0.10, 0.14))

	# Opponent cars (all 9 live moving dots!)
	for rd in _rivals_data:
		var rz: float = float(rd.z)
		var rx := WorldBuilder.get_road_x(rz, _curve_seed, _curve_amp, _curve_style) + float(rd.lane) * 0.45
		var mp := _world_to_map(rx, rz)
		var col: Color = rd.get("color", Color(1.0, 0.45, 0.18))
		draw_circle(mp, 4.2, Color(0.04, 0.05, 0.08, 0.9))
		draw_circle(mp, 3.1, col)

	# Police cars (flashing red/blue dots on Levels 11–100)
	var p_red := (int(_blink_t * 7.0) % 2 == 0)
	var p_col := Color(1.0, 0.16, 0.16) if p_red else Color(0.16, 0.56, 1.0)
	for pd in _police_data:
		var pz: float = float(pd.z)
		var px := WorldBuilder.get_road_x(pz, _curve_seed, _curve_amp, _curve_style) + float(pd.lane) * 0.45
		var mp := _world_to_map(px, pz)
		draw_circle(mp, 4.8, Color(1, 1, 1, 0.9))
		draw_circle(mp, 3.6, p_col)

	# Player car (drawn LAST on top — bright glowing orange/cyan arrow with crisp white outline!)
	var prx := WorldBuilder.get_road_x(_player_z, _curve_seed, _curve_amp, _curve_style) + _player_lane * 0.45
	var pmp := _world_to_map(prx, _player_z)
	draw_circle(pmp, 7.2, Color(0.15, 0.92, 1.0, 0.35))
	draw_circle(pmp, 5.6, Color(1.0, 1.0, 1.0, 0.98))
	draw_circle(pmp, 4.1, Color(1.0, 0.48, 0.08, 1.0))
