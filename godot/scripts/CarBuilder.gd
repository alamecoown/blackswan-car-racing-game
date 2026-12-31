extends RefCounted
class_name CarBuilder

# 2026 AAA Hypercar GLB Catalog (verified real-world proportions & exact -Z forward alignment)
const SUPERCAR_MODELS := {
	"ferrari":    {"path": "res://assets/models/supercars/ferrari_sf90.glb",      "rot_y": PI,  "scale": 1.00},
	"bugatti":    {"path": "res://assets/models/supercars/bugatti_noir.glb",      "rot_y": 0.0, "scale": 1.00},
	"koenigsegg": {"path": "res://assets/models/supercars/koenigsegg_gemera.glb", "rot_y": PI,  "scale": 1.00},
	"pagani":     {"path": "res://assets/models/supercars/pagani_huayra.glb",     "rot_y": PI,  "scale": 1.00},
	"lemans_gt":  {"path": "res://assets/models/supercars/porsche_gt3.glb",       "rot_y": PI,  "scale": 1.00},
	"widebody":   {"path": "res://assets/models/supercars/lambo_v12.glb",         "rot_y": PI,  "scale": 1.00},
	"police_suv": {"path": "res://assets/models/supercars/police_suv.glb",        "rot_y": 0.0, "scale": 0.96},
}

const AI_MODEL_CYCLE := ["ferrari", "bugatti", "koenigsegg", "pagani", "lemans_gt", "widebody"]

static var _scene_cache: Dictionary = {}
static var _ai_cycle_idx: int = 0

static var _shared_ready: bool = false
static var _shadow_mesh: PlaneMesh = null
static var _shadow_mat: StandardMaterial3D = null
static var _beam_mesh: PlaneMesh = null
static var _beam_mat: StandardMaterial3D = null
static var _glass_mat: StandardMaterial3D = null
static var _taillight_mat: StandardMaterial3D = null
static var _headlight_mat: StandardMaterial3D = null
static var _carbon_mat: StandardMaterial3D = null
static var _titanium_mat: StandardMaterial3D
static var _tire_rubber_mat: StandardMaterial3D
static var _dark_trim_mat: StandardMaterial3D = null
static var _inner_flame_mat: StandardMaterial3D = null
static var _outer_flame_mat: StandardMaterial3D = null
static var _red_lamp_mat: StandardMaterial3D = null
static var _blue_lamp_mat: StandardMaterial3D = null
static var _net_mat: StandardMaterial3D = null

static var _traffic_scenes: Array = []
static var _traffic_glass_mat: StandardMaterial3D = null
static var _traffic_wheel_mat: StandardMaterial3D = null
static var _traffic_optics_mat: StandardMaterial3D = null
static var _traffic_tail_glow_mat: StandardMaterial3D = null
static var _traffic_tail_mesh: BoxMesh = null

static func _resolve_model_key(model_style: String, is_police: bool) -> String:
	if is_police:
		return "police_suv"
	if SUPERCAR_MODELS.has(model_style):
		return model_style
	if model_style == "coupe":
		return "bugatti"
	return "ferrari"

static func _get_cached_scene(key: String) -> PackedScene:
	if _scene_cache.has(key):
		return _scene_cache[key]
	var cfg: Dictionary = SUPERCAR_MODELS.get(key, SUPERCAR_MODELS["ferrari"])
	var sc: PackedScene = load(str(cfg["path"]))
	if sc != null:
		_scene_cache[key] = sc
	return sc

static func _ensure_shared() -> void:
	if _shared_ready:
		return
	_shared_ready = true

	# Soft elliptical radial alpha-gradient contact shadow decal (zero shadow-map cost, zero hard edges!)
	_shadow_mesh = PlaneMesh.new()
	_shadow_mesh.size = Vector2(2.70, 5.30)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.90)
	if ResourceLoader.exists("res://assets/textures/contact_shadow_2026.png"):
		_shadow_mat.albedo_texture = load("res://assets/textures/contact_shadow_2026.png")
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.render_priority = -1

	# Soft additive translucent twin headlight light-cones projecting forward onto asphalt at night!
	_beam_mesh = PlaneMesh.new()
	_beam_mesh.size = Vector2(2.55, 11.5)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.65)
	if ResourceLoader.exists("res://assets/textures/headlight_beam_2026.png"):
		_beam_mat.albedo_texture = load("res://assets/textures/headlight_beam_2026.png")
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# v10.4.0 Deep Dark Smoked Automotive Glass
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.02, 0.03, 0.05, 0.88)
	_glass_mat.metallic = 0.35
	_glass_mat.roughness = 0.04
	_glass_mat.clearcoat_enabled = true
	_glass_mat.clearcoat = 1.0
	_glass_mat.clearcoat_roughness = 0.03
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# v10.4.0 Deep Matte Charcoal Rubber Tires
	_tire_rubber_mat = StandardMaterial3D.new()
	_tire_rubber_mat.albedo_color = Color(0.06, 0.06, 0.07)
	_tire_rubber_mat.metallic = 0.0
	_tire_rubber_mat.roughness = 0.88

	# v10.4.0 Matte Dark Carbon / Aero Trim / Grille / Diffuser
	_dark_trim_mat = StandardMaterial3D.new()
	_dark_trim_mat.albedo_color = Color(0.07, 0.08, 0.09)
	_dark_trim_mat.metallic = 0.22
	_dark_trim_mat.roughness = 0.46

	# Glowing Crimson LED Taillights
	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.albedo_color = Color(0.95, 0.06, 0.04)
	_taillight_mat.metallic = 0.15
	_taillight_mat.roughness = 0.12
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(1.0, 0.07, 0.03)
	_taillight_mat.emission_energy_multiplier = 3.2

	# Crisp Xenon/Laser White LED Headlights
	_headlight_mat = StandardMaterial3D.new()
	_headlight_mat.albedo_color = Color(0.96, 0.98, 1.0)
	_headlight_mat.emission_enabled = true
	_headlight_mat.emission = Color(0.92, 0.96, 1.0)
	_headlight_mat.emission_energy_multiplier = 3.0

	# Diagonal 2x2 Carbon Fiber Aero Material
	_carbon_mat = StandardMaterial3D.new()
	_carbon_mat.albedo_color = Color(0.14, 0.15, 0.18)
	if ResourceLoader.exists("res://assets/textures/carbon_weave_2026.jpg"):
		_carbon_mat.albedo_texture = load("res://assets/textures/carbon_weave_2026.jpg")
		_carbon_mat.uv1_scale = Vector3(6.0, 6.0, 6.0)
	_carbon_mat.metallic = 0.42
	_carbon_mat.roughness = 0.26
	_carbon_mat.clearcoat_enabled = true
	_carbon_mat.clearcoat = 0.65

	# Brushed Titanium Exhausts
	_titanium_mat = StandardMaterial3D.new()
	_titanium_mat.albedo_color = Color(0.58, 0.62, 0.70)
	_titanium_mat.metallic = 0.94
	_titanium_mat.roughness = 0.18

	# Sleek Nitro Afterburner Flames (Asphalt 9 cyan-white core + fiery amber outer cone)
	_inner_flame_mat = StandardMaterial3D.new()
	_inner_flame_mat.albedo_color = Color(0.80, 0.96, 1.0, 0.94)
	_inner_flame_mat.emission_enabled = true
	_inner_flame_mat.emission = Color(0.32, 0.88, 1.0)
	_inner_flame_mat.emission_energy_multiplier = 5.2
	_inner_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_inner_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_inner_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_outer_flame_mat = StandardMaterial3D.new()
	_outer_flame_mat.albedo_color = Color(1.0, 0.48, 0.08, 0.62)
	_outer_flame_mat.emission_enabled = true
	_outer_flame_mat.emission = Color(1.0, 0.42, 0.05)
	_outer_flame_mat.emission_energy_multiplier = 4.2
	_outer_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_outer_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Police LED Strobe Lightbar
	_red_lamp_mat = StandardMaterial3D.new()
	_red_lamp_mat.albedo_color = Color(1.0, 0.08, 0.08)
	_red_lamp_mat.emission_enabled = true
	_red_lamp_mat.emission = Color(1.0, 0.08, 0.08)
	_red_lamp_mat.emission_energy_multiplier = 5.5

	_blue_lamp_mat = StandardMaterial3D.new()
	_blue_lamp_mat.albedo_color = Color(0.08, 0.42, 1.0)
	_blue_lamp_mat.emission_enabled = true
	_blue_lamp_mat.emission = Color(0.08, 0.45, 1.0)
	_blue_lamp_mat.emission_energy_multiplier = 5.5

	_net_mat = StandardMaterial3D.new()
	_net_mat.albedo_color = Color(0.15, 0.95, 1.0, 0.55)
	_net_mat.emission_enabled = true
	_net_mat.emission = Color(0.15, 0.95, 1.0)
	_net_mat.emission_energy_multiplier = 2.8
	_net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

static func _make_clearcoat_paint(col: Color) -> StandardMaterial3D:
	# v10.4.0 Hyper-Realistic OEM Automotive Metallic + Clearcoat PBR (heavy painted metal, zero plastic toy look!)
	var m := StandardMaterial3D.new()
	var lum := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	var deepen := 0.84 if lum > 0.70 else 0.76
	m.albedo_color = Color(col.r * deepen, col.g * deepen, col.b * deepen)
	m.metallic = 0.84 if lum > 0.72 else 0.90
	m.metallic_specular = 0.78
	m.roughness = 0.24
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.05
	m.rim_enabled = true
	m.rim = 0.14
	m.rim_tint = 0.35
	return m

static func _is_paint_material(mname: String, model_key: String) -> bool:
	var n := mname.to_lower()
	if model_key == "ferrari":
		return n.contains("paint_material") or n == "paint"
	elif model_key == "bugatti":
		return n.contains("prim_env") or n.contains("coloured")
	elif model_key == "koenigsegg":
		return n.contains("paint_material")
	elif model_key == "pagani":
		return n.contains("paint_material")
	elif model_key == "lemans_gt":
		return n.contains("paint1mtl")
	elif model_key == "widebody":
		return n == "paint" or n.begins_with("paint.")
	elif model_key == "police_suv":
		return false # Preserve authentic police black-and-white livery!
	return n.contains("paint") or n.contains("body")

static func _apply_2026_materials(model: Node3D, model_key: String, primary_color: Color, accent_color: Color, is_police: bool, cast_shadows: bool, body_kit: int = 0) -> void:
	var paint_mat := _make_clearcoat_paint(primary_color)
	var cal_col := accent_color
	if not is_police and body_kit == 1:
		cal_col = Color(0.95, 0.12, 0.10)
	elif not is_police and body_kit == 2:
		cal_col = Color(1.0, 0.76, 0.08)
	elif not is_police and body_kit >= 3:
		cal_col = Color(0.08, 0.86, 1.0)
	var caliper_mat := StandardMaterial3D.new()
	caliper_mat.albedo_color = cal_col
	caliper_mat.metallic = 0.70
	caliper_mat.roughness = 0.20
	caliper_mat.clearcoat_enabled = true
	caliper_mat.clearcoat = 0.95

	# v10.5.0 Per-Body-Kit Glass Tint Material (Stage 0 Stock -> 1 Smoked -> 2 Bronze Stealth -> 3 Mirror-Iridium Visor)
	var kit_glass_mat := _glass_mat
	if not is_police and body_kit >= 1:
		kit_glass_mat = _glass_mat.duplicate()
		if body_kit == 1:
			kit_glass_mat.albedo_color = Color(0.04, 0.06, 0.10, 0.86)
			kit_glass_mat.metallic = 0.35
			kit_glass_mat.roughness = 0.08
		elif body_kit == 2:
			kit_glass_mat.albedo_color = Color(0.12, 0.08, 0.03, 0.92)
			kit_glass_mat.metallic = 0.58
			kit_glass_mat.roughness = 0.06
		else:
			kit_glass_mat.albedo_color = Color(0.04, 0.18, 0.28, 0.94)
			kit_glass_mat.metallic = 0.82
			kit_glass_mat.roughness = 0.04
	var wheel_boost := 1.0 + float(clampi(body_kit, 0, 3)) * 0.05 if not is_police else 1.0

	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stack: Array = [model]
	while stack.size() > 0:
		var nd = stack.pop_back()
		if nd is MeshInstance3D and nd.mesh != null:
			nd.cast_shadow = shadow_mode
			for si in range(nd.mesh.get_surface_count()):
				var om = nd.mesh.surface_get_material(si)
				var mn: String = (om.resource_name if om != null and om.resource_name != "" else nd.name)
				var ml := mn.to_lower()

				if _is_paint_material(mn, model_key):
					nd.set_surface_override_material(si, paint_mat)
				elif ml.contains("red_glass") or ml.contains("glassred") or ml.contains("spec_rr") or ml.contains("meshpart5mtl"):
					nd.set_surface_override_material(si, _taillight_mat)
				elif ml.contains("glass_red"):
					nd.set_surface_override_material(si, _red_lamp_mat)
				elif ml.contains("glass_blue"):
					nd.set_surface_override_material(si, _blue_lamp_mat)
				elif ml.contains("window") or ml.contains("glassmtl") or ml.contains("80202020") or ml.contains("glass_tint"):
					nd.set_surface_override_material(si, kit_glass_mat)
				elif ml.contains("caliper") or ml.contains("calliper"):
					nd.set_surface_override_material(si, caliper_mat)
				elif ml.contains("lightemissive"):
					nd.set_surface_override_material(si, _headlight_mat)
				elif ml.contains("tire") or ml.contains("tyre") or ml.contains("rubber"):
					nd.set_surface_override_material(si, _tire_rubber_mat)
					if wheel_boost > 1.001 and not nd.has_meta("_kit_wheel_scaled"):
						nd.set_meta("_kit_wheel_scaled", true)
						nd.scale *= Vector3(wheel_boost, wheel_boost, wheel_boost)
				elif ml.contains("grille") or ml.contains("diffuser") or ml.contains("vent") or ml.contains("plastic") or ml.contains("black_trim"):
					nd.set_surface_override_material(si, _dark_trim_mat)
				elif om is StandardMaterial3D:
					# Boost metallic/clearcoat sheen subtly on carbon & painted trims without overwriting textures
					if ml.contains("carbon"):
						var cm: StandardMaterial3D = om.duplicate()
						cm.roughness = minf(cm.roughness, 0.28)
						cm.clearcoat_enabled = true
						cm.clearcoat = 0.65
						nd.set_surface_override_material(si, cm)
					elif ml.contains("bodycolor") and is_police:
						var pm: StandardMaterial3D = om.duplicate()
						pm.metallic = 0.55
						pm.roughness = 0.18
						pm.clearcoat_enabled = true
						pm.clearcoat = 0.95
						nd.set_surface_override_material(si, pm)
		for ch in nd.get_children():
			stack.append(ch)

static func build_supercar(primary_color: Color, accent_color: Color, is_police: bool = false, scale_factor: float = 1.0, body_kit: int = 0, mobile_race_lod: bool = true, model_style: String = "ferrari", spoiler_style: int = 0) -> Node3D:
	_ensure_shared()
	var root := Node3D.new()
	root.name = "PoliceCar" if is_police else "Supercar"

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)
	_add_headlight_beams(visual)

	var model_key := _resolve_model_key(model_style, is_police)
	var cfg: Dictionary = SUPERCAR_MODELS[model_key]
	var sc: PackedScene = _get_cached_scene(model_key)
	var cast_sh := (GameData.graphics_quality == "ULTRA") and (not GameData.is_budget_android())

	if sc != null:
		var model: Node3D = sc.instantiate()
		model.name = "GLBModel"
		model.rotation.y = float(cfg["rot_y"])
		var ms: float = float(cfg["scale"])
		model.scale = Vector3(ms, ms, ms)
		_apply_2026_materials(model, model_key, primary_color, accent_color, is_police, cast_sh, body_kit)
		visual.add_child(model)

	# --- Sleek Recessed Quad Titanium Exhaust Tips + Tapered Asphalt-9 Nitro Afterburners ---
	if not is_police:
		for sx in [-0.36, -0.22, 0.22, 0.36]:
			var tip := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.052
			tc.bottom_radius = 0.058
			tc.height = 0.14
			tc.radial_segments = 10
			tip.mesh = tc
			tip.material_override = _titanium_mat
			tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tip.rotation_degrees = Vector3(90, 0, 0)
			tip.position = Vector3(sx, 0.32, 2.24)
			visual.add_child(tip)

		# v10.4.0: Tapered nitro flames anchored directly at exhaust tips (z=2.24) & initialized OFF until boost/shift!
		var flame_group := Node3D.new()
		flame_group.name = "JetFlames"
		flame_group.position = Vector3(0.0, 0.32, 2.24)
		flame_group.visible = false
		flame_group.scale = Vector3.ZERO
		visual.add_child(flame_group)
		for side in [-1.0, 1.0]:
			var outer := MeshInstance3D.new()
			var oc := CylinderMesh.new()
			oc.top_radius = 0.105
			oc.bottom_radius = 0.006
			oc.height = 1.25
			oc.radial_segments = 10
			outer.mesh = oc
			outer.material_override = _outer_flame_mat
			outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			outer.rotation_degrees = Vector3(-90, 0, 0)
			outer.position = Vector3(side * 0.29, 0.0, 0.62)
			flame_group.add_child(outer)

			var inner := MeshInstance3D.new()
			var ic := CylinderMesh.new()
			ic.top_radius = 0.062
			ic.bottom_radius = 0.004
			ic.height = 0.85
			ic.radial_segments = 8
			inner.mesh = ic
			inner.material_override = _inner_flame_mat
			inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inner.rotation_degrees = Vector3(-90, 0, 0)
			inner.position = Vector3(side * 0.29, 0.0, 0.42)
			flame_group.add_child(inner)

		# v10.4.0 Synced 4-Tier 3D Body Kit Upgrades (1: Carbon GT Aero, 2: Widebody Twin-Turbo, 3: Pro Track Aero)
		if body_kit >= 1:
			# Carbon front aero splitter + sleek underglow accent strip
			var splitter := MeshInstance3D.new()
			var spm := BoxMesh.new(); spm.size = Vector3(2.02, 0.05, 0.42)
			splitter.mesh = spm; splitter.material_override = _carbon_mat
			splitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			splitter.position = Vector3(0.0, 0.13, -2.26)
			visual.add_child(splitter)
			var ug_col := Color(1.0, 0.56, 0.12) if body_kit == 1 else (Color(0.08, 0.84, 1.0) if body_kit == 2 else Color(1.0, 0.22, 0.10))
			var ug_mat := StandardMaterial3D.new()
			ug_mat.albedo_color = ug_col
			ug_mat.emission_enabled = true
			ug_mat.emission = ug_col
			ug_mat.emission_energy_multiplier = 2.6 if body_kit < 3 else 3.2
			for side in [-1.0, 1.0]:
				var ug := MeshInstance3D.new()
				var ugm := BoxMesh.new()
				ugm.size = Vector3(0.04, 0.028, 2.35)
				ug.mesh = ugm
				ug.material_override = ug_mat
				ug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ug.position = Vector3(side * 0.96, 0.09, 0.05)
				visual.add_child(ug)

		# v10.5.0 Synced 3D Roof Aero Scoop + Progressive Rear Carbon GT Spoiler (ALL 20 cars!)
		if body_kit >= 1:
			# Roof air scoop (grows from sleek shark fin -> carbon intake -> twin-duct pro roof scoop)
			var scoop := MeshInstance3D.new()
			var scm := BoxMesh.new()
			scm.size = Vector3(0.22 if body_kit == 1 else (0.42 if body_kit == 2 else 0.56), 0.07 if body_kit == 1 else (0.12 if body_kit == 2 else 0.16), 0.52 if body_kit == 1 else (0.76 if body_kit == 2 else 0.94))
			scoop.mesh = scm
			scoop.material_override = _carbon_mat
			scoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			scoop.position = Vector3(0.0, 1.19 + float(body_kit) * 0.02, 0.12)
			visual.add_child(scoop)

		if body_kit == 1:
			# Stage 1: Carbon Rear Deck Lip Spoiler
			var lip := MeshInstance3D.new()
			var lpm := BoxMesh.new(); lpm.size = Vector3(1.68, 0.06, 0.18)
			lip.mesh = lpm; lip.material_override = _carbon_mat
			lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lip.position = Vector3(0.0, 0.95, 2.02)
			lip.rotation_degrees = Vector3(-10, 0, 0)
			visual.add_child(lip)
		elif body_kit >= 2:
			# Stage 2/3: Elevated Carbon GT Wing + Endplates
			var wing_w := 1.88 if body_kit == 2 else 2.12
			var wing_h := 1.18 if body_kit == 2 else 1.32
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(wing_w, 0.045, 0.28 if body_kit == 2 else 0.34)
			blade.mesh = bm
			blade.material_override = _carbon_mat
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			blade.position = Vector3(0, wing_h, 1.94)
			blade.rotation_degrees = Vector3(-7, 0, 0)
			visual.add_child(blade)
			for side in [-0.52, 0.52]:
				var strut := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.05, 0.34 if body_kit == 2 else 0.46, 0.22)
				strut.mesh = sm
				strut.material_override = _carbon_mat
				strut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				strut.position = Vector3(side, wing_h - 0.18, 1.96)
				visual.add_child(strut)
			for ep_side in [-1.0, 1.0]:
				var ep := MeshInstance3D.new()
				var epm := BoxMesh.new()
				epm.size = Vector3(0.04, 0.20 if body_kit == 2 else 0.26, 0.36 if body_kit == 2 else 0.42)
				ep.mesh = epm
				ep.material_override = _carbon_mat
				ep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ep.position = Vector3(ep_side * (wing_w * 0.5), wing_h, 1.94)
				visual.add_child(ep)

	# --- Police Roof LED Strobe Bar ---
	if is_police:
		_add_police_lightbar(visual, 1.98)

	# --- Retractable Roof Weapon Launcher (visible when Rocket/Missile/Plasma/Laser active) ---
	var roof := Node3D.new()
	roof.name = "RoofLauncher"
	roof.visible = false
	var pod := MeshInstance3D.new()
	var pm := BoxMesh.new(); pm.size = Vector3(0.42, 0.16, 0.62)
	pod.mesh = pm; pod.material_override = _carbon_mat; pod.position = Vector3(0, 1.24, 0.15)
	roof.add_child(pod)
	visual.add_child(roof)

	# --- Retractable Sky Wings (visible when Sky Wings weapon active) ---
	var wings := Node3D.new()
	wings.name = "SkyWings"
	wings.visible = false
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.18, 0.88, 1.0, 0.82)
	wmat.emission_enabled = true; wmat.emission = Color(0.18, 0.85, 1.0); wmat.emission_energy_multiplier = 2.6
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0, 1.0]:
		var wg := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = Vector3(2.2, 0.04, 0.85)
		wg.mesh = wm; wg.material_override = wmat
		wg.position = Vector3(side * 1.95, 0.72, 0.25)
		wg.rotation_degrees = Vector3(0, side * -12, side * 6)
		wings.add_child(wg)
	visual.add_child(wings)

	# --- Energy Aura (Shield / Stasis / Ghost / Speed Drain visual) ---
	var aura := MeshInstance3D.new()
	aura.name = "EnergyAura"
	aura.visible = false
	var am := SphereMesh.new(); am.radius = 2.45; am.height = 1.95; am.radial_segments = 14; am.rings = 8
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.18, 0.88, 1.0, 0.22)
	amat.emission_enabled = true; amat.emission = Color(0.18, 0.88, 1.0); amat.emission_energy_multiplier = 2.2
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura.mesh = am; aura.material_override = amat; aura.position = Vector3(0, 0.75, 0)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(aura)

	# --- Net Trap Cage ---
	var cage := MeshInstance3D.new()
	cage.name = "NetCage"
	cage.visible = false
	var cm := BoxMesh.new(); cm.size = Vector3(2.35, 1.45, 4.95)
	cage.mesh = cm; cage.material_override = _net_mat; cage.position = Vector3(0, 0.75, 0)
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(cage)

	# --- Engine Damage Fire & Smoke ---
	_add_damage_fx(visual)

	root.scale = Vector3.ONE * scale_factor
	return root

static func build_fast_ai_car(primary_color: Color, accent_color: Color, is_police: bool = false, scale_factor: float = 1.0) -> Node3D:
	_ensure_shared()
	var root := Node3D.new()
	root.name = "PoliceCar" if is_police else "RivalSupercar"

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)

	var model_key := "police_suv"
	if not is_police:
		model_key = AI_MODEL_CYCLE[_ai_cycle_idx % AI_MODEL_CYCLE.size()]
		_ai_cycle_idx += 1

	var cfg: Dictionary = SUPERCAR_MODELS[model_key]
	var sc: PackedScene = _get_cached_scene(model_key)
	if sc != null:
		var model: Node3D = sc.instantiate()
		model.name = "GLBModel"
		model.rotation.y = float(cfg["rot_y"])
		var ms: float = float(cfg["scale"])
		model.scale = Vector3(ms, ms, ms)
		_apply_2026_materials(model, model_key, primary_color, accent_color, is_police, false)
		visual.add_child(model)

	if is_police:
		_add_police_lightbar(visual, 1.98)

	# Net Trap Cage for rivals hit by Energy Net Trap
	var cage := MeshInstance3D.new()
	cage.name = "NetCage"
	cage.visible = false
	var cm := BoxMesh.new(); cm.size = Vector3(2.35, 1.45, 4.95)
	cage.mesh = cm; cage.material_override = _net_mat; cage.position = Vector3(0, 0.75, 0)
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(cage)

	root.scale = Vector3.ONE * scale_factor
	return root

static func _add_police_lightbar(visual: Node3D, bar_y: float) -> void:
	var bar := Node3D.new()
	bar.name = "PoliceLightbar"
	bar.position = Vector3(0, bar_y, -0.05)
	visual.add_child(bar)

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.28, 0.08, 0.28)
	base.mesh = bm; base.material_override = _carbon_mat
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(base)

	var red_lamp := MeshInstance3D.new()
	red_lamp.name = "RedLamp"
	var lm := BoxMesh.new(); lm.size = Vector3(0.56, 0.14, 0.24)
	red_lamp.mesh = lm; red_lamp.material_override = _red_lamp_mat
	red_lamp.position = Vector3(-0.32, 0.08, 0)
	red_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(red_lamp)

	var blue_lamp := MeshInstance3D.new()
	blue_lamp.name = "BlueLamp"
	blue_lamp.mesh = lm; blue_lamp.material_override = _blue_lamp_mat
	blue_lamp.position = Vector3(0.32, 0.08, 0)
	blue_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(blue_lamp)

static func _add_damage_fx(visual: Node3D) -> void:
	var dmg_fire := Node3D.new()
	dmg_fire.name = "DamageFire"
	dmg_fire.position = Vector3(0, 0.85, -1.25)
	dmg_fire.visible = false
	var fire_sphere := SphereMesh.new(); fire_sphere.radius = 0.26; fire_sphere.height = 0.52; fire_sphere.radial_segments = 6; fire_sphere.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.42, 0.06, 0.85); fmat.emission_enabled = true; fmat.emission = Color(1.0, 0.38, 0.04); fmat.emission_energy_multiplier = 4.2
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for fi in range(3):
		var fp := MeshInstance3D.new(); fp.mesh = fire_sphere; fp.material_override = fmat; fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fp.position = Vector3((float(fi) - 1.0) * 0.22, float(fi) * 0.16, float(fi) * 0.10)
		fp.scale = Vector3.ONE * (1.0 - float(fi) * 0.18)
		dmg_fire.add_child(fp)
	visual.add_child(dmg_fire)

	var dmg_smoke := Node3D.new()
	dmg_smoke.name = "DamageSmoke"
	dmg_smoke.position = Vector3(0, 1.08, -1.25)
	dmg_smoke.visible = false
	var smoke_sphere := SphereMesh.new(); smoke_sphere.radius = 0.30; smoke_sphere.height = 0.60; smoke_sphere.radial_segments = 6; smoke_sphere.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.18, 0.18, 0.20, 0.58); smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for si in range(3):
		var sp := MeshInstance3D.new(); sp.mesh = smoke_sphere; sp.material_override = smat; sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3((float(si) - 1.0) * 0.25, float(si) * 0.26, float(si) * 0.22)
		sp.scale = Vector3.ONE * (0.85 + float(si) * 0.22)
		dmg_smoke.add_child(sp)
	visual.add_child(dmg_smoke)

static func _add_contact_shadow(parent: Node3D) -> void:
	_ensure_shared()
	var sh := MeshInstance3D.new()
	sh.name = "ContactShadow"
	sh.mesh = _shadow_mesh
	sh.material_override = _shadow_mat
	sh.position = Vector3(0, 0.025, 0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sh)

static func _add_headlight_beams(parent: Node3D) -> void:
	_ensure_shared()
	var grp := Node3D.new()
	grp.name = "HeadlightBeams"
	grp.visible = false
	for side in [-1.0, 1.0]:
		var bm := MeshInstance3D.new()
		bm.mesh = _beam_mesh
		bm.material_override = _beam_mat
		bm.position = Vector3(side * 0.72, 0.06, -7.8)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(bm)
	parent.add_child(grp)

static func set_headlight_beams(car_root: Node3D, on: bool) -> void:
	if car_root == null:
		return
	var hb := car_root.get_node_or_null("Visual/HeadlightBeams")
	if hb != null:
		hb.visible = on

static func set_car_ghost_mode(car_root: Node3D, ghost: bool) -> void:
	var model := car_root.get_node_or_null("Visual/GLBModel")
	if model == null:
		return
	var stack: Array = [model]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance3D:
			n.transparency = 0.62 if ghost else 0.0
		for ch in n.get_children():
			stack.append(ch)

static func spin_wheels(car_root: Node3D, delta_angle: float) -> void:
	var rn := car_root.get_node_or_null("Visual/GLBModel")
	if rn == null:
		return
	for ch in rn.get_children():
		if ch is Node3D and ch.name.to_lower().contains("wheel"):
			ch.rotate_x(-delta_angle)

static func set_energy_aura(car_root: Node3D, visible_on: bool, col: Color = Color(0.2, 0.9, 1.0)) -> void:
	var aura := car_root.get_node_or_null("Visual/EnergyAura")
	if aura == null or not (aura is MeshInstance3D):
		return
	aura.visible = visible_on
	if visible_on and aura.material_override is StandardMaterial3D:
		var m: StandardMaterial3D = aura.material_override
		m.albedo_color = Color(col.r, col.g, col.b, 0.24)
		m.emission = col

static func build_police_helicopter() -> Node3D:
	var heli := Node3D.new()
	heli.name = "PoliceHelicopter"

	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.06, 0.07, 0.10)
	black_mat.metallic = 0.78; black_mat.roughness = 0.20; black_mat.clearcoat_enabled = true; black_mat.clearcoat = 0.9

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.95, 0.96, 0.99)
	white_mat.metallic = 0.45; white_mat.roughness = 0.18; white_mat.clearcoat_enabled = true; white_mat.clearcoat = 0.9

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.18, 0.32, 0.85)
	glass_mat.metallic = 0.85; glass_mat.roughness = 0.05; glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(2.2, 1.8, 5.4)
	body.mesh = bm; body.material_override = black_mat; heli.add_child(body)

	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(2.26, 0.72, 3.2)
	stripe.mesh = sm; stripe.material_override = white_mat; stripe.position = Vector3(0, -0.15, 0.2); heli.add_child(stripe)

	var cockpit := MeshInstance3D.new()
	var cm := SphereMesh.new(); cm.radius = 1.15; cm.height = 1.75
	cockpit.mesh = cm; cockpit.material_override = glass_mat; cockpit.position = Vector3(0, 0.15, -2.2); heli.add_child(cockpit)

	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new(); tm.size = Vector3(0.45, 0.55, 5.8)
	tail.mesh = tm; tail.material_override = black_mat; tail.position = Vector3(0, 0.35, 5.1); heli.add_child(tail)

	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(0.16, 1.85, 0.9)
	fin.mesh = fm; fin.material_override = white_mat; fin.position = Vector3(0, 0.95, 7.8); heli.add_child(fin)

	for sx in [-1.15, 1.15]:
		var skid := MeshInstance3D.new()
		var skm := CylinderMesh.new(); skm.top_radius = 0.08; skm.bottom_radius = 0.08; skm.height = 4.6
		skid.mesh = skm; skid.material_override = black_mat; skid.rotation_degrees = Vector3(90, 0, 0); skid.position = Vector3(sx, -1.35, 0)
		heli.add_child(skid)

	var main_rotor := Node3D.new(); main_rotor.name = "MainRotor"; main_rotor.position = Vector3(0, 1.35, 0); heli.add_child(main_rotor)
	for i in range(2):
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new(); blm.size = Vector3(11.5, 0.06, 0.32) if i == 0 else Vector3(0.32, 0.06, 11.5)
		blade.mesh = blm; blade.material_override = black_mat; main_rotor.add_child(blade)

	var tail_rotor := MeshInstance3D.new(); tail_rotor.name = "TailRotor"
	var trm := BoxMesh.new(); trm.size = Vector3(0.08, 1.65, 0.20)
	tail_rotor.mesh = trm; tail_rotor.material_override = white_mat; tail_rotor.position = Vector3(0.32, 0.95, 7.8); heli.add_child(tail_rotor)

	var strobe := MeshInstance3D.new(); var stm := SphereMesh.new(); stm.radius = 0.26
	var stmat := StandardMaterial3D.new()
	stmat.albedo_color = Color(1.0, 0.1, 0.1); stmat.emission_enabled = true; stmat.emission = Color(1.0, 0.1, 0.1); stmat.emission_energy_multiplier = 6.0
	strobe.mesh = stm; strobe.material_override = stmat; strobe.position = Vector3(0, -0.95, -1.8); heli.add_child(strobe)

	return heli


static func _ensure_traffic_models() -> void:
	if _traffic_scenes.size() > 0:
		return
	var paths := [
		"res://assets/models/traffic/generic_sedan.glb",
		"res://assets/models/traffic/generic_suv.glb",
		"res://assets/models/traffic/generic_hatchback.glb",
		"res://assets/models/traffic/generic_coupe.glb",
		"res://assets/models/traffic/generic_pickup.glb"
	]
	for p in paths:
		var sc: PackedScene = load(p)
		if sc != null:
			_traffic_scenes.append(sc)

	_traffic_glass_mat = StandardMaterial3D.new()
	_traffic_glass_mat.albedo_color = Color(0.02, 0.03, 0.05, 0.88)
	_traffic_glass_mat.metallic = 0.35; _traffic_glass_mat.roughness = 0.04
	_traffic_glass_mat.clearcoat_enabled = true; _traffic_glass_mat.clearcoat = 1.0
	_traffic_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_traffic_wheel_mat = StandardMaterial3D.new()
	_traffic_wheel_mat.albedo_color = Color(0.06, 0.06, 0.07)
	_traffic_wheel_mat.metallic = 0.0; _traffic_wheel_mat.roughness = 0.88

	_traffic_optics_mat = StandardMaterial3D.new()
	_traffic_optics_mat.albedo_color = Color(0.95, 0.97, 1.0)
	_traffic_optics_mat.emission_enabled = true; _traffic_optics_mat.emission = Color(0.95, 0.94, 0.88); _traffic_optics_mat.emission_energy_multiplier = 2.6

	_traffic_tail_glow_mat = StandardMaterial3D.new()
	_traffic_tail_glow_mat.albedo_color = Color(1.0, 0.06, 0.06)
	_traffic_tail_glow_mat.emission_enabled = true; _traffic_tail_glow_mat.emission = Color(1.0, 0.05, 0.04); _traffic_tail_glow_mat.emission_energy_multiplier = 4.5

	_traffic_tail_mesh = BoxMesh.new()
	_traffic_tail_mesh.size = Vector3(0.32, 0.10, 0.06)

static func _compute_local_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	var cur_xform := parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var ma: AABB = (node as MeshInstance3D).mesh.get_aabb()
		for i in range(8):
			var pt := cur_xform * ma.get_endpoint(i)
			if first:
				box = AABB(pt, Vector3.ZERO); first = false
			else:
				box = box.expand(pt)
	for ch in node.get_children():
		var cb2 := _compute_local_aabb(ch, cur_xform)
		if cb2.size != Vector3.ZERO:
			if first:
				box = cb2; first = false
			else:
				box = box.merge(cb2)
	return box

static func build_civilian_traffic_car(body_color: Color, model_idx: int = 0) -> Node3D:
	_ensure_traffic_models()
	var root := Node3D.new()
	root.name = "TrafficCar"
	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.metallic = 0.74
	body_mat.roughness = 0.16
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.90
	body_mat.clearcoat_roughness = 0.06

	if _traffic_scenes.size() > 0:
		var sc: PackedScene = _traffic_scenes[absi(model_idx) % _traffic_scenes.size()]
		var inst: Node3D = sc.instantiate()
		inst.name = "TrafficGLB"
		var stack: Array = [inst]
		while stack.size() > 0:
			var n = stack.pop_back()
			if n is MeshInstance3D and n.mesh != null:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.visibility_range_end = 220.0
				for si in range(n.mesh.get_surface_count()):
					var orig_m = n.mesh.surface_get_material(si)
					var mname: String = (orig_m.resource_name.to_lower() if orig_m != null else n.name.to_lower())
					if mname.contains("body") or mname.contains("paint"):
						n.set_surface_override_material(si, body_mat)
					elif mname.contains("glass") or mname.contains("window"):
						n.set_surface_override_material(si, _traffic_glass_mat)
					elif mname.contains("optic") or mname.contains("light"):
						n.set_surface_override_material(si, _traffic_optics_mat)
					elif mname.contains("wheel") or mname.contains("wheek") or mname.contains("tire"):
						n.set_surface_override_material(si, _traffic_wheel_mat)
			for ch in n.get_children():
				stack.append(ch)

		var aabb := _compute_local_aabb(inst, Transform3D.IDENTITY)
		var center := aabb.position + aabb.size * 0.5
		var pivot := Node3D.new()
		pivot.name = "Pivot"
		inst.position = Vector3(-center.x, -aabb.position.y, -center.z)
		pivot.add_child(inst)
		visual.add_child(pivot)

		var half_l := aabb.size.z * 0.5
		var half_w := aabb.size.x * 0.5
		var tail_y := clampf(aabb.size.y * 0.48, 0.58, 0.92)
		for sx in [-1.0, 1.0]:
			var tl := MeshInstance3D.new()
			tl.mesh = _traffic_tail_mesh
			tl.material_override = _traffic_tail_glow_mat
			tl.position = Vector3(sx * (half_w * 0.54), tail_y, half_l - 0.08)
			visual.add_child(tl)
	return root
