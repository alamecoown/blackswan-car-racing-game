extends RefCounted
class_name WorldBuilder

static func get_road_x(z: float, seed_val: float, amp: float) -> float:
	return sin(z * 0.0022 + seed_val) * amp + cos(z * 0.00095 - seed_val * 0.7) * (amp * 0.55)

static func setup_environment(world_env: WorldEnvironment, sun: DirectionalLight3D, biome: Dictionary, quality: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	var hdr_path: String = biome.get("hdri", "res://assets/hdri/alpine_day.hdr")
	if ResourceLoader.exists(hdr_path):
		sky_mat.panorama = load(hdr_path)
	sky_mat.energy_multiplier = float(biome.get("sky_energy", 1.25))
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85 if not biome.get("night", false) else 0.50
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 4.5

	env.glow_enabled = (quality != "BALANCED")
	env.glow_intensity = 0.45
	env.glow_strength = 0.90
	env.glow_bloom = 0.16
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_light_color = biome.get("fog_color", Color(0.55, 0.76, 0.95))
	env.fog_density = float(biome.get("fog_density", 0.00028))
	env.fog_sky_affect = 0.15

	world_env.environment = env

	sun.light_color = biome.get("sun_color", Color(1.0, 0.97, 0.90))
	sun.light_energy = float(biome.get("sun_energy", 1.85))
	sun.rotation_degrees = Vector3(float(biome.get("sun_pitch", -34.0)), float(biome.get("sun_yaw", 38.0)), 0.0)
	sun.shadow_enabled = (quality != "BALANCED")
	sun.directional_shadow_max_distance = 120.0 if quality == "ULTRA" else 75.0

static func build_race_track(parent: Node3D, level_cfg: Dictionary) -> void:
	var biome: Dictionary = level_cfg.biome
	var track_len: float = float(level_cfg.track_length)
	var seed_val: float = float(level_cfg.curve_seed)
	var amp: float = float(level_cfg.curve_amp)
	var road_half_w := 12.0

	# --- 1. Curved PBR Asphalt Highway Mesh (proper upward winding + double-sided safe) ---
	var road_st := SurfaceTool.new()
	road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_len := 16.0
	var num_segs := int((track_len + 360.0) / seg_len)
	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp)
		var x1 := get_road_x(z1, seed_val, amp)
		var v0 := float(i) * 0.7
		var v1 := float(i + 1) * 0.7

		var p00 := Vector3(x0 - road_half_w, 0.0, z0)
		var p10 := Vector3(x0 + road_half_w, 0.0, z0)
		var p01 := Vector3(x1 - road_half_w, 0.0, z1)
		var p11 := Vector3(x1 + road_half_w, 0.0, z1)

		road_st.set_normal(Vector3.UP)
		road_st.set_uv(Vector2(0, v0)); road_st.add_vertex(p00)
		road_st.set_uv(Vector2(0, v1)); road_st.add_vertex(p01)
		road_st.set_uv(Vector2(3, v0)); road_st.add_vertex(p10)

		road_st.set_uv(Vector2(3, v0)); road_st.add_vertex(p10)
		road_st.set_uv(Vector2(0, v1)); road_st.add_vertex(p01)
		road_st.set_uv(Vector2(3, v1)); road_st.add_vertex(p11)

	var road_mesh := MeshInstance3D.new()
	road_mesh.name = "HighwayRoad"
	road_mesh.mesh = road_st.commit()
	var road_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/asphalt_diff.jpg"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_diff.jpg")
	if ResourceLoader.exists("res://assets/textures/asphalt_nor.jpg"):
		road_mat.normal_enabled = true
		road_mat.normal_texture = load("res://assets/textures/asphalt_nor.jpg")
	if ResourceLoader.exists("res://assets/textures/asphalt_rough.jpg"):
		road_mat.roughness_texture = load("res://assets/textures/asphalt_rough.jpg")
	road_mat.albedo_color = Color(0.42, 0.44, 0.48)
	road_mat.roughness = 0.52
	road_mat.metallic = 0.10
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	parent.add_child(road_mesh)

	# --- 2. Crisp White Lane Dashes + Yellow Shoulder Lines + Concrete Highway Guardrails ---
	var lane_st := SurfaceTool.new()
	lane_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yellow_st := SurfaceTool.new()
	yellow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new()
	rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp)
		var x1 := get_road_x(z1, seed_val, amp)

		# Dashed white lane lines (4-lane coastal expressway)
		if i % 2 == 0:
			for lx in [-4.0, 0.0, 4.0]:
				_add_quad(lane_st,
					Vector3(x0 + lx - 0.13, 0.05, z0),
					Vector3(x0 + lx + 0.13, 0.05, z0),
					Vector3(x1 + lx - 0.13, 0.05, z1),
					Vector3(x1 + lx + 0.13, 0.05, z1),
					Vector3.UP)

		# Continuous bright edge shoulder lines
		for side in [-1.0, 1.0]:
			var sx: float = float(side) * (road_half_w - 0.7)
			_add_quad(yellow_st,
				Vector3(x0 + sx - 0.14, 0.05, z0),
				Vector3(x0 + sx + 0.14, 0.05, z0),
				Vector3(x1 + sx - 0.14, 0.05, z1),
				Vector3(x1 + sx + 0.14, 0.05, z1),
				Vector3.UP)

			# Concrete highway barrier walls on both sides + overpass apron down to y=-5
			var rx0: float = x0 + float(side) * (road_half_w + 0.25)
			var rx1: float = x1 + float(side) * (road_half_w + 0.25)
			_add_quad(rail_st,
				Vector3(rx0, 0.0, z0), Vector3(rx0, 1.15, z0),
				Vector3(rx1, 0.0, z1), Vector3(rx1, 1.15, z1),
				Vector3(-float(side), 0, 0))
			_add_quad(rail_st,
				Vector3(rx0 - 0.35, 1.15, z0), Vector3(rx0 + 0.35, 1.15, z0),
				Vector3(rx1 - 0.35, 1.15, z1), Vector3(rx1 + 0.35, 1.15, z1),
				Vector3.UP)
			# Outer overpass bridge wall
			_add_quad(rail_st,
				Vector3(rx0 + float(side) * 0.35, -5.0, z0), Vector3(rx0 + float(side) * 0.35, 1.15, z0),
				Vector3(rx1 + float(side) * 0.35, -5.0, z1), Vector3(rx1 + float(side) * 0.35, 1.15, z1),
				Vector3(float(side), 0, 0))

	var lane_mesh := MeshInstance3D.new()
	lane_mesh.mesh = lane_st.commit()
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.97, 0.98, 1.0)
	lane_mat.roughness = 0.35
	lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lane_mesh.material_override = lane_mat
	parent.add_child(lane_mesh)

	var y_mesh := MeshInstance3D.new()
	y_mesh.mesh = yellow_st.commit()
	var y_mat := StandardMaterial3D.new()
	y_mat.albedo_color = Color(0.98, 0.78, 0.12)
	y_mat.roughness = 0.4
	y_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	y_mesh.material_override = y_mat
	parent.add_child(y_mesh)

	var rail_mesh := MeshInstance3D.new()
	rail_mesh.mesh = rail_st.commit()
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.76, 0.78, 0.80)
	rail_mat.roughness = 0.75
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mesh.material_override = rail_mat
	parent.add_child(rail_mesh)

	# --- 3. Shimmering Turquoise-Blue Ocean (Left) + Lush Green Hillside (Right, cleanly outside road!) ---
	var ocean_enabled: bool = bool(biome.get("ocean", true))
	var max_curve_offset := amp * 1.6 + road_half_w + 6.0

	if ocean_enabled:
		var ocean := MeshInstance3D.new()
		ocean.name = "CoastalOcean"
		var om := PlaneMesh.new()
		om.size = Vector2(1200.0, track_len + 1600.0)
		ocean.mesh = om
		ocean.position = Vector3(-560.0, -4.5, -track_len * 0.5)
		if ResourceLoader.exists("res://assets/shaders/ocean_water.gdshader"):
			var smat := ShaderMaterial.new()
			smat.shader = load("res://assets/shaders/ocean_water.gdshader")
			smat.set_shader_parameter("is_night", 1.0 if bool(biome.get("night", false)) else 0.0)
			ocean.material_override = smat
		else:
			var omat := StandardMaterial3D.new()
			omat.albedo_color = Color(0.03, 0.42, 0.64)
			omat.metallic = 0.55; omat.roughness = 0.14
			ocean.material_override = omat
		parent.add_child(ocean)

		# Coastal turquoise shallow shoreline strip
		var shallow := MeshInstance3D.new()
		var shm := PlaneMesh.new()
		shm.size = Vector2(46.0, track_len + 1200.0)
		shallow.mesh = shm
		shallow.position = Vector3(-max_curve_offset - 18.0, -4.3, -track_len * 0.5)
		var shmat := StandardMaterial3D.new()
		shmat.albedo_color = Color(0.10, 0.68, 0.76) if not biome.get("night", false) else Color(0.04, 0.22, 0.36)
		shmat.metallic = 0.35
		shmat.roughness = 0.18
		shallow.material_override = shmat
		parent.add_child(shallow)

	# Right-side Hillside Terrain (placed strictly beyond max_curve_offset so it NEVER overlaps the highway!)
	var terrain_tex: String = biome.get("terrain_tex", "grass")
	var tmat := StandardMaterial3D.new()
	var diff_p := "res://assets/textures/terrain_%s_diff.jpg" % terrain_tex
	var nor_p := "res://assets/textures/terrain_%s_nor.jpg" % terrain_tex
	if ResourceLoader.exists(diff_p):
		tmat.albedo_texture = load(diff_p)
	if ResourceLoader.exists(nor_p):
		tmat.normal_enabled = true
		tmat.normal_texture = load(nor_p)
	tmat.albedo_color = Color(0.62, 0.76, 0.50) if terrain_tex == "grass" else Color(0.92, 0.80, 0.62)
	tmat.uv1_scale = Vector3(22, 160, 1)
	tmat.roughness = 0.88

	# Lower coastal base ground on right side (below highway deck)
	var ground_r := MeshInstance3D.new()
	var grm := PlaneMesh.new()
	grm.size = Vector2(260.0, track_len + 1400.0)
	ground_r.mesh = grm
	ground_r.position = Vector3(135.0, -4.2, -track_len * 0.5)
	ground_r.material_override = tmat
	parent.add_child(ground_r)

	# Rising scenic mountain slope safely outside right guardrail
	var hill := MeshInstance3D.new()
	var hm := PlaneMesh.new()
	hm.size = Vector2(220.0, track_len + 1400.0)
	hill.mesh = hm
	hill.position = Vector3(max_curve_offset + 108.0, 26.0, -track_len * 0.5)
	hill.rotation_degrees = Vector3(0, 0, 16.5)
	hill.material_override = tmat
	parent.add_child(hill)

	if not ocean_enabled:
		var ground_l := MeshInstance3D.new()
		ground_l.mesh = grm
		ground_l.position = Vector3(-135.0, -4.2, -track_len * 0.5)
		ground_l.material_override = tmat
		parent.add_child(ground_l)

		var hill_l := MeshInstance3D.new()
		hill_l.mesh = hm
		hill_l.position = Vector3(-max_curve_offset - 108.0, 26.0, -track_len * 0.5)
		hill_l.rotation_degrees = Vector3(0, 0, -16.5)
		hill_l.material_override = tmat
		parent.add_child(hill_l)

	# --- 4. Distant Reflective Glass City Skyline Towers across the Bay ---
	if bool(biome.get("city", true)):
		_build_city_skyline(parent, track_len, bool(biome.get("night", false)))

	# --- 5. Multi-Branch 3D Roadside Trees along Right Highway Embankment ---
	_build_roadside_trees(parent, track_len, seed_val, amp, terrain_tex == "sand")

	# --- 6. Start & Finish Cheering Crowd Grandstands + Stylized Female Models ---
	_build_grandstand_complex(parent, 0.0, get_road_x(0.0, seed_val, amp), "START — SUHAILA RACING")
	_build_grandstand_complex(parent, -track_len, get_road_x(-track_len, seed_val, amp), "FINISH LINE — SUHAILA CHAMPION")

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)

static func _build_city_skyline(parent: Node3D, track_len: float, is_night: bool) -> void:
	# Batched GPU MultiMeshInstance3D — 1 single draw call for all 160+ skyscrapers!
	var rng := RandomNumberGenerator.new()
	rng.seed = 4047
	var z_step := 230.0
	var groups := mini(42, int(track_len / z_step) + 10)
	var total := groups * 4

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3(1.0, 1.0, 1.0)
	mm.mesh = unit_box
	mm.instance_count = total

	var idx := 0
	for i in range(groups):
		var z := -float(i) * z_step - 90.0
		for cluster in range(4):
			var w := rng.randf_range(15.0, 28.0)
			var h := rng.randf_range(52.0, 178.0)
			var d := rng.randf_range(15.0, 28.0)
			var pos := Vector3(rng.randf_range(-210.0, -95.0), h * 0.5 - 4.5, z + rng.randf_range(-65.0, 65.0))
			var xform := Transform3D(Basis.from_scale(Vector3(w, h, d)), pos)
			mm.set_instance_transform(idx, xform)
			idx += 1

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CitySkylineBatched"
	mmi.multimesh = mm
	var gm := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/skyline_facade.png"):
		gm.albedo_texture = load("res://assets/textures/skyline_facade.png")
		gm.uv1_scale = Vector3(1.0, 2.0, 1.0)
	gm.albedo_color = Color(0.92, 0.96, 1.0) if not is_night else Color(0.45, 0.58, 0.82)
	gm.metallic = 0.72
	gm.roughness = 0.18
	if is_night:
		gm.emission_enabled = true
		if ResourceLoader.exists("res://assets/textures/skyline_facade.png"):
			gm.emission_texture = load("res://assets/textures/skyline_facade.png")
		gm.emission = Color(0.25, 0.55, 0.95)
		gm.emission_energy_multiplier = 0.85
	mmi.material_override = gm
	parent.add_child(mmi)

	# Batched Rooftop Spires & Antennas (1 draw call)
	var spire_mm := MultiMesh.new()
	spire_mm.transform_format = MultiMesh.TRANSFORM_3D
	var spire_cyl := CylinderMesh.new()
	spire_cyl.top_radius = 0.18; spire_cyl.bottom_radius = 0.85; spire_cyl.height = 18.0; spire_cyl.radial_segments = 6
	spire_mm.mesh = spire_cyl
	spire_mm.instance_count = total
	for s_i in range(total):
		var tx := mm.get_instance_transform(s_i)
		var top_y := tx.origin.y + tx.basis.get_scale().y * 0.5 + 8.5
		spire_mm.set_instance_transform(s_i, Transform3D(Basis.IDENTITY, Vector3(tx.origin.x, top_y, tx.origin.z)))
	var spire_mmi := MultiMeshInstance3D.new()
	spire_mmi.name = "SkylineSpiresBatched"
	spire_mmi.multimesh = spire_mm
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(0.76, 0.82, 0.88)
	sp_mat.metallic = 0.9; sp_mat.roughness = 0.22
	spire_mmi.material_override = sp_mat
	parent.add_child(spire_mmi)

static func _build_roadside_trees(parent: Node3D, track_len: float, seed_val: float, amp: float, is_desert: bool) -> void:
	# Batched GPU MultiMeshInstance3D — 2 draw calls total for ALL 240+ roadside trees!
	var positions: Array[Vector3] = []
	var z := 20.0
	var idx := 0
	while z > -track_len - 120.0:
		var rx := get_road_x(z, seed_val, amp)
		positions.append(Vector3(rx + 16.5 + float(idx % 4) * 3.5, -3.5, z))
		z -= 46.0
		idx += 1

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.20; trunk_mesh.bottom_radius = 0.36; trunk_mesh.height = 6.2; trunk_mesh.radial_segments = 8
	var mm_trunks := MultiMesh.new()
	mm_trunks.transform_format = MultiMesh.TRANSFORM_3D
	mm_trunks.mesh = trunk_mesh
	mm_trunks.instance_count = positions.size()
	for i in range(positions.size()):
		mm_trunks.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i] + Vector3(0, 3.1, 0)))

	var trunks_mmi := MultiMeshInstance3D.new()
	trunks_mmi.name = "TreeTrunksBatched"
	trunks_mmi.multimesh = mm_trunks
	var trunk_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/bark_diff.jpg"):
		trunk_mat.albedo_texture = load("res://assets/textures/bark_diff.jpg")
	trunk_mat.albedo_color = Color(0.40, 0.28, 0.18)
	trunk_mat.roughness = 0.9
	trunks_mmi.material_override = trunk_mat
	parent.add_child(trunks_mmi)

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.4; crown_mesh.height = 3.2; crown_mesh.radial_segments = 10; crown_mesh.rings = 6
	var mm_crowns := MultiMesh.new()
	mm_crowns.transform_format = MultiMesh.TRANSFORM_3D
	mm_crowns.mesh = crown_mesh
	mm_crowns.instance_count = positions.size() * 2
	for i in range(positions.size()):
		mm_crowns.set_instance_transform(i * 2, Transform3D(Basis.IDENTITY, positions[i] + Vector3(0, 6.4, 0)))
		mm_crowns.set_instance_transform(i * 2 + 1, Transform3D(Basis.from_scale(Vector3(0.75, 0.75, 0.75)), positions[i] + Vector3(1.2, 5.4, 0.6)))

	var crowns_mmi := MultiMeshInstance3D.new()
	crowns_mmi.name = "TreeCrownsBatched"
	crowns_mmi.multimesh = mm_crowns
	var leaf_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/foliage_leaf.png"):
		leaf_mat.albedo_texture = load("res://assets/textures/foliage_leaf.png")
		leaf_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	leaf_mat.albedo_color = Color(0.95, 0.88, 0.65) if is_desert else Color(0.95, 1.0, 0.92)
	leaf_mat.roughness = 0.72
	crowns_mmi.material_override = leaf_mat
	parent.add_child(crowns_mmi)

	# Batched Highway Overhead Street Light Poles (1 draw call!)
	var pole_mm := MultiMesh.new()
	pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pole_cyl := CylinderMesh.new()
	pole_cyl.top_radius = 0.10; pole_cyl.bottom_radius = 0.16; pole_cyl.height = 8.2; pole_cyl.radial_segments = 6
	pole_mm.mesh = pole_cyl
	var pole_count := mini(positions.size(), 160)
	pole_mm.instance_count = pole_count
	for p_i in range(pole_count):
		var pz := 20.0 - float(p_i) * 65.0
		var prx := get_road_x(pz, seed_val, amp)
		pole_mm.set_instance_transform(p_i, Transform3D(Basis.IDENTITY, Vector3(prx + 12.6, 4.1, pz)))
	var pole_mmi := MultiMeshInstance3D.new()
	pole_mmi.name = "HighwayPolesBatched"
	pole_mmi.multimesh = pole_mm
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.68, 0.72, 0.78)
	pole_mat.metallic = 0.85; pole_mat.roughness = 0.25
	pole_mmi.material_override = pole_mat
	parent.add_child(pole_mmi)

static func _build_grandstand_complex(parent: Node3D, z_pos: float, x_center: float, banner_text: String) -> void:
	var grp := Node3D.new()
	grp.position = Vector3(x_center, 0.0, z_pos)
	parent.add_child(grp)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.18, 0.22, 0.28)
	steel_mat.metallic = 0.85
	steel_mat.roughness = 0.28

	for sx in [-12.8, 12.8]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.2, 9.5, 1.4)
		pillar.mesh = pm
		pillar.material_override = steel_mat
		pillar.position = Vector3(sx, 4.75, 0)
		grp.add_child(pillar)

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(26.8, 2.2, 1.4)
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.08, 0.12, 0.22)
	bmat.emission_enabled = true
	bmat.emission = Color(0.98, 0.42, 0.05)
	bmat.emission_energy_multiplier = 0.45
	beam.material_override = bmat
	beam.position = Vector3(0, 8.8, 0)
	grp.add_child(beam)

	var lbl := Label3D.new()
	lbl.text = banner_text
	lbl.font_size = 76
	lbl.modulate = Color(1.0, 0.92, 0.65)
	lbl.position = Vector3(0, 8.8, 0.78)
	grp.add_child(lbl)

	var stand := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(8.5, 5.5, 24.0)
	stand.mesh = sm
	stand.material_override = steel_mat
	stand.position = Vector3(17.8, 2.75, 0)
	grp.add_child(stand)

	var crowd_colors := [Color(1, 0.3, 0.2), Color(0.2, 0.7, 1), Color(1, 0.85, 0.1), Color(0.95, 0.95, 0.98), Color(0.3, 0.9, 0.4)]
	for r in range(3):
		for c in range(10):
			var fan := MeshInstance3D.new()
			var fm := CapsuleMesh.new()
			fm.radius = 0.26
			fm.height = 1.25
			fan.mesh = fm
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = crowd_colors[(r * 10 + c) % crowd_colors.size()]
			fan.material_override = fmat
			fan.position = Vector3(14.8 + float(r) * 1.8, 2.1 + float(r) * 1.4, -10.0 + float(c) * 2.2)
			grp.add_child(fan)

	var model := build_female_race_model()
	model.position = Vector3(9.2, 0.0, 2.5)
	model.rotation_degrees = Vector3(0, -35, 0)
	grp.add_child(model)

static func build_female_race_model() -> Node3D:
	var girl := Node3D.new()
	girl.name = "RaceModel"

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.92, 0.75, 0.62)
	skin_mat.roughness = 0.55

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color(1.0, 0.38, 0.05)
	suit_mat.metallic = 0.25
	suit_mat.roughness = 0.35

	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.10, 0.07, 0.05)
	hair_mat.roughness = 0.45

	for sx in [-0.14, 0.14]:
		var leg := MeshInstance3D.new()
		var lm := CapsuleMesh.new()
		lm.radius = 0.085
		lm.height = 0.92
		leg.mesh = lm
		leg.material_override = skin_mat
		leg.position = Vector3(sx, 0.46, 0)
		girl.add_child(leg)

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.18
	tm.height = 0.72
	torso.mesh = tm
	torso.material_override = suit_mat
	torso.position = Vector3(0, 1.15, 0)
	girl.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.15
	hm.height = 0.30
	head.mesh = hm
	head.material_override = skin_mat
	head.position = Vector3(0, 1.66, 0)
	girl.add_child(head)

	var hair := MeshInstance3D.new()
	var hrm := SphereMesh.new()
	hrm.radius = 0.17
	hrm.height = 0.38
	hair.mesh = hrm
	hair.material_override = hair_mat
	hair.position = Vector3(0, 1.68, 0.05)
	girl.add_child(hair)

	var arm := MeshInstance3D.new()
	var am := CapsuleMesh.new()
	am.radius = 0.055
	am.height = 0.62
	arm.mesh = am
	arm.material_override = skin_mat
	arm.position = Vector3(-0.28, 1.48, 0)
	arm.rotation_degrees = Vector3(0, 0, 35)
	girl.add_child(arm)

	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.02
	pm.bottom_radius = 0.02
	pm.height = 1.4
	pole.mesh = pm
	pole.position = Vector3(-0.48, 2.05, 0)
	girl.add_child(pole)

	var flag := MeshInstance3D.new()
	var flm := BoxMesh.new()
	flm.size = Vector3(0.68, 0.44, 0.04)
	flag.mesh = flm
	var flmat := StandardMaterial3D.new()
	flmat.albedo_color = Color(0.96, 0.96, 0.98)
	flag.material_override = flmat
	flag.position = Vector3(-0.82, 2.48, 0)
	girl.add_child(flag)

	return girl

static func build_garage_workshop(parent: Node3D) -> Node3D:
	var garage := Node3D.new()
	garage.name = "MechanicGarage"
	parent.add_child(garage)

	var floor_m := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(36.0, 36.0)
	floor_m.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.10, 0.12, 0.16)
	fmat.metallic = 0.45
	fmat.roughness = 0.16
	floor_m.material_override = fmat
	garage.add_child(floor_m)

	var turntable := MeshInstance3D.new()
	var ttm := CylinderMesh.new()
	ttm.top_radius = 3.4
	ttm.bottom_radius = 3.6
	ttm.height = 0.14
	turntable.mesh = ttm
	var ttmat := StandardMaterial3D.new()
	ttmat.albedo_color = Color(0.15, 0.17, 0.22)
	ttmat.metallic = 0.8
	ttmat.roughness = 0.22
	turntable.material_override = ttmat
	turntable.position = Vector3(0, 0.07, 0)
	garage.add_child(turntable)

	var led_ring := MeshInstance3D.new()
	var lrm := TorusMesh.new()
	lrm.inner_radius = 3.42
	lrm.outer_radius = 3.55
	led_ring.mesh = lrm
	var lrmat := StandardMaterial3D.new()
	lrmat.albedo_color = Color(1.0, 0.45, 0.05)
	lrmat.emission_enabled = true
	lrmat.emission = Color(1.0, 0.42, 0.05)
	lrmat.emission_energy_multiplier = 3.5
	led_ring.material_override = lrmat
	led_ring.position = Vector3(0, 0.08, 0)
	garage.add_child(led_ring)

	var red_steel := StandardMaterial3D.new()
	red_steel.albedo_color = Color(0.82, 0.10, 0.10)
	red_steel.metallic = 0.72
	red_steel.roughness = 0.28

	var dark_wall := StandardMaterial3D.new()
	dark_wall.albedo_color = Color(0.14, 0.16, 0.20)
	dark_wall.roughness = 0.75

	for sx in [-3.9, 3.9]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.45, 4.4, 0.45)
		post.mesh = pm
		post.material_override = red_steel
		post.position = Vector3(sx, 2.2, -0.4)
		garage.add_child(post)

	var top_bar := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(8.3, 0.35, 0.4)
	top_bar.mesh = tbm
	top_bar.material_override = red_steel
	top_bar.position = Vector3(0, 4.35, -0.4)
	garage.add_child(top_bar)

	var back_wall := MeshInstance3D.new()
	var bwm := BoxMesh.new()
	bwm.size = Vector3(24.0, 7.0, 0.4)
	back_wall.mesh = bwm
	back_wall.material_override = dark_wall
	back_wall.position = Vector3(0, 3.5, -7.2)
	garage.add_child(back_wall)

	var sign_lbl := Label3D.new()
	sign_lbl.text = "SUHAILA GARAGE WORKSHOP"
	sign_lbl.font_size = 72
	sign_lbl.modulate = Color(1.0, 0.55, 0.12)
	sign_lbl.position = Vector3(0, 5.1, -6.9)
	garage.add_child(sign_lbl)

	var chest_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_tools.png"):
		chest_mat.albedo_texture = load("res://assets/textures/garage_tools.png")
	chest_mat.metallic = 0.65; chest_mat.roughness = 0.26
	for tx in [-5.8, -4.1]:
		var chest := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.45, 1.45, 0.85)
		chest.mesh = cm
		chest.material_override = chest_mat
		chest.position = Vector3(tx, 0.73, -6.2)
		garage.add_child(chest)

	# Detailed Wall Wrench Pegboard
	var peg := MeshInstance3D.new()
	var pegm := BoxMesh.new(); pegm.size = Vector3(3.4, 1.65, 0.12)
	peg.mesh = pegm
	var peg_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_pegboard.png"):
		peg_mat.albedo_texture = load("res://assets/textures/garage_pegboard.png")
	peg_mat.metallic = 0.5; peg_mat.roughness = 0.35
	peg.material_override = peg_mat
	peg.position = Vector3(-4.9, 2.55, -6.92)
	garage.add_child(peg)

	# Diagnostic Telemetry Cart with Glowing Cyan Screen
	var diag := MeshInstance3D.new()
	var dm_c := BoxMesh.new(); dm_c.size = Vector3(1.0, 1.4, 0.65)
	diag.mesh = dm_c
	diag.material_override = dark_wall
	diag.position = Vector3(2.4, 0.7, -5.8)
	garage.add_child(diag)
	var screen := MeshInstance3D.new()
	var scm := BoxMesh.new(); scm.size = Vector3(0.86, 0.55, 0.06)
	screen.mesh = scm
	var sc_mat := StandardMaterial3D.new()
	sc_mat.albedo_color = Color(0.12, 0.82, 1.0)
	sc_mat.emission_enabled = true; sc_mat.emission = Color(0.12, 0.78, 1.0); sc_mat.emission_energy_multiplier = 2.4
	screen.material_override = sc_mat
	screen.position = Vector3(2.4, 1.65, -5.75)
	garage.add_child(screen)

	# Dramatic Overhead Studio Spotlight on Supercar
	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 6.2, 1.5)
	spot.rotation_degrees = Vector3(-78.0, 0.0, 0.0)
	spot.light_energy = 3.2
	spot.spot_range = 16.0
	spot.spot_angle = 44.0
	garage.add_child(spot)

	var rubber_mat := StandardMaterial3D.new()
	rubber_mat.albedo_color = Color(0.08, 0.08, 0.09)
	rubber_mat.roughness = 0.85
	for i in range(4):
		var tire := MeshInstance3D.new()
		var trm := TorusMesh.new()
		trm.inner_radius = 0.25
		trm.outer_radius = 0.52
		tire.mesh = trm
		tire.material_override = rubber_mat
		tire.position = Vector3(5.8, 0.22 + float(i) * 0.36, -5.6)
		garage.add_child(tire)

	var drum_mat := StandardMaterial3D.new()
	drum_mat.albedo_color = Color(0.12, 0.38, 0.78)
	drum_mat.metallic = 0.65
	drum_mat.roughness = 0.35
	for dx in [4.2, 5.1]:
		var drum := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.36
		dm.bottom_radius = 0.36
		dm.height = 1.05
		drum.mesh = dm
		drum.material_override = drum_mat
		drum.position = Vector3(dx, 0.52, -6.3)
		garage.add_child(drum)

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(1.0, 0.98, 0.95)
	led_mat.emission_enabled = true
	led_mat.emission = Color(1.0, 0.97, 0.92)
	led_mat.emission_energy_multiplier = 4.0
	for lx in [-3.2, 0.0, 3.2]:
		var light_bar := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(2.2, 0.12, 0.35)
		light_bar.mesh = lbm
		light_bar.material_override = led_mat
		light_bar.position = Vector3(lx, 5.8, 0)
		garage.add_child(light_bar)

	var sparks := CPUParticles3D.new()
	sparks.name = "WrenchSparks"
	sparks.position = Vector3(0, 1.0, 0)
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 36
	sparks.lifetime = 0.55
	sparks.explosiveness = 0.85
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 80.0
	sparks.initial_velocity_min = 3.5
	sparks.initial_velocity_max = 7.5
	var sp_mesh := SphereMesh.new()
	sp_mesh.radius = 0.06
	sp_mesh.height = 0.12
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(1.0, 0.82, 0.25)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(1.0, 0.72, 0.15)
	sp_mat.emission_energy_multiplier = 5.0
	sp_mesh.material = sp_mat
	sparks.mesh = sp_mesh
	garage.add_child(sparks)

	return garage
