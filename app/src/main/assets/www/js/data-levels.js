// Blackswan Car Racing - 100 Unique Levels, Locations, Biomes, Police Classes & Helicopters
(function (global) {
  'use strict';

  const LOCATIONS = [
    'Karachi Coastal Expressway', 'Dubai Marina Skyline', 'Neon Tokyo Wangan', 'Miami Vice Ocean Drive', 'Swiss Alps Furka Pass',
    'Sahara Solar Highway', 'Cyber Seoul Gangnam', 'London Neon Embankment', 'Paris Champs-Élysées Night', 'Las Vegas Strip Circuit',
    'Istanbul Bosphorus Bridge', 'Singapore Marina Bay', 'Hong Kong Victoria Peak', 'Lahore Ring Road Rush', 'Abu Dhabi Yas Island',
    'Riyadh Kingdom Boulevard', 'Grand Canyon Rim Run', 'San Francisco Golden Gate', 'New York Times Square', 'Chicago Lower Wacker',
    'Rio Copacabana Sunset', 'Mexico City Reforma', 'Buenos Aires 9 de Julio', 'Toronto Gardiner Loop', 'Vancouver Sea-to-Sky',
    'Sydney Harbour Bridge', 'Melbourne Great Ocean', 'Auckland Sky Tower', 'Cairo Giza Desert Track', 'Cape Town Chapman Peak',
    'Nairobi Expressway', 'Lagos Third Mainland', 'Casablanca Corniche', 'Doha Lusail Circuit', 'Muscat Mutrah Corniche',
    'Islamabad Margalla Hills', 'Gwadar Deep-Sea Highway', 'Mumbai Bandra-Worli', 'Bangkok Sukhumvit Neon', 'Kuala Lumpur Petronas',
    'Jakarta Sudirman Rush', 'Manila Skyway Drift', 'Taipei 101 Cyber Loop', 'Shanghai Bund Tunnel', 'Beijing Olympic Ring',
    'Osaka Dotonbori Express', 'Kyoto Bamboo Midnight', 'Mount Fuji Touge Drift', 'Sapporo Snow Highway', 'Busan Gwangan Bridge',
    'Berlin Autobahn Unlimited', 'Munich Alpine Sprint', 'Monaco Grand Harbor', 'Milan Monza Street', 'Rome Colosseum Circuit',
    'Venice Causeway Run', 'Barcelona Montjuïc', 'Madrid Gran Vía Night', 'Lisbon 25 de Abril', 'Amsterdam Canal Ring',
    'Brussels Atomium Loop', 'Zurich Lakefront', 'Vienna Ringstraße', 'Prague Vltava Night', 'Budapest Chain Bridge',
    'Warsaw Skyline Run', 'Stockholm Archipelago', 'Oslo Fjord Tunnel', 'Reykjavik Aurora Ring', 'Helsinki Ice Harbor',
    'Athens Acropolis Sprint', 'Santorini Cliffside', 'Moscow Red Square Drift', 'Almaty Tian Shan Pass', 'Tashkent Silk Road',
    'Baku Flame Towers', 'Tbilisi Kura Gorge', 'Durban Golden Mile', 'Marrakech Atlas Pass', 'Amman Desert Canyon',
    'Arctic Ice Highway', 'Antarctic Research Track', 'Amazon Canopy Skyway', 'Andes Condor Ridge', 'Patagonia Wind Flats',
    'Yellowstone Geyser Run', 'Death Valley Heatwave', 'Area 51 Classified Strip', 'Hawaii Volcano Caldera', 'Machu Picchu Cloud Road',
    'Sub-Ocean Glass Tunnel', 'Floating Pacific Rig', 'Sky-Bridge Megacity', 'Cyber-Desert Megastructure', 'Stratosphere Mag-Lev',
    'Lunar Crater Circuit', 'Mars Olympus Mons Run', 'Saturn Ice Ring Highway', 'Blackswan Quantum Grid', 'Space Orbital Apex Ring'
  ];

  const PALETTES = [
    { sky1: '#070814', sky2: '#1a103d', road: '#1a1d2e', edge: '#00f5ff', ground: '#0d1021', weather: 'clear' },
    { sky1: '#14081c', sky2: '#3b0a45', road: '#1c1829', edge: '#ff007f', ground: '#120a1f', weather: 'neon_fog' },
    { sky1: '#1c0e06', sky2: '#4a1d08', road: '#261e1a', edge: '#f59e0b', ground: '#2e1a0c', weather: 'sandstorm' },
    { sky1: '#041224', sky2: '#0c2d4d', road: '#17212e', edge: '#38bdf8', ground: '#0b1c2e', weather: 'rain' },
    { sky1: '#091a1c', sky2: '#103b38', road: '#182426', edge: '#2dd4bf', ground: '#0a1f21', weather: 'aurora' },
    { sky1: '#1a060a', sky2: '#450a18', road: '#241418', edge: '#ef4444', ground: '#1c090e', weather: 'volcanic' },
    { sky1: '#0c1428', sky2: '#233559', road: '#1e2638', edge: '#e0f2fe', ground: '#152036', weather: 'snow' },
    { sky1: '#1f102e', sky2: '#5c1d4c', road: '#22172b', edge: '#facc15', ground: '#170d21', weather: 'sunset' },
    { sky1: '#030712', sky2: '#111827', road: '#161b26', edge: '#a855f7', ground: '#080c17', weather: 'night' },
    { sky1: '#020412', sky2: '#0e1338', road: '#131730', edge: '#00ff9d', ground: '#05081a', weather: 'orbital' }
  ];

  // 10 Distinct Police Vehicle Classes (changing every 10 levels from Level 11 to 100)
  const POLICE_CLASSES = [
    { tier: 1, levels: '11-20', name: 'Metro Patrol Sedan', color: '#1d4ed8', accent: '#ffffff', width: 34, length: 62, speedMult: 0.96, hp: 1 },
    { tier: 2, levels: '21-30', name: 'Highway Interceptor Coupe', color: '#0f172a', accent: '#38bdf8', width: 35, length: 64, speedMult: 1.00, hp: 1 },
    { tier: 3, levels: '31-40', name: 'Tactical Pursuit SUV', color: '#1e293b', accent: '#f59e0b', width: 40, length: 68, speedMult: 1.02, hp: 2 },
    { tier: 4, levels: '41-50', name: 'SWAT Armored Van', color: '#111827', accent: '#ef4444', width: 44, length: 74, speedMult: 1.03, hp: 2 },
    { tier: 5, levels: '51-60', name: 'Cyber-Pulse Cruiser', color: '#312e81', accent: '#00f5ff', width: 36, length: 66, speedMult: 1.05, hp: 2 },
    { tier: 6, levels: '61-70', name: 'Heavy Riot Enforcer Truck', color: '#1f2937', accent: '#f97316', width: 46, length: 80, speedMult: 1.06, hp: 3 },
    { tier: 7, levels: '71-80', name: 'Stealth Shadow Enforcer', color: '#09090b', accent: '#a855f7', width: 36, length: 66, speedMult: 1.08, hp: 3 },
    { tier: 8, levels: '81-90', name: 'Titan Armored Juggernaut', color: '#1e1b4b', accent: '#ec4899', width: 48, length: 82, speedMult: 1.10, hp: 3 },
    { tier: 9, levels: '91-95', name: 'Mech-Interceptor V12', color: '#0c4a6e', accent: '#22c55e', width: 42, length: 72, speedMult: 1.12, hp: 4 },
    { tier: 10, levels: '96-100', name: 'Apex Quantum Police Dreadnought', color: '#450a0a', accent: '#ffd700', width: 50, length: 86, speedMult: 1.15, hp: 4 }
  ];

  const RANKS = [
    'Street Rookie', 'Neon Drifter', 'Asphalt Hunter', 'Turbo Outlaw', 'Cyber Racer',
    'Apex Predator', 'Shadow Legend', 'Nitro Warlord', 'Quantum Ace', 'Blackswan Grand Champion'
  ];

  function getPoliceClassForLevel(levelNum) {
    if (levelNum <= 10) return null;
    if (levelNum <= 20) return POLICE_CLASSES[0];
    if (levelNum <= 30) return POLICE_CLASSES[1];
    if (levelNum <= 40) return POLICE_CLASSES[2];
    if (levelNum <= 50) return POLICE_CLASSES[3];
    if (levelNum <= 60) return POLICE_CLASSES[4];
    if (levelNum <= 70) return POLICE_CLASSES[5];
    if (levelNum <= 80) return POLICE_CLASSES[6];
    if (levelNum <= 90) return POLICE_CLASSES[7];
    if (levelNum <= 95) return POLICE_CLASSES[8];
    return POLICE_CLASSES[9];
  }

  function buildLevelWeapons(levelNum, allWeapons) {
    // Every level has at least 6 weapons; unlocks 1 new weapon per level for levels 1..55
    const unlockedCount = Math.min(allWeapons.length, Math.max(7, levelNum));
    const pool = allWeapons.slice(0, unlockedCount);
    const chosen = [];
    // Always include the newly unlocked weapon on levels 1..55
    if (levelNum <= allWeapons.length) {
      chosen.push(allWeapons[levelNum - 1].id);
    }
    // Always include at least 2 signature weapons so core gameplay stays thrilling
    const sigIds = ['rocket_launcher', 'invisibility', 'wings', 'jump', 'auto_align', 'speed_drain', 'net_trap'];
    const sig1 = sigIds[(levelNum - 1) % sigIds.length];
    const sig2 = sigIds[(levelNum + 2) % sigIds.length];
    if (!chosen.includes(sig1)) chosen.push(sig1);
    if (!chosen.includes(sig2)) chosen.push(sig2);

    // Fill up to 7 weapons deterministically per level
    let idx = (levelNum * 3) % pool.length;
    while (chosen.length < 7 && chosen.length < pool.length) {
      const candidate = pool[idx % pool.length].id;
      if (!chosen.includes(candidate)) chosen.push(candidate);
      idx += 1;
    }
    return chosen;
  }

  const LEVELS = [];
  for (let i = 1; i <= 100; i++) {
    const pal = PALETTES[(i - 1) % PALETTES.length];
    const policeClass = getPoliceClassForLevel(i);
    // Race target duration: 185 to 235 seconds (3 to 4 minutes)
    const targetDurationSec = 185 + ((i * 7) % 51);
    // Required car modification tier scales smoothly 1..100
    // Level 1 requires tier 1 (starter car satisfies Level 1 immediately)
    const requiredModTier = i;
    const newWeapon = (global.BS_WEAPONS && i <= global.BS_WEAPONS.length)
      ? global.BS_WEAPONS[i - 1]
      : null;

    LEVELS.push({
      level: i,
      name: LOCATIONS[i - 1],
      palette: pal,
      weather: pal.weather,
      curveIntensity: 0.35 + ((i % 7) * 0.12),
      hurdleDensity: Math.min(1.0, 0.25 + i * 0.0075),
      targetDurationSec: targetDurationSec,
      // Track length in meters tuned so an appropriately upgraded car finishes in 3-4 minutes
      trackLengthMeters: Math.round(targetDurationSec * (62 + i * 0.75)),
      requiredModTier: requiredModTier,
      hasPolice: i >= 11,
      policeClass: policeClass,
      hasHelicopter: i >= 81,
      weapons: global.BS_WEAPONS ? buildLevelWeapons(i, global.BS_WEAPONS) : [],
      newWeaponUnlock: newWeapon ? newWeapon.name : 'Elite Weapon Mastery',
      aiBaseSpeed: 54 + i * 0.72,
      starMilestone: i % 10 === 0
    });
  }

  global.BS_LEVELS = LEVELS;
  global.BS_POLICE_CLASSES = POLICE_CLASSES;
  global.BS_RANKS = RANKS;
})(window);
