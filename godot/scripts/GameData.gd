extends Node

signal profile_changed
signal graphics_changed(quality: String)
signal controls_changed

const SAVE_PATH := "user://blackswan_save_v7.json"

const CRYPTO_CHAINS := {
	"bnb": {
		"id": "bnb",
		"name": "BNB Smart Chain (BEP-20)",
		"symbol": "BNB / USDT",
		"address": "0x900d261C2b95b61Af94f891E173fb47bf606Fd77"
	},
	"solana": {
		"id": "solana",
		"name": "Solana Network",
		"symbol": "SOL / USDC",
		"address": "8tqAbCjKCuWBvrJKb4Qqh2ob88LnX39dbyQoREPQYRVZ"
	},
	"tron": {
		"id": "tron",
		"name": "Tron Network (TRC-20)",
		"symbol": "TRX / USDT",
		"address": "TRidoPZyFPumC8gGweL2k6YN1C2zz2Ufan"
	},
	"ethereum": {
		"id": "ethereum",
		"name": "Ethereum Mainnet (ERC-20)",
		"symbol": "ETH / USDT",
		"address": "0x900d261C2b95b61Af94f891E173fb47bf606Fd77"
	}
}

const RANKS := [
	"Street Rookie",
	"Highway Striker",
	"Nitro Challenger",
	"Apex Hunter",
	"Turbo Outlaw",
	"Velocity Knight",
	"Hyper Vanguard",
	"Phantom Legend",
	"Overdrive Master",
	"Blackswan Emperor"
]

const PAINT_PALETTE := [
	{"name": "Silver & Orange", "primary": Color(0.78, 0.80, 0.84), "accent": Color(1.0, 0.38, 0.04)},
	{"name": "Midnight Carbon", "primary": Color(0.08, 0.22, 0.62), "accent": Color(0.15, 0.78, 1.0)},
	{"name": "Crimson Gold", "primary": Color(0.78, 0.06, 0.12), "accent": Color(1.0, 0.78, 0.15)},
	{"name": "Venom Lime", "primary": Color(0.24, 0.82, 0.12), "accent": Color(0.08, 0.10, 0.12)},
	{"name": "Stealth Matte", "primary": Color(0.11, 0.12, 0.15), "accent": Color(1.0, 0.20, 0.10)},
	{"name": "Royal Violet", "primary": Color(0.38, 0.10, 0.72), "accent": Color(0.95, 0.65, 1.0)},
	{"name": "Pearl White", "primary": Color(0.94, 0.95, 0.97), "accent": Color(0.05, 0.55, 0.95)},
	{"name": "Solar Gold", "primary": Color(0.92, 0.68, 0.08), "accent": Color(0.12, 0.12, 0.14)}
]

const CAR_CATALOG := [
	{
		"id": "diablo_v12", "name": "Diablo V12", "tier": "STARTER", "free": true, "price": 0,
		"default_color": 0,
		"base_torque": 62, "base_top_speed": 68, "base_avg_speed": 64, "base_booster": 66,
		"desc": "Flagship silver & orange twin-jet hypercar."
	},
	{
		"id": "apex_gtr", "name": "Apex GT-R", "tier": "STARTER", "free": true, "price": 0,
		"default_color": 1,
		"base_torque": 68, "base_top_speed": 64, "base_avg_speed": 67, "base_booster": 60,
		"desc": "High-grip midnight blue track interceptor."
	},
	{
		"id": "venom_hyper", "name": "Venom Hyper-S", "tier": "STARTER", "free": true, "price": 0,
		"default_color": 2,
		"base_torque": 60, "base_top_speed": 70, "base_avg_speed": 62, "base_booster": 68,
		"desc": "Crimson aerodynamic rocket with fierce boost."
	},
	{
		"id": "shadow_phantom", "name": "Shadow Phantom", "tier": "PRO", "free": false, "price": 45000,
		"default_color": 4,
		"base_torque": 74, "base_top_speed": 76, "base_avg_speed": 73, "base_booster": 72,
		"desc": "Armored stealth supercar built for police chases."
	},
	{
		"id": "solaris_gtx", "name": "Solaris GT-X", "tier": "ELITE", "free": false, "price": 180000,
		"default_color": 7,
		"base_torque": 78, "base_top_speed": 82, "base_avg_speed": 77, "base_booster": 80,
		"desc": "Solar gold turbine coupe with relentless acceleration."
	},
	{
		"id": "blackswan_apex", "name": "Blackswan Apex-One", "tier": "LEGEND", "free": false, "price": 650000,
		"default_color": 3,
		"base_torque": 84, "base_top_speed": 86, "base_avg_speed": 82, "base_booster": 85,
		"desc": "Ultimate Blackswan Team flagship prototype."
	}
]

const BIOMES := [
	{
		"name": "Coastal Ocean Overpass",
		"hdri": "res://assets/hdri/alpine_day.jpg",
		"sky_energy": 1.25,
		"sun_color": Color(1.0, 0.97, 0.90),
		"sun_energy": 1.85,
		"sun_pitch": -34.0,
		"sun_yaw": 38.0,
		"fog_color": Color(0.58, 0.78, 0.96),
		"fog_density": 0.00055,
		"ocean": true,
		"city": true,
		"terrain_tex": "grass",
		"night": false
	},
	{
		"name": "Sunset Canyon Highway",
		"hdri": "res://assets/hdri/sunset_highway.jpg",
		"sky_energy": 1.15,
		"sun_color": Color(1.0, 0.66, 0.36),
		"sun_energy": 1.75,
		"sun_pitch": -18.0,
		"sun_yaw": -45.0,
		"fog_color": Color(0.88, 0.56, 0.38),
		"fog_density": 0.00065,
		"ocean": false,
		"city": false,
		"terrain_tex": "sand",
		"night": false
	},
	{
		"name": "Neon Night Metropolis",
		"hdri": "res://assets/hdri/night_city.jpg",
		"sky_energy": 0.95,
		"sun_color": Color(0.55, 0.70, 1.0),
		"sun_energy": 0.95,
		"sun_pitch": -42.0,
		"sun_yaw": 25.0,
		"fog_color": Color(0.06, 0.10, 0.22),
		"fog_density": 0.0008,
		"ocean": true,
		"city": true,
		"terrain_tex": "grass",
		"night": true
	},
	{
		"name": "Alpine Mountain Pass",
		"hdri": "res://assets/hdri/alpine_day.jpg",
		"sky_energy": 1.2,
		"sun_color": Color(0.98, 0.99, 1.0),
		"sun_energy": 1.7,
		"sun_pitch": -45.0,
		"sun_yaw": -30.0,
		"fog_color": Color(0.68, 0.82, 0.95),
		"fog_density": 0.0006,
		"ocean": false,
		"city": false,
		"terrain_tex": "grass",
		"night": false
	},
	{
		"name": "Desert Dusk Expressway",
		"hdri": "res://assets/hdri/desert_dusk.jpg",
		"sky_energy": 1.1,
		"sun_color": Color(1.0, 0.75, 0.48),
		"sun_energy": 1.65,
		"sun_pitch": -22.0,
		"sun_yaw": 55.0,
		"fog_color": Color(0.78, 0.58, 0.42),
		"fog_density": 0.0007,
		"ocean": false,
		"city": true,
		"terrain_tex": "sand",
		"night": false
	}
]

const POLICE_CLASSES := [
	{"name": "Patrol Cruiser", "scale": 1.0, "hp": 60, "speed_mult": 1.02},
	{"name": "Highway Interceptor", "scale": 1.04, "hp": 75, "speed_mult": 1.06},
	{"name": "Turbo Enforcer", "scale": 1.06, "hp": 90, "speed_mult": 1.10},
	{"name": "SWAT Pursuit SUV", "scale": 1.16, "hp": 115, "speed_mult": 1.08},
	{"name": "Tactical Striker", "scale": 1.12, "hp": 130, "speed_mult": 1.13},
	{"name": "Armored Rammer", "scale": 1.22, "hp": 160, "speed_mult": 1.12},
	{"name": "Federal GT Pursuit", "scale": 1.08, "hp": 175, "speed_mult": 1.17},
	{"name": "Cyber Riot Unit", "scale": 1.18, "hp": 200, "speed_mult": 1.19},
	{"name": "Apex Black-Ops", "scale": 1.14, "hp": 230, "speed_mult": 1.22},
	{"name": "Omega Titan Police", "scale": 1.28, "hp": 280, "speed_mult": 1.25}
]

var weapons: Array = []

# Persistent user state
var email: String = ""
var signed_up: bool = false
var profile_id: String = "BSW-770100"
var money: float = 20000.0
var unlocked_level: int = 10 # Levels 1..10 open by default; Levels 11..100 unlock strictly by winning!
var highest_won_level: int = 0
var current_level: int = 1
var stars: int = 0
var wins: int = 0
var races: int = 0
var referrals: int = 0
var friends: Array = ["ApexRacer99", "KarachiDrift", "DubaiNitro"]
var selected_car_id: String = "diablo_v12"
var graphics_quality: String = "HIGH" # ULTRA / HIGH / BALANCED
var control_mode: String = "BIG_JOYSTICK" # BIG_JOYSTICK / PUBG_FLOATING / TOUCH_STEER
var steer_sensitivity: String = "HIGH" # NORMAL / HIGH / TURBO
var sound_enabled: bool = true
var car_states: Dictionary = {}
var multiplayer_mode: bool = false
var multiplayer_room: String = "GLOBAL-01"
var mp_players: Array = []

func _ready() -> void:
	_build_weapons_catalog()
	_init_default_cars()
	load_save()
	apply_graphics_quality(graphics_quality)

func _build_weapons_catalog() -> void:
	weapons = [
		# 7 MANDATORY SIGNATURE WEAPONS
		{"id": "rocket_launcher", "name": "Rocket Launcher", "unlock": 1, "cat": "offensive", "effect": "rocket", "color": Color(1.0, 0.23, 0.19), "cd": 1.3, "icon": "RKT"},
		{"id": "invisibility", "name": "Phantom Invisibility", "unlock": 2, "cat": "defensive", "effect": "invisible", "color": Color(0.65, 0.55, 0.98), "cd": 0.0, "icon": "GHOST"},
		{"id": "wings", "name": "Sky Wings", "unlock": 3, "cat": "mobility", "effect": "wings", "color": Color(0.22, 0.74, 0.97), "cd": 0.0, "icon": "WING"},
		{"id": "jump", "name": "Hyper Jump (2nd)", "unlock": 4, "cat": "mobility", "effect": "jump_second", "color": Color(0.98, 0.80, 0.08), "cd": 4.0, "icon": "JUMP"},
		{"id": "auto_align", "name": "Auto-Align Pilot", "unlock": 5, "cat": "mobility", "effect": "auto_align", "color": Color(0.16, 0.90, 0.55), "cd": 0.0, "icon": "AUTO"},
		{"id": "speed_drain", "name": "Speed Drain Pulse", "unlock": 6, "cat": "disrupt", "effect": "slow_mo", "color": Color(0.05, 0.82, 0.95), "cd": 2.5, "icon": "SLOW"},
		{"id": "net_trap", "name": "Energy Net Trap", "unlock": 7, "cat": "disrupt", "effect": "net_trap", "color": Color(0.95, 0.35, 0.85), "cd": 2.2, "icon": "NET"}
	]
	var extra_names := [
		["emp_pulse", "EMP Shockwave", "disrupt", "slow_mo", Color(0.2, 0.6, 1.0)],
		["twin_minigun", "Twin Minigun", "offensive", "rocket", Color(1.0, 0.6, 0.1)],
		["oil_slick", "Black Oil Slick", "disrupt", "net_trap", Color(0.35, 0.35, 0.4)],
		["plasma_shield", "Plasma Shield", "defensive", "invisible", Color(0.1, 0.9, 0.9)],
		["shock_mine", "Proximity Mine", "offensive", "rocket", Color(1.0, 0.3, 0.2)],
		["flame_thrower", "Dragon Flamethrower", "offensive", "rocket", Color(1.0, 0.42, 0.05)],
		["nitro_siphon", "Nitro Siphon", "mobility", "turbo", Color(0.1, 0.95, 0.4)],
		["railgun", "Hyper Railgun", "offensive", "rocket", Color(0.4, 0.85, 1.0)],
		["acid_mist", "Corrosive Mist", "disrupt", "slow_mo", Color(0.55, 0.95, 0.1)],
		["gravity_well", "Gravity Well", "disrupt", "net_trap", Color(0.55, 0.2, 0.95)],
		["sonic_boom", "Sonic Boom", "offensive", "slow_mo", Color(0.95, 0.85, 0.2)],
		["laser_beam", "Orbital Laser", "offensive", "rocket", Color(1.0, 0.1, 0.35)],
		["frost_nova", "Cryo Freeze Nova", "disrupt", "slow_mo", Color(0.5, 0.92, 1.0)],
		["magnet_pull", "Vortex Magnet", "mobility", "turbo", Color(0.85, 0.25, 0.9)],
		["turbo_surge", "Quantum Surge", "mobility", "turbo", Color(0.15, 0.95, 0.75)],
		["cluster_bomb", "Cluster Rockets", "offensive", "rocket", Color(1.0, 0.45, 0.15)],
		["phase_cloak", "Phase Cloak", "defensive", "invisible", Color(0.6, 0.4, 1.0)],
		["aero_glide", "Jet Glider Wings", "mobility", "wings", Color(0.2, 0.85, 1.0)],
		["warp_leap", "Warp Leap", "mobility", "jump_second", Color(1.0, 0.75, 0.1)],
		["ai_copilot", "AI Track Lock", "mobility", "auto_align", Color(0.2, 0.95, 0.45)],
		["tesla_coil", "Tesla Arc Coil", "offensive", "rocket", Color(0.3, 0.75, 1.0)],
		["titan_ram", "Titan Bumper", "defensive", "invisible", Color(0.85, 0.7, 0.3)],
		["smoke_screen", "Tactical Smoke", "disrupt", "slow_mo", Color(0.7, 0.72, 0.75)],
		["homing_swarm", "Micro Missile Swarm", "offensive", "rocket", Color(1.0, 0.28, 0.18)],
		["chrono_slow", "Chrono Field", "disrupt", "slow_mo", Color(0.2, 0.9, 0.85)],
		["web_cannon", "Cyber Web Cannon", "disrupt", "net_trap", Color(0.9, 0.3, 0.8)],
		["ion_cannon", "Ion Disruptor", "offensive", "rocket", Color(0.35, 0.55, 1.0)],
		["nano_repair", "Nano Auto-Repair", "defensive", "repair", Color(0.2, 1.0, 0.45)],
		["afterburn_x", "Afterburner Overclock", "mobility", "turbo", Color(1.0, 0.5, 0.05)],
		["spike_strip", "Titanium Spikes", "disrupt", "net_trap", Color(0.8, 0.82, 0.86)],
		["magma_mortar", "Magma Mortar", "offensive", "rocket", Color(1.0, 0.25, 0.05)],
		["stealth_field", "Stealth Mirage", "defensive", "invisible", Color(0.5, 0.6, 0.95)],
		["sky_boost", "Stratosphere Wings", "mobility", "wings", Color(0.3, 0.8, 1.0)],
		["slingshot", "Slingshot Catapult", "mobility", "jump_second", Color(0.98, 0.88, 0.15)],
		["gyro_lock", "Gyro Stabilizer", "mobility", "auto_align", Color(0.25, 0.9, 0.6)],
		["photon_lance", "Photon Lance", "offensive", "rocket", Color(0.95, 0.95, 0.3)],
		["flash_bang", "Solar Flash", "disrupt", "slow_mo", Color(1.0, 0.95, 0.7)],
		["grapple_net", "Grapple Snare", "disrupt", "net_trap", Color(0.85, 0.45, 0.95)],
		["vortex_cannon", "Vortex Cannon", "offensive", "rocket", Color(0.45, 0.25, 1.0)],
		["aegis_dome", "Aegis Barrier", "defensive", "invisible", Color(0.15, 0.85, 0.95)],
		["hyper_draft", "Hyper Slipstream", "mobility", "turbo", Color(0.1, 0.8, 1.0)],
		["hellfire_pod", "Hellfire Pod", "offensive", "rocket", Color(1.0, 0.2, 0.1)],
		["stasis_ray", "Stasis Ray", "disrupt", "slow_mo", Color(0.3, 0.95, 0.9)],
		["flux_cage", "Flux Energy Cage", "disrupt", "net_trap", Color(0.95, 0.25, 0.65)],
		["fusion_beam", "Fusion Beam", "offensive", "rocket", Color(1.0, 0.65, 0.15)],
		["omega_wings", "Omega Valkyrie Wings", "mobility", "wings", Color(0.4, 0.85, 1.0)],
		["quantum_jump", "Quantum Podium Jump", "mobility", "jump_second", Color(1.0, 0.82, 0.1)],
		["blackswan_nova", "Blackswan Nova", "offensive", "rocket", Color(1.0, 0.35, 0.05)]
	]
	var lvl := 8
	for e in extra_names:
		weapons.append({
			"id": e[0],
			"name": e[1],
			"unlock": lvl,
			"cat": e[2],
			"effect": e[3],
			"color": e[4],
			"cd": 1.6,
			"icon": e[1].substr(0, 4).to_upper()
		})
		lvl += 1

func _init_default_cars() -> void:
	car_states.clear()
	for c in CAR_CATALOG:
		car_states[c.id] = {
			"owned": c.free,
			"color_idx": c.default_color,
			"body_kit": 0,
			"upgrades": {"speed": 0, "engine": 0, "body": 0, "transmission": 0},
			"damage": 0.0
		}

func get_car_meta(car_id: String) -> Dictionary:
	for c in CAR_CATALOG:
		if c.id == car_id:
			return c
	return CAR_CATALOG[0]

func get_car_state(car_id: String) -> Dictionary:
	if not car_states.has(car_id):
		_init_default_cars()
	return car_states[car_id]

# HARD RULE: All 4 stats (torque, top_speed, avg_speed, booster) are NEVER 100% simultaneously!
func get_car_stats(car_id: String) -> Dictionary:
	var meta := get_car_meta(car_id)
	var st := get_car_state(car_id)
	var up: Dictionary = st.upgrades
	var spd_u: int = up.get("speed", 0)
	var eng_u: int = up.get("engine", 0)
	var bdy_u: int = up.get("body", 0)
	var trn_u: int = up.get("transmission", 0)

	# Realistic mechanical trade-offs prevent all 4 hitting 100 at once
	var torque: float = clampf(meta.base_torque + eng_u * 3.1 + trn_u * 1.4 - spd_u * 0.65, 25.0, 98.0)
	var top_speed: float = clampf(meta.base_top_speed + spd_u * 3.2 + eng_u * 1.1 - bdy_u * 0.55, 25.0, 99.0)
	var avg_speed: float = clampf(meta.base_avg_speed + trn_u * 2.8 + bdy_u * 1.5 - eng_u * 0.45, 25.0, 96.0)
	var booster: float = clampf(meta.base_booster + spd_u * 1.8 + eng_u * 1.9 + bdy_u * 0.8 - trn_u * 0.75, 25.0, 97.0)

	# Hard safety guarantee: never allow all 4 >= 95 simultaneously
	if torque >= 95.0 and top_speed >= 95.0 and avg_speed >= 95.0 and booster >= 95.0:
		avg_speed = 91.0

	var damage_penalty: float = 1.0 - (float(st.damage) * 0.0028)
	return {
		"torque": int(round(torque * damage_penalty)),
		"top_speed": int(round(top_speed * damage_penalty)),
		"avg_speed": int(round(avg_speed * damage_penalty)),
		"booster": int(round(booster * damage_penalty))
	}

func get_upgrade_total(car_id: String) -> int:
	var up: Dictionary = get_car_state(car_id).upgrades
	return int(up.get("speed", 0)) + int(up.get("engine", 0)) + int(up.get("body", 0)) + int(up.get("transmission", 0))

func get_required_upgrade_score(level: int) -> int:
	if level <= 1:
		return 0
	return mini(36, int((level - 1) * 1))

func is_car_upgraded_for_level(car_id: String, level: int) -> bool:
	return get_upgrade_total(car_id) >= get_required_upgrade_score(level)

func get_upgrade_cost(car_id: String, stat_key: String) -> float:
	var st := get_car_state(car_id)
	var cur_lvl: int = int(st.upgrades.get(stat_key, 0))
	var base := 800.0
	if unlocked_level > 10:
		base = 2400.0 * pow(1.22, float(mini(unlocked_level - 10, 30)))
	return round(base * pow(1.65, float(cur_lvl)))

func get_repair_cost(car_id: String) -> float:
	var dmg: float = float(get_car_state(car_id).damage)
	if dmg <= 0.1:
		return 0.0
	var mult := 1.0 + float(maxi(0, unlocked_level - 1)) * 0.35
	return round(dmg * 35.0 * mult)

func get_level_reward(level: int) -> float:
	# Starts at $500 on Level 1 and doubles each level (capped at 1e12 for display sanity)
	var exp_val := mini(level - 1, 30)
	return 500.0 * pow(2.0, float(exp_val))

func get_level_config(level: int) -> Dictionary:
	var lvl := clampi(level, 1, 100)
	var biome: Dictionary = BIOMES[0] if lvl == 1 else BIOMES[(lvl - 1) % BIOMES.size()]
	var has_police := lvl >= 11
	var police_tier := clampi(int((lvl - 11) / 10), 0, POLICE_CLASSES.size() - 1) if has_police else 0
	var has_heli := lvl >= 81
	# 3-4 minute pacing scaled smoothly
	var track_length := 9500.0 + float(lvl - 1) * 180.0
	return {
		"level": lvl,
		"biome": biome,
		"track_length": track_length,
		"curve_seed": float(lvl) * 1.63 + 0.45,
		"curve_amp": 72.0 + float((lvl * 3) % 7) * 8.5,
		"curve_style": (lvl - 1) % 6,
		"curve_style_name": ["Sweeping Coastal Bends", "Canyon S-Curves", "Chicane Gauntlet", "Double Hairpin Hwy", "Serpentine Ridge", "Grand Prix Apex"][(lvl - 1) % 6],
		"has_police": has_police,
		"police_tier": police_tier,
		"police_meta": POLICE_CLASSES[police_tier],
		"has_heli": has_heli,
		"reward": get_level_reward(lvl),
		"req_upgrades": get_required_upgrade_score(lvl),
		"hurdle_count": 14 + mini(32, int(lvl / 2))
	}

func get_weapons_for_level(level: int) -> Array:
	var pool: Array = []
	for w in weapons:
		if int(w.unlock) <= level or pool.size() < 7:
			pool.append(w)
	# Always guarantee at least 6 weapons including the 7 signature ones
	return pool

func get_rank_name() -> String:
	var idx := clampi(stars, 0, RANKS.size() - 1)
	return RANKS[idx]

func format_money(val: float) -> String:
	if val >= 1e9:
		return "$%.2fB" % (val / 1e9)
	if val >= 1e6:
		return "$%.2fM" % (val / 1e6)
	var n := int(round(val))
	var s := str(abs(n))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "," + out
	return ("-$" if n < 0 else "$") + out

func sign_up_gmail(user_email: String) -> void:
	email = user_email.strip_edges()
	if not signed_up:
		signed_up = true
		money += 20000.0
	save_game()
	emit_signal("profile_changed")

func add_referral() -> void:
	referrals += 1
	money += 2000.0
	save_game()
	emit_signal("profile_changed")

func credit_crypto_usd(usd_amount: float) -> float:
	# Exact rate: $2 = 4,000 virtual dollars => $1 = 2,000 virtual dollars
	var virtual_dollars := usd_amount * 2000.0
	money += virtual_dollars
	save_game()
	emit_signal("profile_changed")
	return virtual_dollars

func complete_level(level: int, position: int) -> float:
	races += 1
	var reward := 0.0
	if position == 1:
		wins += 1
		reward = get_level_reward(level)
		money += reward
		highest_won_level = maxi(highest_won_level, level)
		unlocked_level = clampi(maxi(10, highest_won_level + 1), 10, 100)
		stars = mini(10, int(unlocked_level / 10))
		if level == 100:
			stars = 10
	elif position <= 3:
		reward = round(get_level_reward(level) * 0.25)
		money += reward
	save_game()
	emit_signal("profile_changed")
	return reward

func apply_graphics_quality(quality: String) -> void:
	graphics_quality = quality
	Engine.max_fps = 60
	# Mobile GLES3 stability (PowerVR GE8320 / Mali-G52, 2-3GB RAM):
	# NEVER enable MSAA_2X or scaling_3d_scale != 1.0 (offscreen blit/MSAA FBOs crash budget mobile GPUs!).
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
	emit_signal("graphics_changed", quality)

func save_game() -> void:
	var data := {
		"email": email,
		"signed_up": signed_up,
		"profile_id": profile_id,
		"money": money,
		"unlocked_level": unlocked_level,
		"highest_won_level": highest_won_level,
		"current_level": current_level,
		"stars": stars,
		"wins": wins,
		"races": races,
		"referrals": referrals,
		"friends": friends,
		"selected_car_id": selected_car_id,
		"graphics_quality": graphics_quality,
		"control_mode": control_mode,
		"steer_sensitivity": steer_sensitivity,
		"sound_enabled": sound_enabled,
		"car_states": car_states
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	email = str(parsed.get("email", email))
	signed_up = bool(parsed.get("signed_up", signed_up))
	profile_id = str(parsed.get("profile_id", profile_id))
	money = float(parsed.get("money", money))
	highest_won_level = clampi(int(parsed.get("highest_won_level", 0)), 0, 100)
	unlocked_level = clampi(maxi(10, highest_won_level + 1), 10, 100)
	current_level = clampi(int(parsed.get("current_level", current_level)), 1, 100)
	stars = clampi(int(parsed.get("stars", stars)), 0, 10)
	wins = int(parsed.get("wins", wins))
	races = int(parsed.get("races", races))
	referrals = int(parsed.get("referrals", referrals))
	if parsed.has("friends") and typeof(parsed.friends) == TYPE_ARRAY:
		friends = parsed.friends
	selected_car_id = str(parsed.get("selected_car_id", selected_car_id))
	graphics_quality = str(parsed.get("graphics_quality", "HIGH"))
	# Auto-migrate legacy saved ULTRA -> HIGH on Android (prevents old saves from triggering heavy effects!)
	if (OS.has_feature("android") or OS.get_name() == "Android") and graphics_quality == "ULTRA":
		graphics_quality = "HIGH"
	control_mode = str(parsed.get("control_mode", control_mode))
	steer_sensitivity = str(parsed.get("steer_sensitivity", steer_sensitivity))
	sound_enabled = bool(parsed.get("sound_enabled", sound_enabled))
	if parsed.has("car_states") and typeof(parsed.car_states) == TYPE_DICTIONARY:
		for k in parsed.car_states.keys():
			if car_states.has(k):
				car_states[k] = parsed.car_states[k]

func get_steer_multiplier() -> float:
	match steer_sensitivity:
		"NORMAL": return 1.0
		"TURBO": return 1.90
		_: return 1.45 # HIGH default!

func set_control_mode(mode: String) -> void:
	control_mode = mode
	save_game()
	emit_signal("controls_changed")

func set_steer_sensitivity(sens: String) -> void:
	steer_sensitivity = sens
	save_game()
	emit_signal("controls_changed")

func is_level_unlocked(level: int) -> bool:
	return level <= unlocked_level

var last_crash_info: String = ""

func _init_crash_guard() -> void:
	if FileAccess.file_exists("user://last_session.txt"):
		var rf := FileAccess.open("user://last_session.txt", FileAccess.READ)
		if rf != null:
			var prev := rf.get_as_text().strip_edges()
			rf.close()
			if prev.begins_with("RUNNING|"):
				last_crash_info = prev
	log_session_breadcrumb("BOOT")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		var wf := FileAccess.open("user://last_session.txt", FileAccess.WRITE)
		if wf != null:
			wf.store_line("CLEAN_EXIT")
			wf.close()

func log_session_breadcrumb(event_name: String) -> void:
	var f := FileAccess.open("user://last_session.txt", FileAccess.WRITE)
	if f != null:
		var ram_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		var adapter := RenderingServer.get_video_adapter_name()
		var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
		f.store_line("RUNNING|%s|RAM=%.1fMB|VRAM=%.1fMB|GPU=%s" % [event_name, ram_mb, vram_mb, adapter])
		f.close()
