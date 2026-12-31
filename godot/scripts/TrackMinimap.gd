extends Control
class_name TrackMinimap

var _track_len: float = 9500.0
var _curve_seed: float = 1.0
var _curve_amp: float = 70.0
var _curve_style: int = 0
var _configured: bool = false

var _is_night: bool = false
var _has_ocean: bool = true
var _has_city: bool = true
var _is_desert: bool = false
var _has_heli: bool = false

var _player_z: float = -4.0
var _player_lane: float = -3.8
var _player_yaw: float = 0.0
var _rivals_data: Array = []   # [{z, lane, color}]
var _police_data: Array = []   # [{z, lane}]
var _traffic_data: Array = []  # [{z, lane}]
var _blink_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func configure_track(level_cfg: Dictionary) -> void:
	_track_len = maxf(500.0, float(level_cfg.get("track_length", 9500.0)))
	_curve_seed = float(level_cfg.get("curve_seed", 1.37))
	_curve_amp = float(level_cfg.get("curve_amp", 72.0))
	_curve_style = int(level_cfg.get("curve_style", 0))
	var biome: Dictionary = level_cfg.get("biome", {})
	_is_night = bool(biome.get("night", false))
	_has_ocean = bool(biome.get("ocean", true))
	_has_city = bool(biome.get("city", true))
	_is_desert = (str(biome.get("terrain_tex", "grass")) == "sand")
	_has_heli = bool(level_cfg.get("has_heli", false))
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
	var view_behind := 115.0
	var view_ahead := 480.0
	var dz_ahead := _player_z - wz
	var pad_top := 28.0
	var pad_bot := 12.0
	var h := maxf(40.0, size.y - pad_top - pad_bot)
	var frac_y := (dz_ahead + view_behind) / (view_ahead + view_behind)
	var py := pad_top + (1.0 - frac_y) * h
	var px := size.x * 0.5 + (wx - center_rx) * 0.92
	return Vector2(px, py)

func _draw_rounded_frame(rect: Rect2, fill: Color, border: Color, border_w: float = 2.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(int(border_w))
	sb.set_corner_radius_all(12)
	draw_style_box(sb, rect)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Modern Forza/PUBG rounded tactical satellite frame
	var bg_col := Color(0.05, 0.11, 0.18, 0.92) if _is_night else (Color(0.24, 0.21, 0.14, 0.90) if _is_desert else Color(0.11, 0.24, 0.15, 0.90))
	_draw_rounded_frame(r, bg_col, Color(0.22, 0.85, 1.0, 0.88), 2.0)

	var clip_r := Rect2(Vector2(4, 26), Vector2(size.x - 8, size.y - 30))

	if _configured:
		var center_rx := WorldBuilder.get_road_x(_player_z, _curve_seed, _curve_amp, _curve_style)

		# 1) Realistic Satellite Biome Backdrop: Ocean water on left + Terrain contours + City block footprints!
		if _has_ocean:
			var sea_poly := PackedVector2Array()
			sea_poly.append(Vector2(clip_r.position.x, clip_r.end.y))
			sea_poly.append(Vector2(clip_r.position.x, clip_r.position.y))
			for si in range(17):
				var f := float(si) / 16.0
				var wz := (_player_z - 480.0) + f * 595.0
				var rx := WorldBuilder.get_road_x(wz, _curve_seed, _curve_amp, _curve_style)
				var sp := _world_to_radar(rx - 15.0, wz, center_rx)
				sp.x = clampf(sp.x, clip_r.position.x + 2.0, clip_r.end.x - 2.0)
				sp.y = clampf(sp.y, clip_r.position.y, clip_r.end.y)
				sea_poly.append(sp)
			var sea_col := Color(0.04, 0.12, 0.26, 0.92) if _is_night else Color(0.08, 0.34, 0.56, 0.88)
			draw_colored_polygon(sea_poly, sea_col)
			# Coastal shoreline foam accent
			var shore := PackedVector2Array()
			for si in range(2, sea_poly.size()):
				shore.append(sea_poly[si])
			if shore.size() >= 2:
				draw_polyline(shore, Color(0.55, 0.88, 1.0, 0.50) if not _is_night else Color(0.18, 0.55, 0.85, 0.40), 2.0, true)

		# Satellite terrain topographic contour bands & city building footprints scrolling with player_z
		var block_step := 55.0
		var first_b := int(floor((_player_z - 480.0) / block_step))
		var last_b := int(ceil((_player_z + 115.0) / block_step))
		var b_col := Color(0.16, 0.28, 0.46, 0.55) if _is_night else (Color(0.36, 0.31, 0.22, 0.45) if _is_desert else Color(0.16, 0.34, 0.20, 0.52))
		var city_col := Color(0.28, 0.52, 0.82, 0.55) if _is_night else Color(0.45, 0.54, 0.62, 0.45)
		for bi in range(first_b, last_b + 1):
			var wz := float(bi) * block_step
			var rx := WorldBuilder.get_road_x(wz, _curve_seed, _curve_amp, _curve_style)
			# Right hillside contour patch
			var rp := _world_to_radar(rx + 28.0, wz, center_rx)
			if clip_r.has_point(rp):
				var bw := 16.0 + float(absi(bi * 7) % 14)
				var bh := 12.0 + float(absi(bi * 11) % 10)
				draw_rect(Rect2(rp - Vector2(bw * 0.3, bh * 0.5), Vector2(bw, bh)), b_col, true)
			# Left skyline city block footprints
			if _has_city:
				var cp := _world_to_radar(rx - 38.0, wz, center_rx)
				if clip_r.has_point(cp):
					var cw := 10.0 + float(absi(bi * 5) % 10)
					var ch := 10.0 + float(absi(bi * 13) % 10)
					draw_rect(Rect2(cp - Vector2(cw * 0.5, ch * 0.5), Vector2(cw, ch)), city_col, true)

		# 2) Subtle Tactical Radar Coordinate Grid & Range Rings
		var grid_col := Color(0.35, 0.85, 1.0, 0.11)
		for gx in range(1, 4):
			var x := clip_r.position.x + clip_r.size.x * (float(gx) / 4.0)
			draw_line(Vector2(x, clip_r.position.y), Vector2(x, clip_r.end.y), grid_col, 1.0)
		for gy in range(1, 5):
			var y := clip_r.position.y + clip_r.size.y * (float(gy) / 5.0)
			draw_line(Vector2(clip_r.position.x, y), Vector2(clip_r.end.x, y), grid_col, 1.0)

		var pmp_ring := _world_to_radar(center_rx + _player_lane, _player_z, center_rx)
		pmp_ring.x = clampf(pmp_ring.x, clip_r.position.x + 12.0, clip_r.end.x - 12.0)
		draw_arc(pmp_ring, 28.0, 0.0, TAU, 28, Color(0.24, 0.86, 1.0, 0.20), 1.2, true)
		draw_arc(pmp_ring, 56.0, 0.0, TAU, 32, Color(0.24, 0.86, 1.0, 0.13), 1.0, true)

		# 3) True Curved 3D-Styled Highway Ribbon + Shoulder Curbs + Dashed Center Line + Cyan GPS Route Ahead!
		var pts := PackedVector2Array()
		var ahead_pts := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var f := float(i) / float(steps)
			var wz := (_player_z + 115.0) - f * 595.0
			if wz > 20.0 or wz < -_track_len - 40.0:
				continue
			var rx := WorldBuilder.get_road_x(wz, _curve_seed, _curve_amp, _curve_style)
			var mp := _world_to_radar(rx, wz, center_rx)
			mp.x = clampf(mp.x, clip_r.position.x + 12.0, clip_r.end.x - 12.0)
			mp.y = clampf(mp.y, clip_r.position.y + 2.0, clip_r.end.y - 2.0)
			pts.append(mp)
			if wz <= _player_z + 2.0:
				ahead_pts.append(mp)

		if pts.size() >= 2:
			# Soft drop shadow under highway ribbon
			var sh_pts := PackedVector2Array()
			for pt in pts:
				sh_pts.append(pt + Vector2(2.0, 2.0))
			draw_polyline(sh_pts, Color(0.0, 0.0, 0.0, 0.48), 26.0, true)
			# Crisp red/white curb border aura + realistic dark asphalt road surface
			draw_polyline(pts, Color(0.92, 0.26, 0.20, 0.82), 24.0, true)
			draw_polyline(pts, Color(0.18, 0.21, 0.26, 0.98), 20.0, true)
			# Glowing cyan GPS navigation route ahead of the player!
			if ahead_pts.size() >= 2:
				draw_polyline(ahead_pts, Color(0.12, 0.88, 1.0, 0.42), 7.5, true)
				draw_polyline(ahead_pts, Color(0.45, 0.98, 1.0, 0.88), 2.4, true)
			# Dashed white highway center divider
			for di in range(0, pts.size() - 1, 2):
				draw_line(pts[di], pts[di + 1], Color(1.0, 1.0, 1.0, 0.48), 1.3, true)

		# 4) Checkered Finish Flag Bar when within 480m ahead!
		if _player_z - (-_track_len) <= 480.0 and _player_z - (-_track_len) >= -115.0:
			var frx := WorldBuilder.get_road_x(-_track_len, _curve_seed, _curve_amp, _curve_style)
			var fp := _world_to_radar(frx, -_track_len, center_rx)
			if clip_r.has_point(fp):
				for ci in range(6):
					var cx := fp.x - 12.0 + float(ci) * 4.0
					draw_rect(Rect2(Vector2(cx, fp.y - 3.0), Vector2(4.0, 3.0)), Color.WHITE if (ci % 2 == 0) else Color.BLACK, true)
					draw_rect(Rect2(Vector2(cx, fp.y), Vector2(4.0, 3.0)), Color.BLACK if (ci % 2 == 0) else Color.WHITE, true)

		# 5) Nearby Civilian Traffic (subtle slate-silver rectangles)
		for td in _traffic_data:
			var tz: float = float(td.z)
			var tdz := _player_z - tz
			if tdz < -105.0 or tdz > 470.0:
				continue
			var tx := WorldBuilder.get_road_x(tz, _curve_seed, _curve_amp, _curve_style) + float(td.lane)
			var tmp := _world_to_radar(tx, tz, center_rx)
			tmp.x = clampf(tmp.x, clip_r.position.x + 8.0, clip_r.end.x - 8.0)
			if clip_r.has_point(tmp):
				draw_rect(Rect2(tmp - Vector2(2.2, 3.2), Vector2(4.4, 6.4)), Color(0.82, 0.86, 0.92, 0.85), true)

		# 6) Nearby Opponents (sleek bordered racer dots)
		for rd in _rivals_data:
			var rz: float = float(rd.z)
			var dz := _player_z - rz
			if dz < -110.0 or dz > 470.0:
				continue
			var rx := WorldBuilder.get_road_x(rz, _curve_seed, _curve_amp, _curve_style) + float(rd.lane)
			var mp := _world_to_radar(rx, rz, center_rx)
			mp.x = clampf(mp.x, clip_r.position.x + 8.0, clip_r.end.x - 8.0)
			if clip_r.has_point(mp):
				var col: Color = rd.get("color", Color(1.0, 0.45, 0.18))
				draw_circle(mp, 5.0, Color(0.02, 0.03, 0.06, 0.95))
				draw_circle(mp, 3.6, col)

		# 7) Nearby Police Interceptors (flashing red/blue siren pulse!)
		var p_red := (int(_blink_t * 8.0) % 2 == 0)
		var p_col := Color(1.0, 0.15, 0.15) if p_red else Color(0.16, 0.58, 1.0)
		for pd in _police_data:
			var pz: float = float(pd.z)
			var dz := _player_z - pz
			if dz < -110.0 or dz > 470.0:
				continue
			var px := WorldBuilder.get_road_x(pz, _curve_seed, _curve_amp, _curve_style) + float(pd.lane)
			var mp := _world_to_radar(px, pz, center_rx)
			mp.x = clampf(mp.x, clip_r.position.x + 8.0, clip_r.end.x - 8.0)
			if clip_r.has_point(mp):
				draw_circle(mp, 7.5, Color(p_col.r, p_col.g, p_col.b, 0.30))
				draw_circle(mp, 4.8, Color(1, 1, 1, 0.96))
				draw_circle(mp, 3.4, p_col)

		# 8) Helicopter Radar Sweep Icon (Levels 81-100!)
		if _has_heli:
			var h_pos := Vector2(clip_r.position.x + clip_r.size.x * 0.5 + sin(_blink_t * 1.4) * 18.0, clip_r.position.y + 30.0)
			draw_circle(h_pos, 9.0, Color(1.0, 0.22, 0.12, 0.22))
			var ang := _blink_t * 8.0
			var r1 := Vector2(cos(ang), sin(ang)) * 7.5
			var r2 := Vector2(-sin(ang), cos(ang)) * 7.5
			draw_line(h_pos - r1, h_pos + r1, Color(1.0, 0.85, 0.25, 0.95), 1.8, true)
			draw_line(h_pos - r2, h_pos + r2, Color(1.0, 0.85, 0.25, 0.95), 1.8, true)
			draw_circle(h_pos, 3.0, Color(1.0, 0.25, 0.18, 1.0))

		# 9) Sleek Player 3D Navigation Chevron + Translucent Forward View Cone!
		var pmp := _world_to_radar(center_rx + _player_lane, _player_z, center_rx)
		pmp.x = clampf(pmp.x, clip_r.position.x + 12.0, clip_r.end.x - 12.0)
		var cone := PackedVector2Array([
			pmp,
			pmp + Vector2(-18.0, -34.0),
			pmp + Vector2(18.0, -34.0)
		])
		draw_colored_polygon(cone, Color(0.20, 0.92, 1.0, 0.18))
		var tri := PackedVector2Array([
			pmp + Vector2(0, -10.5),
			pmp + Vector2(-7.2, 6.8),
			pmp + Vector2(0, 3.2),
			pmp + Vector2(7.2, 6.8)
		])
		draw_colored_polygon(tri, Color(1.0, 0.56, 0.08, 1.0))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(1.0, 1.0, 1.0, 0.98), 1.9, true)

	# Modern Header Bar + Compass Badge ("N")
	draw_rect(Rect2(Vector2(2, 2), Vector2(size.x - 4, 24)), Color(0.04, 0.09, 0.17, 0.92), true)
	draw_line(Vector2(2, 26), Vector2(size.x - 2, 26), Color(0.20, 0.82, 1.0, 0.55), 1.2)
	var font := ThemeDB.fallback_font
	if font != null:
		var rem_km := maxf(0.0, (_track_len + _player_z) / 1000.0)
		draw_string(font, Vector2(8, 18), "SAT-GPS", HORIZONTAL_ALIGNMENT_LEFT, 70, 11, Color(0.32, 0.94, 1.0))
		# Compass N pill
		draw_circle(Vector2(size.x * 0.52, 14), 7.5, Color(0.96, 0.30, 0.16, 0.90))
		draw_string(font, Vector2(size.x * 0.52 - 4.0, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, 12, 10, Color(1, 1, 1))
		draw_string(font, Vector2(size.x - 58, 18), "%.1fkm" % rem_km, HORIZONTAL_ALIGNMENT_RIGHT, 52, 10, Color(1.0, 0.88, 0.34))
