extends RefCounted
class_name CarBuilder

static var _supercar_scene: PackedScene = null

static func _get_supercar_scene() -> PackedScene:
	if _supercar_scene == null:
		_supercar_scene = load("res://assets/models/supercar.glb")
	return _supercar_scene

static func build_supercar(primary_color: Color, accent_color: Color, is_police: bool = false, scale_factor: float = 1.0, body_kit: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "PoliceCar" if is_police else "Supercar"

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_add_contact_shadow(visual)

	var scene := _get_supercar_scene()
	var model: Node3D = null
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

	# --- Progressive Damage: Hood Smoke & Blazing Fire CPUParticles3D ---
	var dmg_fire := CPUParticles3D.new()
	dmg_fire.name = "DamageFire"
	dmg_fire.position = Vector3(0, 0.92, -1.35)
	dmg_fire.emitting = false
	dmg_fire.amount = 28
	dmg_fire.lifetime = 0.65
	dmg_fire.direction = Vector3(0, 1, 0.35)
	dmg_fire.spread = 28.0
	dmg_fire.initial_velocity_min = 2.2
	dmg_fire.initial_velocity_max = 4.6
	dmg_fire.gravity = Vector3(0, 2.0, 0)
	var fire_sphere := SphereMesh.new()
	fire_sphere.radius = 0.24
	fire_sphere.height = 0.48
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.42, 0.05)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.38, 0.04)
	fmat.emission_energy_multiplier = 4.0
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_sphere.material = fmat
	dmg_fire.mesh = fire_sphere
	visual.add_child(dmg_fire)

	var dmg_smoke := CPUParticles3D.new()
	dmg_smoke.name = "DamageSmoke"
	dmg_smoke.position = Vector3(0, 1.05, -1.25)
	dmg_smoke.emitting = false
	dmg_smoke.amount = 18
	dmg_smoke.lifetime = 1.1
	dmg_smoke.direction = Vector3(0, 1, 0.5)
	dmg_smoke.spread = 32.0
	dmg_smoke.initial_velocity_min = 2.0
	dmg_smoke.initial_velocity_max = 3.5
	dmg_smoke.gravity = Vector3(0, 1.2, 0)
	var smoke_sphere := SphereMesh.new()
	smoke_sphere.radius = 0.32
	smoke_sphere.height = 0.64
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.16, 0.16, 0.18, 0.65)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_sphere.material = smat
	dmg_smoke.mesh = smoke_sphere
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
	_ensure_ai_cache()
	var root := Node3D.new()
	root.name = "PoliceCar" if is_police else "RivalCar"
	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.06, 0.07, 0.09) if is_police else primary_color
	body_mat.metallic = 0.84
	body_mat.roughness = 0.18
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 1.0

	_add_contact_shadow(visual)
	var body := MeshInstance3D.new()
	body.mesh = _ai_body_mesh
	body.material_override = body_mat
	body.position = Vector3(0, 0.0, 0)
	visual.add_child(body)


	var cabin := MeshInstance3D.new()
	cabin.mesh = _ai_cabin_mesh
	cabin.material_override = _ai_glass_mat
	cabin.position = Vector3(0, 0.88, 0.12)
	visual.add_child(cabin)

	var spoiler := MeshInstance3D.new()
	spoiler.mesh = _ai_spoiler_mesh
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(0.95, 0.96, 0.98) if is_police else accent_color
	sp_mat.metallic = 0.72; sp_mat.roughness = 0.22
	spoiler.material_override = sp_mat
	spoiler.position = Vector3(0, 0.86, 2.02)
	visual.add_child(spoiler)

	# 4 Wheels
	var w_positions := [
		["Wheel_FL", Vector3(-0.98, 0.36, -1.25)],
		["Wheel_FR", Vector3(0.98, 0.36, -1.25)],
		["Wheel_RL", Vector3(-0.98, 0.36, 1.38)],
		["Wheel_RR", Vector3(0.98, 0.36, 1.38)]
	]
	for wp in w_positions:
		var w := MeshInstance3D.new()
		w.name = wp[0]
		w.mesh = _ai_wheel_mesh
		w.material_override = _ai_wheel_mat
		w.rotation_degrees = Vector3(0, 0, 90)
		w.position = wp[1]
		visual.add_child(w)
		var rim := MeshInstance3D.new(); rim.mesh = _ai_rim_mesh; rim.material_override = _ai_rim_mat; rim.rotation_degrees = Vector3(0, 0, 90); rim.position = wp[1]
		visual.add_child(rim)

	# Glowing Taillights + Twin Exhaust Flames
	for sx in [-0.62, 0.62]:
		var tl := MeshInstance3D.new()
		tl.mesh = _ai_lamp_mesh
		tl.material_override = _ai_tail_mat
		tl.position = Vector3(sx, 0.56, 2.25)
		visual.add_child(tl)

		var fl := MeshInstance3D.new()
		fl.mesh = _ai_flame_mesh
		fl.material_override = _ai_flame_mat
		fl.rotation_degrees = Vector3(-90, 0, 0)
		fl.position = Vector3(sx * 0.75, 0.44, 2.85)
		visual.add_child(fl)

	if is_police:
		var lightbar := Node3D.new()
		lightbar.name = "PoliceLightbar"
		lightbar.position = Vector3(0, 1.32, 0.05)
		visual.add_child(lightbar)

		var rl := MeshInstance3D.new()
		rl.name = "RedLamp"
		rl.mesh = _ai_lamp_mesh
		rl.material_override = _ai_red_lamp_mat
		rl.position = Vector3(-0.32, 0, 0)
		lightbar.add_child(rl)

		var bl := MeshInstance3D.new()
		bl.name = "BlueLamp"
		bl.mesh = _ai_lamp_mesh
		bl.material_override = _ai_blue_lamp_mat
		bl.position = Vector3(0.32, 0, 0)
		lightbar.add_child(bl)
	else:
		# Net Cage placeholder for Net Trap weapon
		var net_cage := MeshInstance3D.new()
		net_cage.name = "NetCage"
		net_cage.visible = false
		var nm := BoxMesh.new(); nm.size = Vector3(2.4, 1.5, 4.8)
		net_cage.mesh = nm
		net_cage.material_override = _ai_net_mat
		net_cage.position = Vector3(0, 0.8, 0)
		visual.add_child(net_cage)

	root.scale = Vector3.ONE * scale_factor
	# Twin Metallic Exhaust Pipes with idle orange glow for Starting Grid & Race realism!
	var ex_mat := StandardMaterial3D.new(); ex_mat.albedo_color = Color(0.18, 0.20, 0.24); ex_mat.metallic = 0.92; ex_mat.roughness = 0.18
	var ex_glow := StandardMaterial3D.new(); ex_glow.albedo_color = Color(1.0, 0.48, 0.12); ex_glow.emission_enabled = true; ex_glow.emission = Color(1.0, 0.45, 0.08); ex_glow.emission_energy_multiplier = 2.6
	for sx in [-0.46, 0.46]:
		var ex := MeshInstance3D.new(); var em := CylinderMesh.new(); em.top_radius = 0.13; em.bottom_radius = 0.13; em.height = 0.36; em.radial_segments = 10
		ex.mesh = em; ex.material_override = ex_mat; ex.rotation_degrees = Vector3(90, 0, 0); ex.position = Vector3(sx, 0.34, 2.22)
		visual.add_child(ex)
		var eg := MeshInstance3D.new(); var egm := SphereMesh.new(); egm.radius = 0.10; egm.height = 0.20
		eg.mesh = egm; eg.material_override = ex_glow; eg.position = Vector3(sx, 0.34, 2.38)
		visual.add_child(eg)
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

static func build_civilian_traffic_car(body_color: Color, is_suv: bool = false) -> Node3D:
	if _civ_body_sedan == null:
		_civ_body_sedan = BoxMesh.new(); _civ_body_sedan.size = Vector3(1.92, 0.62, 4.35)
		_civ_cabin_sedan = BoxMesh.new(); _civ_cabin_sedan.size = Vector3(1.66, 0.54, 2.25)
		_civ_body_suv = BoxMesh.new(); _civ_body_suv.size = Vector3(2.04, 0.78, 4.65)
		_civ_cabin_suv = BoxMesh.new(); _civ_cabin_suv.size = Vector3(1.88, 0.68, 2.85)
		_civ_glass_mat = StandardMaterial3D.new(); _civ_glass_mat.albedo_color = Color(0.08, 0.12, 0.18); _civ_glass_mat.metallic = 0.75; _civ_glass_mat.roughness = 0.16
		_civ_tail_mesh = BoxMesh.new(); _civ_tail_mesh.size = Vector3(0.46, 0.18, 0.08)
		_civ_tail_mat = StandardMaterial3D.new(); _civ_tail_mat.albedo_color = Color(1.0, 0.14, 0.08); _civ_tail_mat.emission_enabled = true; _civ_tail_mat.emission = Color(1.0, 0.12, 0.06); _civ_tail_mat.emission_energy_multiplier = 3.2
	var root := Node3D.new()
	var visual := Node3D.new(); visual.name = "Visual"; root.add_child(visual)
	_add_contact_shadow(visual)
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = body_color; bmat.metallic = 0.48; bmat.roughness = 0.32
	var body := MeshInstance3D.new(); body.mesh = _civ_body_suv if is_suv else _civ_body_sedan; body.material_override = bmat
	body.position = Vector3(0, 0.64 if is_suv else 0.54, 0); visual.add_child(body)
	var cab := MeshInstance3D.new(); cab.mesh = _civ_cabin_suv if is_suv else _civ_cabin_sedan; cab.material_override = _civ_glass_mat
	cab.position = Vector3(0, 1.32 if is_suv else 1.08, 0.12); visual.add_child(cab)
	for sx in [-0.66, 0.66]:
		var tl := MeshInstance3D.new(); tl.mesh = _civ_tail_mesh; tl.material_override = _civ_tail_mat
		tl.position = Vector3(sx, 0.74 if is_suv else 0.64, 2.34 if is_suv else 2.20); visual.add_child(tl)
	return root
