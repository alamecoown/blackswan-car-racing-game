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
	else:
		env.ambient_light_energy = 0.58
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05 if is_showroom else (1.16 if is_night else (1.08 if is_dusk else 1.02))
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

	# --- 6. Coastal Palm Trees, Layered Hillside Foliage, Overhead Steel-Truss LED Gantries & Street Lamps ---
	_build_coastal_foliage_and_furniture(parent, track_len, seed_val, amp, style, is_desert, is_night, is_dusk, has_streetlights)

	# --- 7. 2026 STEPPED 3D STADIUM PAVILIONS WITH REAL 3D VOLUMETRIC SPECTATORS, STEEL-TRUSS GANTRIES & CHECKERED GRID! ---
	_build_grandstand_complex(parent, -24.0, get_road_x(-24.0, seed_val, amp, style), "START  •  SUHAILA GRAND PRIX 2026", is_night, true, quality)
	_build_grandstand_complex(parent, -92.0, get_road_x(-92.0, seed_val, amp, style), "SUHAILA CIRCUIT  •  BLACKSWAN 2026", is_night, true, quality)
	_build_starting_grid_markings(parent)
	var mid_z := -1100.0
	var mid_cnt := 0
	var max_mid := 1 if quality == "LOW" else (2 if quality != "ULTRA" else 5)
	while mid_z > -track_len + 400.0 and mid_cnt < max_mid:
		_build_grandstand_complex(parent, mid_z, get_road_x(mid_z, seed_val, amp, style), "SUHAILA  •  BLACKSWAN GRAND PRIX", is_night, false, quality)
		mid_z -= 1200.0
		mid_cnt += 1
	_build_grandstand_complex(parent, -track_len, get_road_x(-track_len, seed_val, amp, style), "FINISH LINE  •  SUHAILA CHAMPION", is_night, true, quality)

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

static func _build_coastal_foliage_and_furniture(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, is_night: bool, is_dusk: bool = false, has_streetlights: bool = false) -> void:
	# 1. Lush Coastal Palm Trees with 8 Layered Fronds & Textured Bark Trunks
	var palm_pos: Array[Vector3] = []
	var z := 20.0
	var idx := 0
	while z > -track_len - 100.0:
		var rx := get_road_x(z, seed_val, amp, style)
		palm_pos.append(Vector3(rx + 21.8 + float(idx % 3) * 2.6, -1.4, z))
		z -= 42.0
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
	var bark_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/bark_diff.jpg"):
		bark_mat.albedo_texture = load("res://assets/textures/bark_diff.jpg")
	if ResourceLoader.exists("res://assets/textures/bark_nor.jpg"):
		bark_mat.normal_enabled = true; bark_mat.normal_texture = load("res://assets/textures/bark_nor.jpg")
	bark_mat.albedo_color = Color(0.52, 0.38, 0.25); bark_mat.roughness = 0.88
	pt_mmi.material_override = bark_mat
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
