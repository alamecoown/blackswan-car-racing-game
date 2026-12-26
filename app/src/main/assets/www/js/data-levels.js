// Blackswan Car Racing v2.0 - 100 Unique Realistic 3D World Tracks, Police Classes & Helicopters
(function (global) {
  'use strict';

  const LOCATIONS = [
    'Karachi Coastal Expressway', 'Dubai Marina Skyline', 'Tokyo Wangan Highway', 'Miami Ocean Drive', 'Swiss Alps Furka Pass',
    'Sahara Desert Highway', 'Seoul Gangnam Expressway', 'London Thames Embankment', 'Paris Champs-Élysées Night', 'Las Vegas Strip Circuit',
    'Istanbul Bosphorus Bridge', 'Singapore Marina Bay', 'Hong Kong Victoria Peak', 'Lahore Ring Road Rush', 'Abu Dhabi Yas Marina',
    'Riyadh Kingdom Boulevard', 'Grand Canyon Rim Run', 'San Francisco Golden Gate', 'New York Midtown Tunnel', 'Chicago Lower Wacker',
    'Rio Copacabana Sunset', 'Mexico City Reforma', 'Buenos Aires 9 de Julio', 'Toronto Gardiner Loop', 'Vancouver Sea-to-Sky',
    'Sydney Harbour Bridge', 'Melbourne Great Ocean', 'Auckland Skyway', 'Cairo Giza Desert Track', 'Cape Town Chapman Peak',
    'Nairobi Expressway', 'Lagos Third Mainland', 'Casablanca Corniche', 'Doha Lusail Circuit', 'Muscat Mutrah Corniche',
    'Islamabad Margalla Hills', 'Gwadar Deep-Sea Highway', 'Mumbai Bandra-Worli', 'Bangkok Sukhumvit Express', 'Kuala Lumpur Petronas',
    'Jakarta Sudirman Rush', 'Manila Skyway Drift', 'Taipei 101 Mountain Loop', 'Shanghai Bund Tunnel', 'Beijing Olympic Ring',
    'Osaka Dotonbori Express', 'Kyoto Bamboo Midnight', 'Mount Fuji Touge Pass', 'Sapporo Snow Highway', 'Busan Gwangan Bridge',
    'Berlin Autobahn Unlimited', 'Munich Alpine Sprint', 'Monaco Grand Harbor', 'Milan Monza Street', 'Rome Colosseum Circuit',
    'Venice Causeway Run', 'Barcelona Montjuïc', 'Madrid Gran Vía Night', 'Lisbon 25 de Abril', 'Amsterdam Canal Ring',
    'Brussels Atomium Loop', 'Zurich Lakefront', 'Vienna Ringstraße', 'Prague Vltava Night', 'Budapest Chain Bridge',
    'Warsaw Skyline Run', 'Stockholm Archipelago', 'Oslo Fjord Tunnel', 'Reykjavik Glacier Ring', 'Helsinki Ice Harbor',
    'Athens Acropolis Sprint', 'Santorini Cliffside', 'Moscow Red Square Drift', 'Almaty Tian Shan Pass', 'Tashkent Silk Road',
    'Baku Flame Towers', 'Tbilisi Kura Gorge', 'Durban Golden Mile', 'Marrakech Atlas Pass', 'Amman Desert Canyon',
    'Arctic Ice Highway', 'Antarctic Research Track', 'Amazon Canopy Highway', 'Andes Condor Ridge', 'Patagonia Wind Flats',
    'Yellowstone Geyser Run', 'Death Valley Heatwave', 'Nevada Classified Strip', 'Hawaii Volcano Caldera', 'Machu Picchu Cloud Road',
    'Sub-Ocean Glass Tunnel', 'Pacific Offshore Bridge', 'Megacity Sky-Bridge', 'Solar Desert Megastructure', 'High-Altitude Mag-Pass',
    'Alpine Summit Apex', 'Red Canyon Endurance', 'Midnight Autobahn Finale', 'Blackswan Pro Circuit', 'Grand Championship Finale'
  ];

  // 10 Realistic Need for Speed III-inspired Environment Themes (Daylight, Golden Hour, Dusk, Midnight, Rain, Snow, Desert)
  const PALETTES = [
    { name: 'Coastal Sunset', skyTop: '#1e3557', skyHorizon: '#e08b55', fog: '#c98662', fogDensity: 0.0038, ground: '#4d5d42', road: '#2b2e33', sunColor: '#ffbe82', sunIntensity: 1.35, ambient: '#7a8ea6', scenery: 'palms', weather: 'clear', night: false },
    { name: 'Midnight Highway', skyTop: '#070b14', skyHorizon: '#162033', fog: '#101826', fogDensity: 0.0046, ground: '#151922', road: '#22262c', sunColor: '#8fa8cc', sunIntensity: 0.55, ambient: '#334155', scenery: 'buildings', weather: 'night', night: true },
    { name: 'Alpine Daylight', skyTop: '#2b6cb0', skyHorizon: '#b9d6f2', fog: '#a9c7e4', fogDensity: 0.0032, ground: '#3e5e38', road: '#2f3338', sunColor: '#fff5e0', sunIntensity: 1.5, ambient: '#94b4d4', scenery: 'pines', weather: 'clear', night: false },
    { name: 'Desert Heatwave', skyTop: '#3b6ea5', skyHorizon: '#e8c496', fog: '#d9b589', fogDensity: 0.0036, ground: '#a68256', road: '#33312e', sunColor: '#ffe0a8', sunIntensity: 1.55, ambient: '#b89f82', scenery: 'desert', weather: 'sandstorm', night: false },
    { name: 'Rainy Metropolis', skyTop: '#1a222d', skyHorizon: '#425061', fog: '#364352', fogDensity: 0.0052, ground: '#242930', road: '#1f2329', sunColor: '#9fb3c8', sunIntensity: 0.75, ambient: '#4a5568', scenery: 'buildings', weather: 'rain', night: true },
    { name: 'Red Canyon Dusk', skyTop: '#2d2642', skyHorizon: '#c96846', fog: '#a85a44', fogDensity: 0.0040, ground: '#7a4431', road: '#2e2b2b', sunColor: '#ff9e6d', sunIntensity: 1.25, ambient: '#7d5a58', scenery: 'desert', weather: 'sunset', night: false },
    { name: 'Arctic Snow Pass', skyTop: '#3b5978', skyHorizon: '#d6e3f0', fog: '#c7d6e6', fogDensity: 0.0045, ground: '#cfdbe6', road: '#333840', sunColor: '#eef6ff', sunIntensity: 1.3, ambient: '#9db4cc', scenery: 'snow_pines', weather: 'snow', night: false },
    { name: 'Autumn Mountain', skyTop: '#2b4c7e', skyHorizon: '#d9a066', fog: '#bfa07e', fogDensity: 0.0035, ground: '#5c5338', road: '#2c3035', sunColor: '#ffd49c', sunIntensity: 1.35, ambient: '#8c8370', scenery: 'pines', weather: 'clear', night: false },
    { name: 'Overcast Autobahn', skyTop: '#3d4c5c', skyHorizon: '#8fa1b3', fog: '#7e90a1', fogDensity: 0.0042, ground: '#3b4a39', road: '#2a2d32', sunColor: '#dbe4ed', sunIntensity: 1.1, ambient: '#738291', scenery: 'pines', weather: 'clear', night: false },
    { name: 'Twilight Circuit', skyTop: '#0d1526', skyHorizon: '#3b4a6b', fog: '#232f47', fogDensity: 0.0044, ground: '#1d2430', road: '#242830', sunColor: '#c2a6ff', sunIntensity: 0.7, ambient: '#41506b', scenery: 'buildings', weather: 'night', night: true }
  ];

  // 10 Distinct Realistic Police Vehicle Classes (changing every 10 levels from Level 11 to 100)
  const POLICE_CLASSES = [
    { tier: 1, levels: '11-20', name: 'Crown Patrol Sedan', color: '#111827', accent: '#f8fafc', width: 2.0, length: 4.6, height: 1.45, speedMult: 0.96, hp: 1, style: 'sedan' },
    { tier: 2, levels: '21-30', name: 'Highway Interceptor Coupe', color: '#0f172a', accent: '#e2e8f0', width: 2.05, length: 4.7, height: 1.32, speedMult: 1.00, hp: 1, style: 'coupe' },
    { tier: 3, levels: '31-40', name: 'Tactical Pursuit SUV', color: '#1e293b', accent: '#cbd5e1', width: 2.25, length: 5.0, height: 1.85, speedMult: 1.02, hp: 2, style: 'suv' },
    { tier: 4, levels: '41-50', name: 'SWAT Armored Van', color: '#18181b', accent: '#94a3b8', width: 2.4, length: 5.5, height: 2.2, speedMult: 1.03, hp: 2, style: 'van' },
    { tier: 5, levels: '51-60', name: 'V8 Pursuit Charger', color: '#0c192c', accent: '#f1f5f9', width: 2.1, length: 4.9, height: 1.4, speedMult: 1.05, hp: 2, style: 'muscle' },
    { tier: 6, levels: '61-70', name: 'Heavy Riot Enforcer Truck', color: '#1f2937', accent: '#d97706', width: 2.55, length: 6.0, height: 2.45, speedMult: 1.06, hp: 3, style: 'truck' },
    { tier: 7, levels: '71-80', name: 'Unmarked Stealth Enforcer', color: '#111318', accent: '#475569', width: 2.08, length: 4.75, height: 1.3, speedMult: 1.08, hp: 3, style: 'super' },
    { tier: 8, levels: '81-90', name: 'Titan Armored Juggernaut', color: '#1c1917', accent: '#b91c1c', width: 2.6, length: 6.1, height: 2.35, speedMult: 1.10, hp: 3, style: 'truck' },
    { tier: 9, levels: '91-95', name: 'Federal V12 Interceptor', color: '#0f172a', accent: '#d4af37', width: 2.15, length: 4.9, height: 1.28, speedMult: 1.12, hp: 4, style: 'super' },
    { tier: 10, levels: '96-100', name: 'Apex Taskforce Dreadnought', color: '#18181b', accent: '#dc2626', width: 2.65, length: 6.3, height: 2.4, speedMult: 1.15, hp: 4, style: 'truck' }
  ];

  const RANKS = [
    'Street Rookie', 'Highway Drifter', 'Asphalt Hunter', 'Turbo Outlaw', 'GT Contender',
    'Apex Predator', 'Midnight Legend', 'Pursuit Breaker', 'Pro Motorsport Ace', 'Blackswan Grand Champion'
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
    const unlockedCount = Math.min(allWeapons.length, Math.max(7, levelNum));
    const pool = allWeapons.slice(0, unlockedCount);
    const chosen = [];
    if (levelNum <= allWeapons.length) {
      chosen.push(allWeapons[levelNum - 1].id);
    }
    const sigIds = ['rocket_launcher', 'invisibility', 'wings', 'jump', 'auto_align', 'speed_drain', 'net_trap'];
    const sig1 = sigIds[(levelNum - 1) % sigIds.length];
    const sig2 = sigIds[(levelNum + 2) % sigIds.length];
    if (!chosen.includes(sig1)) chosen.push(sig1);
    if (!chosen.includes(sig2)) chosen.push(sig2);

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
    const targetDurationSec = 185 + ((i * 7) % 51);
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
