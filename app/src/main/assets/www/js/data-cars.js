// Blackswan Car Racing v2.0 - 10 Car Models, Realistic Metallic Paints, 5 Upgrade Parts & Strict Stat Caps
(function (global) {
  'use strict';

  const CAR_COLORS = [
    { id: 'crimson_red', name: 'Motorsport Crimson', hex: '#b91c1c', accent: '#7f1d1d' },
    { id: 'gunmetal_grey', name: 'Gunmetal Grey', hex: '#4b5563', accent: '#1f2937' },
    { id: 'obsidian_black', name: 'Obsidian Black', hex: '#181a20', accent: '#374151' },
    { id: 'midnight_blue', name: 'Midnight Blue', hex: '#1e3a5f', accent: '#0f172a' },
    { id: 'pearl_white', name: 'Pearl White', hex: '#e5e7eb', accent: '#9ca3af' },
    { id: 'racing_silver', name: 'Racing Silver', hex: '#9ca3af', accent: '#4b5563' },
    { id: 'british_green', name: 'British Racing Green', hex: '#14532d', accent: '#052e16' },
    { id: 'burnt_orange', name: 'Burnt Orange', hex: '#c2410c', accent: '#7c2d12' },
    { id: 'matte_charcoal', name: 'Matte Charcoal', hex: '#27272a', accent: '#52525b' },
    { id: 'champagne_gold', name: 'Champagne Gold', hex: '#b89b5e', accent: '#785e2a' }
  ];

  // 10 distinct car models with realistic class trade-offs (no car can ever hit 100% on all 4 stats)
  const CAR_MODELS = [
    {
      id: 'bs_gt_starter', name: 'Blackswan Street GT', classLabel: 'Street Coupe', price: 0, baseTier: 1,
      baseStats: { torque: 42, topSpeed: 44, avgSpeed: 46, booster: 40 },
      caps:      { torque: 88, topSpeed: 90, avgSpeed: 91, booster: 86 },
      defaultColor: '#b91c1c', style: 'coupe'
    },
    {
      id: 'bs_viper_rs', name: 'Viper RS-350', classLabel: 'Sport GT', price: 18000, baseTier: 6,
      baseStats: { torque: 52, topSpeed: 54, avgSpeed: 50, booster: 48 },
      caps:      { torque: 94, topSpeed: 93, avgSpeed: 89, booster: 90 },
      defaultColor: '#1e3a5f', style: 'sport'
    },
    {
      id: 'bs_drift_x', name: 'Touge Spec-R', classLabel: 'Tuner Drift', price: 45000, baseTier: 12,
      baseStats: { torque: 60, topSpeed: 52, avgSpeed: 58, booster: 55 },
      caps:      { torque: 98, topSpeed: 89, avgSpeed: 94, booster: 92 },
      defaultColor: '#9ca3af', style: 'coupe'
    },
    {
      id: 'bs_phantom_v8', name: 'Phantom V8 Muscle', classLabel: 'American Muscle', price: 120000, baseTier: 20,
      baseStats: { torque: 68, topSpeed: 60, avgSpeed: 54, booster: 62 },
      caps:      { torque: 99, topSpeed: 92, avgSpeed: 87, booster: 95 },
      defaultColor: '#181a20', style: 'muscle'
    },
    {
      id: 'bs_cyber_gt4', name: 'Diablo GT-400', classLabel: 'Supercar', price: 350000, baseTier: 30,
      baseStats: { torque: 62, topSpeed: 72, avgSpeed: 68, booster: 58 },
      caps:      { torque: 92, topSpeed: 98, avgSpeed: 95, booster: 88 },
      defaultColor: '#c2410c', style: 'super'
    },
    {
      id: 'bs_dubai_apex', name: 'Dubai Apex V10', classLabel: 'Exotic GT', price: 950000, baseTier: 42,
      baseStats: { torque: 66, topSpeed: 76, avgSpeed: 72, booster: 66 },
      caps:      { torque: 94, topSpeed: 99, avgSpeed: 95, booster: 91 },
      defaultColor: '#b89b5e', style: 'super'
    },
    {
      id: 'bs_valkyrie_ev', name: 'Valkyrie Twin-Turbo', classLabel: 'Hypercar', price: 2800000, baseTier: 55,
      baseStats: { torque: 78, topSpeed: 74, avgSpeed: 76, booster: 70 },
      caps:      { torque: 99, topSpeed: 94, avgSpeed: 96, booster: 90 },
      defaultColor: '#14532d', style: 'hyper'
    },
    {
      id: 'bs_solaris_f1', name: 'Solaris LeMans F1', classLabel: 'Track Hyper', price: 8500000, baseTier: 68,
      baseStats: { torque: 72, topSpeed: 84, avgSpeed: 80, booster: 72 },
      caps:      { torque: 93, topSpeed: 99, avgSpeed: 97, booster: 91 },
      defaultColor: '#e5e7eb', style: 'f1'
    },
    {
      id: 'bs_nebula_x', name: 'Stealth Carbon Proto', classLabel: 'Prototype', price: 25000000, baseTier: 80,
      baseStats: { torque: 76, topSpeed: 82, avgSpeed: 78, booster: 84 },
      caps:      { torque: 95, topSpeed: 96, avgSpeed: 92, booster: 99 },
      defaultColor: '#27272a', style: 'hyper'
    },
    {
      id: 'bs_blackswan_omega', name: 'Blackswan Omega X1', classLabel: 'Apex Legend', price: 80000000, baseTier: 90,
      baseStats: { torque: 82, topSpeed: 86, avgSpeed: 82, booster: 82 },
      caps:      { torque: 97, topSpeed: 99, avgSpeed: 95, booster: 96 },
      defaultColor: '#4b5563', style: 'f1'
    }
  ];

  const UPGRADE_PARTS = [
    { id: 'speed', name: 'Aero & Top Speed Kit', icon: '🏎️', desc: 'Carbon wing, splitter & top speed tuning' },
    { id: 'engine', name: 'Twin-Turbo Engine', icon: '⚙️', desc: 'Forged internals, torque & acceleration' },
    { id: 'transmission', name: '7-Speed Race Gearbox', icon: '🔧', desc: 'Shorter gear ratios & higher average speed' },
    { id: 'body', name: 'Chassis Armor & Nitro', icon: '🛡️', desc: 'Reinforced rollcage & 3X Booster tank' },
    { id: 'color', name: 'Ceramic Paint & Mounts', icon: '🎨', desc: 'Metallic ceramic coat & weapon rail sync' }
  ];

  function computeCarStats(carId, upgrades) {
    const model = CAR_MODELS.find(c => c.id === carId) || CAR_MODELS[0];
    const u = upgrades || { speed: 0, engine: 0, transmission: 0, body: 0, color: 0 };

    const sRatio = Math.min(1, (u.speed || 0) / 25);
    const eRatio = Math.min(1, (u.engine || 0) / 25);
    const tRatio = Math.min(1, (u.transmission || 0) / 25);
    const bRatio = Math.min(1, (u.body || 0) / 25);
    const cRatio = Math.min(1, (u.color || 0) / 25);

    let torque   = Math.round(model.baseStats.torque   + (model.caps.torque   - model.baseStats.torque)   * (eRatio * 0.78 + tRatio * 0.14 + cRatio * 0.08));
    let topSpeed = Math.round(model.baseStats.topSpeed + (model.caps.topSpeed - model.baseStats.topSpeed) * (sRatio * 0.78 + eRatio * 0.14 + cRatio * 0.08));
    let avgSpeed = Math.round(model.baseStats.avgSpeed + (model.caps.avgSpeed - model.baseStats.avgSpeed) * (tRatio * 0.74 + sRatio * 0.18 + cRatio * 0.08));
    let booster  = Math.round(model.baseStats.booster  + (model.caps.booster  - model.baseStats.booster)  * (bRatio * 0.80 + cRatio * 0.20));

    torque   = Math.min(99, model.caps.torque, torque);
    topSpeed = Math.min(99, model.caps.topSpeed, topSpeed);
    avgSpeed = Math.min(99, model.caps.avgSpeed, avgSpeed);
    booster  = Math.min(99, model.caps.booster, booster);

    const sum = torque + topSpeed + avgSpeed + booster;
    if (sum > 376) {
      const excess = sum - 376;
      booster = Math.max(70, booster - Math.ceil(excess / 2));
      avgSpeed = Math.max(70, avgSpeed - Math.floor(excess / 2));
    }

    const totalUpgrades = (u.speed || 0) + (u.engine || 0) + (u.transmission || 0) + (u.body || 0) + (u.color || 0);
    const modTier = Math.min(100, Math.max(1, model.baseTier + Math.floor(totalUpgrades * 1.15)));

    return { torque, topSpeed, avgSpeed, booster, modTier };
  }

  function getLevelWinReward(levelNum) {
    return 500 * Math.pow(2, Math.max(0, levelNum - 1));
  }

  function getUpgradeCost(partId, currentLevel, carBaseTier) {
    const base = partId === 'color' ? 650 : 1100;
    const tierMult = 1 + (carBaseTier || 1) * 0.22;
    if (currentLevel < 4) {
      return Math.round(base * tierMult * Math.pow(1.55, currentLevel));
    }
    return Math.round(base * tierMult * Math.pow(1.92, currentLevel));
  }

  function formatMoney(amount) {
    if (!Number.isFinite(amount) || amount < 0) return '$0';
    if (amount < 1000) return '$' + Math.floor(amount).toLocaleString();
    const suffixes = ['', 'K', 'M', 'B', 'T', 'Qa', 'Qi', 'Sx', 'Sp', 'Oc', 'No', 'Dc'];
    const exp = Math.min(suffixes.length - 1, Math.floor(Math.log10(amount) / 3));
    const scaled = amount / Math.pow(10, exp * 3);
    const fixed = scaled >= 100 ? scaled.toFixed(0) : scaled >= 10 ? scaled.toFixed(1) : scaled.toFixed(2);
    return '$' + fixed.replace(/\.0+$/, '') + suffixes[exp];
  }

  global.BS_CAR_COLORS = CAR_COLORS;
  global.BS_CAR_MODELS = CAR_MODELS;
  global.BS_UPGRADE_PARTS = UPGRADE_PARTS;
  global.BS_computeCarStats = computeCarStats;
  global.BS_getLevelWinReward = getLevelWinReward;
  global.BS_getUpgradeCost = getUpgradeCost;
  global.BS_formatMoney = formatMoney;
})(window);
