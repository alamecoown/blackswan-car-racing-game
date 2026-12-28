extends RefCounted
class_name CarBuilder

static var _supercar_scene: PackedScene = null
static var _ai_sport_scenes: Array = []
static var _ai_sport_idx: int = 0

static func _get_ai_sport_scene() -> PackedScene:
	if _ai_sport_scenes.is_empty():
		for p in ["res://assets/models/traffic/generic_sport.glb", "res://assets/models/traffic/generic_coupe.glb"]:
			var sc: PackedScene = load(p)
			if sc != null:
				_ai_sport_scenes.append(sc)
	if _ai_sport_scenes.is_empty():
		return _get_supercar_scene()
	var res: PackedScene = _ai_sport_scenes[_ai_sport_idx % _ai_sport_scenes.size()]
	_ai_sport_idx += 1
	return res

static func _get_supercar_scene() -> PackedScene:
	if _supercar_scene == null:
		_supercar_scene = load("res://assets/models/traffic/generic_sport.glb")
	return _supercar_scene

static func build_supercar(primary_color: Color, accent_color: Color, is_police: bool = false, scale_factor: float = 1.0, body_kit: int = 0, mobile_race_lod: bool = true, model_style: String = "sport", spoiler_style: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "PoliceCar" if is_police else "Supercar"

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)

	var model: Node3D = null
	if true:
		_ensure_traffic_models()
		var sport_sc: PackedScene = load("res://assets/models/traffic/generic_coupe.glb" if model_style == "coupe" else "res://assets/models/traffic/generic_sport.glb")
		if sport_sc != null:
			model = sport_sc.instantiate()
			model.name = "GLBModel"
			# generic_coupe.glb faces 180 deg opposite to generic_sport.glb; flip it so the
			# Twin Jet Afterburners & GT Wing sit on the REAR trunk (matching generic_sport.glb).
			if model_style == "coupe":
				model.rotation.y = PI
			var p_body := StandardMaterial3D.new()
			p_body.albedo_color = Color(0.06, 0.07, 0.09) if is_police else primary_color
			p_body.metallic = 0.84; p_body.roughness = 0.16
			var st_arr: Array = [model]
			while st_arr.size() > 0:
				var nd = st_arr.pop_back()
				if nd is MeshInstance3D and nd.mesh != null:
					nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					for si in range(nd.mesh.get_surface_count()):
						var om = nd.mesh.surface_get_material(si)
						var mn: String = (om.resource_name.to_lower() if om != null else nd.name.to_lower())
						if mn.contains("body") or mn.contains("paint"):
							nd.set_surface_override_material(si, p_body)
						elif mn.contains("glass") or mn.contains("window"):
							nd.set_surface_override_material(si, _traffic_glass_mat)
						elif mn.contains("optic") or mn.contains("light"):
							nd.set_surface_override_material(si, _traffic_optics_mat)
						elif mn.contains("wheel") or mn.contains("wheek") or mn.contains("tire"):
							nd.set_surface_override_material(si, _traffic_wheel_mat)
				for ch in nd.get_children():
					st_arr.append(ch)
			var ab := _compute_local_aabb(model, Transform3D.IDENTITY)
			var ctr := ab.position + ab.size * 0.5
			model.position = Vector3(-ctr.x, -ab.position.y, -ctr.z)
			visual.add_child(model)
	else:
		var scene := _get_supercar_scene()
		if scene != null:
			model = scene.instantiate()
			model.name = "GLBModel"
			visual.add_child(model)
			_apply_car_materials(model, primary_color, accent_color, is_police)

	# --- Massive Twin Rear Jet-Turbine Afterburners (matching ref-wide.jpg!) ---
	var jets := Node3D.new()
	jets.name = "JetTurbines"
	visual.add_child(jets)

	var nozzle_mat := StandardMaterial3D.new()
	nozzle_mat.albedo_color = Color(0.28, 0.30, 0.35)
	nozzle_mat.metallic = 0.92
	nozzle_mat.roughness = 0.22

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.85, 0.55, 0.2) if not is_police else Color(0.2, 0.4, 0.95)
	ring_mat.metallic = 0.85
	ring_mat.roughness = 0.25

	var inner_flame_mat := StandardMaterial3D.new()
	inner_flame_mat.albedo_color = Color(0.75, 0.96, 1.0, 0.92)
	inner_flame_mat.emission_enabled = true
	inner_flame_mat.emission = Color(0.35, 0.88, 1.0)
	inner_flame_mat.emission_energy_multiplier = 5.5
	inner_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var mid_flame_mat := StandardMaterial3D.new()
	mid_flame_mat.albedo_color = Color(0.14, 0.60, 1.0, 0.68)
	mid_flame_mat.emission_enabled = true
	mid_flame_mat.emission = Color(0.15, 0.62, 1.0)
	mid_flame_mat.emission_energy_multiplier = 4.4
	mid_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mid_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mid_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var outer_flame_mat := StandardMaterial3D.new()
	outer_flame_mat.albedo_color = Color(1.0, 0.46, 0.05, 0.56)
	outer_flame_mat.emission_enabled = true
	outer_flame_mat.emission = Color(1.0, 0.40, 0.03)
	outer_flame_mat.emission_energy_multiplier = 4.2
	outer_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var flame_group := Node3D.new()
	flame_group.name = "JetFlames"
	visual.add_child(flame_group)

	for side in [-1.0, 1.0]:
		var pod := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.20 if not is_police else 0.11
		cyl.bottom_radius = 0.24 if not is_police else 0.13
		cyl.height = 0.65 if not is_police else 0.35
		pod.mesh = cyl
		pod.material_override = nozzle_mat
		pod.rotation_degrees = Vector3(90, 0, 0)
		pod.position = Vector3(side * 0.48, 0.56, 2.15)
		jets.add_child(pod)

		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.18 if not is_police else 0.09
		torus.outer_radius = 0.25 if not is_police else 0.14
		ring.mesh = torus
		ring.material_override = ring_mat
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.position = Vector3(side * 0.48, 0.56, 2.46)
		jets.add_child(ring)

		# Outer fiery orange jet cone
		var outer := MeshInstance3D.new()
		var oc := CylinderMesh.new()
		oc.top_radius = 0.21 if not is_police else 0.10
		oc.bottom_radius = 0.01
		oc.height = 1.6
		outer.mesh = oc
		outer.material_override = outer_flame_mat
		outer.rotation_degrees = Vector3(-90, 0, 0)
		outer.position = Vector3(side * 0.48, 0.56, 3.25)
		flame_group.add_child(outer)

		# Mid electric-blue afterburner shock cone
		var mid_c := MeshInstance3D.new()
		var mc_m := CylinderMesh.new()
		mc_m.top_radius = 0.16 if not is_police else 0.07
		mc_m.bottom_radius = 0.01
		mc_m.height = 1.38
		mid_c.mesh = mc_m
		mid_c.material_override = mid_flame_mat
		mid_c.rotation_degrees = Vector3(-90, 0, 0)
		mid_c.position = Vector3(side * 0.48, 0.56, 3.16)
		flame_group.add_child(mid_c)

		# Inner white-cyan plasma jet core
		var inner := MeshInstance3D.new()
		var ic := CylinderMesh.new()
		ic.top_radius = 0.10 if not is_police else 0.05
		ic.bottom_radius = 0.008
		ic.height = 1.05
		inner.mesh = ic
		inner.material_override = inner_flame_mat
		inner.rotation_degrees = Vector3(-90, 0, 0)
		inner.position = Vector3(side * 0.48, 0.56, 3.00)
		flame_group.add_child(inner)

	# --- Side Fender Weapon Pods (matching ref-wide.jpg!) ---
	if not is_police:
		var gun_mat := StandardMaterial3D.new()
		gun_mat.albedo_color = Color(0.18, 0.20, 0.24)
		gun_mat.metallic = 0.90
		gun_mat.roughness = 0.28
		for side in [-1.0, 1.0]:
			var pod := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.20, 0.18, 0.68)
			pod.mesh = b
			pod.material_override = gun_mat
			pod.position = Vector3(side * 1.02, 0.66, -1.05)
			visual.add_child(pod)
			for barrel_y in [-0.04, 0.04]:
				var br := MeshInstance3D.new()
				var bc := CylinderMesh.new()
				bc.top_radius = 0.032
				bc.bottom_radius = 0.032
				bc.height = 0.55
				br.mesh = bc
				br.material_override = gun_mat
				br.rotation_degrees = Vector3(90, 0, 0)
				br.position = Vector3(side * 1.02, 0.66 + barrel_y, -1.48)
				visual.add_child(br)

		# Always-On Stylish Carbon GT Rear Wing + Front Aero Splitter + Side Skirts + Neon Underglow!
		var aero_carbon := StandardMaterial3D.new()
		aero_carbon.albedo_color = Color(0.09, 0.10, 0.13)
		aero_carbon.metallic = 0.65; aero_carbon.roughness = 0.22
		var underglow_mat := StandardMaterial3D.new()
		underglow_mat.albedo_color = accent_color
		underglow_mat.emission_enabled = true; underglow_mat.emission = accent_color; underglow_mat.emission_energy_multiplier = 2.2

		# Aggressive Front Carbon Splitter
		var splitter := MeshInstance3D.new()
		var spm := BoxMesh.new(); spm.size = Vector3(2.06, 0.06, 0.55)
		splitter.mesh = spm; splitter.material_override = aero_carbon
		splitter.position = Vector3(0, 0.18, -2.18)
		visual.add_child(splitter)

		# Side Aero Skirts + Subtle Neon Underglow Strips
		for side in [-1.0, 1.0]:
			var skirt := MeshInstance3D.new()
			var skm := BoxMesh.new(); skm.size = Vector3(0.14, 0.08, 2.35)
			skirt.mesh = skm; skirt.material_override = aero_carbon
			skirt.position = Vector3(side * 1.02, 0.19, 0.12)
			visual.add_child(skirt)
			var ug := MeshInstance3D.new()
			var ugm := BoxMesh.new(); ugm.size = Vector3(0.05, 0.04, 2.15)
			ug.mesh = ugm; ug.material_override = underglow_mat
			ug.position = Vector3(side * 0.96, 0.12, 0.12)
			visual.add_child(ug)

		# Sleek Carbon & Accent GT Rear Wing Spoiler (always on, taller with body_kit)
		if true:
			var wing_mat := StandardMaterial3D.new()
			wing_mat.albedo_color = accent_color
			wing_mat.metallic = 0.75
			wing_mat.roughness = 0.2
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.98, 0.06, 0.34)
			if spoiler_style == 1:
				bm.size = Vector3(1.70, 0.10, 0.52)
			elif spoiler_style == 2:
				bm.size = Vector3(2.25, 0.05, 0.30)
			blade.mesh = bm
			blade.material_override = wing_mat
			blade.position = Vector3(0, 1.16 + float(body_kit) * 0.06, 1.96)
			for eside in [-1.0, 1.0]:
				var endp := MeshInstance3D.new()
				var epm := BoxMesh.new(); epm.size = Vector3(0.05, 0.24, 0.42)
				endp.mesh = epm; endp.material_override = aero_carbon
				endp.position = Vector3(eside * 1.0, 1.16 + float(body_kit) * 0.06, 1.96)
				visual.add_child(endp)
			visual.add_child(blade)
			for sx in [-0.62, 0.62]:
				var strut := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.06, 0.34, 0.22)
				strut.mesh = sm
				strut.material_override = gun_mat
				strut.position = Vector3(sx, 0.99, 1.90)
				visual.add_child(strut)

	# --- Police Lightbar & Push Bar ---
	if is_police:
		var lightbar := Node3D.new()
		lightbar.name = "PoliceLightbar"
		lightbar.position = Vector3(0, 1.24, -0.08)
		visual.add_child(lightbar)

		var bar_base := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(1.18, 0.09, 0.24)
		bar_base.mesh = bb
		bar_base.material_override = nozzle_mat
		lightbar.add_child(bar_base)

		var red_lamp := MeshInstance3D.new()
		red_lamp.name = "RedLamp"
		var rm := BoxMesh.new()
		rm.size = Vector3(0.48, 0.12, 0.22)
		red_lamp.mesh = rm
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(1.0, 0.1, 0.1)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.08, 0.08)
		rmat.emission_energy_multiplier = 6.0
		red_lamp.material_override = rmat
		red_lamp.position = Vector3(-0.30, 0.03, 0)
		lightbar.add_child(red_lamp)

		var blue_lamp := MeshInstance3D.new()
		blue_lamp.name = "BlueLamp"
		blue_lamp.mesh = rm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.1, 0.35, 1.0)
		bmat.emission_enabled = true
		bmat.emission = Color(0.1, 0.42, 1.0)
		bmat.emission_energy_multiplier = 6.0
		blue_lamp.material_override = bmat
		blue_lamp.position = Vector3(0.30, 0.03, 0)
		lightbar.add_child(blue_lamp)

		# Chrome front push bar
		var push := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.55, 0.32, 0.18)
		push.mesh = pm
		push.material_override = nozzle_mat
		push.position = Vector3(0, 0.46, -2.32)
		visual.add_child(push)

	# --- Deployable Roof Rocket Launcher (visible when weapon active) ---
	var roof_rkt := Node3D.new()
	roof_rkt.name = "RoofLauncher"
	roof_rkt.visible = false
	roof_rkt.position = Vector3(0, 1.36, -0.05)
	visual.add_child(roof_rkt)
	var rkt_mat := StandardMaterial3D.new()
	rkt_mat.albedo_color = Color(0.14, 0.16, 0.20); rkt_mat.metallic = 0.85; rkt_mat.roughness = 0.22
	var rkt_glow := StandardMaterial3D.new()
	rkt_glow.albedo_color = Color(1.0, 0.22, 0.08); rkt_glow.emission_enabled = true; rkt_glow.emission = Color(1.0, 0.28, 0.06); rkt_glow.emission_energy_multiplier = 3.2
	var mount := MeshInstance3D.new(); var mm := BoxMesh.new(); mm.size = Vector3(1.15, 0.16, 0.65); mount.mesh = mm; mount.material_override = rkt_mat
	roof_rkt.add_child(mount)
	for sx in [-0.46, 0.46]:
		var pod := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.17; pm.bottom_radius = 0.19; pm.height = 1.35; pm.radial_segments = 12
		pod.mesh = pm; pod.material_override = rkt_mat; pod.rotation_degrees = Vector3(90, 0, 0); pod.position = Vector3(sx, 0.14, -0.08)
		roof_rkt.add_child(pod)
		var tip := MeshInstance3D.new(); var tm := SphereMesh.new(); tm.radius = 0.15; tm.height = 0.30
		tip.mesh = tm; tip.material_override = rkt_glow; tip.position = Vector3(sx, 0.14, -0.76)
		roof_rkt.add_child(tip)

	# --- Glowing 3D Utility/Power Energy Aura (Auto-Align / Speed Drain / Net Trap / Jump) ---
	var energy_aura := Node3D.new()
	energy_aura.name = "EnergyAura"
	energy_aura.visible = false
	visual.add_child(energy_aura)
	var aura_mat := StandardMaterial3D.new()
	aura_mat.albedo_color = Color(0.2, 0.9, 1.0, 0.72)
	aura_mat.emission_enabled = true; aura_mat.emission = Color(0.2, 0.9, 1.0); aura_mat.emission_energy_multiplier = 2.8
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for sx in [-1.22, 1.22]:
		var rail := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.14, 0.18, 4.3)
		rail.mesh = rm; rail.material_override = aura_mat; rail.position = Vector3(sx, 0.45, 0.0)
		energy_aura.add_child(rail)
	var halo := MeshInstance3D.new(); var hm := TorusMesh.new(); hm.inner_radius = 1.15; hm.outer_radius = 1.32
	halo.mesh = hm; halo.material_override = aura_mat; halo.position = Vector3(0, 1.35, 0.0)
	energy_aura.add_child(halo)

	# --- Deployable Sky Wings (visible when Wings weapon active) ---
	var sky_wings := Node3D.new()
	sky_wings.name = "SkyWings"
	sky_wings.visible = false
	sky_wings.position = Vector3(0, 0.78, 0.15)
	visual.add_child(sky_wings)
	var wing_glow := StandardMaterial3D.new()
	wing_glow.albedo_color = Color(0.2, 0.85, 1.0, 0.88)
	wing_glow.emission_enabled = true
	wing_glow.emission = Color(0.18, 0.78, 1.0)
	wing_glow.emission_energy_multiplier = 3.2
	wing_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(2.9, 0.12, 1.35)
		w.mesh = wm
		w.material_override = wing_glow
		w.position = Vector3(side * 2.1, 0.12, 0.1)
		w.rotation_degrees = Vector3(0, side * -16.0, side * 8.0)
		sky_wings.add_child(w)

	# --- Net Trap Glowing Energy Cage (visible when netted) ---
	var net_cage := MeshInstance3D.new()
	net_cage.name = "NetCage"
	net_cage.visible = false
	var nm := BoxMesh.new()
	nm.size = Vector3(2.5, 1.65, 5.0)
	net_cage.mesh = nm
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(0.95, 0.25, 0.88, 0.36)
	nmat.emission_enabled = true
	nmat.emission = Color(0.95, 0.25, 0.90)
	nmat.emission_energy_multiplier = 2.8
	nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_cage.material_override = nmat
	net_cage.position = Vector3(0, 0.85, 0)
	visual.add_child(net_cage)

	# --- Progressive Damage: Zero-Crash Low-Poly Animated Hood Smoke & Fire (NO CPUParticles3D!) ---
	var dmg_fire := Node3D.new()
	dmg_fire.name = "DamageFire"
	dmg_fire.position = Vector3(0, 0.92, -1.35)
	dmg_fire.visible = false
	var fire_sphere := SphereMesh.new(); fire_sphere.radius = 0.24; fire_sphere.height = 0.48; fire_sphere.radial_segments = 6; fire_sphere.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.42, 0.05); fmat.emission_enabled = true; fmat.emission = Color(1.0, 0.38, 0.04); fmat.emission_energy_multiplier = 3.5; fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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

	root.scale = Vector3.ONE * scale_factor
	return root

static func _apply_car_materials(model: Node3D, primary_color: Color, accent_color: Color, is_police: bool) -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.06, 0.07, 0.09) if is_police else primary_color
	body_mat.metallic = 0.84
	body_mat.roughness = 0.16
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 1.0
	body_mat.clearcoat_roughness = 0.06

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.95, 0.96, 0.98) if is_police else accent_color
	accent_mat.metallic = 0.72
	accent_mat.roughness = 0.20
	accent_mat.clearcoat_enabled = true
	accent_mat.clearcoat = 0.95

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.12, 0.18, 0.78)
	glass_mat.metallic = 0.9
	glass_mat.roughness = 0.05
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.95, 0.98, 1.0)
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.88, 0.95, 1.0)
	head_mat.emission_energy_multiplier = 4.2

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.08, 0.08)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.06, 0.06)
	tail_mat.emission_energy_multiplier = 4.8

	var carbon_mat := StandardMaterial3D.new()
	carbon_mat.albedo_color = Color(0.11, 0.12, 0.14)
	carbon_mat.metallic = 0.45
	carbon_mat.roughness = 0.35

	var stack: Array = [model]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance3D:
			var lname: String = n.name.to_lower()
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if lname.contains("interior") or lname.contains("leather") or lname.contains("steering") or lname.contains("plastic") or lname.contains("brake") or lname.contains("chrome") or lname.contains("metal") or lname.contains("disc") or lname.contains("caliper") or lname.contains("engine"):
				n.visible = false
				continue
			if lname == "body":
				n.material_override = body_mat
			elif lname.contains("trim") or lname.contains("yellow") or lname.contains("blue"):
				n.material_override = accent_mat
			elif lname == "glass":
				n.material_override = glass_mat
			elif lname == "lights" or lname == "leds":
				n.material_override = head_mat
			elif lname == "lights_red":
				n.material_override = tail_mat
			elif lname.contains("carbon"):
				n.material_override = carbon_mat
		for c in n.get_children():
			stack.append(c)

static func set_car_ghost_mode(car_root: Node3D, ghost: bool) -> void:
	var model := car_root.get_node_or_null("Visual/GLBModel")
	if model == null:
		return
	var stack: Array = [model]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance3D and n.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = n.material_override
			if ghost:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = 0.34
				m.emission_enabled = true
				m.emission = Color(0.45, 0.35, 1.0)
				m.emission_energy_multiplier = 1.6
			else:
				if n.name.to_lower() != "glass":
					m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					m.albedo_color.a = 1.0
				if not n.name.to_lower().contains("light") and n.name.to_lower() != "leds":
					m.emission_enabled = false
		for c in n.get_children():
			stack.append(c)

static func spin_wheels(car_root: Node3D, delta_angle: float) -> void:
	var rn := car_root.get_node_or_null("Visual/GLBModel/RootNode")
	if rn != null:
		for wname in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
			var w = rn.get_node_or_null(wname)
			if w:
				w.rotate_x(-delta_angle)
		return
	var vis := car_root.get_node_or_null("Visual")
	if vis != null:
		for wname in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
			var w = vis.get_node_or_null(wname)
			if w:
				w.rotate_x(-delta_angle)

static func build_police_helicopter() -> Node3D:
	var heli := Node3D.new()
	heli.name = "PoliceHelicopter"

	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.08, 0.09, 0.12)
	black_mat.metallic = 0.65
	black_mat.roughness = 0.25

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.95, 0.96, 0.98)
	white_mat.metallic = 0.35
	white_mat.roughness = 0.22

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.15, 0.28, 0.45, 0.85)
	glass_mat.metallic = 0.85
	glass_mat.roughness = 0.08
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Fuselage
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 1.8, 5.4)
	body.mesh = bm
	body.material_override = black_mat
	heli.add_child(body)

	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(2.26, 0.72, 3.2)
	stripe.mesh = sm
	stripe.material_override = white_mat
	stripe.position = Vector3(0, -0.15, 0.2)
	heli.add_child(stripe)

	var cockpit := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 1.15
	cm.height = 1.75
	cockpit.mesh = cm
	cockpit.material_override = glass_mat
	cockpit.position = Vector3(0, 0.15, -2.2)
	heli.add_child(cockpit)

	# Tail boom
	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.45, 0.55, 5.8)
	tail.mesh = tm
	tail.material_override = black_mat
	tail.position = Vector3(0, 0.35, 5.1)
	heli.add_child(tail)

	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.16, 1.85, 0.9)
	fin.mesh = fm
	fin.material_override = white_mat
	fin.position = Vector3(0, 0.95, 7.8)
	heli.add_child(fin)

	# Landing skids
	for sx in [-1.15, 1.15]:
		var skid := MeshInstance3D.new()
		var skm := CylinderMesh.new()
		skm.top_radius = 0.08
		skm.bottom_radius = 0.08
		skm.height = 4.6
		skid.mesh = skm
		skid.material_override = black_mat
		skid.rotation_degrees = Vector3(90, 0, 0)
		skid.position = Vector3(sx, -1.35, 0)
		heli.add_child(skid)

	# Spinning Main Rotor
	var main_rotor := Node3D.new()
	main_rotor.name = "MainRotor"
	main_rotor.position = Vector3(0, 1.35, 0)
	heli.add_child(main_rotor)
	for i in range(2):
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new()
		blm.size = Vector3(11.5, 0.06, 0.32) if i == 0 else Vector3(0.32, 0.06, 11.5)
		blade.mesh = blm
		blade.material_override = black_mat
		main_rotor.add_child(blade)

	# Tail Rotor
	var tail_rotor := MeshInstance3D.new()
	tail_rotor.name = "TailRotor"
	var trm := BoxMesh.new()
	trm.size = Vector3(0.08, 1.65, 0.20)
	tail_rotor.mesh = trm
	tail_rotor.material_override = white_mat
	tail_rotor.position = Vector3(0.32, 0.95, 7.8)
	heli.add_child(tail_rotor)

	# Police Strobe
	var strobe := MeshInstance3D.new()
	var stm := SphereMesh.new()
	stm.radius = 0.26
	strobe.mesh = stm
	var stmat := StandardMaterial3D.new()
	stmat.albedo_color = Color(1.0, 0.1, 0.1)
	stmat.emission_enabled = true
	stmat.emission = Color(1.0, 0.1, 0.1)
	stmat.emission_energy_multiplier = 6.0
	strobe.material_override = stmat
	strobe.position = Vector3(0, -0.95, -1.8)
	heli.add_child(strobe)

	return heli


# --- SHARED MESH/MATERIAL CACHE FOR ULTRA-FAST AI & POLICE SUPERCARS (~6 DRAW CALLS EACH!) ---
static var _ai_cache_ready: bool = false
static var _ai_body_mesh: ArrayMesh = null
static var _shadow_mesh: PlaneMesh = null
static var _shadow_mat: StandardMaterial3D = null
static var _ai_rim_mesh: CylinderMesh = null
static var _ai_rim_mat: StandardMaterial3D = null
static var _ai_cabin_mesh: PrismMesh = null
static var _ai_hood_mesh: BoxMesh = null
static var _ai_spoiler_mesh: BoxMesh = null
static var _ai_wheel_mesh: CylinderMesh = null
static var _ai_lamp_mesh: BoxMesh = null
static var _ai_flame_mesh: CylinderMesh = null
static var _ai_glass_mat: StandardMaterial3D = null
static var _ai_wheel_mat: StandardMaterial3D = null
static var _ai_head_mat: StandardMaterial3D = null
static var _ai_tail_mat: StandardMaterial3D = null
static var _ai_flame_mat: StandardMaterial3D = null
static var _ai_red_lamp_mat: StandardMaterial3D = null
static var _ai_blue_lamp_mat: StandardMaterial3D = null
static var _ai_net_mat: StandardMaterial3D = null

static func _ensure_ai_cache() -> void:
	if _ai_cache_ready:
		return
	_ai_cache_ready = true

	_ai_body_mesh = _build_sculpted_supercar_body_mesh()
	_ai_rim_mesh = CylinderMesh.new(); _ai_rim_mesh.top_radius = 0.24; _ai_rim_mesh.bottom_radius = 0.24; _ai_rim_mesh.height = 0.30; _ai_rim_mesh.radial_segments = 10
	_ai_rim_mat = StandardMaterial3D.new(); _ai_rim_mat.albedo_color = Color(0.86, 0.88, 0.92); _ai_rim_mat.metallic = 0.92; _ai_rim_mat.roughness = 0.16
	_ai_cabin_mesh = PrismMesh.new(); _ai_cabin_mesh.size = Vector3(1.56, 0.46, 2.15)
	_ai_hood_mesh = BoxMesh.new(); _ai_hood_mesh.size = Vector3(1.92, 0.24, 1.35)
	_ai_spoiler_mesh = BoxMesh.new(); _ai_spoiler_mesh.size = Vector3(1.96, 0.08, 0.34)
	_ai_wheel_mesh = CylinderMesh.new(); _ai_wheel_mesh.top_radius = 0.36; _ai_wheel_mesh.bottom_radius = 0.36; _ai_wheel_mesh.height = 0.28; _ai_wheel_mesh.radial_segments = 12
	_ai_lamp_mesh = BoxMesh.new(); _ai_lamp_mesh.size = Vector3(0.46, 0.14, 0.14)
	_ai_flame_mesh = CylinderMesh.new(); _ai_flame_mesh.top_radius = 0.14; _ai_flame_mesh.bottom_radius = 0.01; _ai_flame_mesh.height = 1.25; _ai_flame_mesh.radial_segments = 8

	_ai_glass_mat = StandardMaterial3D.new()
	_ai_glass_mat.albedo_color = Color(0.08, 0.12, 0.20)
	_ai_glass_mat.metallic = 0.9; _ai_glass_mat.roughness = 0.08

	_ai_wheel_mat = StandardMaterial3D.new()
	_ai_wheel_mat.albedo_color = Color(0.10, 0.11, 0.13)
	_ai_wheel_mat.metallic = 0.4; _ai_wheel_mat.roughness = 0.55

	_ai_head_mat = StandardMaterial3D.new()
	_ai_head_mat.albedo_color = Color(0.95, 0.98, 1.0)
	_ai_head_mat.emission_enabled = true; _ai_head_mat.emission = Color(0.9, 0.96, 1.0); _ai_head_mat.emission_energy_multiplier = 3.5

	_ai_tail_mat = StandardMaterial3D.new()
	_ai_tail_mat.albedo_color = Color(1.0, 0.08, 0.08)
	_ai_tail_mat.emission_enabled = true; _ai_tail_mat.emission = Color(1.0, 0.06, 0.06); _ai_tail_mat.emission_energy_multiplier = 4.2

	_ai_flame_mat = StandardMaterial3D.new()
	_ai_flame_mat.albedo_color = Color(1.0, 0.52, 0.08, 0.85)
	_ai_flame_mat.emission_enabled = true; _ai_flame_mat.emission = Color(1.0, 0.46, 0.05); _ai_flame_mat.emission_energy_multiplier = 3.8
	_ai_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ai_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_ai_red_lamp_mat = StandardMaterial3D.new()
	_ai_red_lamp_mat.albedo_color = Color(1.0, 0.1, 0.1)
	_ai_red_lamp_mat.emission_enabled = true; _ai_red_lamp_mat.emission = Color(1.0, 0.08, 0.08); _ai_red_lamp_mat.emission_energy_multiplier = 6.0

	_ai_blue_lamp_mat = StandardMaterial3D.new()
	_ai_blue_lamp_mat.albedo_color = Color(0.1, 0.35, 1.0)
	_ai_blue_lamp_mat.emission_enabled = true; _ai_blue_lamp_mat.emission = Color(0.1, 0.42, 1.0); _ai_blue_lamp_mat.emission_energy_multiplier = 6.0

	_ai_net_mat = StandardMaterial3D.new()
	_ai_net_mat.albedo_color = Color(0.95, 0.25, 0.88, 0.36)
	_ai_net_mat.emission_enabled = true; _ai_net_mat.emission = Color(0.95, 0.25, 0.90); _ai_net_mat.emission_energy_multiplier = 2.8
	_ai_net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

static func build_fast_ai_car(primary_color: Color, accent_color: Color, is_police: bool = false, scale_factor: float = 1.0) -> Node3D:
	# Mobile-Optimized REAL 3D GLB Sports Supercar (~6.2K tris, 57x lighter than 358K supercar.glb — ZERO boxes, ZERO mobile GPU OOM!)
	_ensure_ai_cache()
	_ensure_traffic_models()
	var root := Node3D.new()
	root.name = "PoliceCar" if is_police else "RivalCar"
	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.06, 0.07, 0.10) if is_police else primary_color
	body_mat.metallic = 0.78
	body_mat.roughness = 0.18

	var scene := _get_ai_sport_scene()
	var half_l := 2.2
	var half_w := 0.96
	if scene != null:
		var inst: Node3D = scene.instantiate()
		inst.name = "GLBModel"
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
		inst.position = Vector3(-center.x, -aabb.position.y, -center.z)
		visual.add_child(inst)
		half_l = aabb.size.z * 0.5
		half_w = aabb.size.x * 0.5

	# Racing GT Spoiler + Glowing Red Taillights + Twin Exhaust Flames
	var spoiler := MeshInstance3D.new()
	spoiler.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spoiler.mesh = _ai_spoiler_mesh
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(0.95, 0.96, 0.98) if is_police else accent_color
	sp_mat.metallic = 0.72; sp_mat.roughness = 0.22
	spoiler.material_override = sp_mat
	spoiler.position = Vector3(0, 1.06, half_l - 0.18)
	visual.add_child(spoiler)

	for sx in [-1.0, 1.0]:
		var tl := MeshInstance3D.new()
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tl.mesh = _traffic_tail_mesh
		tl.material_override = _traffic_tail_glow_mat
		tl.position = Vector3(sx * (half_w * 0.55), 0.68, half_l - 0.06)
		visual.add_child(tl)

		var fl := MeshInstance3D.new()
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.mesh = _ai_flame_mesh
		fl.material_override = _ai_flame_mat
		fl.rotation_degrees = Vector3(-90, 0, 0)
		fl.position = Vector3(sx * 0.44, 0.42, half_l + 0.52)
		visual.add_child(fl)

	if is_police:
		var lightbar := Node3D.new()
		lightbar.name = "PoliceLightbar"
		lightbar.position = Vector3(0, 1.32, 0.0)
		visual.add_child(lightbar)
		var rl := MeshInstance3D.new(); rl.name = "RedLamp"; rl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rl.mesh = _ai_lamp_mesh; rl.material_override = _ai_red_lamp_mat; rl.position = Vector3(-0.30, 0, 0); lightbar.add_child(rl)
		var bl := MeshInstance3D.new(); bl.name = "BlueLamp"; bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bl.mesh = _ai_lamp_mesh; bl.material_override = _ai_blue_lamp_mat; bl.position = Vector3(0.30, 0, 0); lightbar.add_child(bl)
	else:
		var net_cage := MeshInstance3D.new()
		net_cage.name = "NetCage"; net_cage.visible = false; net_cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nm := BoxMesh.new(); nm.size = Vector3(2.4, 1.5, 4.8)
		net_cage.mesh = nm; net_cage.material_override = _ai_net_mat; net_cage.position = Vector3(0, 0.8, 0)
		visual.add_child(net_cage)

	root.scale = Vector3.ONE * scale_factor
	return root

static func _add_contact_shadow(parent: Node3D) -> void:
	if _shadow_mesh == null:
		_shadow_mesh = PlaneMesh.new(); _shadow_mesh.size = Vector2(2.45, 4.95)
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_color = Color(0.02, 0.03, 0.05, 0.52)
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.roughness = 1.0
	var sh := MeshInstance3D.new()
	sh.mesh = _shadow_mesh; sh.material_override = _shadow_mat
	sh.position = Vector3(0, 0.03, 0.05)
	parent.add_child(sh)

static func _build_sculpted_supercar_body_mesh() -> ArrayMesh:
	# True sculpted curved aerodynamic supercar body (sloped nose, wide haunches, tapered tail — 1 draw call!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cross-sections from front nose (-2.30) to rear tail (+2.25): [z, half_w_bot, half_w_top, y_bot, y_top]
	var secs := [
		[-2.32, 0.72, 0.62, 0.22, 0.36],
		[-1.75, 1.02, 0.90, 0.22, 0.62],
		[-0.95, 1.06, 0.94, 0.20, 0.76],
		[ 0.15, 1.02, 0.88, 0.20, 0.78],
		[ 1.35, 1.08, 0.96, 0.22, 0.82],
		[ 2.24, 0.96, 0.86, 0.28, 0.74]
	]
	for i in range(secs.size() - 1):
		var s0: Array = secs[i]; var s1: Array = secs[i + 1]
		var z0: float = s0[0]; var z1: float = s1[0]
		var bl0 := Vector3(-s0[1], s0[3], z0); var br0 := Vector3(s0[1], s0[3], z0)
		var tl0 := Vector3(-s0[2], s0[4], z0); var tr0 := Vector3(s0[2], s0[4], z0)
		var bl1 := Vector3(-s1[1], s1[3], z1); var br1 := Vector3(s1[1], s1[3], z1)
		var tl1 := Vector3(-s1[2], s1[4], z1); var tr1 := Vector3(s1[2], s1[4], z1)
		# Top hood/deck
		st.add_vertex(tl0); st.add_vertex(tr0); st.add_vertex(tl1)
		st.add_vertex(tr0); st.add_vertex(tr1); st.add_vertex(tl1)
		# Left fender flank
		st.add_vertex(bl0); st.add_vertex(tl0); st.add_vertex(bl1)
		st.add_vertex(tl0); st.add_vertex(tl1); st.add_vertex(bl1)
		# Right fender flank
		st.add_vertex(tr0); st.add_vertex(br0); st.add_vertex(tr1)
		st.add_vertex(br0); st.add_vertex(br1); st.add_vertex(tr1)
	# Front nose cap & rear diffuser cap
	var sf: Array = secs[0]; var sr: Array = secs[secs.size() - 1]
	st.add_vertex(Vector3(-sf[1], sf[3], sf[0])); st.add_vertex(Vector3(sf[1], sf[3], sf[0])); st.add_vertex(Vector3(-sf[2], sf[4], sf[0]))
	st.add_vertex(Vector3(sf[1], sf[3], sf[0])); st.add_vertex(Vector3(sf[2], sf[4], sf[0])); st.add_vertex(Vector3(-sf[2], sf[4], sf[0]))
	st.add_vertex(Vector3(-sr[2], sr[4], sr[0])); st.add_vertex(Vector3(sr[2], sr[4], sr[0])); st.add_vertex(Vector3(-sr[1], sr[3], sr[0]))
	st.add_vertex(Vector3(sr[2], sr[4], sr[0])); st.add_vertex(Vector3(sr[1], sr[3], sr[0])); st.add_vertex(Vector3(-sr[1], sr[3], sr[0]))
	st.generate_normals()
	return st.commit()

static func set_energy_aura(car_root: Node3D, visible_on: bool, col: Color = Color(0.2, 0.9, 1.0)) -> void:
	var aura := car_root.get_node_or_null("Visual/EnergyAura")
	if aura == null:
		return
	aura.visible = visible_on
	if visible_on:
		for c in aura.get_children():
			if c is MeshInstance3D and c.material_override is StandardMaterial3D:
				var m: StandardMaterial3D = c.material_override
				m.albedo_color = Color(col.r, col.g, col.b, 0.72)
				m.emission = col

static var _civ_body_sedan: BoxMesh = null
static var _civ_cabin_sedan: BoxMesh = null
static var _civ_body_suv: BoxMesh = null
static var _civ_cabin_suv: BoxMesh = null
static var _civ_glass_mat: StandardMaterial3D = null
static var _civ_tail_mesh: BoxMesh = null
static var _civ_tail_mat: StandardMaterial3D = null

static var _traffic_scenes: Array = []
static var _traffic_glass_mat: StandardMaterial3D = null
static var _traffic_wheel_mat: StandardMaterial3D = null
static var _traffic_optics_mat: StandardMaterial3D = null
static var _traffic_tail_glow_mat: StandardMaterial3D = null
static var _traffic_tail_mesh: BoxMesh = null

static func _ensure_traffic_models() -> void:
	if _traffic_scenes.size() > 0:
		return
	var paths := [
		"res://assets/models/traffic/generic_sedan.glb",     # Toyota Corolla / Camry style Sedan
		"res://assets/models/traffic/generic_suv.glb",       # Toyota Fortuner / BMW X5 style SUV
		"res://assets/models/traffic/generic_hatchback.glb", # Suzuki Swift / Golf style Hatchback
		"res://assets/models/traffic/generic_coupe.glb",     # BMW 4-Series / Sport Coupe
		"res://assets/models/traffic/generic_pickup.glb"     # Toyota Hilux / Ranger style Pickup
	]
	for p in paths:
		var sc: PackedScene = load(p)
		if sc != null:
			_traffic_scenes.append(sc)

	_traffic_glass_mat = StandardMaterial3D.new()
	_traffic_glass_mat.albedo_color = Color(0.06, 0.09, 0.14, 0.86)
	_traffic_glass_mat.metallic = 0.85
	_traffic_glass_mat.roughness = 0.06
	_traffic_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_traffic_wheel_mat = StandardMaterial3D.new()
	_traffic_wheel_mat.albedo_color = Color(0.16, 0.17, 0.20)
	_traffic_wheel_mat.metallic = 0.55
	_traffic_wheel_mat.roughness = 0.36

	_traffic_optics_mat = StandardMaterial3D.new()
	_traffic_optics_mat.albedo_color = Color(0.95, 0.96, 1.0)
	_traffic_optics_mat.emission_enabled = true
	_traffic_optics_mat.emission = Color(0.95, 0.92, 0.85)
	_traffic_optics_mat.emission_energy_multiplier = 2.4

	_traffic_tail_glow_mat = StandardMaterial3D.new()
	_traffic_tail_glow_mat.albedo_color = Color(1.0, 0.06, 0.06)
	_traffic_tail_glow_mat.emission_enabled = true
	_traffic_tail_glow_mat.emission = Color(1.0, 0.04, 0.04)
	_traffic_tail_glow_mat.emission_energy_multiplier = 5.0

	_traffic_tail_mesh = BoxMesh.new()
	_traffic_tail_mesh.size = Vector3(0.30, 0.10, 0.06)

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
		var cb := _compute_local_aabb(ch, cur_xform)
		if cb.size != Vector3.ZERO:
			if first:
				box = cb; first = false
			else:
				box = box.merge(cb)
	return box

static func build_civilian_traffic_car(body_color: Color, model_idx: int = 0) -> Node3D:
	# REAL 3D GLB civilian traffic car (Sedan, SUV, Hatchback, Coupe, Pickup) — ZERO boxes!
	_ensure_traffic_models()
	var root := Node3D.new()
	root.name = "TrafficCar"
	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.metallic = 0.72
	body_mat.roughness = 0.18
	body_mat.clearcoat_enabled = false

	if _traffic_scenes.size() > 0:
		var sc: PackedScene = _traffic_scenes[absi(model_idx) % _traffic_scenes.size()]
		var inst: Node3D = sc.instantiate()
		inst.name = "TrafficGLB"

		# Apply realistic glossy automotive paint, tinted glass, alloy wheels & glowing optics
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

		# Auto-center exact mesh AABB so wheels sit flush at y=0 and car centers cleanly at (0,0,0) facing -Z!
		var aabb := _compute_local_aabb(inst, Transform3D.IDENTITY)
		var center := aabb.position + aabb.size * 0.5
		var pivot := Node3D.new()
		pivot.name = "Pivot"
		# Generic pack faces +Z by default, rotate 180 deg Y so front faces -Z along the highway!
		pivot.rotation_degrees = Vector3.ZERO
		inst.position = Vector3(-center.x, -aabb.position.y, -center.z)
		pivot.add_child(inst)
		visual.add_child(pivot)

		# Add crisp glowing red LED taillight accents on the rear (+Z after 180 deg flip) so slow traffic is unmistakable!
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
