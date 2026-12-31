extends Node

signal profile_changed
signal graphics_changed(quality: String)
signal controls_changed
signal audio_settings_changed

const LEGACY_SAVE_PATH := "user://blackswan_save_v7.json" # v9.4 and older single global save (migrated once per matching email)
const SESSION_PATH := "user://suhaila_session.json" # device-level session pointer + device preferences

# v9.5.0: strict per-email isolated accounts
var active_email: String = "" # normalized (lowercased, trimmed); "" when logged out
var is_logged_in: bool = false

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
	{"name": "Ferrari Rosso Corsa", "primary": Color(0.78, 0.03, 0.05), "accent": Color(1.0, 0.76, 0.12)},
	{"name": "Bugatti Racing Blue", "primary": Color(0.03, 0.22, 0.74), "accent": Color(0.15, 0.82, 1.0)},
	{"name": "McLaren Papaya Spark", "primary": Color(0.92, 0.32, 0.02), "accent": Color(0.12, 0.13, 0.16)},
	{"name": "Lambo Verde Mantis", "primary": Color(0.14, 0.66, 0.07), "accent": Color(0.08, 0.10, 0.12)},
	{"name": "Pagani Obsidian Carbon", "primary": Color(0.08, 0.09, 0.12), "accent": Color(1.0, 0.22, 0.10)},
	{"name": "Porsche GT Silver", "primary": Color(0.68, 0.72, 0.77), "accent": Color(1.0, 0.38, 0.05)},
	{"name": "Koenigsegg Pearl White", "primary": Color(0.90, 0.92, 0.96), "accent": Color(0.05, 0.52, 0.95)},
	{"name": "Aston Racing Green", "primary": Color(0.03, 0.26, 0.12), "accent": Color(0.96, 0.74, 0.14)},
	{"name": "Blackswan Royal Violet", "primary": Color(0.28, 0.06, 0.46), "accent": Color(0.95, 0.76, 0.20)}
]

const CAR_CATALOG := [
	{"id": "diablo_v12", "name": "Diablo V12", "tier": "STARTER", "free": true, "price": 0, "default_color": 0, "model": "ferrari", "spoiler": 0,
		"base_torque": 62, "base_top_speed": 68, "base_avg_speed": 64, "base_booster": 66, "desc": "Flagship silver & orange twin-jet hypercar."},
	{"id": "shadow_phantom", "name": "Shadow Phantom", "tier": "STARTER", "free": true, "price": 0, "default_color": 4, "model": "widebody", "spoiler": 1,
		"base_torque": 70, "base_top_speed": 66, "base_avg_speed": 68, "base_booster": 62, "desc": "Stealth matte coupe built for police chases."},
	{"id": "valkyrie_gtr", "name": "Valkyrie GT-R", "tier": "STARTER", "free": true, "price": 0, "default_color": 1, "model": "lemans_gt", "spoiler": 2,
		"base_torque": 68, "base_top_speed": 70, "base_avg_speed": 67, "base_booster": 64, "desc": "Midnight blue track interceptor with razor handling."},
	{"id": "apex_veneno", "name": "Apex Veneno", "tier": "PRO", "free": false, "price": 150000, "default_color": 3, "model": "pagani", "spoiler": 1,
		"base_torque": 66, "base_top_speed": 73, "base_avg_speed": 65, "base_booster": 70, "desc": "Venom lime aero-blade with wild boost."},
	{"id": "solaris_huracan", "name": "Solaris Huracan", "tier": "PRO", "free": false, "price": 220000, "default_color": 7, "model": "ferrari", "spoiler": 0,
		"base_torque": 72, "base_top_speed": 71, "base_avg_speed": 70, "base_booster": 68, "desc": "Solar gold V10 screamer with relentless pull."},
	{"id": "blackswan_hyperion", "name": "Blackswan Hyperion", "tier": "ELITE", "free": false, "price": 300000, "default_color": 5, "model": "koenigsegg", "spoiler": 2,
		"base_torque": 70, "base_top_speed": 76, "base_avg_speed": 69, "base_booster": 74, "desc": "Royal violet hypercar from the Blackswan works."},
	{"id": "cobra_venom_f5", "name": "Cobra Venom F5", "tier": "ELITE", "free": false, "price": 400000, "default_color": 2, "model": "lemans_gt", "spoiler": 2,
		"base_torque": 76, "base_top_speed": 78, "base_avg_speed": 72, "base_booster": 70, "desc": "Crimson top-speed monster with twin turbines."},
	{"id": "mirage_jesko", "name": "Mirage Jesko", "tier": "ELITE", "free": false, "price": 520000, "default_color": 6, "model": "koenigsegg", "spoiler": 0,
		"base_torque": 74, "base_top_speed": 80, "base_avg_speed": 75, "base_booster": 73, "desc": "Pearl white aero king of the long straights."},
	{"id": "obsidian_chiron", "name": "Obsidian Chiron", "tier": "ELITE", "free": false, "price": 650000, "default_color": 4, "model": "bugatti", "spoiler": 1,
		"base_torque": 82, "base_top_speed": 77, "base_avg_speed": 76, "base_booster": 72, "desc": "Quad-turbo torque titan in obsidian black."},
	{"id": "vortex_aventador", "name": "Vortex Aventador", "tier": "ELITE", "free": false, "price": 800000, "default_color": 0, "model": "pagani", "spoiler": 1,
		"base_torque": 78, "base_top_speed": 81, "base_avg_speed": 74, "base_booster": 78, "desc": "Sharp-edged V12 with howling jet thrust."},
	{"id": "titan_mclaren_p1", "name": "Titan McLaren P1", "tier": "LEGEND", "free": false, "price": 950000, "default_color": 1, "model": "ferrari", "spoiler": 0,
		"base_torque": 80, "base_top_speed": 82, "base_avg_speed": 80, "base_booster": 79, "desc": "Hybrid hypercar with instant electric torque."},
	{"id": "kestrel_pagani_zonda", "name": "Kestrel Pagani Zonda", "tier": "LEGEND", "free": false, "price": 1150000, "default_color": 5, "model": "pagani", "spoiler": 2,
		"base_torque": 83, "base_top_speed": 80, "base_avg_speed": 79, "base_booster": 77, "desc": "Hand-built V12 art with quad exhausts."},
	{"id": "eclipse_laferrari", "name": "Eclipse LaFerrari", "tier": "LEGEND", "free": false, "price": 1350000, "default_color": 2, "model": "ferrari", "spoiler": 0,
		"base_torque": 81, "base_top_speed": 84, "base_avg_speed": 81, "base_booster": 82, "desc": "Crimson hybrid legend with active aero."},
	{"id": "inferno_gt40", "name": "Inferno GT40", "tier": "LEGEND", "free": false, "price": 1600000, "default_color": 7, "model": "lemans_gt", "spoiler": 1,
		"base_torque": 86, "base_top_speed": 79, "base_avg_speed": 82, "base_booster": 76, "desc": "Le Mans endurance brute with brutal torque."},
	{"id": "tempest_rimac", "name": "Tempest Rimac", "tier": "LEGEND", "free": false, "price": 1850000, "default_color": 1, "model": "koenigsegg", "spoiler": 1,
		"base_torque": 88, "base_top_speed": 83, "base_avg_speed": 80, "base_booster": 85, "desc": "Electric hypercar with lightning launch."},
	{"id": "aether_koenigsegg", "name": "Aether Koenigsegg", "tier": "HYPER", "free": false, "price": 2100000, "default_color": 6, "model": "koenigsegg", "spoiler": 2,
		"base_torque": 84, "base_top_speed": 88, "base_avg_speed": 83, "base_booster": 84, "desc": "Megacar built to chase 400+ KM/H."},
	{"id": "falcon_porsche_gt2", "name": "Falcon Porsche GT2", "tier": "HYPER", "free": false, "price": 2400000, "default_color": 3, "model": "widebody", "spoiler": 2,
		"base_torque": 85, "base_top_speed": 86, "base_avg_speed": 86, "base_booster": 82, "desc": "Rear-engine widowmaker tuned for corners."},
	{"id": "nyx_aston_vulcan", "name": "Nyx Aston Vulcan", "tier": "HYPER", "free": false, "price": 2750000, "default_color": 4, "model": "pagani", "spoiler": 0,
		"base_torque": 87, "base_top_speed": 85, "base_avg_speed": 85, "base_booster": 86, "desc": "Track-only V12 with a giant swan-neck wing."},
	{"id": "suhaila_sovereign", "name": "Suhaila Sovereign", "tier": "HYPER", "free": false, "price": 3100000, "default_color": 7, "model": "ferrari", "spoiler": 1,
		"base_torque": 89, "base_top_speed": 88, "base_avg_speed": 86, "base_booster": 88, "desc": "Royal gold Suhaila flagship with quad jets."},
	{"id": "blackswan_omega_x", "name": "Blackswan Omega X", "tier": "MYTHIC", "free": false, "price": 3500000, "default_color": 5, "model": "bugatti", "spoiler": 2,
		"base_torque": 90, "base_top_speed": 90, "base_avg_speed": 88, "base_booster": 90, "desc": "Ultimate Blackswan prototype. Nothing faster."}
]

const BIOMES := [
	{
		"name": "Coastal Ocean Overpass",
		"hdri": "res://assets/hdri/coastal_day_2026.jpg",
		"sky_energy": 1.06,
		"sun_color": Color(1.0, 0.93, 0.80),
		"sun_energy": 1.72,
		"sun_pitch": -26.0,
		"sun_yaw": 42.0,
		"fog_color": Color(0.42, 0.62, 0.84),
		"fog_density": 0.00042,
		"ocean": true,
		"city": true,
		"terrain_tex": "grass",
		"night": false
	},
	{
		"name": "Sunset Canyon Highway",
		"hdri": "res://assets/hdri/sunset_canyon_2026.jpg",
		"sky_energy": 1.18,
		"sun_color": Color(1.0, 0.70, 0.42),
		"sun_energy": 1.78,
		"sun_pitch": -18.0,
		"sun_yaw": -45.0,
		"fog_color": Color(0.88, 0.58, 0.40),
		"fog_density": 0.00058,
		"ocean": false,
		"city": false,
		"terrain_tex": "sand",
		"night": false,
		"dusk": true,
		"streetlights": true
	},
	{
		"name": "Neon Night Metropolis",
		"hdri": "res://assets/hdri/night_metropolis_2026.jpg",
		"sky_energy": 1.12,
		"sun_color": Color(0.68, 0.80, 1.0),
		"sun_energy": 1.28,
		"sun_pitch": -42.0,
		"sun_yaw": 25.0,
		"fog_color": Color(0.10, 0.16, 0.32),
		"fog_density": 0.00058,
		"ocean": true,
		"city": true,
		"terrain_tex": "grass",
		"night": true,
		"dusk": false,
		"streetlights": true
	},
	{
		"name": "Alpine Mountain Pass",
		"hdri": "res://assets/hdri/coastal_day_2026.jpg",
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
		"hdri": "res://assets/hdri/desert_dusk_2026.jpg",
		"sky_energy": 1.15,
		"sun_color": Color(1.0, 0.76, 0.50),
		"sun_energy": 1.72,
		"sun_pitch": -22.0,
		"sun_yaw": 55.0,
		"fog_color": Color(0.78, 0.58, 0.42),
		"fog_density": 0.00060,
		"ocean": false,
		"city": true,
		"terrain_tex": "sand",
		"night": false,
		"dusk": true,
		"streetlights": true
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
var profile_id: String = ""
var email_id_map: Dictionary = {}
var reward_form_data: Dictionary = {}
var credited_tx_hashes: Dictionary = {}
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
var graphics_quality: String = "ULTRA" # ULTRA / HIGH / MEDIUM (auto-downgraded to HIGH on budget Android)
var control_mode: String = "BIG_JOYSTICK" # BIG_JOYSTICK / PUBG_FLOATING / TOUCH_STEER
var camera_mode: int = 0 # 0=REAR CHASE, 1=WIDE REAR, 2=ROOF / HOOD, 3=DASHBOARD
var steer_sensitivity: String = "HIGH" # NORMAL / HIGH / TURBO
var sound_enabled: bool = true
var music_enabled: bool = true
var mute_all: bool = false
var master_vol: float = 1.0
var music_vol: float = 0.85
var sfx_vol: float = 1.0
var car_states: Dictionary = {}
var multiplayer_mode: bool = false
var multiplayer_room: String = "GLOBAL-01"
var mp_players: Array = []

func _ready() -> void:
	_build_weapons_catalog()
	_init_default_cars()
	_load_session()
	# Auto-resume ONLY the account that is still signed in on this device.
	# Logged out / fresh install -> stay logged out (Home / Gmail Login screen). Never auto-load the legacy global save.
	if active_email != "" and FileAccess.file_exists(get_account_save_path(active_email)):
		_reset_account_memory()
		_load_account_from_path(get_account_save_path(active_email))
		email = active_email
		is_logged_in = true
		if profile_id == "" or profile_id == "BSW-770100":
			profile_id = generate_unique_game_id(email)
	else:
		active_email = ""
		is_logged_in = false
		_reset_account_memory()
	apply_graphics_quality(graphics_quality)

func _build_weapons_catalog() -> void:
	# v9.1.0: 55 GENUINELY DISTINCT WEAPONS (7 signature originals + 48 new), each with its own mechanic.
	weapons = [
		{"id": "rocket_launcher", "name": "Rocket Launcher", "unlock": 1, "cat": "offensive", "effect": "rocket", "mechanic": "rocket", "color": Color(1.00, 0.23, 0.19), "cd": 0.6, "icon": "RKT", "specialty": "Single heavy homing rocket blasts the target ahead"},
		{"id": "invisibility", "name": "Phantom Invisibility", "unlock": 2, "cat": "defensive", "effect": "invisible", "mechanic": "invisible", "color": Color(0.65, 0.55, 0.98), "cd": 0.6, "icon": "GHOST", "specialty": "Ghost mode: pass through traffic, rivals & hurdles"},
		{"id": "wings", "name": "Sky Wings", "unlock": 3, "cat": "mobility", "effect": "wings", "mechanic": "wings", "color": Color(0.22, 0.74, 0.97), "cd": 0.6, "icon": "WING", "specialty": "Fly above traffic and hurdles"},
		{"id": "jump", "name": "Hyper Jump (2nd)", "unlock": 4, "cat": "mobility", "effect": "jump_second", "mechanic": "jump_second", "color": Color(0.98, 0.80, 0.08), "cd": 0.6, "icon": "JUMP", "specialty": "Catapults you up to 2nd place"},
		{"id": "auto_align", "name": "Auto-Align Pilot", "unlock": 5, "cat": "mobility", "effect": "auto_align", "mechanic": "auto_align", "color": Color(0.16, 0.90, 0.55), "cd": 0.6, "icon": "AUTO", "specialty": "Autopilot steers perfectly around hurdles & traffic"},
		{"id": "speed_drain", "name": "Speed Drain Pulse", "unlock": 6, "cat": "disrupt", "effect": "slow_mo", "mechanic": "slow_mo", "color": Color(0.05, 0.82, 0.95), "cd": 0.6, "icon": "SLOW", "specialty": "Slow-Mo drains speed of all nearby rivals & police"},
		{"id": "net_trap", "name": "Energy Net Trap", "unlock": 7, "cat": "disrupt", "effect": "net_trap", "mechanic": "net_trap", "color": Color(0.95, 0.35, 0.85), "cd": 0.6, "icon": "NET", "specialty": "Nets the closest chaser behind you"},
		{"id": "twin_sidewinders", "name": "Twin Sidewinders", "unlock": 8, "cat": "offensive", "effect": "twin", "mechanic": "twin", "color": Color(1.00, 0.55, 0.12), "cd": 0.6, "icon": "TWIN", "specialty": "Fires 2 heat-seeking missiles from side rails"},
		{"id": "swarm_pod", "name": "Swarm Pod", "unlock": 9, "cat": "offensive", "effect": "swarm", "mechanic": "swarm", "color": Color(1.00, 0.32, 0.30), "cd": 0.6, "icon": "SWRM", "specialty": "4-missile micro-swarm salvo hits multiple targets"},
		{"id": "plasma_railgun", "name": "Plasma Railgun", "unlock": 10, "cat": "offensive", "effect": "railgun", "mechanic": "railgun", "color": Color(0.40, 0.85, 1.00), "cd": 0.6, "icon": "RAIL", "specialty": "Instant piercing beam through every car in your lane"},
		{"id": "laser_cutter", "name": "Laser Cutter", "unlock": 11, "cat": "offensive", "effect": "laser", "mechanic": "laser", "color": Color(1.00, 0.12, 0.35), "cd": 0.6, "icon": "LASR", "specialty": "Sweeping laser cuts all cars in a wide arc ahead"},
		{"id": "vulcan_gatling", "name": "Vulcan Gatling", "unlock": 12, "cat": "offensive", "effect": "gatling", "mechanic": "gatling", "color": Color(1.00, 0.72, 0.10), "cd": 0.6, "icon": "VULC", "specialty": "6-round rapid autocannon burst"},
		{"id": "rotary_cannon", "name": "Rotary Cannon", "unlock": 13, "cat": "offensive", "effect": "rotary", "mechanic": "rotary", "color": Color(0.85, 0.62, 0.30), "cd": 0.6, "icon": "ROTR", "specialty": "3 heavy explosive shells with big blast radius"},
		{"id": "cryo_cannon", "name": "Cryo Cannon", "unlock": 14, "cat": "disrupt", "effect": "cryo", "mechanic": "cryo", "color": Color(0.55, 0.90, 1.00), "cd": 0.6, "icon": "CRYO", "specialty": "Freezes the rival ahead solid"},
		{"id": "frost_nova", "name": "Frost Nova", "unlock": 15, "cat": "disrupt", "effect": "frost_nova", "mechanic": "frost_nova", "color": Color(0.70, 0.95, 1.00), "cd": 0.6, "icon": "FRST", "specialty": "Ice ring freezes every car around you"},
		{"id": "emp_disruptor", "name": "EMP Disruptor", "unlock": 16, "cat": "disrupt", "effect": "emp", "mechanic": "emp", "color": Color(0.25, 0.55, 1.00), "cd": 0.6, "icon": "EMP", "specialty": "EMP pulse kills boosters & stalls rivals in radius"},
		{"id": "tesla_chain", "name": "Tesla Chain", "unlock": 17, "cat": "offensive", "effect": "tesla", "mechanic": "tesla", "color": Color(0.35, 0.75, 1.00), "cd": 0.6, "icon": "TSLA", "specialty": "Lightning chains through up to 3 rivals"},
		{"id": "harpoon_grapple", "name": "Harpoon Grapple", "unlock": 18, "cat": "disrupt", "effect": "harpoon", "mechanic": "harpoon", "color": Color(0.80, 0.80, 0.85), "cd": 0.6, "icon": "HRPN", "specialty": "Harpoons the race leader and yanks it back"},
		{"id": "gravity_well", "name": "Gravity Well", "unlock": 19, "cat": "disrupt", "effect": "gravity", "mechanic": "gravity", "color": Color(0.55, 0.20, 0.95), "cd": 0.6, "icon": "GRAV", "specialty": "Drops a gravity well behind that drags chasers in"},
		{"id": "sonic_boom", "name": "Sonic Boom", "unlock": 20, "cat": "offensive", "effect": "sonic", "mechanic": "sonic", "color": Color(0.95, 0.85, 0.20), "cd": 0.6, "icon": "SONC", "specialty": "Blasts every nearby car sideways off your line"},
		{"id": "shockwave_ram", "name": "Shockwave Ram", "unlock": 21, "cat": "offensive", "effect": "shock_ram", "mechanic": "shock_ram", "color": Color(0.95, 0.60, 0.25), "cd": 0.6, "icon": "SHCK", "specialty": "Forward shockwave shoves cars ahead aside"},
		{"id": "thunder_clap", "name": "Thunder Clap", "unlock": 22, "cat": "disrupt", "effect": "thunder", "mechanic": "thunder", "color": Color(0.80, 0.80, 1.00), "cd": 0.6, "icon": "THDR", "specialty": "Thunder clap stuns all cars in a close radius"},
		{"id": "oil_slick", "name": "Oil Slick", "unlock": 23, "cat": "trap", "effect": "oil", "mechanic": "oil", "color": Color(0.20, 0.20, 0.24), "cd": 0.6, "icon": "OIL", "specialty": "Drops oil behind: chasers spin out"},
		{"id": "spike_strip", "name": "Spike Strip", "unlock": 24, "cat": "trap", "effect": "spikes", "mechanic": "spikes", "color": Color(0.80, 0.82, 0.86), "cd": 0.6, "icon": "SPKE", "specialty": "Drops spikes behind: chasers blow tires & crawl"},
		{"id": "landmine_cluster", "name": "Landmine Cluster", "unlock": 25, "cat": "trap", "effect": "mine", "mechanic": "mine", "color": Color(0.60, 0.45, 0.20), "cd": 0.6, "icon": "MINE", "specialty": "Drops 3 landmines behind that explode on chasers"},
		{"id": "glue_tar", "name": "Glue Tar", "unlock": 26, "cat": "trap", "effect": "glue", "mechanic": "glue", "color": Color(0.45, 0.30, 0.12), "cd": 0.6, "icon": "GLUE", "specialty": "Sticky tar locks chasing cars in place"},
		{"id": "smoke_screen", "name": "Smoke Screen", "unlock": 27, "cat": "trap", "effect": "smoke", "mechanic": "smoke", "color": Color(0.70, 0.72, 0.75), "cd": 0.6, "icon": "SMOK", "specialty": "Smoke cloud blinds chasers and makes them swerve"},
		{"id": "caltrop_barrage", "name": "Caltrop Barrage", "unlock": 28, "cat": "trap", "effect": "caltrop", "mechanic": "caltrop", "color": Color(0.60, 0.62, 0.50), "cd": 0.6, "icon": "CLTR", "specialty": "Scatters caltrops across all lanes behind"},
		{"id": "emp_mine", "name": "EMP Mine", "unlock": 29, "cat": "trap", "effect": "emp_mine", "mechanic": "emp_mine", "color": Color(0.20, 0.40, 0.90), "cd": 0.6, "icon": "EMPM", "specialty": "Rear EMP mine shuts down police & rivals"},
		{"id": "holo_decoy", "name": "Holo Decoy", "unlock": 30, "cat": "trap", "effect": "decoy", "mechanic": "decoy", "color": Color(0.30, 1.00, 0.85), "cd": 0.6, "icon": "HOLO", "specialty": "Hologram decoy lures police away from you"},
		{"id": "phase_blink", "name": "Phase Blink", "unlock": 31, "cat": "mobility", "effect": "blink", "mechanic": "blink", "color": Color(0.75, 0.40, 1.00), "cd": 0.6, "icon": "BLNK", "specialty": "Instant forward teleport dash"},
		{"id": "lowg_thruster", "name": "Low-G Thruster", "unlock": 32, "cat": "mobility", "effect": "lowg", "mechanic": "lowg", "color": Color(0.50, 1.00, 0.80), "cd": 0.6, "icon": "LOWG", "specialty": "Bouncy low-gravity hops over hurdles"},
		{"id": "nitro_surge", "name": "Nitro Surge", "unlock": 33, "cat": "mobility", "effect": "nitro", "mechanic": "nitro", "color": Color(0.10, 0.95, 0.40), "cd": 0.6, "icon": "NTRS", "specialty": "Instant +100% boost and full nitro refill"},
		{"id": "slipstream_magnet", "name": "Slipstream Magnet", "unlock": 34, "cat": "mobility", "effect": "slipstream", "mechanic": "slipstream", "color": Color(0.10, 0.80, 1.00), "cd": 0.6, "icon": "SLIP", "specialty": "Steals speed from the car ahead and pulls you up"},
		{"id": "time_freeze", "name": "Time Freeze", "unlock": 35, "cat": "disrupt", "effect": "time_freeze", "mechanic": "time_freeze", "color": Color(0.30, 0.95, 0.90), "cd": 0.6, "icon": "TIME", "specialty": "Briefly halts every nearby car in time"},
		{"id": "vortex_pull", "name": "Vortex Pull", "unlock": 36, "cat": "disrupt", "effect": "vortex", "mechanic": "vortex", "color": Color(0.45, 0.25, 1.00), "cd": 0.6, "icon": "VRTX", "specialty": "Swirling vortex spins rivals off their line"},
		{"id": "titanium_shield", "name": "Titanium Shield", "unlock": 37, "cat": "defensive", "effect": "shield", "mechanic": "shield", "color": Color(0.75, 0.78, 0.85), "cd": 0.6, "icon": "SHLD", "specialty": "Absorbs your next 3 hits"},
		{"id": "mirror_reflector", "name": "Mirror Reflector", "unlock": 38, "cat": "defensive", "effect": "mirror", "mechanic": "mirror", "color": Color(0.90, 0.92, 1.00), "cd": 0.6, "icon": "MIRR", "specialty": "Reflects bombs & rams back at attackers"},
		{"id": "nano_repair", "name": "Nano Auto-Repair", "unlock": 39, "cat": "defensive", "effect": "repair", "mechanic": "repair", "color": Color(0.20, 1.00, 0.45), "cd": 0.6, "icon": "NANO", "specialty": "Restores +35% car HP mid-race"},
		{"id": "cash_magnet", "name": "Cash Magnet", "unlock": 40, "cat": "utility", "effect": "cash", "mechanic": "cash", "color": Color(1.00, 0.84, 0.10), "cd": 0.6, "icon": "CASH", "specialty": "Magnet pulls in a bonus cash pickup"},
		{"id": "ghost_ram_armor", "name": "Ghost Ram Armor", "unlock": 41, "cat": "defensive", "effect": "ram", "mechanic": "ram", "color": Color(0.85, 0.70, 0.30), "cd": 0.6, "icon": "RAM", "specialty": "Knock rivals away on contact without damage"},
		{"id": "flame_jet", "name": "Flame Jet", "unlock": 42, "cat": "offensive", "effect": "flame", "mechanic": "flame", "color": Color(1.00, 0.42, 0.05), "cd": 0.6, "icon": "FLAM", "specialty": "Front flame jet burns close rivals ahead"},
		{"id": "acid_mortar", "name": "Acid Mortar", "unlock": 43, "cat": "disrupt", "effect": "acid", "mechanic": "acid", "color": Color(0.55, 0.95, 0.10), "cd": 0.6, "icon": "ACID", "specialty": "Acid corrodes rival speed over time"},
		{"id": "cluster_bomb", "name": "Cluster Bomb", "unlock": 44, "cat": "offensive", "effect": "cluster", "mechanic": "cluster", "color": Color(1.00, 0.45, 0.15), "cd": 0.6, "icon": "CLST", "specialty": "Bomb splits into 3 blasts across lanes"},
		{"id": "sawblade_disc", "name": "Sawblade Disc", "unlock": 45, "cat": "offensive", "effect": "saw", "mechanic": "saw", "color": Color(0.90, 0.90, 0.95), "cd": 0.6, "icon": "SAW", "specialty": "Sawblade ricochets between rivals"},
		{"id": "scatter_shotgun", "name": "Scatter Shotgun", "unlock": 46, "cat": "offensive", "effect": "shotgun", "mechanic": "shotgun", "color": Color(0.95, 0.50, 0.45), "cd": 0.6, "icon": "SHTG", "specialty": "Wide cone blast hits every car ahead"},
		{"id": "flashbang", "name": "Flashbang", "unlock": 47, "cat": "disrupt", "effect": "flash", "mechanic": "flash", "color": Color(1.00, 0.98, 0.75), "cd": 0.6, "icon": "FLSH", "specialty": "Blinds nearby AI so they swerve and slow"},
		{"id": "rear_flamer", "name": "Rear Flamer", "unlock": 48, "cat": "offensive", "effect": "rear_flame", "mechanic": "rear_flame", "color": Color(1.00, 0.30, 0.02), "cd": 0.6, "icon": "RFLM", "specialty": "Rear exhaust flames burn chasing police & rivals"},
		{"id": "magnet_repulsor", "name": "Magnet Repulsor", "unlock": 49, "cat": "defensive", "effect": "repulsor", "mechanic": "repulsor", "color": Color(0.95, 0.20, 0.60), "cd": 0.6, "icon": "RPUL", "specialty": "Magnetic field pushes all nearby cars away"},
		{"id": "nitro_siphon", "name": "Nitro Siphon", "unlock": 50, "cat": "utility", "effect": "siphon", "mechanic": "siphon", "color": Color(0.20, 0.90, 0.70), "cd": 0.6, "icon": "SIPH", "specialty": "Siphons nitro from rivals to refill your tank"},
		{"id": "overdrive_core", "name": "Overdrive Core", "unlock": 51, "cat": "mobility", "effect": "overdrive", "mechanic": "overdrive", "color": Color(1.00, 0.50, 0.05), "cd": 0.6, "icon": "OVRD", "specialty": "Long overdrive surge with lighter steering"},
		{"id": "seismic_slam", "name": "Seismic Slam", "unlock": 52, "cat": "offensive", "effect": "seismic", "mechanic": "seismic", "color": Color(0.65, 0.45, 0.25), "cd": 0.6, "icon": "SEIS", "specialty": "Ground slam launches cars ahead into the air"},
		{"id": "photon_lance", "name": "Photon Lance", "unlock": 53, "cat": "offensive", "effect": "photon", "mechanic": "photon", "color": Color(0.95, 0.95, 0.30), "cd": 0.6, "icon": "PHTN", "specialty": "Long-range photon lance snipes the farthest car ahead"},
		{"id": "stasis_bubble", "name": "Stasis Bubble", "unlock": 54, "cat": "defensive", "effect": "stasis", "mechanic": "stasis", "color": Color(0.40, 0.70, 0.95), "cd": 0.6, "icon": "STAS", "specialty": "Stasis bubble: immune to damage and hurdles"},
		{"id": "blackswan_nova", "name": "Blackswan Nova", "unlock": 55, "cat": "offensive", "effect": "nova", "mechanic": "nova", "color": Color(1.00, 0.35, 0.05), "cd": 0.6, "icon": "NOVA", "specialty": "Massive nova blast knocks out every car around"},
	]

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

func get_car_index(car_id: String) -> int:
	for i in range(CAR_CATALOG.size()):
		if CAR_CATALOG[i].id == car_id:
			return i
	return 0

func is_starter_car(car_id: String) -> bool:
	return get_car_index(car_id) <= 2

# v9.4.0 TIER GATING: Levels 1-10 allow starter cars (index 0). From Level 11, every 5 levels
# the minimum required supercar index rises by 1: L11-15 -> Car 4 (idx 3) ... L91-100 -> Car 20 (idx 19).
func get_required_car_index_for_level(level: int) -> int:
	if level <= 10:
		return 0
	return clampi(3 + int((level - 11) / 5), 3, CAR_CATALOG.size() - 1)

func is_car_under_tier_for_level(car_idx: int, level: int) -> bool:
	return car_idx < get_required_car_index_for_level(level)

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
	# v9.1.0 economy ($2,000 L1 / $10,000 per win): upgrades start at $1,200 and scale sensibly.
	var st := get_car_state(car_id)
	var cur_lvl: int = int(st.upgrades.get(stat_key, 0))
	var meta := get_car_meta(car_id)
	var tier_mult := 1.0 + float(CAR_CATALOG.find(meta)) * 0.04
	return round(1200.0 * tier_mult * pow(1.38, float(cur_lvl)) / 50.0) * 50.0

func get_repair_cost(car_id: String) -> float:
	# v9.1.0: full repair costs $1,500 (light damage) up to $3,500 (heavy damage).
	var dmg: float = float(get_car_state(car_id).damage)
	if dmg <= 0.1:
		return 0.0
	return round(1500.0 + clampf(dmg, 0.0, 100.0) * 20.0)

func get_level_reward(level: int) -> float:
	# v9.1.0 EXACT PRIZE: Level 1 win = $2,000; Levels 2-100 win = $10,000 flat (NO doubling!)
	return 2000.0 if level <= 1 else 10000.0

func get_police_bonus(level: int) -> float:
	# Police Chase escape bonus: flat +$5,000 on police levels (11-100) only.
	return 5000.0 if level >= 11 else 0.0

func get_total_win_prize(level: int) -> float:
	return get_level_reward(level) + get_police_bonus(level)

func get_prize_label(level: int) -> String:
	if level >= 11:
		return "Win: %s (+%s Police Bonus)" % [format_money(get_level_reward(level)), format_money(get_police_bonus(level))]
	return "Win: %s" % format_money(get_level_reward(level))

var last_prize_breakdown: Dictionary = {}

func is_car_owned(car_id: String) -> bool:
	return bool(get_car_state(car_id).get("owned", false))

func buy_car(car_id: String) -> bool:
	var meta := get_car_meta(car_id)
	var st := get_car_state(car_id)
	if bool(st.get("owned", false)):
		return true
	var price := float(meta.price)
	if money < price:
		return false
	money -= price
	st["owned"] = true
	st["purchased"] = true
	save_game()
	emit_signal("profile_changed")
	return true

func get_weapon_by_id(wid: String) -> Dictionary:
	for w in weapons:
		if str(w.id) == wid:
			return w
	return weapons[0]

const WORLD_TOUR_COUNTRIES := [
	# 0: UAE
	{"country": "UAE", "theme": "dubai", "terrain": "sand", "tracks": [
		{"city": "Dubai", "name": "Sheikh Zayed Expressway", "env": "highway_scenic", "ocean": false, "city_sky": true, "tod": "Early Morning"},
		{"city": "Abu Dhabi", "name": "Yas Marina Corniche", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Dubai", "name": "Palm Jumeirah Boulevard", "env": "residential", "ocean": true, "city_sky": true, "tod": "Sunset"}
	]},
	# 1: France
	{"country": "France", "theme": "france", "terrain": "grass", "tracks": [
		{"city": "Paris", "name": "Champs-Élysées Grand Boulevard", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Afternoon"},
		{"city": "Nice", "name": "Promenade des Anglais", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"},
		{"city": "Paris", "name": "Seine Midnight Circuit", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"}
	]},
	# 2: Switzerland
	{"country": "Switzerland", "theme": "switzerland", "terrain": "grass", "tracks": [
		{"city": "Zurich", "name": "Gotthard Alpine Pass", "env": "residential", "ocean": false, "city_sky": false, "tod": "Sunset"},
		{"city": "Geneva", "name": "Lake Geneva Chalet Road", "env": "residential", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Zermatt", "name": "Matterhorn Glacier Highway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Early Morning"}
	]},
	# 3: Japan (Pass 3 is placed at Level 98 for Shinjuku Neon Metropolis!)
	{"country": "Japan", "theme": "japan", "terrain": "grass", "tracks": [
		{"city": "Tokyo", "name": "Shibuya Midnight Highway", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Kyoto", "name": "Fushimi Sakura Avenue", "env": "residential", "ocean": false, "city_sky": false, "tod": "Early Morning"},
		{"city": "Tokyo", "name": "Shinjuku Neon Metropolis", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Night"}
	]},
	# 4: China
	{"country": "China", "theme": "china", "terrain": "grass", "tracks": [
		{"city": "Shanghai", "name": "Pudong Dragon Expressway", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Beijing", "name": "Forbidden Lantern Boulevard", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Hong Kong", "name": "Victoria Peak Harbour Road", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Afternoon"}
	]},
	# 5: Pakistan
	{"country": "Pakistan", "theme": "pakistan", "terrain": "grass", "tracks": [
		{"city": "Islamabad", "name": "Margalla Foothills Ring", "env": "residential", "ocean": false, "city_sky": true, "tod": "Early Morning"},
		{"city": "Karachi", "name": "Clifton Sea View Drive", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Lahore", "name": "Mall Road Heritage Circuit", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"}
	]},
	# 6: Italy
	{"country": "Italy", "theme": "italy", "terrain": "grass", "tracks": [
		{"city": "Rome", "name": "Amalfi Autostrada", "env": "residential", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Milan", "name": "Via Montenapoleone Sprint", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Early Morning"},
		{"city": "Florence", "name": "Tuscan Cypress Valley", "env": "residential", "ocean": false, "city_sky": false, "tod": "Sunset"}
	]},
	# 7: UK
	{"country": "UK", "theme": "uk", "terrain": "grass", "tracks": [
		{"city": "London", "name": "Thames Embankment Circuit", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Edinburgh", "name": "Royal Mile Stoneway", "env": "residential", "ocean": false, "city_sky": false, "tod": "Afternoon"},
		{"city": "London", "name": "Piccadilly Midnight Run", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Early Morning"}
	]},
	# 8: Egypt
	{"country": "Egypt", "theme": "egypt", "terrain": "sand", "tracks": [
		{"city": "Cairo", "name": "Giza Pyramids Desert Highway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Sunset"},
		{"city": "Alexandria", "name": "Mediterranean Corniche", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Early Morning"},
		{"city": "Luxor", "name": "Valley of Kings Sandway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Afternoon"}
	]},
	# 9: Singapore
	{"country": "Singapore", "theme": "singapore", "terrain": "grass", "tracks": [
		{"city": "Singapore", "name": "Marina Bay Harbor Grand Prix", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Night"},
		{"city": "Singapore", "name": "Orchard Road Neon Strip", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Afternoon"},
		{"city": "Singapore", "name": "Sentosa Coastal Causeway", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Early Morning"}
	]},
	# 10: USA
	{"country": "USA", "theme": "usa", "terrain": "grass", "tracks": [
		{"city": "New York", "name": "Manhattan Bridge Expressway", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Afternoon"},
		{"city": "Los Angeles", "name": "Sunset Strip Boulevard", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Miami", "name": "Ocean Drive Palm Circuit", "env": "residential", "ocean": true, "city_sky": true, "tod": "Night"}
	]},
	# 11: Saudi Arabia
	{"country": "Saudi Arabia", "theme": "saudi", "terrain": "sand", "tracks": [
		{"city": "Riyadh", "name": "Kingdom Tower Desert Way", "env": "highway_scenic", "ocean": false, "city_sky": true, "tod": "Early Morning"},
		{"city": "Jeddah", "name": "Red Sea Corniche GP", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Night"},
		{"city": "AlUla", "name": "Sandstone Canyon Run", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Sunset"}
	]},
	# 12: Turkey
	{"country": "Turkey", "theme": "turkey", "terrain": "grass", "tracks": [
		{"city": "Istanbul", "name": "Bosphorus Bridge Parkway", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Antalya", "name": "Turquoise Coast Boulevard", "env": "residential", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Istanbul", "name": "Sultanahmet Night Circuit", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"}
	]},
	# 13: South Korea
	{"country": "South Korea", "theme": "korea", "terrain": "grass", "tracks": [
		{"city": "Seoul", "name": "Gangnam Neon Expressway", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Busan", "name": "Haeundae Bay Parkway", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Early Morning"},
		{"city": "Seoul", "name": "Han River Skyline Sprint", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Afternoon"}
	]},
	# 14: Australia
	{"country": "Australia", "theme": "australia", "terrain": "grass", "tracks": [
		{"city": "Sydney", "name": "Harbour Bridge Coastal Run", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Early Morning"},
		{"city": "Melbourne", "name": "Albert Park Grand Circuit", "env": "residential", "ocean": false, "city_sky": true, "tod": "Afternoon"},
		{"city": "Gold Coast", "name": "Surfers Paradise Drive", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"}
	]},
	# 15: Brazil
	{"country": "Brazil", "theme": "brazil", "terrain": "grass", "tracks": [
		{"city": "Rio de Janeiro", "name": "Copacabana Coastal Avenue", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Afternoon"},
		{"city": "São Paulo", "name": "Paulista Avenue Sprint", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Rio de Janeiro", "name": "Tijuca Tropical Ridge", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"}
	]},
	# 16: Morocco
	{"country": "Morocco", "theme": "morocco", "terrain": "sand", "tracks": [
		{"city": "Marrakech", "name": "Medina Palms Desert Road", "env": "residential", "ocean": false, "city_sky": false, "tod": "Sunset"},
		{"city": "Casablanca", "name": "Atlantic Corniche Sprint", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Early Morning"},
		{"city": "Agadir", "name": "Sahara Foothills Highway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Afternoon"}
	]},
	# 17: Germany
	{"country": "Germany", "theme": "germany", "terrain": "grass", "tracks": [
		{"city": "Munich", "name": "Bavarian Autobahn A9", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Early Morning"},
		{"city": "Berlin", "name": "Kurfürstendamm Boulevard", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Sunset"},
		{"city": "Stuttgart", "name": "Black Forest Alpine Pass", "env": "residential", "ocean": false, "city_sky": false, "tod": "Sunset"}
	]},
	# 18: Spain
	{"country": "Spain", "theme": "spain", "terrain": "grass", "tracks": [
		{"city": "Barcelona", "name": "Las Ramblas Coastal Circuit", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Afternoon"},
		{"city": "Madrid", "name": "Gran Vía Midnight Strip", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Seville", "name": "Andalusian Villa Parkway", "env": "residential", "ocean": false, "city_sky": false, "tod": "Early Morning"}
	]},
	# 19: Monaco
	{"country": "Monaco", "theme": "monaco", "terrain": "grass", "tracks": [
		{"city": "Monte Carlo", "name": "Casino Square Grand Prix", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Night"},
		{"city": "Monte Carlo", "name": "Harbor Chicane Promenade", "env": "residential", "ocean": true, "city_sky": true, "tod": "Afternoon"},
		{"city": "Monte Carlo", "name": "Riviera Sunset Circuit", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Sunset"}
	]},
	# 20: Canada
	{"country": "Canada", "theme": "usa", "terrain": "grass", "tracks": [
		{"city": "Toronto", "name": "CN Skyline Lakeshore Way", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Early Morning"},
		{"city": "Vancouver", "name": "Sea-to-Sky Alpine Drive", "env": "residential", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Montreal", "name": "Old Port Grand Circuit", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"}
	]},
	# 21: Thailand
	{"country": "Thailand", "theme": "china", "terrain": "grass", "tracks": [
		{"city": "Bangkok", "name": "Sukhumvit Neon Market Strip", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Phuket", "name": "Andaman Palm Coastal Road", "env": "residential", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Bangkok", "name": "Chao Phraya Lantern Hwy", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Sunset"}
	]},
	# 22: Malaysia
	{"country": "Malaysia", "theme": "singapore", "terrain": "grass", "tracks": [
		{"city": "Kuala Lumpur", "name": "Twin Towers City Expressway", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Sunset"},
		{"city": "Penang", "name": "Georgetown Heritage Drive", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"},
		{"city": "Kuala Lumpur", "name": "Bukit Bintang Night Run", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"}
	]},
	# 23: Netherlands
	{"country": "Netherlands", "theme": "france", "terrain": "grass", "tracks": [
		{"city": "Amsterdam", "name": "Canal Ring Townhouse Way", "env": "residential", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Rotterdam", "name": "Erasmus Bridge Expressway", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Night"},
		{"city": "Amsterdam", "name": "Tulip Boulevard Dawn Run", "env": "residential", "ocean": false, "city_sky": false, "tod": "Early Morning"}
	]},
	# 24: Greece
	{"country": "Greece", "theme": "italy", "terrain": "grass", "tracks": [
		{"city": "Athens", "name": "Acropolis Coastal Highway", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"},
		{"city": "Santorini", "name": "Aegean Cliffside Villas", "env": "residential", "ocean": true, "city_sky": false, "tod": "Sunset"},
		{"city": "Athens", "name": "Plaka Boutique Avenue", "env": "city_shops", "ocean": false, "city_sky": false, "tod": "Afternoon"}
	]},
	# 25: Austria
	{"country": "Austria", "theme": "switzerland", "terrain": "grass", "tracks": [
		{"city": "Vienna", "name": "Ringstrasse Imperial Ave", "env": "city_shops", "ocean": false, "city_sky": false, "tod": "Sunset"},
		{"city": "Innsbruck", "name": "Tyrol Alpine Chalet Pass", "env": "residential", "ocean": false, "city_sky": false, "tod": "Early Morning"},
		{"city": "Salzburg", "name": "Mozart Valley Expressway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Early Morning"}
	]},
	# 26: Norway
	{"country": "Norway", "theme": "switzerland", "terrain": "grass", "tracks": [
		{"city": "Oslo", "name": "Fjord Ridge Coastal Pass", "env": "highway_scenic", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Bergen", "name": "Bryggen Timber Street", "env": "residential", "ocean": true, "city_sky": false, "tod": "Sunset"},
		{"city": "Tromsø", "name": "Arctic Midnight Highway", "env": "highway_scenic", "ocean": true, "city_sky": false, "tod": "Early Morning"}
	]},
	# 27: Mexico
	{"country": "Mexico", "theme": "spain", "terrain": "sand", "tracks": [
		{"city": "Mexico City", "name": "Reforma Grand Boulevard", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"},
		{"city": "Cancún", "name": "Caribbean Palm Strip", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"},
		{"city": "Guadalajara", "name": "Jalisco Sunset Expressway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Sunset"}
	]},
	# 28: South Africa
	{"country": "South Africa", "theme": "australia", "terrain": "grass", "tracks": [
		{"city": "Cape Town", "name": "Table Mountain Coastal Way", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Early Morning"},
		{"city": "Johannesburg", "name": "Sandton Skyline Boulevard", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Afternoon"}
	]},
	# 29: Qatar
	{"country": "Qatar", "theme": "dubai", "terrain": "sand", "tracks": [
		{"city": "Doha", "name": "Lusail Pearl Expressway", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Sunset"},
		{"city": "Doha", "name": "West Bay Desert Corniche", "env": "highway_scenic", "ocean": true, "city_sky": true, "tod": "Night"}
	]},
	# 30: Portugal
	{"country": "Portugal", "theme": "spain", "terrain": "grass", "tracks": [
		{"city": "Lisbon", "name": "Avenida da Liberdade", "env": "city_shops", "ocean": true, "city_sky": false, "tod": "Afternoon"},
		{"city": "Porto", "name": "Douro River Villa Road", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"}
	]},
	# 31: Sweden
	{"country": "Sweden", "theme": "germany", "terrain": "grass", "tracks": [
		{"city": "Stockholm", "name": "Gamla Stan Waterfront", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"},
		{"city": "Gothenburg", "name": "Nordic Pine Expressway", "env": "highway_scenic", "ocean": true, "city_sky": false, "tod": "Sunset"}
	]},
	# 32: Indonesia
	{"country": "Indonesia", "theme": "singapore", "terrain": "grass", "tracks": [
		{"city": "Bali", "name": "Uluwatu Tropical Cliff Road", "env": "residential", "ocean": true, "city_sky": false, "tod": "Sunset"},
		{"city": "Jakarta", "name": "Sudirman Neon Avenue", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Night"}
	]},
	# 33: India
	{"country": "India", "theme": "pakistan", "terrain": "grass", "tracks": [
		{"city": "Mumbai", "name": "Marine Drive Queen's Necklace", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Night"},
		{"city": "Jaipur", "name": "Pink City Heritage Parkway", "env": "residential", "ocean": false, "city_sky": false, "tod": "Early Morning"}
	]},
	# 34: Argentina
	{"country": "Argentina", "theme": "brazil", "terrain": "grass", "tracks": [
		{"city": "Buenos Aires", "name": "Avenida 9 de Julio Sprint", "env": "city_shops", "ocean": false, "city_sky": true, "tod": "Afternoon"},
		{"city": "Mendoza", "name": "Andes Foothills Highway", "env": "highway_scenic", "ocean": false, "city_sky": false, "tod": "Sunset"}
	]},
	# 35: New Zealand
	{"country": "New Zealand", "theme": "switzerland", "terrain": "grass", "tracks": [
		{"city": "Queenstown", "name": "Southern Alps Lakeside Pass", "env": "residential", "ocean": true, "city_sky": false, "tod": "Early Morning"},
		{"city": "Auckland", "name": "Sky Tower Harbour Circuit", "env": "city_shops", "ocean": true, "city_sky": true, "tod": "Afternoon"}
	]}
]

func _get_world_tour_entry(lvl: int) -> Dictionary:
	var n := WORLD_TOUR_COUNTRIES.size() # 36 distinct countries
	var c_idx := 0
	var pass_idx := 0
	if lvl <= n:
		c_idx = lvl - 1
		pass_idx = 0
	elif lvl <= n * 2:
		c_idx = lvl - 1 - n
		pass_idx = 1
	else:
		pass_idx = 2
		# Levels 73..100 (28 levels): place Japan (idx 3) at Level 98 (Shinjuku Neon Metropolis),
		# shifting indices 4..25 left by 1 so EVERY country maintains gap >= 35 levels and count <= 3!
		var off := lvl - 1 - n * 2 # 0..27
		if off <= 2:
			c_idx = off
		elif off < 25:
			c_idx = off + 1 # 4..25 -> levels 76..97
		elif off == 25:
			c_idx = 3 # Japan -> Level 98
		else:
			c_idx = off # 26..27 -> levels 99..100
	var c_data: Dictionary = WORLD_TOUR_COUNTRIES[c_idx]
	var tracks: Array = c_data.tracks
	var tr: Dictionary = tracks[mini(pass_idx, tracks.size() - 1)]
	var city_name: String = str(tr.city)
	var country_name: String = str(c_data.country)
	var location: String = city_name if city_name == country_name else ("%s, %s" % [city_name, country_name])
	var tod: String = str(tr.tod)
	var region_theme: String = str(c_data.theme)
	var terrain_tex: String = str(c_data.terrain)
	var road_env: String = str(tr.env)
	var ocean_flag: bool = bool(tr.ocean)
	var city_flag: bool = bool(tr.city_sky)

	# Build authentic 4-time-of-day lighting profile
	var hdri := "res://assets/hdri/coastal_day_2026.jpg"
	var sky_energy := 1.18
	var sun_color := Color(1.0, 0.96, 0.90)
	var sun_energy := 1.76
	var sun_pitch := -48.0
	var sun_yaw := 32.0
	var fog_color := Color(0.56, 0.76, 0.94)
	var fog_density := 0.00042
	var is_night := false
	var is_dusk := false
	var is_morning := false
	var streetlights := false

	match tod:
		"Early Morning":
			is_morning = true
			hdri = "res://assets/hdri/coastal_day_2026.jpg"
			sky_energy = 1.08
			sun_color = Color(1.0, 0.87, 0.70)
			sun_energy = 1.66
			sun_pitch = -14.0
			sun_yaw = 52.0
			fog_color = Color(0.86, 0.78, 0.70) if terrain_tex == "sand" else Color(0.76, 0.80, 0.86)
			fog_density = 0.00052
		"Afternoon":
			hdri = "res://assets/hdri/alpine_day.jpg" if region_theme == "switzerland" else "res://assets/hdri/coastal_day_2026.jpg"
			sky_energy = 1.24
			sun_color = Color(1.0, 0.98, 0.94)
			sun_energy = 1.82
			sun_pitch = -55.0
			sun_yaw = 28.0
			fog_color = Color(0.78, 0.74, 0.64) if terrain_tex == "sand" else Color(0.54, 0.75, 0.94)
			fog_density = 0.00038
		"Sunset":
			is_dusk = true
			streetlights = true
			hdri = "res://assets/hdri/desert_dusk_2026.jpg" if terrain_tex == "sand" else "res://assets/hdri/sunset_canyon_2026.jpg"
			sky_energy = 1.18
			sun_color = Color(1.0, 0.66, 0.36)
			sun_energy = 1.78
			sun_pitch = -9.0
			sun_yaw = -48.0
			fog_color = Color(0.86, 0.56, 0.38)
			fog_density = 0.00056
		"Night":
			is_night = true
			streetlights = true
			hdri = "res://assets/hdri/night_metropolis_2026.jpg"
			sky_energy = 1.14
			sun_color = Color(0.68, 0.80, 1.0)
			sun_energy = 1.30
			sun_pitch = -40.0
			sun_yaw = 25.0
			fog_color = Color(0.09, 0.14, 0.28)
			fog_density = 0.00056

	var biome := {
		"name": str(tr.name),
		"track_name": str(tr.name),
		"city_name": city_name,
		"country": country_name,
		"location": location,
		"time_of_day": tod,
		"region_theme": region_theme,
		"road_env": road_env,
		"hdri": hdri,
		"sky_energy": sky_energy,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"sun_pitch": sun_pitch,
		"sun_yaw": sun_yaw,
		"fog_color": fog_color,
		"fog_density": fog_density,
		"ocean": ocean_flag,
		"city": city_flag,
		"terrain_tex": terrain_tex,
		"night": is_night,
		"dusk": is_dusk,
		"is_morning": is_morning,
		"streetlights": streetlights
	}
	return biome

func get_level_config(level: int) -> Dictionary:
	var lvl := clampi(level, 1, 100)
	var biome: Dictionary = _get_world_tour_entry(lvl)
	var has_police := lvl >= 11
	var police_tier := clampi(int((lvl - 11) / 10), 0, POLICE_CLASSES.size() - 1) if has_police else 0
	var has_heli := lvl >= 81
	# 3-4 minute pacing scaled smoothly
	var track_length := 9500.0 + float(lvl - 1) * 180.0
	return {
		"level": lvl,
		"biome": biome,
		"track_name": str(biome.track_name),
		"city": str(biome.city_name),
		"country": str(biome.country),
		"location": str(biome.location),
		"time_of_day": str(biome.time_of_day),
		"region_theme": str(biome.region_theme),
		"road_env": str(biome.road_env),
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
		"hurdle_count": (14 + mini(32, int(lvl / 2))) + (18 if lvl >= 95 else 0)
	}

func get_weapons_for_level(level: int) -> Array:
	return get_race_weapon_pool(level)

# v9.1.0: every race gets a level-specific rotating pool of 14 distinct weapons:
# the level's brand-new SPOTLIGHT weapon + 3 signature favorites + 10 rotating arsenal weapons.
func get_race_weapon_pool(level: int) -> Array:
	var lvl := clampi(level, 1, 100)
	var pool: Array = []
	var ids: Dictionary = {}
	var extras_n := weapons.size() - 7
	var spotlight: Dictionary = weapons[7 + ((lvl - 1) % extras_n)]
	pool.append(spotlight)
	ids[spotlight.id] = true
	# Signature favorites: Rocket Launcher always + 2 rotating originals
	var sig_order := [0, 1 + ((lvl - 1) % 6), 1 + ((lvl + 2) % 6)]
	for si in sig_order:
		var sw: Dictionary = weapons[si]
		if not ids.has(sw.id):
			pool.append(sw)
			ids[sw.id] = true
	# Rotating arsenal: stride through the full 55 so consecutive levels feel fresh
	var stride := 7
	var cursor := (lvl * 11) % weapons.size()
	var guard := 0
	while pool.size() < 14 and guard < 500:
		guard += 1
		var w: Dictionary = weapons[cursor % weapons.size()]
		cursor += stride
		if not ids.has(w.id):
			pool.append(w)
			ids[w.id] = true
	cursor = 0
	while pool.size() < 14:
		var w2: Dictionary = weapons[cursor]
		cursor += 1
		if not ids.has(w2.id):
			pool.append(w2)
			ids[w2.id] = true
	return pool

func get_spotlight_weapon(level: int) -> Dictionary:
	return weapons[7 + ((clampi(level, 1, 100) - 1) % (weapons.size() - 7))]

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

func generate_unique_game_id(user_email: String) -> String:
	var norm := user_email.strip_edges().to_lower()
	if norm == "":
		var guest_seed := "GUEST_%d_%d" % [Time.get_unix_time_from_system(), randi()]
		var ctx_g := HashingContext.new()
		ctx_g.start(HashingContext.HASH_SHA256)
		ctx_g.update(guest_seed.to_utf8_buffer())
		return "BSW-G" + ctx_g.finish().hex_encode().substr(0, 7).to_upper()
	if email_id_map.has(norm):
		return str(email_id_map[norm])
	var salt := 0
	var gid := ""
	while true:
		var payload := "SUHAILA_BSW_V92:" + norm + ("" if salt == 0 else (":" + str(salt)))
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(payload.to_utf8_buffer())
		gid = "BSW-" + ctx.finish().hex_encode().substr(0, 8).to_upper()
		var collision := false
		for k in email_id_map.keys():
			if str(email_id_map[k]) == gid and str(k) != norm:
				collision = true
				break
		if not collision:
			break
		salt += 1
	email_id_map[norm] = gid
	return gid

func sign_up_gmail(user_email: String) -> void:
	# v9.5.0: kept for compatibility — routes into the isolated per-email login.
	login_with_email(user_email)

func add_referral() -> void:
	referrals += 1
	money += 2000.0
	save_game()
	emit_signal("profile_changed")

func is_tx_credited(tx_hash: String) -> bool:
	var key := tx_hash.strip_edges().to_lower()
	if key == "":
		return false
	return credited_tx_hashes.has(key)

func credit_verified_deposit(chain: String, tx_hash: String, usd_amount: float) -> float:
	# Real on-chain verified deposit only! Minimum $0.50 USD, replay-protected by tx_hash.
	# Exact rate: $2 USD = 4,000 Virtual Dollars ($1 = 2,000 Virtual Dollars, proportional).
	var key := tx_hash.strip_edges().to_lower()
	if key == "" or usd_amount < 0.50:
		return 0.0
	if credited_tx_hashes.has(key):
		return 0.0
	var virtual_dollars := float(int(round(usd_amount * 2000.0)))
	money += virtual_dollars
	credited_tx_hashes[key] = {
		"chain": chain,
		"usd": snappedf(usd_amount, 0.01),
		"virtual_cash": virtual_dollars,
		"ts": int(Time.get_unix_time_from_system())
	}
	save_game()
	emit_signal("profile_changed")
	return virtual_dollars

func mark_tx_claimed(chain: String, tx_hash: String, note: String = "") -> void:
	# Record a tx hash as already settled WITHOUT adding cash (used when the same native deposit
	# was already credited through another detection path), so it can never be credited later.
	var key := tx_hash.strip_edges().to_lower()
	if key == "" or credited_tx_hashes.has(key):
		return
	credited_tx_hashes[key] = {
		"chain": chain,
		"usd": 0.0,
		"virtual_cash": 0.0,
		"note": note,
		"ts": int(Time.get_unix_time_from_system())
	}
	save_game()

func complete_level(level: int, position: int) -> float:
	races += 1
	var reward := 0.0
	if position == 1:
		wins += 1
		reward = get_total_win_prize(level)
		money += reward
		highest_won_level = maxi(highest_won_level, level)
		unlocked_level = clampi(maxi(10, highest_won_level + 1), 10, 100)
		stars = mini(10, int(unlocked_level / 10))
		if level == 100:
			stars = 10
	elif position <= 3:
		reward = round(get_level_reward(level) * 0.25)
		money += reward
	last_prize_breakdown = {
		"level": level, "position": position,
		"base": get_level_reward(level) if position == 1 else reward,
		"police_bonus": get_police_bonus(level) if position == 1 else 0.0,
		"total": reward
	}
	save_game()
	emit_signal("profile_changed")
	return reward

func apply_graphics_quality(quality: String) -> void:
	var uq := quality.to_upper()
	if not (uq in ["LOW", "MEDIUM", "HIGH", "ULTRA"]):
		uq = get_default_graphics_quality()
	graphics_quality = uq
	Engine.max_fps = 60
	# Mobile GLES3 stability (PowerVR GE8320 / Mali-G52, 2-3GB RAM):
	# NEVER enable MSAA_2X or scaling_3d_scale != 1.0 (offscreen blit/MSAA FBOs crash budget mobile GPUs!).
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
	_save_session()
	emit_signal("graphics_changed", graphics_quality)

func _normalize_email(raw_email: String) -> String:
	return raw_email.strip_edges().to_lower()

func get_account_save_path(norm_email: String) -> String:
	return "user://suhaila_acct_" + norm_email.sha256_text().substr(0, 16) + ".json"

var _budget_android_cached: int = -1 # -1=unset, 0=modern/desktop, 1=budget Android

func _is_android() -> bool:
	return OS.has_feature("android") or OS.get_name() == "Android"

func is_budget_android() -> bool:
	if _budget_android_cached != -1:
		return _budget_android_cached == 1
	if not _is_android():
		_budget_android_cached = 0
		return false
	var budget := false
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	for weak_gpu in ["powervr", "ge8320", "ge8300", "mali-g52", "mali-g31", "mali-t", "adreno (tm) 5", "adreno (tm) 4", "adreno (tm) 3", "adreno 5", "adreno 4", "adreno 3"]:
		if adapter.contains(weak_gpu):
			budget = true
			break
	if not budget and FileAccess.file_exists("/proc/meminfo"):
		var mf := FileAccess.open("/proc/meminfo", FileAccess.READ)
		if mf != null:
			var txt := mf.get_as_text()
			mf.close()
			for line in txt.split("\n"):
				if line.begins_with("MemTotal:"):
					var parts := line.replace("MemTotal:", "").strip_edges().split(" ", false)
					if parts.size() > 0:
						var kb := int(parts[0])
						if kb > 0 and kb <= 3700000: # <= ~3.55 GB RAM (e.g. Infinix Hot 10i 2GB/3GB)
							budget = true
					break
	_budget_android_cached = 1 if budget else 0
	return budget

func get_default_graphics_quality() -> String:
	return "HIGH" if is_budget_android() else "ULTRA"

func _migrate_gfx(q: String) -> String:
	var uq := q.to_upper()
	if uq == "BALANCED":
		uq = "MEDIUM"
	if not (uq in ["LOW", "MEDIUM", "HIGH", "ULTRA"]):
		uq = get_default_graphics_quality()
	# Protect budget Android (<=3.5GB RAM / PowerVR) from heavy shadow/glow FBOs even if ULTRA was saved
	if is_budget_android() and uq == "ULTRA":
		return "HIGH"
	return uq

func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func _save_session() -> void:
	var data := {
		"active_email": active_email,
		"graphics_quality": graphics_quality,
		"sound_enabled": sound_enabled,
		"music_enabled": music_enabled,
		"mute_all": mute_all,
		"master_vol": master_vol,
		"music_vol": music_vol,
		"sfx_vol": sfx_vol,
		"control_mode": control_mode,
		"camera_mode": camera_mode,
		"steer_sensitivity": steer_sensitivity,
		"session_v95": true
	}
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func _load_session() -> void:
	var parsed := _read_json_dict(SESSION_PATH)
	if parsed.is_empty():
		# First launch of v9.5 on this device: carry over DEVICE preferences only from the legacy save
		# (never its account progress, and never its login — the player must sign in with their own Gmail).
		var legacy := _read_json_dict(LEGACY_SAVE_PATH)
		if not legacy.is_empty():
			graphics_quality = _migrate_gfx(str(legacy.get("graphics_quality", "HIGH")))
			control_mode = str(legacy.get("control_mode", control_mode))
			steer_sensitivity = str(legacy.get("steer_sensitivity", steer_sensitivity))
			sound_enabled = bool(legacy.get("sound_enabled", sound_enabled))
		active_email = ""
		_save_session()
		return
	active_email = _normalize_email(str(parsed.get("active_email", "")))
	graphics_quality = _migrate_gfx(str(parsed.get("graphics_quality", "HIGH")))
	control_mode = str(parsed.get("control_mode", control_mode))
	camera_mode = clampi(int(parsed.get("camera_mode", camera_mode)), 0, 3)
	steer_sensitivity = str(parsed.get("steer_sensitivity", steer_sensitivity))
	sound_enabled = bool(parsed.get("sound_enabled", sound_enabled))
	music_enabled = bool(parsed.get("music_enabled", true))
	mute_all = bool(parsed.get("mute_all", not sound_enabled))
	sound_enabled = not mute_all
	master_vol = clampf(float(parsed.get("master_vol", 1.0)), 0.0, 1.0)
	music_vol = clampf(float(parsed.get("music_vol", 0.85)), 0.0, 1.0)
	sfx_vol = clampf(float(parsed.get("sfx_vol", 1.0)), 0.0, 1.0)

# Reset ONLY per-account in-memory state to fresh defaults (device preferences are untouched).
func _reset_account_memory() -> void:
	email = ""
	signed_up = false
	profile_id = ""
	email_id_map = {}
	reward_form_data = {}
	credited_tx_hashes = {}
	money = 20000.0
	unlocked_level = 10
	highest_won_level = 0
	current_level = 1
	stars = 0
	wins = 0
	races = 0
	referrals = 0
	friends = ["ApexRacer99", "KarachiDrift", "DubaiNitro"]
	selected_car_id = "diablo_v12"
	multiplayer_mode = false
	multiplayer_room = "GLOBAL-01"
	last_prize_breakdown = {}
	_init_default_cars()

func reset_to_fresh_account(norm_email: String) -> void:
	_reset_account_memory()
	email = norm_email
	signed_up = true
	money = 20000.0 # $20,000 initial bonus
	unlocked_level = 10 # Levels 1-10 open, 11-100 locked
	current_level = 1
	profile_id = generate_unique_game_id(norm_email)
	reward_form_data = {"email": norm_email, "game_id": profile_id}
	active_email = norm_email
	is_logged_in = true
	save_game()
	_save_session()

func login_with_email(raw_email: String) -> Dictionary:
	var norm_email := _normalize_email(raw_email)
	if norm_email == "":
		return {"is_new": false, "email": "", "profile_id": "", "ok": false}
	# Safely persist the outgoing account into ITS OWN file before switching.
	if active_email != "" and is_logged_in:
		save_game()
	var path := get_account_save_path(norm_email)
	var is_new := false
	if FileAccess.file_exists(path):
		# Returning user: restore THEIR exact progress
		_reset_account_memory()
		_load_account_from_path(path)
		email = norm_email
		signed_up = true
		active_email = norm_email
		is_logged_in = true
		if profile_id == "" or profile_id == "BSW-770100":
			profile_id = generate_unique_game_id(norm_email)
		_save_session()
	else:
		var migrated := false
		# ONE legacy migration case: the old global save belongs to exactly this email.
		var legacy := _read_json_dict(LEGACY_SAVE_PATH)
		if not legacy.is_empty() and _normalize_email(str(legacy.get("email", ""))) == norm_email:
			_reset_account_memory()
			_load_account_from_path(LEGACY_SAVE_PATH)
			email = norm_email
			signed_up = true
			active_email = norm_email
			is_logged_in = true
			if profile_id == "" or profile_id == "BSW-770100":
				profile_id = generate_unique_game_id(norm_email)
			save_game()
			migrated = true
		if not migrated:
			reset_to_fresh_account(norm_email)
			is_new = true
	emit_signal("profile_changed")
	return {"is_new": is_new, "email": norm_email, "profile_id": profile_id, "ok": true}

func logout_current_account() -> void:
	if active_email != "" and is_logged_in:
		save_game() # keep this user's exact progress in their own file
	active_email = ""
	is_logged_in = false
	_save_session()
	_reset_account_memory()
	emit_signal("profile_changed")

func save_game() -> void:
	_save_session()
	if active_email == "" or not is_logged_in:
		return # logged out: never write account data anywhere
	var data := {
		"email": active_email,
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
		"camera_mode": camera_mode,
		"steer_sensitivity": steer_sensitivity,
		"sound_enabled": sound_enabled,
		"car_states": car_states,
		"email_id_map": email_id_map,
		"reward_form_data": reward_form_data,
		"credited_tx_hashes": credited_tx_hashes,
		"car_lock_v91": true,
		"car_lock_v92": true
	}
	var f := FileAccess.open(get_account_save_path(active_email), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func load_save() -> void:
	# v9.5.0 compatibility shim: reload the ACTIVE account only (never the legacy global save).
	if active_email != "" and FileAccess.file_exists(get_account_save_path(active_email)):
		_reset_account_memory()
		_load_account_from_path(get_account_save_path(active_email))
		email = active_email

func _load_account_from_path(path: String) -> void:
	var parsed := _read_json_dict(path)
	if parsed.is_empty():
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
	# Device preferences (graphics / controls / sound) live in SESSION_PATH and are NOT overridden by account files.
	if parsed.has("email_id_map") and typeof(parsed.email_id_map) == TYPE_DICTIONARY:
		email_id_map = parsed.email_id_map
	if parsed.has("reward_form_data") and typeof(parsed.reward_form_data) == TYPE_DICTIONARY:
		reward_form_data = parsed.reward_form_data
	if parsed.has("credited_tx_hashes") and typeof(parsed.credited_tx_hashes) == TYPE_DICTIONARY:
		credited_tx_hashes = parsed.credited_tx_hashes
	if parsed.has("car_states") and typeof(parsed.car_states) == TYPE_DICTIONARY:
		for k in parsed.car_states.keys():
			if car_states.has(k):
				car_states[k] = parsed.car_states[k]
	# v9.2.0: Cars 1-3 (indices 0, 1, 2) are ALWAYS unlocked starter models; Cars 4-20 stay locked unless purchased!
	if not bool(parsed.get("car_lock_v92", false)):
		for i in range(3, CAR_CATALOG.size()):
			var cid: String = CAR_CATALOG[i].id
			if not bool(car_states[cid].get("purchased", false)):
				car_states[cid]["owned"] = false
	for si in range(3):
		car_states[CAR_CATALOG[si].id]["owned"] = true
	if not car_states.has(selected_car_id) or not is_car_owned(selected_car_id):
		selected_car_id = str(CAR_CATALOG[0].id)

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

func set_camera_mode(mode: int) -> void:
	camera_mode = clampi(mode, 0, 3)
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
