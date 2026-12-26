// Blackswan Car Racing - 55 Distinct Road-Pickup Weapons
(function (global) {
  'use strict';

  const WEAPONS = [
    // --- 7 MANDATORY SIGNATURE WEAPONS ---
    {
      id: 'rocket_launcher', name: 'Rocket Launcher', unlockLevel: 1, icon: '🚀', color: '#ff3b30',
      category: 'offensive', duration: 20, cooldown: 1.4, targeted: true, effectType: 'rocket',
      description: 'Mounts on car roof with forward crosshair reticle. Fires KO rockets at targeted opponents or police.'
    },
    {
      id: 'invisibility', name: 'Phantom Invisibility', unlockLevel: 2, icon: '👻', color: '#a78bfa',
      category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'invisible',
      description: 'Turns your car translucent so you pass straight through opponent cars, police, and road hurdles.'
    },
    {
      id: 'wings', name: 'Sky Wings', unlockLevel: 3, icon: '🪽', color: '#38bdf8',
      category: 'mobility', duration: 20, cooldown: 0, targeted: false, effectType: 'wings',
      description: 'Sprouts glowing cyber-wings to fly smoothly above hurdles, traffic, and helicopter bombs.'
    },
    {
      id: 'jump', name: 'Hyper Jump (2nd Place)', unlockLevel: 4, icon: '🦘', color: '#facc15',
      category: 'mobility', duration: 20, cooldown: 4.5, targeted: false, effectType: 'jump_second',
      description: 'Launches your car forward! If behind 2nd place, catapults you directly up to 2nd place.'
    },
    {
      id: 'auto_align', name: 'Auto-Align Pilot', unlockLevel: 5, icon: '🎯', color: '#22c55e',
      category: 'control', duration: 20, cooldown: 0, targeted: false, effectType: 'auto_align',
      description: 'Locks car onto the optimal racing line, auto-steering curves and dodging every hurdle cleanly.'
    },
    {
      id: 'speed_drain', name: 'Speed Drain Slow-Mo', unlockLevel: 6, icon: '⏳', color: '#06b6d4',
      category: 'control', duration: 20, cooldown: 2.5, targeted: false, effectType: 'slow_nearby',
      description: 'Emits a chrono-wave that drastically slows down all nearby opponent and police cars.'
    },
    {
      id: 'net_trap', name: 'Cyber Net Trap', unlockLevel: 7, icon: '🕸️', color: '#f472b6',
      category: 'offensive', duration: 20, cooldown: 2.0, targeted: true, effectType: 'net_trap',
      description: 'Fires an energy net onto a targeted opponent or police car to lock it down so it falls behind.'
    },

    // --- 48 ADDITIONAL CREATIVE WEAPONS (55 TOTAL) ---
    { id: 'emp_pulse', name: 'EMP Pulse', unlockLevel: 8, icon: '⚡', color: '#60a5fa', category: 'offensive', duration: 20, cooldown: 2.6, targeted: false, effectType: 'emp', description: 'Disables nearby opponent and police engines for 3 seconds.' },
    { id: 'oil_slick', name: 'Neon Oil Slick', unlockLevel: 9, icon: '🛢️', color: '#a855f7', category: 'control', duration: 20, cooldown: 1.8, targeted: false, effectType: 'drop_hazard', description: 'Drops slippery plasma oil behind your car causing pursuers to spin out.' },
    { id: 'laser_beam', name: 'Hyper Laser Beam', unlockLevel: 10, icon: '🔦', color: '#ef4444', category: 'offensive', duration: 20, cooldown: 1.2, targeted: true, effectType: 'laser', description: 'Fires an instant piercing neon laser along the forward crosshair.' },
    { id: 'shield_dome', name: 'Aegis Shield Dome', unlockLevel: 11, icon: '🛡️', color: '#00f5ff', category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'shield', description: 'Absorbs hurdle crashes, police rams, and bomb blasts without losing speed.' },
    { id: 'spike_strip', name: 'Titan Spike Strip', unlockLevel: 12, icon: '📌', color: '#fb923c', category: 'control', duration: 20, cooldown: 2.0, targeted: false, effectType: 'drop_hazard', description: 'Deploys road spikes behind you to puncture opponent and police tires.' },
    { id: 'freeze_ray', name: 'Cryo Freeze Ray', unlockLevel: 13, icon: '❄️', color: '#7dd3fc', category: 'offensive', duration: 20, cooldown: 1.8, targeted: true, effectType: 'freeze', description: 'Freezes a targeted car solid in ice, halting it on the track.' },
    { id: 'sonic_boom', name: 'Sonic Boom Wave', unlockLevel: 14, icon: '🔊', color: '#f59e0b', category: 'offensive', duration: 20, cooldown: 2.4, targeted: false, effectType: 'shockwave', description: 'Blasts a radial sonic wave that shoves all nearby cars sideways.' },
    { id: 'plasma_mine', name: 'Plasma Mine', unlockLevel: 15, icon: '💣', color: '#ec4899', category: 'offensive', duration: 20, cooldown: 1.7, targeted: false, effectType: 'drop_hazard', description: 'Leaves glowing proximity mines that detonate on pursuing racers.' },
    { id: 'magnet_pull', name: 'Slingshot Magnet', unlockLevel: 16, icon: '🧲', color: '#f43f5e', category: 'mobility', duration: 20, cooldown: 2.5, targeted: true, effectType: 'magnet', description: 'Locks onto the car ahead and slingshots you past it at extreme speed.' },
    { id: 'chain_lightning', name: 'Chain Lightning', unlockLevel: 17, icon: '🌩️', color: '#93c5fd', category: 'offensive', duration: 20, cooldown: 2.2, targeted: true, effectType: 'lightning', description: 'Arcs high-voltage lightning across up to 3 nearby opponent or police cars.' },
    { id: 'smoke_screen', name: 'Cyber Smoke Screen', unlockLevel: 18, icon: '💨', color: '#94a3b8', category: 'defensive', duration: 20, cooldown: 2.0, targeted: false, effectType: 'slow_nearby', description: 'Releases thick holographic smoke that blinds and slows chasers.' },
    { id: 'railgun', name: 'Kinetic Railgun', unlockLevel: 19, icon: '🔫', color: '#38bdf8', category: 'offensive', duration: 20, cooldown: 2.1, targeted: true, effectType: 'laser', description: 'Fires a supersonic slug that obliterates any car or hurdle in your lane.' },
    { id: 'saw_blades', name: 'Buzzsaw Bumpers', unlockLevel: 20, icon: '⚙️', color: '#fbbf24', category: 'offensive', duration: 20, cooldown: 0, targeted: false, effectType: 'ram_armor', description: 'Spinning side blades shred opponents and police cars on side contact.' },
    { id: 'hologram_decoy', name: 'Hologram Decoy', unlockLevel: 21, icon: '🪞', color: '#c084fc', category: 'defensive', duration: 20, cooldown: 2.5, targeted: false, effectType: 'decoy', description: 'Projects decoy cars that distract police interceptors and helicopters.' },
    { id: 'acid_trail', name: 'Corrosive Acid Trail', unlockLevel: 22, icon: '🧪', color: '#84cc16', category: 'control', duration: 20, cooldown: 1.6, targeted: false, effectType: 'drop_hazard', description: 'Leaves a glowing acid stream that melts pursuing cars speed.' },
    { id: 'shockwave_ram', name: 'Juggernaut Ram', unlockLevel: 23, icon: '🦏', color: '#f97316', category: 'offensive', duration: 20, cooldown: 0, targeted: false, effectType: 'ram_armor', description: 'Reinforces front bumper to smash straight through hurdles and police.' },
    { id: 'homing_drones', name: 'Swarm Drones', unlockLevel: 24, icon: '🛸', color: '#2dd4bf', category: 'offensive', duration: 20, cooldown: 2.2, targeted: true, effectType: 'rocket', description: 'Launches twin mini-drones that hunt down the nearest opponent.' },
    { id: 'time_warp', name: 'Chrono Time Warp', unlockLevel: 25, icon: '🌀', color: '#818cf8', category: 'mobility', duration: 20, cooldown: 2.8, targeted: false, effectType: 'surge', description: 'Warps local time around your car for a massive instant distance surge.' },
    { id: 'turbo_vortex', name: 'Turbo Vortex', unlockLevel: 26, icon: '🌪️', color: '#0ea5e9', category: 'mobility', duration: 20, cooldown: 2.2, targeted: false, effectType: 'surge', description: 'Creates a slipstream tunnel boosting your car speed by 45%.' },
    { id: 'fire_trail', name: 'Inferno Fire Trail', unlockLevel: 27, icon: '🔥', color: '#ef4444', category: 'control', duration: 20, cooldown: 1.5, targeted: false, effectType: 'drop_hazard', description: 'Ignites dual flame tracks behind your tires to scorch trailing cars.' },
    { id: 'ice_wall', name: 'Glacier Barrier', unlockLevel: 28, icon: '🧊', color: '#bae6fd', category: 'control', duration: 20, cooldown: 2.5, targeted: false, effectType: 'drop_hazard', description: 'Summons an instant ice barrier behind you to block police chases.' },
    { id: 'cyber_hack', name: 'ECU Cyber Hack', unlockLevel: 29, icon: '💻', color: '#10b981', category: 'control', duration: 20, cooldown: 2.4, targeted: true, effectType: 'net_trap', description: 'Hacks targeted opponent ECU to trigger emergency brakes.' },
    { id: 'bouncer_bumper', name: 'Kinetic Bouncer', unlockLevel: 30, icon: '💥', color: '#facc15', category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'ram_armor', description: 'Repels any colliding car violently away while keeping your lane.' },
    { id: 'vortex_cannon', name: 'Vortex Cannon', unlockLevel: 31, icon: '⭕', color: '#a855f7', category: 'offensive', duration: 20, cooldown: 2.0, targeted: true, effectType: 'net_trap', description: 'Fires a swirling air vortex that lifts and spins the target car.' },
    { id: 'twin_turrets', name: 'Twin Vulcan Turrets', unlockLevel: 32, icon: '🎯', color: '#fb7185', category: 'offensive', duration: 20, cooldown: 0.7, targeted: true, effectType: 'laser', description: 'Rapid-fire hood-mounted pulse turrets shredding targets in crosshair.' },
    { id: 'mortar_strike', name: 'Orbital Mortar', unlockLevel: 33, icon: '☄️', color: '#fb923c', category: 'offensive', duration: 20, cooldown: 2.6, targeted: true, effectType: 'rocket', description: 'Lobs an explosive shell ahead onto the leading opponent car.' },
    { id: 'phase_dash', name: 'Phase Blink Dash', unlockLevel: 34, icon: '✨', color: '#e879f9', category: 'mobility', duration: 20, cooldown: 2.3, targeted: false, effectType: 'surge', description: 'Blinks forward through solid objects in a neon flash.' },
    { id: 'energy_whip', name: 'Plasma Whip', unlockLevel: 35, icon: '〰️', color: '#f43f5e', category: 'offensive', duration: 20, cooldown: 1.5, targeted: true, effectType: 'lightning', description: 'Lashes out with an arc of plasma to yank opponents off balance.' },
    { id: 'nano_repair', name: 'Nano-Bot Repair', unlockLevel: 36, icon: '🔧', color: '#4ade80', category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'repair', description: 'Continuously repairs car hull, restores booster gas, and clears slows.' },
    { id: 'overdrive_core', name: 'Overdrive Core', unlockLevel: 37, icon: '🔋', color: '#facc15', category: 'mobility', duration: 20, cooldown: 0, targeted: false, effectType: 'overdrive', description: 'Supercharges engine torque and refills 3X Booster tank continuously.' },
    { id: 'flashbang', name: 'Strobe Flashbang', unlockLevel: 38, icon: '💡', color: '#fef08a', category: 'control', duration: 20, cooldown: 2.5, targeted: false, effectType: 'emp', description: 'Blinds nearby racers and police cars with a blinding neon burst.' },
    { id: 'stasis_field', name: 'Stasis Bubble', unlockLevel: 39, icon: '🫧', color: '#67e8f9', category: 'control', duration: 20, cooldown: 2.4, targeted: true, effectType: 'freeze', description: 'Traps a targeted racer inside a zero-velocity stasis sphere.' },
    { id: 'cluster_missiles', name: 'Cluster Missiles', unlockLevel: 40, icon: '🧨', color: '#f97316', category: 'offensive', duration: 20, cooldown: 2.4, targeted: true, effectType: 'cluster', description: 'Fires 3 spreading micro-missiles across the road ahead.' },
    { id: 'grapple_hook', name: 'Grapple Tow Hook', unlockLevel: 41, icon: '🪝', color: '#cbd5e1', category: 'mobility', duration: 20, cooldown: 2.3, targeted: true, effectType: 'magnet', description: 'Hooks onto a car ahead, pulling you forward while dragging it back.' },
    { id: 'earthquake_slam', name: 'Seismic Slam', unlockLevel: 42, icon: '🌋', color: '#dc2626', category: 'offensive', duration: 20, cooldown: 2.8, targeted: false, effectType: 'shockwave', description: 'Slams the asphalt to send a shockwave knocking out nearby cars.' },
    { id: 'solar_flare', name: 'Solar Flare Nova', unlockLevel: 43, icon: '☀️', color: '#fde047', category: 'offensive', duration: 20, cooldown: 2.7, targeted: false, effectType: 'emp', description: 'Unleashes a golden solar burst that stalls all cars in sight.' },
    { id: 'phantom_clone', name: 'Phantom Shadow', unlockLevel: 44, icon: '👥', color: '#8b5cf6', category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'invisible', description: 'Splits into neon afterimages that phase cleanly through traffic.' },
    { id: 'cryo_mines', name: 'Cryo Frost Mines', unlockLevel: 45, icon: '💠', color: '#38bdf8', category: 'control', duration: 20, cooldown: 1.8, targeted: false, effectType: 'drop_hazard', description: 'Drops frost mines that flash-freeze any car driving over them.' },
    { id: 'quantum_blink', name: 'Quantum Warp', unlockLevel: 46, icon: '⚛️', color: '#00f5ff', category: 'mobility', duration: 20, cooldown: 3.5, targeted: false, effectType: 'jump_second', description: 'Quantum-tunnels your car ahead — leaps to 2nd place if trailing!' },
    { id: 'thermal_seeker', name: 'Thermal Seeker', unlockLevel: 47, icon: '🌡️', color: '#ef4444', category: 'offensive', duration: 20, cooldown: 1.6, targeted: true, effectType: 'rocket', description: 'Heat-seeking missile that locks onto the hottest engine ahead.' },
    { id: 'ion_beam', name: 'Orbital Ion Beam', unlockLevel: 48, icon: '📡', color: '#3b82f6', category: 'offensive', duration: 20, cooldown: 2.5, targeted: true, effectType: 'laser', description: 'Calls down a sky-high ion strike onto the locked target.' },
    { id: 'gravity_well', name: 'Gravity Well', unlockLevel: 49, icon: '🕳️', color: '#6366f1', category: 'control', duration: 20, cooldown: 2.5, targeted: false, effectType: 'slow_nearby', description: 'Crushes nearby cars under 4G gravity, cutting their speed in half.' },
    { id: 'nitro_syphon', name: 'Nitro Syphon', unlockLevel: 50, icon: '⛽', color: '#22c55e', category: 'special', duration: 20, cooldown: 2.0, targeted: true, effectType: 'syphon', description: 'Steals speed from the targeted car and refills your 3X Booster tank.' },
    { id: 'rail_shield', name: 'Magnetic Rail Shield', unlockLevel: 51, icon: '🧲', color: '#14b8a6', category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'shield', description: 'Magnetic armor deflects bombs, rockets, and police rams.' },
    { id: 'acid_rain', name: 'Cyber Acid Storm', unlockLevel: 52, icon: '🌧️', color: '#a3e635', category: 'offensive', duration: 20, cooldown: 2.6, targeted: false, effectType: 'slow_nearby', description: 'Summons localized acid rain over opponent lanes.' },
    { id: 'pulse_grenade', name: 'Pulse Grenade', unlockLevel: 53, icon: '🟢', color: '#34d399', category: 'offensive', duration: 20, cooldown: 1.7, targeted: true, effectType: 'cluster', description: 'Bounces an energy grenade forward that detonates on impact.' },
    { id: 'mirror_shield', name: 'Prism Mirror Shield', unlockLevel: 54, icon: '💎', color: '#f0abfc', category: 'defensive', duration: 20, cooldown: 0, targeted: false, effectType: 'shield', description: 'Reflects hazards and grants immunity to police takedowns.' },
    { id: 'hyper_drill', name: 'Hyper Plasma Drill', unlockLevel: 55, icon: '🔩', color: '#fbbf24', category: 'special', duration: 20, cooldown: 0, targeted: false, effectType: 'ram_armor', description: 'Mounts a glowing front plasma drill that vaporizes hurdles and police.' }
  ];

  const WEAPON_MAP = {};
  WEAPONS.forEach(w => { WEAPON_MAP[w.id] = w; });

  global.BS_WEAPONS = WEAPONS;
  global.BS_WEAPON_MAP = WEAPON_MAP;
})(window);
