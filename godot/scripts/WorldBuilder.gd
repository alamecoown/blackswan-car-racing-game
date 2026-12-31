extends RefCounted
class_name WorldBuilder

static func get_road_x(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	# First 260m is 100% DEAD STRAIGHT for an orderly, iconic 2x5 Motorsport Starting Grid!
	var d := maxf(0.0, -z - 260.0)
	if d <= 0.0:
		return 0.0
	var seg_len := 820.0
	var seg_idx := int(floor(d / seg_len))
	var local_d := fmod(d, seg_len)
	var x := 0.0
	for k in range(seg_idx):
		x += _sector_delta_x(k, seed_val, amp, style)
	if local_d > 300.0:
		var t := clampf((local_d - 300.0) / 520.0, 0.0, 1.0)
		var smooth := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		x += _sector_delta_x(seg_idx, seed_val, amp, style) * smooth
	return x

static func _sector_delta_x(k: int, seed_val: float, amp: float, style: int) -> float:
	var h := sin(float(k + 1) * 1.91 + seed_val * 2.13 + float(style) * 1.17)
	var dir := 1.0 if h >= 0.0 else -1.0
	if k % 3 == 2:
		dir = -dir
	var mag := (0.48 + 0.42 * absf(cos(float(k) * 1.37 + seed_val))) * minf(amp, 95.0)
	return dir * mag

static func get_road_heading(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	var x0 := get_road_x(z, seed_val, amp, style)
	var x1 := get_road_x(z - 12.0, seed_val, amp, style)
	return atan2(x0 - x1, 12.0)

static func get_road_curvature(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	var xm := get_road_x(z + 10.0, seed_val, amp, style)
	var x0 := get_road_x(z, seed_val, amp, style)
	var xp := get_road_x(z - 10.0, seed_val, amp, style)
	return (xp - 2.0 * x0 + xm) / 100.0

static var _light_pool_tex: ImageTexture = null

static func _get_light_pool_tex() -> ImageTexture:
	if _light_pool_tex != null:
		return _light_pool_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var ny := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var nx := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(nx * nx + ny * ny)
			var falloff := clampf(1.0 - r, 0.0, 1.0)
			var alpha := falloff * falloff * (1.25 - 0.25 * r)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	_light_pool_tex = ImageTexture.create_from_image(img)
	return _light_pool_tex

static func setup_environment(world_env: WorldEnvironment, sun: DirectionalLight3D, biome: Dictionary, quality: String) -> void:
	var is_night: bool = bool(biome.get("night", false))
	var is_dusk: bool = bool(biome.get("dusk", false))
	var is_morning: bool = bool(biome.get("is_morning", false))
	var is_showroom: bool = bool(biome.get("showroom", false))
	var is_low: bool = (quality == "LOW")
	var is_ultra: bool = (quality == "ULTRA") and (not GameData.is_budget_android())

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	if is_low:
		sky.radiance_size = Sky.RADIANCE_SIZE_32
	elif is_ultra or is_showroom:
		sky.radiance_size = Sky.RADIANCE_SIZE_128
	else:
		sky.radiance_size = Sky.RADIANCE_SIZE_64

	var sky_mat := PanoramaSkyMaterial.new()
	var hdr_path: String = biome.get("hdri", "res://assets/hdri/coastal_day_2026.jpg")
	if ResourceLoader.exists(hdr_path):
		sky_mat.panorama = load(hdr_path)
	if is_showroom:
		sky_mat.energy_multiplier = 0.85
	else:
		sky_mat.energy_multiplier = float(biome.get("sky_energy", 1.08)) * (0.96 if not is_night else 0.90)
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if is_showroom:
		env.ambient_light_energy = 0.55
	elif is_night:
		env.ambient_light_energy = 0.88
	elif is_dusk:
		env.ambient_light_energy = 0.80
	elif is_morning:
		env.ambient_light_energy = 0.66
	else:
		env.ambient_light_energy = 0.60
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05 if is_showroom else (1.16 if is_night else (1.08 if is_dusk else (1.04 if is_morning else 1.02)))
	env.tonemap_white = 5.4

	# Adaptive 4-Tier Quality:
	# - LOW / MEDIUM / HIGH / Budget Android: ZERO shadow FBOs, ZERO Glow/Adjustment FBOs (VRAM <= 65MB!)
	# - ULTRA (4GB+ Modern Android / Desktop): Crisp single-cascade shadows + subtle HDR LED bloom!
	env.adjustment_enabled = false
	if is_ultra:
		env.glow_enabled = true
		env.glow_hdr_threshold = 1.28
		env.glow_intensity = 0.36
		env.glow_bloom = 0.09
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	else:
		env.glow_enabled = false

	env.fog_enabled = not is_showroom
	if env.fog_enabled:
		env.fog_light_color = biome.get("fog_color", Color(0.58, 0.79, 0.96))
		env.fog_density = float(biome.get("fog_density", 0.00050)) * (1.35 if is_low else 1.0)
		env.fog_sky_affect = 0.24

	world_env.environment = env

	sun.light_color = biome.get("sun_color", Color(1.0, 0.97, 0.92))
	if is_showroom:
		sun.light_energy = 1.45
	elif is_night:
		sun.light_energy = 1.28
	elif is_dusk:
		sun.light_energy = clampf(float(biome.get("sun_energy", 1.75)) * 0.90, 1.32, 1.66)
	else:
		sun.light_energy = clampf(float(biome.get("sun_energy", 1.8)) * 0.88, 1.35, 1.68)
	sun.rotation_degrees = Vector3(float(biome.get("sun_pitch", -34.0)), float(biome.get("sun_yaw", 38.0)), 0.0)

	if is_ultra:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 75.0
		sun.shadow_opacity = 0.68
		sun.shadow_bias = 0.06
	else:
		sun.shadow_enabled = false
		sun.directional_shadow_max_distance = 0.0

static func build_race_track(parent: Node3D, level_cfg: Dictionary, quality: String = "HIGH") -> void:
	var biome: Dictionary = level_cfg.biome
	var track_len: float = float(level_cfg.track_length)
	var seed_val: float = float(level_cfg.curve_seed)
	var amp: float = float(level_cfg.curve_amp)
	var style: int = int(level_cfg.get("curve_style", 0))
	var is_night: bool = bool(biome.get("night", false))
	var is_dusk: bool = bool(biome.get("dusk", false))
	var has_streetlights: bool = bool(biome.get("streetlights", is_night or is_dusk))
	var is_desert: bool = (biome.get("terrain_tex", "grass") == "sand")
	var region_theme: String = str(biome.get("region_theme", ""))
	var road_env: String = str(biome.get("road_env", "highway_scenic"))
	var loc_upper: String = str(biome.get("location", "SUHAILA")).to_upper()
	var road_half_w := 12.0

	# --- 1. Curved 2026 HD PBR Highway Asphalt Mesh (Albedo + Normal + Roughness + Wet Night Sheen!) ---
	var road_st := SurfaceTool.new()
	road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_len := 16.0 if quality == "ULTRA" else 24.0
	var num_segs := int((track_len + 360.0) / seg_len)
	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp, style)
		var x1 := get_road_x(z1, seed_val, amp, style)
		var v0 := float(i) * 0.90
		var v1 := float(i + 1) * 0.90

		var p00 := Vector3(x0 - road_half_w, 0.0, z0)
		var p10 := Vector3(x0 + road_half_w, 0.0, z0)
		var p01 := Vector3(x1 - road_half_w, 0.0, z1)
		var p11 := Vector3(x1 + road_half_w, 0.0, z1)

		road_st.set_normal(Vector3.UP)
		road_st.set_uv(Vector2(0.0, v0)); road_st.add_vertex(p00)
		road_st.set_uv(Vector2(0.0, v1)); road_st.add_vertex(p01)
		road_st.set_uv(Vector2(1.0, v0)); road_st.add_vertex(p10)

		road_st.set_uv(Vector2(1.0, v0)); road_st.add_vertex(p10)
		road_st.set_uv(Vector2(0.0, v1)); road_st.add_vertex(p01)
		road_st.set_uv(Vector2(1.0, v1)); road_st.add_vertex(p11)

	var road_mesh := MeshInstance3D.new()
	road_mesh.name = "HighwayAsphalt"
	road_mesh.mesh = road_st.commit()
	var road_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/asphalt_2026_diff.jpg"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_2026_diff.jpg")
	elif ResourceLoader.exists("res://assets/textures/asphalt_realistic_v83.png"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_realistic_v83.png")
	if ResourceLoader.exists("res://assets/textures/asphalt_2026_nor.jpg"):
		road_mat.normal_enabled = true
		road_mat.normal_texture = load("res://assets/textures/asphalt_2026_nor.jpg")
		road_mat.normal_scale = 1.05
	if ResourceLoader.exists("res://assets/textures/asphalt_2026_rough.jpg"):
		road_mat.roughness_texture = load("res://assets/textures/asphalt_2026_rough.jpg")
		road_mat.roughness = 0.48 if is_night else 0.88
	else:
		road_mat.roughness = 0.46 if is_night else 0.72
	road_mat.albedo_color = Color(0.68, 0.72, 0.80) if is_night else Color(0.76, 0.78, 0.82)
	road_mat.metallic = 0.24 if is_night else 0.08
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	parent.add_child(road_mesh)

	# --- 2. Crisp Lane Dividers + 3D BEVELED Red/White PBR FIA Racing Curbs + Weathered PBR Concrete Barriers ---
	var lane_st := SurfaceTool.new(); lane_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_st := SurfaceTool.new(); curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verge_st := SurfaceTool.new(); verge_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap_st := SurfaceTool.new(); cap_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp, style)
		var x1 := get_road_x(z1, seed_val, amp, style)
		var uv_v0 := float(i) * 1.0
		var uv_v1 := float(i + 1) * 1.0

		# Crisp dashed lane lines
		if i % 2 == 0:
			for lx in [-4.0, 0.0, 4.0]:
				_add_quad_uv(lane_st,
					Vector3(x0 + lx - 0.11, 0.035, z0), Vector3(x0 + lx + 0.11, 0.035, z0),
					Vector3(x1 + lx - 0.11, 0.035, z1), Vector3(x1 + lx + 0.11, 0.035, z1),
					Vector3.UP, 0.0, 1.0, uv_v0, uv_v1)

		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			# Solid white edge line
			var ex: float = s_f * (road_half_w - 1.25)
			_add_quad_uv(lane_st,
				Vector3(x0 + ex - 0.10, 0.035, z0), Vector3(x0 + ex + 0.10, 0.035, z0),
				Vector3(x1 + ex - 0.10, 0.035, z1), Vector3(x1 + ex + 0.10, 0.035, z1),
				Vector3.UP, 0.0, 1.0, uv_v0, uv_v1)

			# TRUE 3D BEVELED RAISED FIA RED/WHITE CURBS (inner ramp + flat top + outer shoulder bevel!)
			var c_in: float = s_f * (road_half_w - 1.05)
			var c_t1: float = s_f * (road_half_w - 0.78)
			var c_t2: float = s_f * (road_half_w - 0.18)
			var c_out: float = s_f * (road_half_w + 0.05)
			var cur_v0 := float(i) * 1.5
			var cur_v1 := float(i + 1) * 1.5
			# Inner sloped bevel rising from asphalt (y=0.01 -> 0.13)
			_add_quad_uv(curb_st,
				Vector3(x0 + c_in, 0.01, z0), Vector3(x0 + c_t1, 0.13, z0),
				Vector3(x1 + c_in, 0.01, z1), Vector3(x1 + c_t1, 0.13, z1),
				Vector3(-s_f * 0.45, 0.89, 0).normalized(), 0.0, 0.28, cur_v0, cur_v1)
			# Top raised curb crown (y=0.13)
			_add_quad_uv(curb_st,
				Vector3(x0 + c_t1, 0.13, z0), Vector3(x0 + c_t2, 0.13, z0),
				Vector3(x1 + c_t1, 0.13, z1), Vector3(x1 + c_t2, 0.13, z1),
				Vector3.UP, 0.28, 0.82, cur_v0, cur_v1)
			# Outer edge dropping into dirt/grass verge
			_add_quad_uv(curb_st,
				Vector3(x0 + c_t2, 0.13, z0), Vector3(x0 + c_out, 0.02, z0),
				Vector3(x1 + c_t2, 0.13, z1), Vector3(x1 + c_out, 0.02, z1),
				Vector3(s_f * 0.45, 0.89, 0).normalized(), 0.82, 1.0, cur_v0, cur_v1)

			# Dirt/Grass shoulder verge strip blending curb cleanly into roadside terrain!
			var v_in: float = s_f * (road_half_w + 0.02)
			var v_out: float = s_f * (road_half_w + 4.8)
			_add_quad_uv(verge_st,
				Vector3(x0 + v_in, -0.02, z0), Vector3(x0 + v_out, -0.18, z0),
				Vector3(x1 + v_in, -0.02, z1), Vector3(x1 + v_out, -0.18, z1),
				Vector3.UP, 0.0, 1.0, uv_v0 * 1.4, uv_v1 * 1.4)

			# Weathered PBR Concrete FIA Safety Barrier (placed cleanly outside the grass verge strip!)
			var rx0: float = x0 + s_f * (road_half_w + 2.15)
			var rx1: float = x1 + s_f * (road_half_w + 2.15)
			_add_quad_uv(rail_st,
				Vector3(rx0, -0.10, z0), Vector3(rx0, 1.08, z0),
				Vector3(rx1, -0.10, z1), Vector3(rx1, 1.08, z1),
				Vector3(-s_f, 0, 0), 0.0, 1.0, uv_v0 * 1.5, uv_v1 * 1.5)
			_add_quad_uv(rail_st,
				Vector3(rx0 - 0.34, 1.08, z0), Vector3(rx0 + 0.34, 1.08, z0),
				Vector3(rx1 - 0.34, 1.08, z1), Vector3(rx1 + 0.34, 1.08, z1),
				Vector3.UP, 0.0, 0.4, uv_v0 * 1.5, uv_v1 * 1.5)
			_add_quad_uv(rail_st,
				Vector3(rx0 + s_f * 0.34, -5.5, z0), Vector3(rx0 + s_f * 0.34, 1.08, z0),
				Vector3(rx1 + s_f * 0.34, -5.5, z1), Vector3(rx1 + s_f * 0.34, 1.08, z1),
				Vector3(s_f, 0, 0), 0.0, 1.0, uv_v0 * 1.5, uv_v1 * 1.5)
			# Brushed metallic double guardrail strip along barrier
			_add_quad_uv(cap_st,
				Vector3(rx0 - s_f * 0.05, 0.66, z0), Vector3(rx0 - s_f * 0.05, 0.92, z0),
				Vector3(rx1 - s_f * 0.05, 0.66, z1), Vector3(rx1 - s_f * 0.05, 0.92, z1),
				Vector3(-s_f, 0, 0), 0.0, 1.0, uv_v0, uv_v1)

	var lane_mesh := MeshInstance3D.new(); lane_mesh.mesh = lane_st.commit()
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.96, 0.97, 1.0); lane_mat.roughness = 0.35; lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if is_night:
		lane_mat.emission_enabled = true; lane_mat.emission = Color(0.55, 0.68, 0.90); lane_mat.emission_energy_multiplier = 0.42
	lane_mesh.material_override = lane_mat
	parent.add_child(lane_mesh)

	var curb_mesh := MeshInstance3D.new(); curb_mesh.name = "BeveledFIACurbs"; curb_mesh.mesh = curb_st.commit()
	var curb_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/curb_2026_diff.jpg"):
		curb_mat.albedo_texture = load("res://assets/textures/curb_2026_diff.jpg")
	if ResourceLoader.exists("res://assets/textures/curb_2026_nor.jpg"):
		curb_mat.normal_enabled = true
		curb_mat.normal_texture = load("res://assets/textures/curb_2026_nor.jpg")
		curb_mat.normal_scale = 0.90
	curb_mat.roughness = 0.56; curb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	curb_mesh.material_override = curb_mat
	parent.add_child(curb_mesh)

	var verge_mesh := MeshInstance3D.new(); verge_mesh.name = "GrassVergeStrip"; verge_mesh.mesh = verge_st.commit()
	var verge_mat := StandardMaterial3D.new()
	if not is_desert and ResourceLoader.exists("res://assets/textures/grass_2026_diff.jpg"):
		verge_mat.albedo_texture = load("res://assets/textures/grass_2026_diff.jpg")
		verge_mat.albedo_color = Color(0.72, 0.80, 0.64)
		if ResourceLoader.exists("res://assets/textures/grass_2026_nor.jpg"):
			verge_mat.normal_enabled = true; verge_mat.normal_texture = load("res://assets/textures/grass_2026_nor.jpg"); verge_mat.normal_scale = 0.95
	elif ResourceLoader.exists("res://assets/textures/terrain_sand_diff.jpg"):
		verge_mat.albedo_texture = load("res://assets/textures/terrain_sand_diff.jpg")
	verge_mat.roughness = 0.86; verge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	verge_mesh.material_override = verge_mat
	parent.add_child(verge_mesh)

	var rail_mesh := MeshInstance3D.new(); rail_mesh.mesh = rail_st.commit()
	var rail_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/concrete_2026_diff.jpg"):
		rail_mat.albedo_texture = load("res://assets/textures/concrete_2026_diff.jpg")
	if ResourceLoader.exists("res://assets/textures/concrete_2026_nor.jpg"):
		rail_mat.normal_enabled = true; rail_mat.normal_texture = load("res://assets/textures/concrete_2026_nor.jpg"); rail_mat.normal_scale = 0.92
	rail_mat.albedo_color = Color(0.84, 0.86, 0.89); rail_mat.roughness = 0.72; rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mesh.material_override = rail_mat
	parent.add_child(rail_mesh)

	var cap_mesh := MeshInstance3D.new(); cap_mesh.mesh = cap_st.commit()
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.76, 0.80, 0.86); cap_mat.metallic = 0.86; cap_mat.roughness = 0.24; cap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cap_mesh.material_override = cap_mat
	parent.add_child(cap_mesh)

	# --- 3. Animated Shimmering Turquoise Ocean (Left) + Sculpted 3D Undulating Coastal Cliffs ---
	var ocean_enabled: bool = bool(biome.get("ocean", true))
	if ocean_enabled:
		var ocean := MeshInstance3D.new()
		ocean.name = "CoastalOcean"
		var om := PlaneMesh.new()
		om.size = Vector2(3200.0, track_len + 2000.0)
		ocean.mesh = om
		ocean.position = Vector3(-1350.0, -4.5, -track_len * 0.5)
		if ResourceLoader.exists("res://assets/shaders/ocean_water.gdshader"):
			var smat := ShaderMaterial.new()
			smat.shader = load("res://assets/shaders/ocean_water.gdshader")
			smat.set_shader_parameter("is_night", 1.0 if is_night else 0.0)
			ocean.material_override = smat
		parent.add_child(ocean)
		_build_ocean_yachts(parent, track_len, seed_val, amp, style)

	_build_coastal_cliffs(parent, track_len, seed_val, amp, style, is_desert, 1.0)
	if not ocean_enabled:
		_build_coastal_cliffs(parent, track_len, seed_val, amp, style, is_desert, -1.0)

	# --- 4. REAL 3D GPU-INSTANCED TRACKSIDE GRASS TUFTS WITH WIND-SWAY SHADER + ROADSIDE ROCKS, TIRE BARRIERS & SPONSOR BOARDS! ---
	_build_trackside_grass_and_props(parent, track_len, seed_val, amp, style, is_desert, is_night, quality, ocean_enabled)

	# --- 5. 2026 Architectural Glass-Facade Skyscrapers ---
	if bool(biome.get("city", true)):
		_build_city_skyline(parent, track_len, is_night, seed_val, amp, style)

	# --- 6. Regional Foliage, Overhead Steel-Truss LED Gantries & Street Lamps ---
	_build_coastal_foliage_and_furniture(parent, track_len, seed_val, amp, style, is_desert, is_night, is_dusk, has_streetlights, region_theme, road_env)

	# --- 6B. v10.6.0 Urban City Shops / Residential Houses & Authentic Country Landmarks ---
	_build_road_env_scenery(parent, track_len, seed_val, amp, style, road_env, region_theme, is_night, is_dusk, ocean_enabled, quality)
	_build_regional_landmarks(parent, track_len, seed_val, amp, style, region_theme, is_night, is_dusk, ocean_enabled, quality)

	# --- 7. 2026 STEPPED 3D STADIUM PAVILIONS (highway_scenic) OR CLEAN OVERHEAD GANTRIES (city_shops / residential so storefronts & chalets shine!) ---
	if road_env == "city_shops" or road_env == "residential":
		var g_start := Node3D.new(); g_start.position = Vector3(get_road_x(-24.0, seed_val, amp, style), 0.0, -24.0); parent.add_child(g_start)
		_build_steel_truss_gantry(g_start, 0.0, "START  •  " + loc_upper, is_night, true)
		var g_fin := Node3D.new(); g_fin.position = Vector3(get_road_x(-track_len, seed_val, amp, style), 0.0, -track_len); parent.add_child(g_fin)
		_build_steel_truss_gantry(g_fin, 0.0, "FINISH  •  " + loc_upper, is_night, false)
		_build_starting_grid_markings(parent)
	else:
		_build_grandstand_complex(parent, -24.0, get_road_x(-24.0, seed_val, amp, style), "START  •  " + loc_upper, is_night, true, quality)
		_build_grandstand_complex(parent, -92.0, get_road_x(-92.0, seed_val, amp, style), loc_upper + "  •  SUHAILA GP", is_night, true, quality)
		_build_starting_grid_markings(parent)
		var mid_z := -1100.0
		var mid_cnt := 0
		var max_mid := 1 if quality == "LOW" else (2 if quality != "ULTRA" else 5)
		while mid_z > -track_len + 400.0 and mid_cnt < max_mid:
			_build_grandstand_complex(parent, mid_z, get_road_x(mid_z, seed_val, amp, style), loc_upper + "  •  BLACKSWAN GP", is_night, false, quality)
			mid_z -= 1200.0
			mid_cnt += 1
		_build_grandstand_complex(parent, -track_len, get_road_x(-track_len, seed_val, amp, style), "FINISH  •  " + loc_upper, is_night, true, quality)

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)

static func _add_quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, u0: float, u1: float, v0: float, v1: float) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(u0, v1)); st.add_vertex(c)
	st.set_uv(Vector2(u1, v0)); st.add_vertex(b)
	st.set_uv(Vector2(u1, v0)); st.add_vertex(b)
	st.set_uv(Vector2(u0, v1)); st.add_vertex(c)
	st.set_uv(Vector2(u1, v1)); st.add_vertex(d)

static func _build_coastal_cliffs(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, side_sign: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_step := 48.0
	var edge_offset := 16.2
	var z_rows := int((track_len + 600.0) / z_step)
	var x_offsets := [-12.0, 1.5, 20.0, 48.0, 92.0, 155.0]

	for r in range(z_rows):
		var z0 := 140.0 - float(r) * z_step
		var z1 := z0 - z_step
		var rx0 := get_road_x(z0, seed_val, amp, style)
		var rx1 := get_road_x(z1, seed_val, amp, style)
		for c in range(x_offsets.size() - 1):
			var d0: float = x_offsets[c]
			var d1: float = x_offsets[c + 1]
			var p00 := Vector3(rx0 + side_sign * (edge_offset + d0), _cliff_h(d0, z0), z0)
			var p10 := Vector3(rx0 + side_sign * (edge_offset + d1), _cliff_h(d1, z0), z0)
			var p01 := Vector3(rx1 + side_sign * (edge_offset + d0), _cliff_h(d0, z1), z1)
			var p11 := Vector3(rx1 + side_sign * (edge_offset + d1), _cliff_h(d1, z1), z1)

			var u0 := float(c) * 2.2; var u1 := float(c + 1) * 2.2
			var v0 := float(r) * 1.8; var v1 := float(r + 1) * 1.8
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

	st.generate_normals()
	var cliff := MeshInstance3D.new()
	cliff.name = "SculptedCoastalCliffs"
	cliff.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	if not is_desert and ResourceLoader.exists("res://assets/textures/grass_2026_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/grass_2026_diff.jpg")
		mat.albedo_color = Color(0.74, 0.80, 0.68)
		if ResourceLoader.exists("res://assets/textures/grass_2026_nor.jpg"):
			mat.normal_enabled = true
			mat.normal_texture = load("res://assets/textures/grass_2026_nor.jpg")
			mat.normal_scale = 1.05
		if ResourceLoader.exists("res://assets/textures/grass_2026_rough.jpg"):
			mat.roughness_texture = load("res://assets/textures/grass_2026_rough.jpg")
			mat.roughness = 0.90
	elif ResourceLoader.exists("res://assets/textures/terrain_sand_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/terrain_sand_diff.jpg")
		if ResourceLoader.exists("res://assets/textures/terrain_sand_nor.jpg"):
			mat.normal_enabled = true
			mat.normal_texture = load("res://assets/textures/terrain_sand_nor.jpg")
			mat.normal_scale = 0.95
		mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cliff.material_override = mat
	parent.add_child(cliff)

static func _cliff_h(dist: float, z: float) -> float:
	if dist < 0.0:
		return -3.2
	var base := pow(dist * 0.045, 1.08) * 7.2 - 1.6
	var ridge := sin(z * 0.011 + dist * 0.06) * (4.2 + dist * 0.08) + cos(z * 0.023 - dist * 0.04) * 2.8
	return maxf(-2.8, base + ridge)

static func _build_crossed_grass_mesh() -> ArrayMesh:
	# 3-plane crossed 3D grass tuft (0 deg, 60 deg, 120 deg) so it looks lush & volumetric from EVERY angle!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.85
	var h := 0.88
	for ang_deg in [0.0, 60.0, 120.0]:
		var rad := deg_to_rad(ang_deg)
		var dx := cos(rad) * w * 0.5
		var dz := sin(rad) * w * 0.5
		var n := Vector3(-sin(rad), 0.35, cos(rad)).normalized()
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(-dx, h, -dz)
		var p3 := Vector3(dx, h, dz)
		_add_quad_uv(st, p2, p3, p0, p1, n, 0.0, 1.0, 0.0, 1.0)
	return st.commit()

static func _build_trackside_grass_and_props(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, is_night: bool, quality: String, ocean_enabled: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026101

	# 1) REAL 3D GPU-INSTANCED TRACKSIDE GRASS TUFTS WITH WIND-SWAY SHADER (1 draw call!)
	var target_tufts := 0
	if quality == "MEDIUM":
		target_tufts = 900
	elif quality == "HIGH":
		target_tufts = 1150
	elif quality == "ULTRA":
		target_tufts = 2500

	if target_tufts > 0 and not is_desert:
		var grass_mm := MultiMesh.new()
		grass_mm.transform_format = MultiMesh.TRANSFORM_3D
		grass_mm.mesh = _build_crossed_grass_mesh()
		grass_mm.instance_count = target_tufts
		var placed := 0
		# Extra-dense lush grass tufts along the first 350m (starting straight & close-up edge!) + full course verges!
		var hero_count := mini(target_tufts / 3, 620)
		for i in range(hero_count):
			var gz := 35.0 - float(i) * (390.0 / float(hero_count)) + rng.randf_range(-0.6, 0.6)
			var rx := get_road_x(gz, seed_val, amp, style)
			var side := -1.0 if (i % 2 == 0) else 1.0
			var lat := 12.15 + rng.randf_range(0.05, 1.75)
			var gy := -0.04
			var sc := Vector3(rng.randf_range(0.75, 1.35), rng.randf_range(0.68, 1.28), rng.randf_range(0.75, 1.35))
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(sc)
			grass_mm.set_instance_transform(placed, Transform3D(b, Vector3(rx + side * lat, gy, gz)))
			placed += 1

		# Remaining tufts distributed along both highway verges & right hillside all the way to the finish!
		var rem := target_tufts - placed
		for j in range(rem):
			var gz := -20.0 - float(j) * (track_len / float(maxi(1, rem))) + rng.randf_range(-4.0, 4.0)
			var rx := get_road_x(gz, seed_val, amp, style)
			var on_hill := (j % 3 == 0)
			var side := 1.0 if (on_hill or (j % 2 == 1)) else -1.0
			var lat := (12.2 + rng.randf_range(0.1, 1.75)) if not on_hill else (17.5 + rng.randf_range(0.5, 14.0))
			var gy := -0.04 if not on_hill else _cliff_h(lat - 16.2, gz)
			var sc := Vector3(rng.randf_range(0.85, 1.55), rng.randf_range(0.75, 1.45), rng.randf_range(0.85, 1.55))
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(sc)
			grass_mm.set_instance_transform(placed, Transform3D(b, Vector3(rx + side * lat, gy, gz)))
			placed += 1

		var grass_mmi := MultiMeshInstance3D.new()
		grass_mmi.name = "TracksideGrass3D"
		grass_mmi.multimesh = grass_mm
		grass_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ResourceLoader.exists("res://assets/shaders/grass_wind_2026.gdshader") and ResourceLoader.exists("res://assets/textures/grass_tuft_2026.png"):
			var gsh := ShaderMaterial.new()
			gsh.shader = load("res://assets/shaders/grass_wind_2026.gdshader")
			gsh.set_shader_parameter("albedo_tex", load("res://assets/textures/grass_tuft_2026.png"))
			gsh.set_shader_parameter("tint_color", Color(0.55, 0.72, 0.58, 1.0) if is_night else Color(0.98, 1.0, 0.90, 1.0))
			gsh.set_shader_parameter("root_blend", Color(0.14, 0.24, 0.12, 1.0) if is_night else Color(0.24, 0.42, 0.15, 1.0))
			grass_mmi.material_override = gsh
		else:
			var gmat := StandardMaterial3D.new()
			if ResourceLoader.exists("res://assets/textures/grass_tuft_2026.png"):
				gmat.albedo_texture = load("res://assets/textures/grass_tuft_2026.png")
				gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				gmat.alpha_scissor_threshold = 0.38
			gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			gmat.roughness = 0.75
			grass_mmi.material_override = gmat
		parent.add_child(grass_mmi)

	# 2) ROADSIDE RED-WHITE TIRE BARRIER STACKS (1 draw call!)
	var tire_count := 36 if quality == "LOW" else (64 if quality != "ULTRA" else 110)
	var tire_mm := MultiMesh.new()
	tire_mm.transform_format = MultiMesh.TRANSFORM_3D
	tire_mm.use_colors = true
	var tmesh := CylinderMesh.new(); tmesh.top_radius = 0.46; tmesh.bottom_radius = 0.48; tmesh.height = 0.92; tmesh.radial_segments = 10
	tire_mm.mesh = tmesh
	tire_mm.instance_count = tire_count * 2
	for ti in range(tire_count):
		var tz := -135.0 - float(ti) * (track_len / float(tire_count))
		var rx := get_road_x(tz, seed_val, amp, style)
		var side := 1.0 if (ti % 2 == 0) else -1.0
		var col := Color(0.92, 0.14, 0.12) if (ti % 2 == 0) else Color(0.94, 0.95, 0.97)
		tire_mm.set_instance_transform(ti * 2, Transform3D(Basis.IDENTITY, Vector3(rx + side * 13.45, 0.46, tz)))
		tire_mm.set_instance_color(ti * 2, col)
		tire_mm.set_instance_transform(ti * 2 + 1, Transform3D(Basis.IDENTITY, Vector3(rx + side * 13.45, 0.46, tz - 1.05)))
		tire_mm.set_instance_color(ti * 2 + 1, Color(0.94, 0.95, 0.97) if (ti % 2 == 0) else Color(0.92, 0.14, 0.12))
	var tire_mmi := MultiMeshInstance3D.new()
	tire_mmi.name = "RoadsideTireBarriers"
	tire_mmi.multimesh = tire_mm
	var tire_mat := StandardMaterial3D.new()
	tire_mat.vertex_color_use_as_albedo = true; tire_mat.roughness = 0.78
	tire_mmi.material_override = tire_mat
	parent.add_child(tire_mmi)

	# 3) ROADSIDE SCULPTED ROCKS / BOULDERS (1 draw call!)
	var rock_count := 28 if quality == "LOW" else (56 if quality != "ULTRA" else 95)
	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	var rmesh := SphereMesh.new(); rmesh.radius = 1.0; rmesh.height = 1.25; rmesh.radial_segments = 7; rmesh.rings = 4
	rock_mm.mesh = rmesh
	rock_mm.instance_count = rock_count
	for ri in range(rock_count):
		var rz := -55.0 - float(ri) * (track_len / float(rock_count)) + rng.randf_range(-12.0, 12.0)
		var rx := get_road_x(rz, seed_val, amp, style)
		var lat := 15.8 + rng.randf_range(0.8, 12.5)
		var ry := _cliff_h(lat - 16.2, rz) + 0.25
		var sc := Vector3(rng.randf_range(0.9, 2.6), rng.randf_range(0.55, 1.4), rng.randf_range(0.9, 2.2))
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(sc)
		rock_mm.set_instance_transform(ri, Transform3D(b, Vector3(rx + lat, ry, rz)))
	var rock_mmi := MultiMeshInstance3D.new()
	rock_mmi.name = "RoadsideRocks"
	rock_mmi.multimesh = rock_mm
	var rock_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/concrete_2026_diff.jpg"):
		rock_mat.albedo_texture = load("res://assets/textures/concrete_2026_diff.jpg")
	rock_mat.albedo_color = Color(0.55, 0.50, 0.44) if is_desert else Color(0.46, 0.47, 0.45)
	rock_mat.roughness = 0.90
	rock_mmi.material_override = rock_mat
	parent.add_child(rock_mmi)

	# 4) TRACKSIDE BLACKSWAN / SUHAILA MOTORSPORT SPONSOR BOARDS (1 draw call!)
	var sb_count := 24 if quality == "LOW" else (44 if quality != "ULTRA" else 72)
	var sb_mm := MultiMesh.new()
	sb_mm.transform_format = MultiMesh.TRANSFORM_3D
	sb_mm.use_colors = true
	var sbm := BoxMesh.new(); sbm.size = Vector3(0.22, 1.35, 8.5)
	sb_mm.mesh = sbm
	sb_mm.instance_count = sb_count
	var sb_palette := [Color(0.95, 0.45, 0.06), Color(0.10, 0.58, 0.92), Color(0.92, 0.14, 0.14), Color(0.96, 0.78, 0.12)]
	for si in range(sb_count):
		var sz := -165.0 - float(si) * (track_len / float(sb_count))
		var rx := get_road_x(sz, seed_val, amp, style)
		var yaw := get_road_heading(sz, seed_val, amp, style)
		var side := -1.0 if (si % 2 == 0) else 1.0
		var b := Basis(Vector3.UP, yaw)
		sb_mm.set_instance_transform(si, Transform3D(b, Vector3(rx + side * 14.35, 1.75, sz)))
		sb_mm.set_instance_color(si, sb_palette[si % sb_palette.size()])
	var sb_mmi := MultiMeshInstance3D.new()
	sb_mmi.name = "SponsorBoards"
	sb_mmi.multimesh = sb_mm
	var sb_mat := StandardMaterial3D.new()
	sb_mat.vertex_color_use_as_albedo = true; sb_mat.roughness = 0.35; sb_mat.metallic = 0.25
	if is_night:
		sb_mat.emission_enabled = true; sb_mat.emission = Color(0.45, 0.45, 0.55); sb_mat.emission_energy_multiplier = 0.45
	sb_mmi.material_override = sb_mat
	parent.add_child(sb_mmi)

static func _build_ocean_yachts(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int) -> void:
	var count := 24
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var hull := PrismMesh.new(); hull.size = Vector3(5.5, 3.2, 16.0)
	mm.mesh = hull
	mm.instance_count = count
	var rng := RandomNumberGenerator.new(); rng.seed = 8801
	for i in range(count):
		var z := -float(i) * (track_len / float(count)) - 120.0
		var min_rx := _min_road_x_in_band(z, 90.0, seed_val, amp, style)
		var pos := Vector3(min_rx - rng.randf_range(55.0, 145.0), -3.2, z)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.97, 0.99); mat.roughness = 0.20; mat.metallic = 0.25; mat.clearcoat_enabled = true; mat.clearcoat = 0.8
	mmi.material_override = mat
	parent.add_child(mmi)

static func _min_road_x_in_band(z_center: float, half_band: float, seed_val: float, amp: float, style: int) -> float:
	var min_x := get_road_x(z_center, seed_val, amp, style)
	var sz := z_center - half_band
	while sz <= z_center + half_band:
		var rx := get_road_x(sz, seed_val, amp, style)
		if rx < min_x:
			min_x = rx
		sz += 10.0
	return min_x

static func _build_city_skyline(parent: Node3D, track_len: float, is_night: bool, seed_val: float, amp: float, style: int) -> void:
	# 2026 Architectural Glass-Facade Skyscrapers + Tapered Crowns + Spires + Aviation Beacons (4 draw calls!)
	var rng := RandomNumberGenerator.new(); rng.seed = 4042
	var z_step := 230.0
	var groups := mini(48, int(track_len / z_step) + 2)
	var total := groups * 4

	var mm_base := MultiMesh.new(); mm_base.transform_format = MultiMesh.TRANSFORM_3D
	var bmesh := BoxMesh.new(); bmesh.size = Vector3(1, 1, 1)
	mm_base.mesh = bmesh; mm_base.instance_count = total

	var mm_crown := MultiMesh.new(); mm_crown.transform_format = MultiMesh.TRANSFORM_3D
	mm_crown.mesh = bmesh; mm_crown.instance_count = total

	var mm_spire := MultiMesh.new(); mm_spire.transform_format = MultiMesh.TRANSFORM_3D
	var scyl := CylinderMesh.new(); scyl.top_radius = 0.16; scyl.bottom_radius = 0.9; scyl.height = 22.0; scyl.radial_segments = 6
	mm_spire.mesh = scyl; mm_spire.instance_count = total

	var mm_beacon := MultiMesh.new(); mm_beacon.transform_format = MultiMesh.TRANSFORM_3D
	var bsph := SphereMesh.new(); bsph.radius = 0.85; bsph.height = 1.7; bsph.radial_segments = 8; bsph.rings = 4
	mm_beacon.mesh = bsph; mm_beacon.instance_count = total

	var idx := 0
	for i in range(groups):
		var z := -float(i) * z_step - 95.0
		for cl in range(4):
			var w := rng.randf_range(16.0, 30.0)
			var h := rng.randf_range(64.0, 196.0)
			var d := rng.randf_range(16.0, 30.0)
			var pz := z + rng.randf_range(-62.0, 62.0)
			var min_rx := _min_road_x_in_band(pz, 120.0, seed_val, amp, style)
			var px := min_rx - (w * 0.5) - rng.randf_range(64.0, 165.0)
			mm_base.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(w, h * 0.78, d)), Vector3(px, h * 0.39 - 4.5, pz)))
			var ch := h * 0.24
			mm_crown.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(w * 0.68, ch, d * 0.68)), Vector3(px, h * 0.78 + ch * 0.5 - 4.5, pz)))
			var top_y := h * 0.78 + ch - 4.5
			mm_spire.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, top_y + 11.0, pz)))
			mm_beacon.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, top_y + 22.4, pz)))
			idx += 1

	var glass_mat := StandardMaterial3D.new()
	var tex_path := "res://assets/textures/skyline_2026_night.jpg" if is_night else "res://assets/textures/skyline_2026_day.jpg"
	if ResourceLoader.exists(tex_path):
		var t = load(tex_path)
		glass_mat.albedo_texture = t
		if is_night:
			glass_mat.emission_enabled = true
			glass_mat.emission_texture = t
			glass_mat.emission_energy_multiplier = 1.35
	glass_mat.albedo_color = Color(0.92, 0.96, 1.0) if not is_night else Color(0.80, 0.86, 0.96)
	glass_mat.metallic = 0.72 if not is_night else 0.48
	glass_mat.roughness = 0.14 if not is_night else 0.20
	glass_mat.uv1_scale = Vector3(2.0, 3.0, 1.0)

	var base_mmi := MultiMeshInstance3D.new(); base_mmi.multimesh = mm_base; base_mmi.material_override = glass_mat
	var crown_mmi := MultiMeshInstance3D.new(); crown_mmi.multimesh = mm_crown; crown_mmi.material_override = glass_mat
	parent.add_child(base_mmi); parent.add_child(crown_mmi)

	var spire_mat := StandardMaterial3D.new()
	spire_mat.albedo_color = Color(0.75, 0.80, 0.88); spire_mat.metallic = 0.90; spire_mat.roughness = 0.20
	var spire_mmi := MultiMeshInstance3D.new(); spire_mmi.multimesh = mm_spire; spire_mmi.material_override = spire_mat
	parent.add_child(spire_mmi)

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.12, 0.10); beacon_mat.emission_enabled = true; beacon_mat.emission = Color(1.0, 0.15, 0.10); beacon_mat.emission_energy_multiplier = 4.2
	var beacon_mmi := MultiMeshInstance3D.new(); beacon_mmi.multimesh = mm_beacon; beacon_mmi.material_override = beacon_mat
	parent.add_child(beacon_mmi)

static func _build_coastal_foliage_and_furniture(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, is_night: bool, is_dusk: bool = false, has_streetlights: bool = false, region_theme: String = "", road_env: String = "highway_scenic") -> void:
	var use_palms: bool = (region_theme == "") or (region_theme in ["dubai", "egypt", "saudi", "morocco", "singapore", "brazil", "australia", "monaco", "spain", "pakistan"])
	var bark_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/bark_diff.jpg"):
		bark_mat.albedo_texture = load("res://assets/textures/bark_diff.jpg")
	if ResourceLoader.exists("res://assets/textures/bark_nor.jpg"):
		bark_mat.normal_enabled = true; bark_mat.normal_texture = load("res://assets/textures/bark_nor.jpg")
	bark_mat.albedo_color = Color(0.52, 0.38, 0.25); bark_mat.roughness = 0.88

	# 1. Lush Coastal Palm Trees with 8 Layered Fronds & Textured Bark Trunks (warm/tropical/desert regions)
	var z := 20.0
	var idx := 0
	if use_palms:
		var palm_pos: Array[Vector3] = []
		var palm_lat_base := 20.5 if road_env == "highway_scenic" else 21.2
		while z > -track_len - 100.0:
			var rx := get_road_x(z, seed_val, amp, style)
			palm_pos.append(Vector3(rx + palm_lat_base + float(idx % 3) * 2.2, -1.2, z))
			if region_theme in ["dubai", "egypt", "saudi", "morocco"] and (idx % 2 == 0):
				palm_pos.append(Vector3(rx - palm_lat_base - float(idx % 2) * 2.0, -1.2, z - 16.0))
			z -= 44.0
			idx += 1

		var p_trunk_mm := MultiMesh.new(); p_trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
		var pt_mesh := CylinderMesh.new(); pt_mesh.top_radius = 0.18; pt_mesh.bottom_radius = 0.36; pt_mesh.height = 10.8; pt_mesh.radial_segments = 8
		p_trunk_mm.mesh = pt_mesh; p_trunk_mm.instance_count = palm_pos.size()

		var frond_mm := MultiMesh.new(); frond_mm.transform_format = MultiMesh.TRANSFORM_3D
		var fm := PlaneMesh.new(); fm.size = Vector2(2.6, 5.4)
		frond_mm.mesh = fm; frond_mm.instance_count = palm_pos.size() * 8

		for i in range(palm_pos.size()):
			var lean := Basis(Vector3.FORWARD, 0.13)
			p_trunk_mm.set_instance_transform(i, Transform3D(lean, palm_pos[i] + Vector3(-0.6, 5.3, 0)))
			var crown_top := palm_pos[i] + Vector3(-1.35, 10.4, 0)
			for f_i in range(8):
				var ang := float(f_i) * (TAU / 8.0) + float(i) * 0.35
				var pitch := 0.36 if (f_i % 2 == 0) else 0.62
				var fb := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, pitch)
				var offset := fb * Vector3(0, 0, -2.25)
				frond_mm.set_instance_transform(i * 8 + f_i, Transform3D(fb, crown_top + offset))

		var pt_mmi := MultiMeshInstance3D.new(); pt_mmi.multimesh = p_trunk_mm
		pt_mmi.material_override = bark_mat
		pt_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(pt_mmi)

		var fr_mmi := MultiMeshInstance3D.new(); fr_mmi.multimesh = frond_mm
		var fr_mat := StandardMaterial3D.new()
		if ResourceLoader.exists("res://assets/textures/palm_frond.png"):
			fr_mat.albedo_texture = load("res://assets/textures/palm_frond.png")
			fr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			fr_mat.alpha_scissor_threshold = 0.35
		fr_mat.albedo_color = Color(0.92, 1.0, 0.88)
		fr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fr_mat.roughness = 0.62
		fr_mmi.material_override = fr_mat
		fr_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(fr_mmi)

	# 2. Layered Hillside Cypress/Broadleaf Trees (3-tier canopy + trunk!)
	var tree_pos: Array[Vector3] = []
	z = -18.0; idx = 0
	while z > -track_len - 100.0:
		var rx := get_road_x(z, seed_val, amp, style)
		var lat := 25.5 + float(idx % 5) * 4.8
		tree_pos.append(Vector3(rx + lat, _cliff_h(lat - 16.2, z), z))
		z -= 54.0; idx += 1

	var t_trunk_mm := MultiMesh.new(); t_trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	var ttm := CylinderMesh.new(); ttm.top_radius = 0.22; ttm.bottom_radius = 0.38; ttm.height = 4.6; ttm.radial_segments = 6
	t_trunk_mm.mesh = ttm; t_trunk_mm.instance_count = tree_pos.size()

	var crown_mesh := SphereMesh.new(); crown_mesh.radius = 2.4; crown_mesh.height = 3.2; crown_mesh.radial_segments = 10; crown_mesh.rings = 6
	var c_mm := MultiMesh.new(); c_mm.transform_format = MultiMesh.TRANSFORM_3D
	c_mm.mesh = crown_mesh; c_mm.instance_count = tree_pos.size() * 3
	for i in range(tree_pos.size()):
		t_trunk_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, tree_pos[i] + Vector3(0, 2.2, 0)))
		c_mm.set_instance_transform(i * 3, Transform3D(Basis.IDENTITY, tree_pos[i] + Vector3(0, 5.2, 0)))
		c_mm.set_instance_transform(i * 3 + 1, Transform3D(Basis.from_scale(Vector3(0.78, 0.78, 0.78)), tree_pos[i] + Vector3(1.4, 4.3, 0.9)))
		c_mm.set_instance_transform(i * 3 + 2, Transform3D(Basis.from_scale(Vector3(0.66, 0.72, 0.66)), tree_pos[i] + Vector3(-1.1, 6.4, -0.5)))

	var tt_mmi := MultiMeshInstance3D.new(); tt_mmi.multimesh = t_trunk_mm; tt_mmi.material_override = bark_mat
	parent.add_child(tt_mmi)

	var c_mmi := MultiMeshInstance3D.new(); c_mmi.multimesh = c_mm
	var leaf_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/foliage_leaf.png"):
		leaf_mat.albedo_texture = load("res://assets/textures/foliage_leaf.png")
		leaf_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	leaf_mat.albedo_color = Color(0.92, 0.84, 0.62) if is_desert else Color(0.86, 0.98, 0.84)
	leaf_mat.roughness = 0.74
	c_mmi.material_override = leaf_mat
	parent.add_child(c_mmi)

	# 3. Overhead Highway Steel-Truss Gantries + Sleek Streetlamps
	var gantry_count := mini(42, int(track_len / 260.0))
	var g_pillar_mm := MultiMesh.new(); g_pillar_mm.transform_format = MultiMesh.TRANSFORM_3D
	var gpm := BoxMesh.new(); gpm.size = Vector3(0.65, 9.2, 0.65)
	g_pillar_mm.mesh = gpm; g_pillar_mm.instance_count = gantry_count * 2

	var g_beam_mm := MultiMesh.new(); g_beam_mm.transform_format = MultiMesh.TRANSFORM_3D
	var gbm := BoxMesh.new(); gbm.size = Vector3(28.8, 1.25, 0.70)
	g_beam_mm.mesh = gbm; g_beam_mm.instance_count = gantry_count

	for gi in range(gantry_count):
		var gz := -210.0 - float(gi) * 260.0
		var grx := get_road_x(gz, seed_val, amp, style)
		var gyaw := get_road_heading(gz, seed_val, amp, style)
		var gb := Basis(Vector3.UP, gyaw)
		var gpos := Vector3(grx, 0.0, gz)
		g_pillar_mm.set_instance_transform(gi * 2, Transform3D(gb, gpos + gb * Vector3(-14.2, 4.6, 0)))
		g_pillar_mm.set_instance_transform(gi * 2 + 1, Transform3D(gb, gpos + gb * Vector3(14.2, 4.6, 0)))
		g_beam_mm.set_instance_transform(gi, Transform3D(gb, gpos + Vector3(0, 8.7, 0)))

	var steel_m := StandardMaterial3D.new(); steel_m.albedo_color = Color(0.58, 0.63, 0.70); steel_m.metallic = 0.90; steel_m.roughness = 0.22
	var gp_mmi := MultiMeshInstance3D.new(); gp_mmi.multimesh = g_pillar_mm; gp_mmi.material_override = steel_m
	parent.add_child(gp_mmi)

	var sign_m := StandardMaterial3D.new()
	sign_m.albedo_color = Color(0.08, 0.16, 0.28)
	sign_m.metallic = 0.65; sign_m.roughness = 0.24
	sign_m.emission_enabled = true
	sign_m.emission = Color(0.08, 0.72, 1.0) if is_night else Color(0.95, 0.45, 0.08)
	sign_m.emission_energy_multiplier = 1.65 if is_night else 0.42
	var gb_mmi := MultiMeshInstance3D.new(); gb_mmi.multimesh = g_beam_mm; gb_mmi.material_override = sign_m
	parent.add_child(gb_mmi)

	# v10.4.0: Dual-Side Overhead Highway Streetlights + Luminous Asphalt Light-Pool Decals on ALL Sunset/Dusk/Night/Neon tracks!
	var use_lit_highway := has_streetlights or is_night or is_dusk
	var spacing := 28.0 if use_lit_highway else 68.0
	var pairs := mini(240 if use_lit_highway else 120, int((track_len + 80.0) / spacing))
	var total_poles := pairs * 2 if use_lit_highway else pairs

	var pole_mm := MultiMesh.new(); pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pcyl := CylinderMesh.new(); pcyl.top_radius = 0.09; pcyl.bottom_radius = 0.16; pcyl.height = 8.8; pcyl.radial_segments = 6
	pole_mm.mesh = pcyl; pole_mm.instance_count = total_poles

	var arm_mm := MultiMesh.new(); arm_mm.transform_format = MultiMesh.TRANSFORM_3D
	var abox := BoxMesh.new(); abox.size = Vector3(3.8, 0.16, 0.18)
	arm_mm.mesh = abox; arm_mm.instance_count = total_poles

	var lamp_mm := MultiMesh.new(); lamp_mm.transform_format = MultiMesh.TRANSFORM_3D
	var lbox := BoxMesh.new(); lbox.size = Vector3(1.85, 0.24, 0.56)
	lamp_mm.mesh = lbox; lamp_mm.instance_count = total_poles

	var pool_mm: MultiMesh = null
	if use_lit_highway:
		pool_mm = MultiMesh.new(); pool_mm.transform_format = MultiMesh.TRANSFORM_3D
		var pmesh := PlaneMesh.new(); pmesh.size = Vector2(14.5, 17.5)
		pool_mm.mesh = pmesh; pool_mm.instance_count = total_poles

	var idx_p := 0
	for pi in range(pairs):
		var pz := 18.0 - float(pi) * spacing
		var prx := get_road_x(pz, seed_val, amp, style)
		var pyaw := get_road_heading(pz, seed_val, amp, style)
		var pb := Basis(Vector3.UP, pyaw)
		var base_pos := Vector3(prx, 0.0, pz)
		var sides: Array = [-1.0, 1.0] if use_lit_highway else [1.0]
		for side in sides:
			pole_mm.set_instance_transform(idx_p, Transform3D(pb, base_pos + pb * Vector3(side * 13.6, 4.4, 0.0)))
			arm_mm.set_instance_transform(idx_p, Transform3D(pb, base_pos + pb * Vector3(side * 11.8, 8.70, 0.0)))
			lamp_mm.set_instance_transform(idx_p, Transform3D(pb, base_pos + pb * Vector3(side * 10.1, 8.52, 0.0)))
			if pool_mm != null:
				pool_mm.set_instance_transform(idx_p, Transform3D(pb, base_pos + pb * Vector3(side * 5.6, 0.048, 0.0)))
			idx_p += 1

	var pole_mmi := MultiMeshInstance3D.new(); pole_mmi.name = "HighwayStreetlightPoles"; pole_mmi.multimesh = pole_mm; pole_mmi.material_override = steel_m
	pole_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole_mmi)

	var arm_mmi := MultiMeshInstance3D.new(); arm_mmi.name = "HighwayStreetlightArms"; arm_mmi.multimesh = arm_mm; arm_mmi.material_override = steel_m
	arm_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(arm_mmi)

	var lamp_mmi := MultiMeshInstance3D.new(); lamp_mmi.name = "HighwayStreetlightFixtures"; lamp_mmi.multimesh = lamp_mm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.96, 0.98, 1.0); lmat.emission_enabled = true
	lmat.emission = Color(0.84, 0.94, 1.0) if is_night else Color(1.0, 0.88, 0.68)
	lmat.emission_energy_multiplier = 4.2 if is_night else (3.6 if is_dusk else 1.8)
	lamp_mmi.material_override = lmat
	lamp_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lamp_mmi)

	if pool_mm != null:
		var pool_mmi := MultiMeshInstance3D.new(); pool_mmi.name = "HighwayStreetlightPools"; pool_mmi.multimesh = pool_mm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_texture = _get_light_pool_tex()
		pmat.albedo_color = Color(0.82, 0.92, 1.0, 0.36) if is_night else Color(1.0, 0.92, 0.78, 0.32)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		pool_mmi.material_override = pmat
		pool_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(pool_mmi)

static func _build_spectator_body_mesh() -> ArrayMesh:
	# Sculpted 3D volumetric human torso + shoulders + cheering arms (zero flat billboard!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_box := func(center: Vector3, sz: Vector3):
		var hx := sz.x * 0.5; var hy := sz.y * 0.5; var hz := sz.z * 0.5
		var c := center
		var v000 := c + Vector3(-hx, -hy, -hz); var v100 := c + Vector3(hx, -hy, -hz)
		var v010 := c + Vector3(-hx, hy, -hz);  var v110 := c + Vector3(hx, hy, -hz)
		var v001 := c + Vector3(-hx, -hy, hz);  var v101 := c + Vector3(hx, -hy, hz)
		var v011 := c + Vector3(-hx, hy, hz);   var v111 := c + Vector3(hx, hy, hz)
		_add_quad(st, v011, v111, v001, v101, Vector3(0, 0, 1))
		_add_quad(st, v110, v010, v100, v000, Vector3(0, 0, -1))
		_add_quad(st, v111, v110, v101, v100, Vector3(1, 0, 0))
		_add_quad(st, v010, v011, v000, v001, Vector3(-1, 0, 0))
		_add_quad(st, v010, v110, v011, v111, Vector3(0, 1, 0))
	# Seated lower legs + torso + broad shoulders + raised cheering left & right arms!
	add_box.call(Vector3(0.0, 0.25, 0.14), Vector3(0.36, 0.42, 0.28))
	add_box.call(Vector3(0.0, 0.78, 0.0), Vector3(0.46, 0.66, 0.28))
	add_box.call(Vector3(-0.30, 1.12, 0.04), Vector3(0.14, 0.52, 0.15))
	add_box.call(Vector3(0.30, 1.06, 0.04), Vector3(0.14, 0.46, 0.15))
	return st.commit()

static func _build_steel_truss_gantry(parent: Node3D, z_local: float, banner_text: String, is_night: bool, include_start_lights: bool) -> void:
	# Photorealistic Brushed-Steel Lattice Truss Gantry (replaces flat navy boxes!)
	var g := Node3D.new()
	g.position = Vector3(0.0, 0.0, z_local)
	parent.add_child(g)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.68, 0.73, 0.80); steel_mat.metallic = 0.92; steel_mat.roughness = 0.20

	var dark_metal := StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.12, 0.15, 0.20); dark_metal.metallic = 0.84; dark_metal.roughness = 0.28

	var span := 29.2
	var half_span := span * 0.5

	# Twin 3D Lattice Support Towers (4 corner steel chords + horizontal rungs per side!)
	for sx in [-half_span, half_span]:
		for cx in [-0.42, 0.42]:
			for cz in [-0.42, 0.42]:
				var col := MeshInstance3D.new()
				var cm := BoxMesh.new(); cm.size = Vector3(0.16, 10.2, 0.16)
				col.mesh = cm; col.material_override = steel_mat
				col.position = Vector3(sx + cx, 5.1, cz)
				g.add_child(col)
		for ry in [1.8, 3.8, 5.8, 7.8, 9.6]:
			var rung := MeshInstance3D.new()
			var rm := BoxMesh.new(); rm.size = Vector3(0.95, 0.14, 0.95)
			rung.mesh = rm; rung.material_override = steel_mat
			rung.position = Vector3(sx, ry, 0.0)
			g.add_child(rung)

	# Overhead Horizontal Brushed-Steel Truss Chords (Top & Bottom + Diagonal Lattice Struts!)
	for ty in [8.45, 10.15]:
		for tz in [-0.45, 0.45]:
			var chord := MeshInstance3D.new()
			var chm := BoxMesh.new(); chm.size = Vector3(span + 1.1, 0.18, 0.18)
			chord.mesh = chm; chord.material_override = steel_mat
			chord.position = Vector3(0.0, ty, tz)
			g.add_child(chord)
	for di in range(-12, 13):
		var strut := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.12, 1.95, 0.12)
		strut.mesh = sm; strut.material_override = steel_mat
		strut.position = Vector3(float(di) * 1.15, 9.3, 0.0)
		strut.rotation_degrees = Vector3(0.0, 0.0, 32.0 if (di % 2 == 0) else -32.0)
		g.add_child(strut)

	# Sleek Illuminated Motorsport Header Banner Panel
	var banner := MeshInstance3D.new()
	var bnm := BoxMesh.new(); bnm.size = Vector3(21.5, 1.42, 0.24)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.06, 0.09, 0.16); bmat.metallic = 0.70; bmat.roughness = 0.22
	bmat.emission_enabled = true; bmat.emission = Color(0.98, 0.46, 0.08); bmat.emission_energy_multiplier = 0.55 if is_night else 0.28
	banner.mesh = bnm; banner.material_override = bmat; banner.position = Vector3(0.0, 9.30, 0.52)
	g.add_child(banner)

	var lbl := Label3D.new()
	lbl.text = banner_text; lbl.font_size = 70; lbl.modulate = Color(1.0, 0.95, 0.76)
	lbl.outline_modulate = Color(0.04, 0.05, 0.09); lbl.outline_size = 12
	lbl.position = Vector3(0.0, 9.30, 0.68)
	g.add_child(lbl)

	# Recessed 5-Pod FIA LED Race Start Lights (when requested)
	if include_start_lights:
		var pod_bar := MeshInstance3D.new()
		var pbm := BoxMesh.new(); pbm.size = Vector3(11.6, 1.05, 0.55)
		pod_bar.mesh = pbm; pod_bar.material_override = dark_metal
		pod_bar.position = Vector3(0.0, 7.65, 0.35)
		g.add_child(pod_bar)
		for li in range(5):
			var lamp := MeshInstance3D.new()
			var lm := SphereMesh.new(); lm.radius = 0.34; lm.height = 0.68; lm.radial_segments = 12; lm.rings = 6
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(1.0, 0.14, 0.08); lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.18, 0.06); lmat.emission_energy_multiplier = 4.2
			lamp.mesh = lm; lamp.material_override = lmat
			lamp.position = Vector3(-4.2 + float(li) * 2.1, 7.65, 0.66)
			g.add_child(lamp)

static func _build_grandstand_complex(parent: Node3D, z_pos: float, x_center: float, banner_text: String, is_night: bool = false, both_sides: bool = true, quality: String = "HIGH") -> void:
	# v10.2.0 SLEEK ARCHITECTURAL GLASS-AND-STEEL FIA GRANDSTANDS (ZERO blocky Lego figures!)
	var grp := Node3D.new()
	grp.position = Vector3(x_center, 0.0, z_pos)
	parent.add_child(grp)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.18, 0.21, 0.26); steel_mat.metallic = 0.88; steel_mat.roughness = 0.26

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.68, 0.72, 0.78); trim_mat.metallic = 0.85; trim_mat.roughness = 0.22

	var concrete_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/concrete_2026_diff.jpg"):
		concrete_mat.albedo_texture = load("res://assets/textures/concrete_2026_diff.jpg")
		concrete_mat.uv1_scale = Vector3(5.0, 1.8, 1.0)
	if ResourceLoader.exists("res://assets/textures/concrete_2026_nor.jpg"):
		concrete_mat.normal_enabled = true; concrete_mat.normal_texture = load("res://assets/textures/concrete_2026_nor.jpg")
	concrete_mat.albedo_color = Color(0.46, 0.49, 0.54); concrete_mat.roughness = 0.78

	var vip_glass_mat := StandardMaterial3D.new()
	vip_glass_mat.albedo_color = Color(0.06, 0.10, 0.16, 0.88)
	vip_glass_mat.metallic = 0.65; vip_glass_mat.roughness = 0.08
	vip_glass_mat.clearcoat_enabled = true; vip_glass_mat.clearcoat = 1.0

	# Realistic subtle dark-toned seated crowd slope under shaded canopy (natural depth, ZERO neon blocks!)
	var crowd_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/grandstand_crowd_2026.jpg"):
		crowd_mat.albedo_texture = load("res://assets/textures/grandstand_crowd_2026.jpg")
		crowd_mat.uv1_scale = Vector3(6.0, 2.2, 1.0)
	crowd_mat.albedo_color = Color(0.56, 0.58, 0.64) if not is_night else Color(0.46, 0.50, 0.60)
	crowd_mat.roughness = 0.88

	var fence_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/catch_fence_2026.png"):
		fence_mat.albedo_texture = load("res://assets/textures/catch_fence_2026.png")
		fence_mat.uv1_scale = Vector3(18.0, 2.0, 1.0)
		fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		fence_mat.alpha_scissor_threshold = 0.25
	fence_mat.metallic = 0.78; fence_mat.roughness = 0.28; fence_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var flood_mat := StandardMaterial3D.new()
	flood_mat.albedo_color = Color(1.0, 0.96, 0.90); flood_mat.emission_enabled = true
	flood_mat.emission = Color(1.0, 0.95, 0.88); flood_mat.emission_energy_multiplier = 4.2 if is_night else 1.6

	var sponsor_mat := StandardMaterial3D.new()
	sponsor_mat.albedo_color = Color(0.08, 0.11, 0.17); sponsor_mat.metallic = 0.45; sponsor_mat.roughness = 0.35

	_build_steel_truss_gantry(grp, 0.0, banner_text, is_night, false)

	var flag_palette := [
		Color(0.84, 0.12, 0.12), Color(0.06, 0.46, 0.20), Color(0.92, 0.93, 0.96),
		Color(0.08, 0.30, 0.78), Color(0.92, 0.70, 0.10), Color(0.88, 0.36, 0.06),
		Color(0.10, 0.64, 0.78), Color(0.76, 0.14, 0.40)
	]

	var sides: Array = [1.0, -1.0] if both_sides else [1.0]
	var stand_len := 64.0
	var rows := 6

	for side_val in sides:
		var side_f: float = float(side_val)
		var front_x := side_f * 16.0

		# Clean architectural concrete podium & sponsor fascia wall
		var base_wall := MeshInstance3D.new()
		var bwm := BoxMesh.new(); bwm.size = Vector3(1.1, 2.2, stand_len)
		base_wall.mesh = bwm; base_wall.material_override = sponsor_mat
		base_wall.position = Vector3(front_x, 1.1, 0.0)
		grp.add_child(base_wall)

		# Shaded tiered concrete seating deck + subtle photographic crowd plane angled cleanly under canopy
		for ri in range(rows):
			var tier_x := front_x + side_f * (float(ri) * 1.45 + 0.95)
			var tier_h := 2.1 + float(ri) * 0.95
			var step := MeshInstance3D.new()
			var sm := BoxMesh.new(); sm.size = Vector3(1.48, 0.42, stand_len)
			step.mesh = sm; step.material_override = concrete_mat
			step.position = Vector3(tier_x, tier_h, 0.0)
			grp.add_child(step)

		var slope := MeshInstance3D.new()
		var slm := PlaneMesh.new(); slm.size = Vector2(stand_len - 1.2, 9.8)
		slope.mesh = slm; slope.material_override = crowd_mat
		slope.position = Vector3(front_x + side_f * 4.8, 4.95, 0.0)
		slope.rotation_degrees = Vector3(0.0, -90.0 if side_f > 0.0 else 90.0, 0.0)
		slope.rotate_object_local(Vector3.RIGHT, deg_to_rad(56.0))
		grp.add_child(slope)

		# Glass-and-steel VIP Paddock Skybox above the upper tier!
		var skybox := MeshInstance3D.new()
		var sbm := BoxMesh.new(); sbm.size = Vector3(2.8, 2.8, stand_len - 2.0)
		skybox.mesh = sbm; skybox.material_override = vip_glass_mat
		skybox.position = Vector3(front_x + side_f * 9.6, 9.1, 0.0)
		grp.add_child(skybox)

		# Steel support columns along the back & front edge
		for ci in range(5):
			var cz := -stand_len * 0.46 + float(ci) * (stand_len * 0.92 / 4.0)
			var col_m := MeshInstance3D.new()
			var cm := BoxMesh.new(); cm.size = Vector3(0.45, 11.4, 0.45)
			col_m.mesh = cm; col_m.material_override = steel_mat
			col_m.position = Vector3(front_x + side_f * 10.6, 5.7, cz)
			grp.add_child(col_m)

		# Brushed steel guardrail along front podium
		var rail := MeshInstance3D.new()
		var rlm := BoxMesh.new(); rlm.size = Vector3(0.12, 0.14, stand_len)
		rail.mesh = rlm; rail.material_override = trim_mat
		rail.position = Vector3(front_x - side_f * 0.35, 2.45, 0.0)
		grp.add_child(rail)

		# Sleek cantilevered architectural steel canopy roof + LED fascia
		var roof := MeshInstance3D.new()
		var rfm := BoxMesh.new(); rfm.size = Vector3(12.2, 0.44, stand_len + 2.0)
		roof.mesh = rfm; roof.material_override = steel_mat
		roof.position = Vector3(front_x + side_f * 5.2, 11.4, 0.0)
		roof.rotation_degrees = Vector3(0, 0, side_f * 7.0)
		grp.add_child(roof)

		var fascia := MeshInstance3D.new()
		var fsm := BoxMesh.new(); fsm.size = Vector3(0.24, 0.38, stand_len + 2.0)
		fascia.mesh = fsm; fascia.material_override = flood_mat
		fascia.position = Vector3(front_x - side_f * 0.8, 10.7, 0.0)
		grp.add_child(fascia)

		# Trackside catch fence
		var fence := MeshInstance3D.new()
		var fnm := PlaneMesh.new(); fnm.size = Vector2(stand_len, 3.0)
		fence.mesh = fnm; fence.material_override = fence_mat
		fence.position = Vector3(side_f * 14.5, 2.5, 0.0)
		fence.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		fence.rotate_object_local(Vector3.RIGHT, deg_to_rad(90.0))
		grp.add_child(fence)

		# International racing flags along roof
		for fi in range(8):
			var fz := -stand_len * 0.42 + float(fi) * (stand_len * 0.84 / 7.0)
			var pole := MeshInstance3D.new()
			var plm := CylinderMesh.new(); plm.top_radius = 0.05; plm.bottom_radius = 0.08; plm.height = 5.0; plm.radial_segments = 6
			pole.mesh = plm; pole.material_override = trim_mat
			pole.position = Vector3(front_x + side_f * 9.8, 13.7, fz)
			grp.add_child(pole)

			var flag := MeshInstance3D.new()
			var flm := BoxMesh.new(); flm.size = Vector3(0.05, 1.25, 2.20)
			var flmat := StandardMaterial3D.new()
			flmat.albedo_color = flag_palette[(fi + (0 if side_f > 0.0 else 3)) % flag_palette.size()]
			flmat.roughness = 0.58
			flag.mesh = flm; flag.material_override = flmat
			flag.position = Vector3(front_x + side_f * 9.8, 15.4, fz - 1.08)
			grp.add_child(flag)

static func _build_starting_grid_markings(parent: Node3D) -> void:
	var white_st := SurfaceTool.new(); white_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black_st := SurfaceTool.new(); black_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r in range(5):
		var gz := -4.0 - float(r) * 10.0
		for col in [-3.8, 3.8]:
			_add_quad(white_st,
				Vector3(col - 1.55, 0.045, gz - 2.65), Vector3(col + 1.55, 0.045, gz - 2.65),
				Vector3(col - 1.55, 0.045, gz - 2.35), Vector3(col + 1.55, 0.045, gz - 2.35), Vector3.UP)
			for side in [-1.45, 1.45]:
				_add_quad(white_st,
					Vector3(col + side - 0.12, 0.045, gz - 2.65), Vector3(col + side + 0.12, 0.045, gz - 2.65),
					Vector3(col + side - 0.12, 0.045, gz - 0.25), Vector3(col + side + 0.12, 0.045, gz - 0.25), Vector3.UP)

	var sq_w := 1.45
	for row_i in range(2):
		var cz0 := -53.5 - float(row_i) * sq_w
		var cz1 := cz0 - sq_w
		for col_i in range(16):
			var cx0 := -11.6 + float(col_i) * sq_w
			var cx1 := cx0 + sq_w
			var target_st := white_st if ((row_i + col_i) % 2 == 0) else black_st
			_add_quad(target_st, Vector3(cx0, 0.048, cz0), Vector3(cx1, 0.048, cz0), Vector3(cx0, 0.048, cz1), Vector3(cx1, 0.048, cz1), Vector3.UP)

	var wm := MeshInstance3D.new(); wm.mesh = white_st.commit()
	var wmat := StandardMaterial3D.new(); wmat.albedo_color = Color(0.96, 0.97, 0.99); wmat.roughness = 0.35; wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.material_override = wmat; parent.add_child(wm)

	var bm_mesh := MeshInstance3D.new(); bm_mesh.mesh = black_st.commit()
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color(0.06, 0.07, 0.09); bmat.roughness = 0.45; bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm_mesh.material_override = bmat; parent.add_child(bm_mesh)

	_build_steel_truss_gantry(parent, -56.0, "SUHAILA  •  BLACKSWAN GRAND PRIX", false, true)

static func build_garage_workshop(parent: Node3D) -> Node3D:
	# v10.2.0 BALANCED FORZA / GT7 DARK-GRAPHITE LUXURY SHOWROOM (ZERO blown-out white glare, ZERO dark cave!)
	var showroom := Node3D.new()
	showroom.name = "GarageWorkshop"
	parent.add_child(showroom)

	# Medium-dark satin slate-grey porcelain floor
	var floor_m := MeshInstance3D.new()
	var fm := PlaneMesh.new(); fm.size = Vector2(36.0, 36.0)
	floor_m.mesh = fm
	var flmat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/showroom_floor_2026.jpg"):
		flmat.albedo_texture = load("res://assets/textures/showroom_floor_2026.jpg")
		flmat.uv1_scale = Vector3(8.0, 8.0, 1.0)
	flmat.albedo_color = Color(0.14, 0.16, 0.20)
	flmat.metallic = 0.24
	flmat.roughness = 0.22
	flmat.clearcoat_enabled = true
	flmat.clearcoat = 0.72
	flmat.clearcoat_roughness = 0.10
	floor_m.material_override = flmat
	showroom.add_child(floor_m)

	# Sleek dark brushed-graphite display turntable
	var tt_mat := StandardMaterial3D.new()
	tt_mat.albedo_color = Color(0.11, 0.13, 0.17)
	tt_mat.metallic = 0.72; tt_mat.roughness = 0.18; tt_mat.clearcoat_enabled = true; tt_mat.clearcoat = 0.85

	var turntable := MeshInstance3D.new()
	var ttm := CylinderMesh.new(); ttm.top_radius = 3.25; ttm.bottom_radius = 3.45; ttm.height = 0.14; ttm.radial_segments = 48
	turntable.mesh = ttm; turntable.material_override = tt_mat; turntable.position = Vector3(0, 0.07, 0)
	showroom.add_child(turntable)

	# Subtle soft studio reflection ring under the turntable (tasteful, NOT blinding!)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.16, 0.72, 0.96); ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.14, 0.68, 0.95); ring_mat.emission_energy_multiplier = 1.45
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new(); rm.inner_radius = 3.30; rm.outer_radius = 3.38; rm.rings = 48; rm.ring_segments = 8
	ring.mesh = rm; ring.material_override = ring_mat; ring.position = Vector3(0, 0.05, 0)
	showroom.add_child(ring)

	# Clean dark architectural concrete/slate walls & smoked glass panels
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.12, 0.14, 0.18); wall_mat.metallic = 0.14; wall_mat.roughness = 0.52

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.24, 0.27, 0.33); metal_mat.metallic = 0.88; metal_mat.roughness = 0.24

	var glass_win_mat := StandardMaterial3D.new()
	glass_win_mat.albedo_color = Color(0.06, 0.08, 0.12)
	glass_win_mat.metallic = 0.58; glass_win_mat.roughness = 0.08
	glass_win_mat.clearcoat_enabled = true; glass_win_mat.clearcoat = 0.95

	var accent_gold := StandardMaterial3D.new()
	accent_gold.albedo_color = Color(0.95, 0.55, 0.12); accent_gold.emission_enabled = true
	accent_gold.emission = Color(0.95, 0.50, 0.10); accent_gold.emission_energy_multiplier = 1.35

	# Crisp horizontal overhead studio softbox strips (reflect cleanly off car hood & roof!)
	var softbox_mat := StandardMaterial3D.new()
	softbox_mat.albedo_color = Color(0.96, 0.98, 1.0); softbox_mat.emission_enabled = true
	softbox_mat.emission = Color(0.96, 0.98, 1.0); softbox_mat.emission_energy_multiplier = 1.85

	for wz in [-8.2, 8.2]:
		var wall := MeshInstance3D.new()
		var bwm := BoxMesh.new(); bwm.size = Vector3(26.0, 9.5, 0.4)
		wall.mesh = bwm; wall.material_override = wall_mat; wall.position = Vector3(0, 4.75, wz)
		showroom.add_child(wall)
		for wx in [-5.4, 5.4]:
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new(); wm.size = Vector3(3.0, 5.6, 0.12)
			win.mesh = wm; win.material_override = glass_win_mat
			win.position = Vector3(wx, 3.6, wz * 0.955)
			showroom.add_child(win)

	for sx in [-10.5, 10.5]:
		var sw := MeshInstance3D.new()
		var swm := BoxMesh.new(); swm.size = Vector3(0.4, 9.5, 22.0)
		sw.mesh = swm; sw.material_override = wall_mat; sw.position = Vector3(sx, 4.75, 0.0)
		showroom.add_child(sw)
		for sz in [-4.5, 0.0, 4.5]:
			var swin := MeshInstance3D.new()
			var swinm := BoxMesh.new(); swinm.size = Vector3(0.12, 5.4, 3.2)
			swin.mesh = swinm; swin.material_override = glass_win_mat
			swin.position = Vector3(sx * 0.97, 3.6, sz)
			showroom.add_child(swin)

	for wz_p in [-7.85, 7.85]:
		for px in [-7.2, -3.6, 0.0, 3.6, 7.2]:
			var pil := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.55, 9.2, 0.65)
			pil.mesh = pm; pil.material_override = metal_mat; pil.position = Vector3(px, 4.6, wz_p)
			showroom.add_child(pil)
			if absf(px) > 0.1:
				var strip := MeshInstance3D.new()
				var stm := BoxMesh.new(); stm.size = Vector3(0.06, 6.8, 0.06)
				strip.mesh = stm; strip.material_override = ring_mat if absf(px) > 5.0 else accent_gold
				strip.position = Vector3(px, 4.2, wz_p * 0.955)
				showroom.add_child(strip)

	# Sleek dark ceiling + crisp horizontal overhead studio softboxes
	var ceil_m := MeshInstance3D.new()
	var clm := PlaneMesh.new(); clm.size = Vector2(26.0, 22.0)
	ceil_m.mesh = clm; ceil_m.material_override = wall_mat; ceil_m.position = Vector3(0, 6.2, 0); ceil_m.rotation_degrees = Vector3(180, 0, 0)
	showroom.add_child(ceil_m)

	for si in range(-2, 3):
		var frame := MeshInstance3D.new()
		var frm := BoxMesh.new(); frm.size = Vector3(0.85, 0.12, 9.2)
		frame.mesh = frm; frame.material_override = metal_mat; frame.position = Vector3(float(si) * 2.1, 5.55, -0.4)
		showroom.add_child(frame)

		var panel := MeshInstance3D.new()
		var pnm := BoxMesh.new(); pnm.size = Vector3(0.58, 0.06, 8.8)
		panel.mesh = pnm; panel.material_override = softbox_mat; panel.position = Vector3(float(si) * 2.1, 5.46, -0.4)
		showroom.add_child(panel)

	for mz_cfg in [[-7.45, 0.0], [7.45, 180.0]]:
		var m_bg := MeshInstance3D.new()
		var m_bm := BoxMesh.new(); m_bm.size = Vector3(11.0, 1.05, 0.12)
		var m_mat := StandardMaterial3D.new(); m_mat.albedo_color = Color(0.06, 0.08, 0.13); m_mat.metallic = 0.65; m_mat.roughness = 0.24
		m_bg.mesh = m_bm; m_bg.material_override = m_mat; m_bg.position = Vector3(0, 4.2, float(mz_cfg[0]))
		showroom.add_child(m_bg)

		var marquee := Label3D.new()
		marquee.text = "SUHAILA MOTORSPORT  •  BLACKSWAN 2026"
		marquee.font_size = 54
		marquee.modulate = Color(1.0, 0.86, 0.52)
		marquee.position = Vector3(0, 4.2, float(mz_cfg[0]) + (0.12 if float(mz_cfg[1]) == 0.0 else -0.12))
		marquee.rotation_degrees = Vector3(0, float(mz_cfg[1]), 0)
		showroom.add_child(marquee)

	# Balanced 3-point lighting: Main warm key (1.45 via sun) + Cool rim fill (0.85)
	var fill_rim := DirectionalLight3D.new()
	fill_rim.name = "ShowroomRimFill"
	fill_rim.light_color = Color(0.84, 0.92, 1.0)
	fill_rim.light_energy = 0.85
	fill_rim.shadow_enabled = false
	fill_rim.rotation_degrees = Vector3(-24.0, -142.0, 0.0)
	showroom.add_child(fill_rim)

	var sparks := Node3D.new()
	sparks.name = "WrenchSparks"
	sparks.visible = false
	showroom.add_child(sparks)

	return showroom


# ============================================================================
# v10.6.0: URBAN CITY SHOPS, RESIDENTIAL HOUSES & AUTHENTIC COUNTRY LANDMARKS
# Built with lightweight MultiMesh & shared PBR materials (VRAM <= 60MB, ORPHANS = 0)
# ============================================================================
static func _make_pbr_mat(col: Color, rough: float = 0.55, metal: float = 0.08, emit_col: Color = Color(0, 0, 0), emit_energy: float = 0.0, use_vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = use_vcol
	if emit_energy > 0.001:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_energy
	return m

static func _add_mmi(parent: Node3D, node_name: String, mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

static func _build_road_env_scenery(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, road_env: String, region_theme: String, is_night: bool, is_dusk: bool, ocean_enabled: bool, quality: String) -> void:
	if road_env != "city_shops" and road_env != "residential":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 10600 + region_theme.hash()
	var sides: Array[float] = []
	if ocean_enabled:
		sides.append(1.0)
	else:
		sides.append(-1.0)
		sides.append(1.0)

	# Continuous raised concrete sidewalks along the road verge (safely outside guardrails at abs(x) >= 16.0)
	var sw_step := 36.0
	var sw_rows := mini(220, int((track_len + 140.0) / sw_step))
	var sw_mm := MultiMesh.new(); sw_mm.transform_format = MultiMesh.TRANSFORM_3D
	var sw_box := BoxMesh.new(); sw_box.size = Vector3(4.8, 0.36, sw_step + 0.8)
	sw_mm.mesh = sw_box; sw_mm.instance_count = sw_rows * sides.size()
	var sw_i := 0
	for r in range(sw_rows):
		var sz := 20.0 - float(r) * sw_step
		var rx := get_road_x(sz, seed_val, amp, style)
		var yaw := get_road_heading(sz, seed_val, amp, style)
		var b := Basis(Vector3.UP, yaw)
		for side in sides:
			sw_mm.set_instance_transform(sw_i, Transform3D(b, Vector3(rx, 0.14, sz) + b * Vector3(side * 17.6, 0.0, 0.0)))
			sw_i += 1
	_add_mmi(parent, "UrbanSidewalks", sw_mm, _make_pbr_mat(Color(0.68, 0.69, 0.72), 0.82, 0.04))

	if road_env == "city_shops":
		# Detailed multi-story city storefronts, glowing display windows, striped café/boutique awnings & retail signboards!
		var step_z := 28.0 if quality != "LOW" else 38.0
		var rows := mini(180, int((track_len + 80.0) / step_z))
		var total := rows * sides.size()

		var body_mm := MultiMesh.new(); body_mm.transform_format = MultiMesh.TRANSFORM_3D; body_mm.use_colors = true
		var bmesh := BoxMesh.new(); bmesh.size = Vector3(1.0, 1.0, 1.0)
		body_mm.mesh = bmesh; body_mm.instance_count = total

		var roof_mm := MultiMesh.new(); roof_mm.transform_format = MultiMesh.TRANSFORM_3D; roof_mm.use_colors = true
		var rmesh := BoxMesh.new(); rmesh.size = Vector3(1.0, 1.0, 1.0)
		roof_mm.mesh = rmesh; roof_mm.instance_count = total

		var win_mm := MultiMesh.new(); win_mm.transform_format = MultiMesh.TRANSFORM_3D; win_mm.use_colors = true
		win_mm.mesh = bmesh; win_mm.instance_count = total * 2 # ground shopfront window + upper floor lit window band

		var awn_mm := MultiMesh.new(); awn_mm.transform_format = MultiMesh.TRANSFORM_3D; awn_mm.use_colors = true
		awn_mm.mesh = bmesh; awn_mm.instance_count = total

		var sign_mm := MultiMesh.new(); sign_mm.transform_format = MultiMesh.TRANSFORM_3D; sign_mm.use_colors = true
		sign_mm.mesh = bmesh; sign_mm.instance_count = total

		# Region-authentic storefront palettes
		var wall_pal: Array = [Color(0.86, 0.82, 0.74), Color(0.82, 0.76, 0.68), Color(0.76, 0.74, 0.70), Color(0.88, 0.84, 0.78)]
		var roof_pal: Array = [Color(0.20, 0.24, 0.30), Color(0.26, 0.28, 0.34), Color(0.32, 0.22, 0.18)]
		var awn_pal: Array = [Color(0.78, 0.16, 0.18), Color(0.12, 0.36, 0.62), Color(0.14, 0.48, 0.30), Color(0.82, 0.52, 0.14), Color(0.52, 0.18, 0.38)]
		var sign_pal: Array = [Color(0.95, 0.76, 0.20), Color(0.18, 0.82, 0.96), Color(0.96, 0.26, 0.42), Color(0.28, 0.92, 0.56), Color(1.0, 0.54, 0.16)]

		if region_theme == "france" or region_theme == "monaco":
			wall_pal = [Color(0.90, 0.86, 0.77), Color(0.86, 0.82, 0.73), Color(0.92, 0.88, 0.80)]
			roof_pal = [Color(0.18, 0.22, 0.30), Color(0.22, 0.26, 0.34)]
			awn_pal = [Color(0.74, 0.14, 0.18), Color(0.12, 0.26, 0.48), Color(0.14, 0.42, 0.28), Color(0.68, 0.18, 0.24)]
		elif region_theme == "japan" or region_theme == "korea":
			wall_pal = [Color(0.22, 0.24, 0.29), Color(0.28, 0.30, 0.36), Color(0.18, 0.20, 0.25), Color(0.34, 0.35, 0.40)]
			roof_pal = [Color(0.12, 0.14, 0.18), Color(0.16, 0.18, 0.22)]
			awn_pal = [Color(0.92, 0.14, 0.46), Color(0.08, 0.76, 0.94), Color(0.96, 0.62, 0.10), Color(0.88, 0.16, 0.20)]
			sign_pal = [Color(1.0, 0.14, 0.64), Color(0.08, 0.92, 1.0), Color(1.0, 0.82, 0.12), Color(0.98, 0.20, 0.28)]
		elif region_theme == "china":
			wall_pal = [Color(0.76, 0.72, 0.66), Color(0.32, 0.34, 0.40), Color(0.68, 0.22, 0.18), Color(0.82, 0.78, 0.72)]
			roof_pal = [Color(0.56, 0.14, 0.12), Color(0.20, 0.24, 0.30)]
			awn_pal = [Color(0.86, 0.14, 0.14), Color(0.90, 0.66, 0.12), Color(0.72, 0.16, 0.16)]
		elif region_theme == "uk":
			wall_pal = [Color(0.58, 0.30, 0.24), Color(0.82, 0.78, 0.70), Color(0.50, 0.26, 0.22), Color(0.74, 0.70, 0.64)]
			roof_pal = [Color(0.18, 0.20, 0.24), Color(0.26, 0.24, 0.26)]
			awn_pal = [Color(0.76, 0.12, 0.16), Color(0.12, 0.34, 0.24), Color(0.16, 0.24, 0.44)]

		var idx := 0
		for r in range(rows):
			var sz := 6.0 - float(r) * step_z
			var rx := get_road_x(sz, seed_val, amp, style)
			var yaw := get_road_heading(sz, seed_val, amp, style)
			var b := Basis(Vector3.UP, yaw)
			for side in sides:
				var bw := rng.randf_range(11.5, 14.5)
				var bh := rng.randf_range(12.5, 22.0)
				var bd := rng.randf_range(18.0, 23.5)
				var face_x := side * 20.6
				var center_x := face_x + side * (bw * 0.5)
				var base_p := Vector3(rx, 0.0, sz)

				body_mm.set_instance_transform(idx, Transform3D(b * Basis.from_scale(Vector3(bw, bh, bd)), base_p + b * Vector3(center_x, bh * 0.5, 0.0)))
				body_mm.set_instance_color(idx, wall_pal[(idx + r) % wall_pal.size()])

				# Mansard / parapet roof trim
				roof_mm.set_instance_transform(idx, Transform3D(b * Basis.from_scale(Vector3(bw * 0.94, 2.6, bd * 0.96)), base_p + b * Vector3(center_x, bh + 1.3, 0.0)))
				roof_mm.set_instance_color(idx, roof_pal[idx % roof_pal.size()])

				# Ground-floor glowing shopfront display window + upper apartment window strip
				var win_c := Color(1.0, 0.90, 0.66) if (idx % 3 != 0) else Color(0.76, 0.94, 1.0)
				win_mm.set_instance_transform(idx * 2, Transform3D(b * Basis.from_scale(Vector3(0.45, 3.2, bd * 0.78)), base_p + b * Vector3(face_x - side * 0.12, 2.0, 0.0)))
				win_mm.set_instance_color(idx * 2, win_c)
				win_mm.set_instance_transform(idx * 2 + 1, Transform3D(b * Basis.from_scale(Vector3(0.40, 2.2, bd * 0.72)), base_p + b * Vector3(face_x - side * 0.10, bh * 0.66, 0.0)))
				win_mm.set_instance_color(idx * 2 + 1, Color(1.0, 0.88, 0.62) if (is_night or is_dusk) else Color(0.32, 0.44, 0.58))

				# Sloped colorful café / boutique awning overhanging the sidewalk!
				var awn_tilt := Basis(Vector3.FORWARD, side * 0.32)
				awn_mm.set_instance_transform(idx, Transform3D(b * awn_tilt * Basis.from_scale(Vector3(2.8, 0.24, bd * 0.84)), base_p + b * Vector3(face_x - side * 1.3, 4.15, 0.0)))
				awn_mm.set_instance_color(idx, awn_pal[idx % awn_pal.size()])

				# Illuminated retail shop signboard right above awning!
				sign_mm.set_instance_transform(idx, Transform3D(b * Basis.from_scale(Vector3(0.38, 1.35, bd * 0.66)), base_p + b * Vector3(face_x - side * 0.28, 5.45, 0.0)))
				sign_mm.set_instance_color(idx, sign_pal[idx % sign_pal.size()])
				idx += 1

		_add_mmi(parent, "CityShopBuildings", body_mm, _make_pbr_mat(Color(1, 1, 1), 0.72, 0.08, Color(0, 0, 0), 0.0, true))
		_add_mmi(parent, "CityShopRoofs", roof_mm, _make_pbr_mat(Color(1, 1, 1), 0.55, 0.24, Color(0, 0, 0), 0.0, true))
		var shop_win_mat := _make_pbr_mat(Color(1, 1, 1), 0.16, 0.25, Color(0, 0, 0), 0.0, true)
		if is_night or is_dusk:
			shop_win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_add_mmi(parent, "CityShopWindows", win_mm, shop_win_mat)
		_add_mmi(parent, "CityShopAwnings", awn_mm, _make_pbr_mat(Color(1, 1, 1), 0.68, 0.04, Color(0, 0, 0), 0.0, true))
		var shop_sign_mat := _make_pbr_mat(Color(1, 1, 1), 0.28, 0.20, Color(0, 0, 0), 0.0, true)
		if is_night or is_dusk:
			shop_sign_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_add_mmi(parent, "CityShopSigns", sign_mm, shop_sign_mat)

	elif road_env == "residential":
		# Charming regional houses, Swiss wooden chalets, Mediterranean villas, or heritage townhouses + garden walls!
		var step_z := 34.0 if quality != "LOW" else 46.0
		var rows := mini(155, int((track_len + 80.0) / step_z))
		var total := rows * sides.size()

		var house_mm := MultiMesh.new(); house_mm.transform_format = MultiMesh.TRANSFORM_3D; house_mm.use_colors = true
		var hbox := BoxMesh.new(); hbox.size = Vector3(1.0, 1.0, 1.0)
		house_mm.mesh = hbox; house_mm.instance_count = total

		var roof_mm := MultiMesh.new(); roof_mm.transform_format = MultiMesh.TRANSFORM_3D; roof_mm.use_colors = true
		var rprism := PrismMesh.new(); rprism.size = Vector3(1.0, 1.0, 1.0)
		roof_mm.mesh = rprism; roof_mm.instance_count = total

		var hwin_mm := MultiMesh.new(); hwin_mm.transform_format = MultiMesh.TRANSFORM_3D; hwin_mm.use_colors = true
		hwin_mm.mesh = hbox; hwin_mm.instance_count = total * 2

		var wall_mm := MultiMesh.new(); wall_mm.transform_format = MultiMesh.TRANSFORM_3D
		var gwall := BoxMesh.new(); gwall.size = Vector3(0.55, 1.15, step_z * 0.84)
		wall_mm.mesh = gwall; wall_mm.instance_count = total

		var wall_pal: Array = [Color(0.92, 0.88, 0.80), Color(0.88, 0.80, 0.70), Color(0.84, 0.74, 0.62)]
		var roof_pal: Array = [Color(0.68, 0.24, 0.16), Color(0.56, 0.20, 0.14), Color(0.28, 0.22, 0.20)]
		if region_theme == "switzerland":
			# Authentic Swiss timber & white-plaster alpine chalets with pitched red/brown/snow-trimmed roofs!
			wall_pal = [Color(0.54, 0.34, 0.20), Color(0.62, 0.40, 0.24), Color(0.88, 0.85, 0.80), Color(0.46, 0.28, 0.16)]
			roof_pal = [Color(0.86, 0.90, 0.95), Color(0.58, 0.20, 0.16), Color(0.76, 0.82, 0.88)]
		elif region_theme == "italy" or region_theme == "spain":
			wall_pal = [Color(0.94, 0.82, 0.64), Color(0.90, 0.72, 0.56), Color(0.95, 0.90, 0.82)]
			roof_pal = [Color(0.74, 0.30, 0.18), Color(0.66, 0.26, 0.16)]
		elif region_theme == "pakistan" or region_theme == "morocco":
			wall_pal = [Color(0.94, 0.92, 0.86), Color(0.88, 0.80, 0.68), Color(0.92, 0.86, 0.76)]
			roof_pal = [Color(0.76, 0.66, 0.54), Color(0.62, 0.26, 0.18)]
		elif region_theme == "japan":
			wall_pal = [Color(0.30, 0.24, 0.20), Color(0.88, 0.86, 0.82), Color(0.36, 0.28, 0.22)]
			roof_pal = [Color(0.16, 0.18, 0.22), Color(0.22, 0.24, 0.28)]

		var idx := 0
		for r in range(rows):
			var sz := 4.0 - float(r) * step_z
			var rx := get_road_x(sz, seed_val, amp, style)
			var yaw := get_road_heading(sz, seed_val, amp, style)
			var b := Basis(Vector3.UP, yaw)
			var base_p := Vector3(rx, 0.0, sz)
			for side in sides:
				var hw := rng.randf_range(9.0, 12.5)
				var hh := rng.randf_range(6.4, 9.2)
				var hd := rng.randf_range(12.0, 16.5)
				var face_x := side * 22.8
				var cx := face_x + side * (hw * 0.5)
				var gy := 0.0
				house_mm.set_instance_transform(idx, Transform3D(b * Basis.from_scale(Vector3(hw, hh, hd)), base_p + b * Vector3(cx, gy + hh * 0.5, 0.0)))
				house_mm.set_instance_color(idx, wall_pal[(idx + r) % wall_pal.size()])

				# Overhanging pitched chalet/villa roof
				var rh := rng.randf_range(3.6, 5.2)
				roof_mm.set_instance_transform(idx, Transform3D(b * Basis.from_scale(Vector3(hw * 1.18, rh, hd * 1.14)), base_p + b * Vector3(cx, gy + hh + rh * 0.5, 0.0)))
				roof_mm.set_instance_color(idx, roof_pal[idx % roof_pal.size()])

				# Warm cozy front windows (ground + upper chalet floor)
				hwin_mm.set_instance_transform(idx * 2, Transform3D(b * Basis.from_scale(Vector3(0.40, 1.8, hd * 0.54)), base_p + b * Vector3(face_x - side * 0.10, gy + 2.2, 0.0)))
				hwin_mm.set_instance_color(idx * 2, Color(1.0, 0.86, 0.54))
				hwin_mm.set_instance_transform(idx * 2 + 1, Transform3D(b * Basis.from_scale(Vector3(0.38, 1.5, hd * 0.44)), base_p + b * Vector3(face_x - side * 0.10, gy + hh * 0.72, 0.0)))
				hwin_mm.set_instance_color(idx * 2 + 1, Color(1.0, 0.82, 0.48))

				# Low stone / garden hedge wall along the sidewalk
				wall_mm.set_instance_transform(idx, Transform3D(b, base_p + b * Vector3(side * 19.8, 0.58, 0.0)))
				idx += 1

		_add_mmi(parent, "ResidentialHouses", house_mm, _make_pbr_mat(Color(1, 1, 1), 0.78, 0.05, Color(0, 0, 0), 0.0, true))
		_add_mmi(parent, "ResidentialRoofs", roof_mm, _make_pbr_mat(Color(1, 1, 1), 0.65, 0.08, Color(0, 0, 0), 0.0, true))
		var hwin_mat := _make_pbr_mat(Color(1, 1, 1), 0.18, 0.25, Color(0, 0, 0), 0.0, true)
		if is_night or is_dusk:
			hwin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_add_mmi(parent, "ResidentialWindows", hwin_mm, hwin_mat)
		var hedge_col := Color(0.20, 0.36, 0.18) if region_theme in ["switzerland", "uk", "france", "germany", "italy"] else Color(0.76, 0.72, 0.64)
		_add_mmi(parent, "ResidentialGardenWalls", wall_mm, _make_pbr_mat(hedge_col, 0.86, 0.04))

static func _build_regional_landmarks(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, region_theme: String, is_night: bool, is_dusk: bool, ocean_enabled: bool, quality: String) -> void:
	if region_theme == "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20600 + region_theme.hash()

	match region_theme:
		"dubai":
			# 1. Iconic Burj-Style 6-Tier Stepped Tapered Silver-Glass Mega-Spire visible right from the starting grid!
			var burj_z_list := [-260.0, -1450.0, -2900.0, -4800.0, -7200.0]
			var silver_glass := _make_pbr_mat(Color(0.78, 0.86, 0.94), 0.14, 0.85, Color(0.85, 0.92, 1.0), 0.55 if (is_night or is_dusk) else 0.08)
			var gold_trim := _make_pbr_mat(Color(0.94, 0.78, 0.36), 0.22, 0.88, Color(1.0, 0.82, 0.38), 1.2 if (is_night or is_dusk) else 0.15)
			for bi in range(burj_z_list.size()):
				var bz: float = burj_z_list[bi]
				if -bz > track_len + 200.0:
					break
				var rx := get_road_x(bz, seed_val, amp, style)
				var side := 1.0 if (bi % 2 == 0) else -1.0
				var bx := rx + side * 66.0
				var tower := Node3D.new()
				tower.name = "DubaiBurjSpire_%d" % bi
				tower.position = Vector3(bx, -2.0, bz)
				parent.add_child(tower)
				var tiers := [
					{"r": 16.0, "h": 58.0, "y": 29.0},
					{"r": 12.2, "h": 54.0, "y": 84.0},
					{"r": 8.8, "h": 48.0, "y": 134.0},
					{"r": 5.8, "h": 42.0, "y": 178.0},
					{"r": 3.2, "h": 34.0, "y": 215.0},
					{"r": 0.9, "h": 42.0, "y": 252.0}
				]
				for t in tiers:
					var mi := MeshInstance3D.new()
					var cm := CylinderMesh.new(); cm.top_radius = float(t.r) * 0.82; cm.bottom_radius = float(t.r); cm.height = float(t.h); cm.radial_segments = 6
					mi.mesh = cm; mi.material_override = silver_glass; mi.position = Vector3(0, float(t.y), 0)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					tower.add_child(mi)
				# Glowing spire beacon
				var bcn := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 1.8; sp.height = 3.6; sp.radial_segments = 8; sp.rings = 4
				bcn.mesh = sp; bcn.material_override = gold_trim; bcn.position = Vector3(0, 274.0, 0)
				bcn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tower.add_child(bcn)

			# 2. Sleek White-Gold Arabian Roadside Gateway Arches along both sides
			var arch_cnt := mini(40, int(track_len / 220.0))
			var col_mm := MultiMesh.new(); col_mm.transform_format = MultiMesh.TRANSFORM_3D
			var cbox := BoxMesh.new(); cbox.size = Vector3(1.6, 13.0, 1.6)
			col_mm.mesh = cbox; col_mm.instance_count = arch_cnt * 2
			var top_mm := MultiMesh.new(); top_mm.transform_format = MultiMesh.TRANSFORM_3D
			var tbox := BoxMesh.new(); tbox.size = Vector3(1.8, 1.5, 11.0)
			top_mm.mesh = tbox; top_mm.instance_count = arch_cnt
			for ai in range(arch_cnt):
				var az := -70.0 - float(ai) * 220.0
				var arx := get_road_x(az, seed_val, amp, style)
				var side := 1.0 if (ai % 2 == 0) else -1.0
				col_mm.set_instance_transform(ai * 2, Transform3D(Basis.IDENTITY, Vector3(arx + side * 19.5, 6.5, az - 4.5)))
				col_mm.set_instance_transform(ai * 2 + 1, Transform3D(Basis.IDENTITY, Vector3(arx + side * 19.5, 6.5, az + 4.5)))
				top_mm.set_instance_transform(ai, Transform3D(Basis.IDENTITY, Vector3(arx + side * 19.5, 13.2, az)))
			_add_mmi(parent, "DubaiArchColumns", col_mm, _make_pbr_mat(Color(0.95, 0.93, 0.88), 0.30, 0.25))
			_add_mmi(parent, "DubaiArchCrowns", top_mm, gold_trim)

		"france", "monaco":
			# 1. Iconic Eiffel-Style Tapered Iron Lattice Tower visible from the starting grid & along the boulevard!
			var iron_mat := _make_pbr_mat(Color(0.32, 0.26, 0.22), 0.42, 0.78, Color(0.98, 0.78, 0.40), 0.65 if (is_night or is_dusk) else 0.0)
			var gold_bcn := _make_pbr_mat(Color(1.0, 0.88, 0.56), 0.18, 0.6, Color(1.0, 0.86, 0.48), 3.2 if (is_night or is_dusk) else 0.45)
			var eiffel_z := [-230.0, -1450.0, -3100.0, -5200.0]
			for ei in range(eiffel_z.size()):
				var ez: float = eiffel_z[ei]
				if -ez > track_len + 200.0:
					break
				var rx := get_road_x(ez, seed_val, amp, style)
				var side := -1.0 if (ei % 2 == 0 and not ocean_enabled) else 1.0
				var et := Node3D.new()
				et.name = "ParisEiffelTower_%d" % ei
				et.position = Vector3(rx + side * 56.0, -1.0, ez)
				parent.add_child(et)
				# 4 splayed curved base legs
				for lx in [-1.0, 1.0]:
					for lz in [-1.0, 1.0]:
						var leg := MeshInstance3D.new()
						var lm := BoxMesh.new(); lm.size = Vector3(4.2, 48.0, 4.2)
						leg.mesh = lm; leg.material_override = iron_mat
						leg.position = Vector3(lx * 13.5, 22.0, lz * 13.5)
						leg.rotation_degrees = Vector3(-lz * 16.0, 0.0, lx * 16.0)
						leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						et.add_child(leg)
				# 1st & 2nd observation decks
				for deck in [{"w": 22.0, "y": 44.0, "h": 3.5}, {"w": 13.5, "y": 82.0, "h": 3.0}]:
					var dmi := MeshInstance3D.new()
					var dm := BoxMesh.new(); dm.size = Vector3(float(deck.w), float(deck.h), float(deck.w))
					dmi.mesh = dm; dmi.material_override = iron_mat; dmi.position = Vector3(0, float(deck.y), 0)
					dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					et.add_child(dmi)
				# Tapered upper lattice shaft + spire
				var mid := MeshInstance3D.new()
				var mm := CylinderMesh.new(); mm.top_radius = 4.6; mm.bottom_radius = 10.0; mm.height = 42.0; mm.radial_segments = 4
				mid.mesh = mm; mid.material_override = iron_mat; mid.position = Vector3(0, 63.0, 0); mid.rotation_degrees.y = 45.0
				mid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				et.add_child(mid)
				var spire := MeshInstance3D.new()
				var sm := CylinderMesh.new(); sm.top_radius = 0.6; sm.bottom_radius = 4.8; sm.height = 86.0; sm.radial_segments = 4
				spire.mesh = sm; spire.material_override = iron_mat; spire.position = Vector3(0, 126.0, 0); spire.rotation_degrees.y = 45.0
				spire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				et.add_child(spire)
				var tip := MeshInstance3D.new()
				var tsp := SphereMesh.new(); tsp.radius = 2.0; tsp.height = 4.0; tsp.radial_segments = 8; tsp.rings = 4
				tip.mesh = tsp; tip.material_override = gold_bcn; tip.position = Vector3(0, 170.0, 0)
				tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				et.add_child(tip)
			_build_avenue_trees(parent, track_len, seed_val, amp, style, ocean_enabled, Color(0.24, 0.48, 0.22), 38.0)

		"switzerland", "germany":
			# 1. Towering Snow-Capped Jagged Alpine Peaks flanking BOTH sides of the highway!
			var peak_cnt := mini(76, int(track_len / 120.0) * 2)
			var rock_mm := MultiMesh.new(); rock_mm.transform_format = MultiMesh.TRANSFORM_3D
			var rcone := CylinderMesh.new(); rcone.top_radius = 8.0; rcone.bottom_radius = 46.0; rcone.height = 115.0; rcone.radial_segments = 6
			rock_mm.mesh = rcone; rock_mm.instance_count = peak_cnt
			var snow_mm := MultiMesh.new(); snow_mm.transform_format = MultiMesh.TRANSFORM_3D
			var scone := CylinderMesh.new(); scone.top_radius = 0.8; scone.bottom_radius = 22.0; scone.height = 48.0; scone.radial_segments = 6
			snow_mm.mesh = scone; snow_mm.instance_count = peak_cnt
			for pi in range(peak_cnt):
				var side := -1.0 if (pi % 2 == 0 and not ocean_enabled) else 1.0
				var pz := -60.0 - float(pi / 2) * 125.0 + rng.randf_range(-25.0, 25.0)
				var rx := get_road_x(pz, seed_val, amp, style)
				var sc := rng.randf_range(0.85, 1.55)
				var px := rx + side * rng.randf_range(78.0, 145.0)
				var rot := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
				rock_mm.set_instance_transform(pi, Transform3D(rot * Basis.from_scale(Vector3(sc, sc, sc)), Vector3(px, 52.0 * sc - 10.0, pz)))
				snow_mm.set_instance_transform(pi, Transform3D(rot * Basis.from_scale(Vector3(sc, sc, sc)), Vector3(px, 114.0 * sc - 10.0, pz)))
			_add_mmi(parent, "AlpineGranitePeaks", rock_mm, _make_pbr_mat(Color(0.32, 0.35, 0.40), 0.90, 0.04))
			_add_mmi(parent, "AlpineSnowCaps", snow_mm, _make_pbr_mat(Color(0.94, 0.97, 1.0), 0.52, 0.05))

			# 2. Dense 3-Tiered Evergreen Alpine Pine Conifer Forests along both sides!
			_build_pine_forest(parent, track_len, seed_val, amp, style, ocean_enabled, region_theme == "switzerland")

		"japan":
			# 1. Vibrant Vermilion-Red Torii Shrine Gates along roadside overlooks!
			var torii_cnt := mini(52, int(track_len / 145.0))
			var pil_mm := MultiMesh.new(); pil_mm.transform_format = MultiMesh.TRANSFORM_3D
			var pcyl := CylinderMesh.new(); pcyl.top_radius = 0.36; pcyl.bottom_radius = 0.46; pcyl.height = 9.2; pcyl.radial_segments = 8
			pil_mm.mesh = pcyl; pil_mm.instance_count = torii_cnt * 2
			var beam_mm := MultiMesh.new(); beam_mm.transform_format = MultiMesh.TRANSFORM_3D
			var bbox := BoxMesh.new(); bbox.size = Vector3(1.1, 0.95, 9.8)
			beam_mm.mesh = bbox; beam_mm.instance_count = torii_cnt * 2
			var cap_mm := MultiMesh.new(); cap_mm.transform_format = MultiMesh.TRANSFORM_3D
			var cbox := BoxMesh.new(); cbox.size = Vector3(1.25, 0.55, 10.6)
			cap_mm.mesh = cbox; cap_mm.instance_count = torii_cnt
			for ti in range(torii_cnt):
				var tz := -68.0 - float(ti) * 145.0
				var rx := get_road_x(tz, seed_val, amp, style)
				var yaw := get_road_heading(tz, seed_val, amp, style)
				var b := Basis(Vector3.UP, yaw)
				var side := 1.0 if (ti % 2 == 0 or ocean_enabled) else -1.0
				var bp := Vector3(rx, 0.0, tz)
				pil_mm.set_instance_transform(ti * 2, Transform3D(b, bp + b * Vector3(side * 19.2, 4.6, -2.9)))
				pil_mm.set_instance_transform(ti * 2 + 1, Transform3D(b, bp + b * Vector3(side * 19.2, 4.6, 2.9)))
				beam_mm.set_instance_transform(ti * 2, Transform3D(b, bp + b * Vector3(side * 19.2, 9.1, 0.0)))
				beam_mm.set_instance_transform(ti * 2 + 1, Transform3D(b * Basis.from_scale(Vector3(0.8, 0.72, 0.84)), bp + b * Vector3(side * 19.2, 7.2, 0.0)))
				cap_mm.set_instance_transform(ti, Transform3D(b, bp + b * Vector3(side * 19.2, 9.75, 0.0)))
			var vermilion := _make_pbr_mat(Color(0.88, 0.14, 0.09), 0.38, 0.12, Color(0.95, 0.18, 0.10), 0.42 if is_night else 0.0)
			_add_mmi(parent, "JapanToriiPillars", pil_mm, vermilion)
			_add_mmi(parent, "JapanToriiBeams", beam_mm, vermilion)
			_add_mmi(parent, "JapanToriiCaps", cap_mm, _make_pbr_mat(Color(0.08, 0.09, 0.12), 0.45, 0.25))

			# 2. Blooming Pink Sakura (Cherry Blossom) Trees along both sides!
			_build_avenue_trees(parent, track_len, seed_val, amp, style, ocean_enabled, Color(0.98, 0.66, 0.78), 36.0)

			# 3. Tokyo Cyberpunk Vertical Neon Billboards on both sides!
			var neon_cnt := mini(84, int(track_len / 95.0))
			var neon_mm := MultiMesh.new(); neon_mm.transform_format = MultiMesh.TRANSFORM_3D; neon_mm.use_colors = true
			var nbox := BoxMesh.new(); nbox.size = Vector3(0.55, 11.5, 3.2)
			neon_mm.mesh = nbox; neon_mm.instance_count = neon_cnt
			var npal := [Color(1.0, 0.12, 0.68), Color(0.08, 0.94, 1.0), Color(1.0, 0.84, 0.12), Color(1.0, 0.22, 0.26), Color(0.56, 0.22, 1.0)]
			for ni in range(neon_cnt):
				var nz := -48.0 - float(ni) * 95.0
				var rx := get_road_x(nz, seed_val, amp, style)
				var yaw := get_road_heading(nz, seed_val, amp, style)
				var b := Basis(Vector3.UP, yaw)
				var side := -1.0 if (ni % 2 == 0 and not ocean_enabled) else 1.0
				neon_mm.set_instance_transform(ni, Transform3D(b, Vector3(rx, 0.0, nz) + b * Vector3(side * 19.6, 12.2, 0.0)))
				neon_mm.set_instance_color(ni, npal[ni % npal.size()])
			var neon_mat := _make_pbr_mat(Color(1, 1, 1), 0.18, 0.2, Color(0, 0, 0), 0.0, true)
			neon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_add_mmi(parent, "TokyoNeonBillboards", neon_mm, neon_mat)

			# 4. Majestic Snow-Capped Mt. Fuji Silhouette on the horizon!
			for fi in range(3):
				var fz := -480.0 - float(fi) * 2400.0
				if -fz > track_len + 400.0:
					break
				var rx := get_road_x(fz, seed_val, amp, style)
				var fuji := Node3D.new(); fuji.name = "MtFuji_%d" % fi
				fuji.position = Vector3(rx + 150.0, -8.0, fz)
				parent.add_child(fuji)
				var fbase := MeshInstance3D.new()
				var fb_m := CylinderMesh.new(); fb_m.top_radius = 28.0; fb_m.bottom_radius = 125.0; fb_m.height = 145.0; fb_m.radial_segments = 16
				fbase.mesh = fb_m; fbase.material_override = _make_pbr_mat(Color(0.20, 0.24, 0.36), 0.9, 0.02); fbase.position = Vector3(0, 72.0, 0)
				fbase.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fuji.add_child(fbase)
				var fsnow := MeshInstance3D.new()
				var fs_m := CylinderMesh.new(); fs_m.top_radius = 14.0; fs_m.bottom_radius = 44.0; fs_m.height = 46.0; fs_m.radial_segments = 16
				fsnow.mesh = fs_m; fsnow.material_override = _make_pbr_mat(Color(0.94, 0.96, 1.0), 0.5, 0.04, Color(0.75, 0.85, 1.0), 0.25 if is_night else 0.0); fsnow.position = Vector3(0, 150.0, 0)
				fsnow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fuji.add_child(fsnow)

		"china":
			# 1. Multi-Tiered Crimson-and-Gold Chinese Pagodas + Glowing Red Silk Festival Lanterns + Oriental Pearl Towers!
			var crim := _make_pbr_mat(Color(0.78, 0.12, 0.12), 0.45, 0.15)
			var gold_roof := _make_pbr_mat(Color(0.92, 0.72, 0.20), 0.32, 0.65)
			var pag_z := [-140.0, -780.0, -1600.0, -2600.0, -3800.0, -5200.0]
			for pi in range(pag_z.size()):
				var pz: float = pag_z[pi]
				if -pz > track_len + 100.0:
					break
				var rx := get_road_x(pz, seed_val, amp, style)
				var side := 1.0 if (pi % 2 == 0 or ocean_enabled) else -1.0
				var pag := Node3D.new(); pag.name = "ChinaPagoda_%d" % pi
				pag.position = Vector3(rx + side * 38.0, -1.0, pz)
				parent.add_child(pag)
				for tier in range(4):
					var sc := 1.0 - float(tier) * 0.18
					var ty := float(tier) * 8.2
					var body := MeshInstance3D.new()
					var bm := CylinderMesh.new(); bm.top_radius = 6.2 * sc; bm.bottom_radius = 6.5 * sc; bm.height = 6.5; bm.radial_segments = 8
					body.mesh = bm; body.material_override = crim; body.position = Vector3(0, ty + 3.2, 0)
					body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pag.add_child(body)
					var eave := MeshInstance3D.new()
					var em := CylinderMesh.new(); em.top_radius = 4.2 * sc; em.bottom_radius = 9.6 * sc; em.height = 2.6; em.radial_segments = 8
					eave.mesh = em; eave.material_override = gold_roof; eave.position = Vector3(0, ty + 7.2, 0)
					eave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pag.add_child(eave)
			# Glowing Red Silk Festival Lanterns along BOTH sides!
			var l_cnt := mini(110, int(track_len / 64.0) * 2)
			var l_mm := MultiMesh.new(); l_mm.transform_format = MultiMesh.TRANSFORM_3D
			var lsph := SphereMesh.new(); lsph.radius = 0.85; lsph.height = 1.9; lsph.radial_segments = 8; lsph.rings = 5
			l_mm.mesh = lsph; l_mm.instance_count = l_cnt
			for li in range(l_cnt):
				var lz := -35.0 - float(li / 2) * 64.0
				var rx := get_road_x(lz, seed_val, amp, style)
				var side := -1.0 if (li % 2 == 0 and not ocean_enabled) else 1.0
				l_mm.set_instance_transform(li, Transform3D(Basis.IDENTITY, Vector3(rx + side * 16.5, 6.2, lz)))
			_add_mmi(parent, "ChinaRedLanterns", l_mm, _make_pbr_mat(Color(0.98, 0.14, 0.12), 0.3, 0.1, Color(1.0, 0.20, 0.10), 2.8 if (is_night or is_dusk) else 0.85))
			# Oriental Pearl Twin-Sphere Skyline Tower
			for oi in range(2):
				var oz := -340.0 - float(oi) * 2200.0
				if -oz > track_len:
					break
				var rx := get_road_x(oz, seed_val, amp, style)
				var op := Node3D.new(); op.name = "OrientalPearl_%d" % oi
				op.position = Vector3(rx + 68.0, -2.0, oz)
				parent.add_child(op)
				var sh := MeshInstance3D.new()
				var shm := CylinderMesh.new(); shm.top_radius = 1.8; shm.bottom_radius = 4.2; shm.height = 185.0; shm.radial_segments = 10
				sh.mesh = shm; sh.material_override = _make_pbr_mat(Color(0.84, 0.88, 0.94), 0.2, 0.85); sh.position = Vector3(0, 92.0, 0)
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; op.add_child(sh)
				for sy in [{"y": 62.0, "r": 12.5}, {"y": 128.0, "r": 9.2}]:
					var sp := MeshInstance3D.new()
					var spm := SphereMesh.new(); spm.radius = float(sy.r); spm.height = float(sy.r) * 2.0; spm.radial_segments = 12; spm.rings = 8
					sp.mesh = spm; sp.material_override = _make_pbr_mat(Color(0.98, 0.26, 0.56), 0.22, 0.45, Color(1.0, 0.22, 0.62), 2.2 if (is_night or is_dusk) else 0.35)
					sp.position = Vector3(0, float(sy.y), 0); sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; op.add_child(sp)

		"egypt":
			# Monumental Golden Giza Pyramids on the desert horizon!
			var sand_pyr := _make_pbr_mat(Color(0.86, 0.72, 0.46), 0.84, 0.04)
			var pz_list := [-260.0, -1350.0, -2800.0, -4500.0]
			for pi in range(pz_list.size()):
				var pz: float = pz_list[pi]
				if -pz > track_len + 200.0:
					break
				var rx := get_road_x(pz, seed_val, amp, style)
				var side := 1.0 if (pi % 2 == 0) else -1.0
				var pyr := MeshInstance3D.new(); pyr.name = "GizaPyramid_%d" % pi
				var pm := CylinderMesh.new(); pm.top_radius = 0.4; pm.bottom_radius = 78.0; pm.height = 112.0; pm.radial_segments = 4
				pyr.mesh = pm; pyr.material_override = sand_pyr
				pyr.position = Vector3(rx + side * 112.0, 52.0, pz); pyr.rotation_degrees.y = 45.0
				pyr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(pyr)

		"pakistan", "turkey":
			# Iconic White-and-Gold Marble Domes & 4 Slender Minarets (Faisal / Blue Mosque inspired silhouettes)
			var marble := _make_pbr_mat(Color(0.95, 0.96, 0.98), 0.28, 0.12, Color(0.95, 0.96, 1.0), 0.35 if is_night else 0.0)
			var gold_m := _make_pbr_mat(Color(0.96, 0.78, 0.26), 0.22, 0.85, Color(1.0, 0.84, 0.32), 1.4 if (is_night or is_dusk) else 0.1)
			for mi_i in range(3):
				var mz := -240.0 - float(mi_i) * 1800.0
				if -mz > track_len:
					break
				var rx := get_road_x(mz, seed_val, amp, style)
				var side := 1.0 if (mi_i % 2 == 0 or ocean_enabled) else -1.0
				var mnode := Node3D.new(); mnode.name = "MarbleLandmark_%d" % mi_i
				mnode.position = Vector3(rx + side * 62.0, -1.0, mz)
				parent.add_child(mnode)
				var dome := MeshInstance3D.new()
				var dm := SphereMesh.new(); dm.radius = 20.0; dm.height = 28.0; dm.radial_segments = 12; dm.rings = 8
				dome.mesh = dm; dome.material_override = marble; dome.position = Vector3(0, 18.0, 0)
				dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mnode.add_child(dome)
				for mx in [-22.0, 22.0]:
					for mzo in [-18.0, 18.0]:
						var min_m := MeshInstance3D.new()
						var mc := CylinderMesh.new(); mc.top_radius = 1.2; mc.bottom_radius = 2.0; mc.height = 68.0; mc.radial_segments = 8
						min_m.mesh = mc; min_m.material_override = marble; min_m.position = Vector3(mx, 34.0, mzo)
						min_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mnode.add_child(min_m)
						var tip := MeshInstance3D.new()
						var tc := CylinderMesh.new(); tc.top_radius = 0.1; tc.bottom_radius = 1.3; tc.height = 7.0; tc.radial_segments = 8
						tip.mesh = tc; tip.material_override = gold_m; tip.position = Vector3(mx, 71.5, mzo)
						tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mnode.add_child(tip)
			_build_avenue_trees(parent, track_len, seed_val, amp, style, ocean_enabled, Color(0.16, 0.42, 0.22), 40.0)

		"uk":
			# Iconic Big Ben Gothic Clocktower silhouette!
			var stone := _make_pbr_mat(Color(0.80, 0.72, 0.56), 0.72, 0.08)
			var clock_m := _make_pbr_mat(Color(1.0, 0.96, 0.84), 0.2, 0.1, Color(1.0, 0.94, 0.74), 2.4 if (is_night or is_dusk) else 0.35)
			var spire_m := _make_pbr_mat(Color(0.18, 0.22, 0.26), 0.48, 0.45)
			for bi in range(3):
				var bz := -220.0 - float(bi) * 1800.0
				if -bz > track_len:
					break
				var rx := get_road_x(bz, seed_val, amp, style)
				var bb := Node3D.new(); bb.name = "BigBen_%d" % bi
				bb.position = Vector3(rx + 54.0, -1.0, bz)
				parent.add_child(bb)
				var shaft := MeshInstance3D.new()
				var sm := BoxMesh.new(); sm.size = Vector3(13.0, 76.0, 13.0)
				shaft.mesh = sm; shaft.material_override = stone; shaft.position = Vector3(0, 38.0, 0)
				shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bb.add_child(shaft)
				var face := MeshInstance3D.new()
				var fm := BoxMesh.new(); fm.size = Vector3(13.6, 9.0, 13.6)
				face.mesh = fm; face.material_override = clock_m; face.position = Vector3(0, 66.0, 0)
				face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bb.add_child(face)
				var roof := MeshInstance3D.new()
				var rm := CylinderMesh.new(); rm.top_radius = 0.4; rm.bottom_radius = 8.8; rm.height = 28.0; rm.radial_segments = 4
				roof.mesh = rm; roof.material_override = spire_m; roof.position = Vector3(0, 90.0, 0); roof.rotation_degrees.y = 45.0
				roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bb.add_child(roof)
			_build_avenue_trees(parent, track_len, seed_val, amp, style, ocean_enabled, Color(0.22, 0.46, 0.24), 42.0)

		"italy", "spain":
			# Tall slender Italian Cypress Pines along the road + warm stone aqueduct arches!
			_build_cypress_trees(parent, track_len, seed_val, amp, style, ocean_enabled)

		"singapore", "australia", "brazil":
			# Iconic Marina Bay Triple-Tower SkyPark Silhouette!
			var glass_m := _make_pbr_mat(Color(0.76, 0.86, 0.96), 0.16, 0.82, Color(0.50, 0.85, 1.0), 0.65 if (is_night or is_dusk) else 0.08)
			var deck_m := _make_pbr_mat(Color(0.92, 0.94, 0.98), 0.22, 0.65, Color(1.0, 0.82, 0.36), 1.4 if (is_night or is_dusk) else 0.12)
			for si in range(2):
				var sz := -260.0 - float(si) * 2000.0
				if -sz > track_len:
					break
				var rx := get_road_x(sz, seed_val, amp, style)
				var mbs := Node3D.new(); mbs.name = "MarinaSkyPark_%d" % si
				mbs.position = Vector3(rx + 68.0, -2.0, sz)
				parent.add_child(mbs)
				for tz in [-22.0, 0.0, 22.0]:
					var tw := MeshInstance3D.new()
					var tm := BoxMesh.new(); tm.size = Vector3(11.0, 96.0, 11.0)
					tw.mesh = tm; tw.material_override = glass_m; tw.position = Vector3(0, 48.0, tz)
					tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mbs.add_child(tw)
				var skypark := MeshInstance3D.new()
				var spm := BoxMesh.new(); spm.size = Vector3(16.0, 5.5, 72.0)
				skypark.mesh = spm; skypark.material_override = deck_m; skypark.position = Vector3(0, 98.5, 0)
				skypark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mbs.add_child(skypark)

		"usa", "korea", "saudi", "morocco":
			_build_avenue_trees(parent, track_len, seed_val, amp, style, ocean_enabled, Color(0.24, 0.50, 0.24), 44.0)

static func _build_avenue_trees(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, ocean_enabled: bool, crown_col: Color, spacing: float) -> void:
	var sides: Array[float] = []
	if ocean_enabled:
		sides.append(1.0)
	else:
		sides.append(-1.0)
		sides.append(1.0)
	var rows := mini(140, int((track_len + 80.0) / spacing))
	var total := rows * sides.size()
	var tr_mm := MultiMesh.new(); tr_mm.transform_format = MultiMesh.TRANSFORM_3D
	var tm := CylinderMesh.new(); tm.top_radius = 0.20; tm.bottom_radius = 0.34; tm.height = 4.4; tm.radial_segments = 6
	tr_mm.mesh = tm; tr_mm.instance_count = total
	var cr_mm := MultiMesh.new(); cr_mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := SphereMesh.new(); cm.radius = 2.6; cm.height = 3.8; cm.radial_segments = 9; cm.rings = 6
	cr_mm.mesh = cm; cr_mm.instance_count = total
	var idx := 0
	for r in range(rows):
		var z := 10.0 - float(r) * spacing
		var rx := get_road_x(z, seed_val, amp, style)
		for side in sides:
			var px := rx + side * 18.2
			tr_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, 2.2, z)))
			cr_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, 5.4, z)))
			idx += 1
	_add_mmi(parent, "RegionalAvenueTrunks", tr_mm, _make_pbr_mat(Color(0.36, 0.24, 0.16), 0.90, 0.02))
	_add_mmi(parent, "RegionalAvenueCrowns", cr_mm, _make_pbr_mat(crown_col, 0.72, 0.04))

static func _build_pine_forest(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, ocean_enabled: bool, snow_dusted: bool) -> void:
	var sides: Array[float] = []
	if ocean_enabled:
		sides.append(1.0)
	else:
		sides.append(-1.0)
		sides.append(1.0)
	var rows := mini(140, int((track_len + 80.0) / 30.0))
	var total := rows * sides.size()
	var tr_mm := MultiMesh.new(); tr_mm.transform_format = MultiMesh.TRANSFORM_3D
	var tm := CylinderMesh.new(); tm.top_radius = 0.22; tm.bottom_radius = 0.36; tm.height = 3.8; tm.radial_segments = 6
	tr_mm.mesh = tm; tr_mm.instance_count = total
	var pn_mm := MultiMesh.new(); pn_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := CylinderMesh.new(); pm.top_radius = 0.15; pm.bottom_radius = 2.6; pm.height = 8.4; pm.radial_segments = 7
	pn_mm.mesh = pm; pn_mm.instance_count = total * 2
	var idx := 0
	for r in range(rows):
		var z := 8.0 - float(r) * 30.0
		var rx := get_road_x(z, seed_val, amp, style)
		for side in sides:
			var lat := 19.0 + float((r + idx) % 3) * 1.4
			var px := rx + side * lat
			tr_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, 1.9, z)))
			pn_mm.set_instance_transform(idx * 2, Transform3D(Basis.IDENTITY, Vector3(px, 6.4, z)))
			pn_mm.set_instance_transform(idx * 2 + 1, Transform3D(Basis.from_scale(Vector3(0.76, 0.78, 0.76)), Vector3(px, 9.6, z)))
			idx += 1
	_add_mmi(parent, "AlpinePineTrunks", tr_mm, _make_pbr_mat(Color(0.34, 0.22, 0.14), 0.90, 0.02))
	var pine_col := Color(0.16, 0.36, 0.24) if not snow_dusted else Color(0.22, 0.42, 0.32)
	_add_mmi(parent, "AlpinePineFoliage", pn_mm, _make_pbr_mat(pine_col, 0.78, 0.02))

static func _build_cypress_trees(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, ocean_enabled: bool) -> void:
	var sides: Array[float] = []
	if ocean_enabled:
		sides.append(1.0)
	else:
		sides.append(-1.0)
		sides.append(1.0)
	var rows := mini(130, int((track_len + 80.0) / 34.0))
	var total := rows * sides.size()
	var cy_mm := MultiMesh.new(); cy_mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new(); cm.top_radius = 0.25; cm.bottom_radius = 1.15; cm.height = 10.5; cm.radial_segments = 7
	cy_mm.mesh = cm; cy_mm.instance_count = total
	var idx := 0
	for r in range(rows):
		var z := 8.0 - float(r) * 34.0
		var rx := get_road_x(z, seed_val, amp, style)
		for side in sides:
			cy_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(rx + side * 18.5, 5.2, z)))
			idx += 1
	_add_mmi(parent, "MediterraneanCypress", cy_mm, _make_pbr_mat(Color(0.14, 0.34, 0.16), 0.80, 0.02))
