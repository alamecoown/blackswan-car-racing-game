// Blackswan Car Racing - 10 Car Models, Colors, 5 Upgrade Parts, Strict Stat Caps & Economy
(function (global) {
  'use strict';

  const CAR_COLORS = [
    { id: 'cyber_cyan', name: 'Cyber Cyan', hex: '#00f5ff', accent: '#0284c7' },
    { id: 'neon_pink', name: 'Neon Magenta', hex: '#ff007f', accent: '#be185d' },
    { id: 'solar_gold', name: 'Solar Gold', hex: '#ffd700', accent: '#b45309' },
    { id: 'crimson_fury', name: 'Crimson Fury', hex: '#ef4444', accent: '#991b1b' },
    { id: 'phantom_purple', name: 'Phantom Purple', hex: '#a855f7', accent: '#6b21a8' },
    { id: 'toxic_lime', name: 'Toxic Lime', hex: '#84cc16', accent: '#3f6212' },
    { id: 'stealth_obsidian', name: 'Stealth Obsidian', hex: '#1e293b', accent: '#00f5ff' },
    { id: 'arctic_pearl', name: 'Arctic Pearl', hex: '#f8fafc', accent: '#38bdf8' },
    { id: 'inferno_orange', name: 'Inferno Orange', hex: '#f97316', accent: '#9a3412' },
    { id: 'emerald_viper', name: 'Emerald Viper', hex: '#10b981', accent: '#065f46' }
  ];

  // 10 distinct car models with realistic class trade-offs (no car can ever hit 100% on all 4 stats)
  const CAR_MODELS = [
    {
      id: 'bs_gt_starter', name: 'Blackswan Street GT', classLabel: 'Street', price: 0, baseTier: 1,
      baseStats: { torque: 42, topSpeed: 44, avgSpeed: 46, booster: 40 },
      caps:      { torque: 88, topSpeed: 90, avgSpeed: 91, booster: 86 },
      defaultColor: '#00f5ff', style: 'coupe'
    },
    {
      id: 'bs_viper_rs', name: 'Neon Viper RS', classLabel: 'Sport', price: 18000, baseTier: 6,
      baseStats: { torque: 52, topSpeed: 54, avgSpeed: 50, booster: 48 },
      caps:      { torque: 94, topSpeed: 93, avgSpeed: 89, booster: 90 },
      defaultColor: '#ff007f', style: 'sport'
    },
    {
      id: 'bs_drift_x', name: 'Tokyo Drift X', classLabel: 'Drift', price: 45000, baseTier: 12,
      baseStats: { torque: 60, topSpeed: 52, avgSpeed: 58, booster: 55 },
      caps:      { torque: 98, topSpeed: 89, avgSpeed: 94, booster: 92 },
      defaultColor: '#facc15', style: 'coupe'
    },
    {
      id: 'bs_phantom_v8', name: 'Phantom V8 Muscle', classLabel: 'Muscle', price: 120000, baseTier: 20,
      baseStats: { torque: 68, topSpeed: 60, avgSpeed: 54, booster: 62 },
      caps:      { torque: 99, topSpeed: 92, avgSpeed: 87, booster: 95 },
      defaultColor: '#ef4444', style: 'muscle'
    },
    {
      id: 'bs_cyber_gt4', name: 'Cyber GT-400', classLabel: 'Super', price: 350000, baseTier: 30,
      baseStats: { torque: 62, topSpeed: 72, avgSpeed: 68, booster: 58 },
      caps:      { torque: 92, topSpeed: 98, avgSpeed: 95, booster: 88 },
      defaultColor: '#a855f7', style: 'super'
    },
    {
      id: 'bs_dubai_apex', name: 'Dubai Apex V10', classLabel: 'Super', price: 950000, baseTier: 42,
      baseStats: { torque: 66, topSpeed: 76, avgSpeed: 72, booster: 66 },
      caps:      { torque: 94, topSpeed: 99, avgSpeed: 95, booster: 91 },
      defaultColor: '#ffd700', style: 'super'
    },
    {
      id: 'bs_valkyrie_ev', name: 'Valkyrie Quantum EV', classLabel: 'Hyper', price: 2800000, baseTier: 55,
      baseStats: { torque: 78, topSpeed: 74, avgSpeed: 76, booster: 70 },
      caps:      { torque: 99, topSpeed: 94, avgSpeed: 96, booster: 90 },
      defaultColor: '#10b981', style: 'hyper'
    },
    {
      id: 'bs_solaris_f1', name: 'Solaris Hyper-F1', classLabel: 'Hyper', price: 8500000, baseTier: 68,
      baseStats: { torque: 72, topSpeed: 84, avgSpeed: 80, booster: 72 },
      caps:      { torque: 93, topSpeed: 99, avgSpeed: 97, booster: 91 },
      defaultColor: '#f97316', style: 'f1'
    },
    {
      id: 'bs_nebula_x', name: 'Nebula Stealth Proto', classLabel: 'Prototype', price: 25000000, baseTier: 80,
      baseStats: { torque: 76, topSpeed: 82, avgSpeed: 78, booster: 84 },
      caps:      { torque: 95, topSpeed: 96, avgSpeed: 92, booster: 99 },
      defaultColor: '#38bdf8', style: 'hyper'
    },
    {
      id: 'bs_blackswan_omega', name: 'Blackswan Omega X1', classLabel: 'Apex Legend', price: 80000000, baseTier: 90,
      baseStats: { torque: 82, topSpeed: 86, avgSpeed: 82, booster: 82 },
      caps:      { torque: 97, topSpeed: 99, avgSpeed: 95, booster: 96 },
      defaultColor: '#00f5ff', style: 'f1'
    }
  ];

  const UPGRADE_PARTS = [
    { id: 'speed', name: 'Speed & Aero Kit', icon: '🏎️', desc: 'Increases Top Speed & aerodynamics' },
    { id: 'engine', name: 'Engine & Turbo', icon: '⚙️', desc: 'Increases Torque & acceleration' },
    { id: 'transmission', name: 'Transmission', icon: '🔧', desc: 'Increases Average Speed & gear shift' },
    { id: 'body', name: 'Body & Nitro Tank', icon: '🛡️', desc: 'Increases Armor & 3X Booster Capacity' },
    { id: 'color', name: 'Pro Paint & Coating', icon: '🎨', desc: 'Nano-coat finish & weapon mount sync' }
  ];

  /**
   * Computes car stats (0..99) with HARD RULE:
   * All 4 stats (torque, topSpeed, avgSpeed, booster) can NEVER be 100% simultaneously!
   * Even at max upgrades, realistic trade-offs keep total <= 376/400 and each stat <= cap (max 99).
   */
  function computeCarStats(carId, upgrades) {
    const model = CAR_MODELS.find(c => c.id === carId) || CAR_MODELS[0];
    const u = upgrades || { speed: 0, engine: 0, transmission: 0, body: 0, color: 0 };

    // Each part can be upgraded up to level 25
    const sRatio = Math.min(1, (u.speed || 0) / 25);
    const eRatio = Math.min(1, (u.engine || 0) / 25);
    const tRatio = Math.min(1, (u.transmission || 0) / 25);
    const bRatio = Math.min(1, (u.body || 0) / 25);
    const cRatio = Math.min(1, (u.color || 0) / 25);

    let torque   = Math.round(model.baseStats.torque   + (model.caps.torque   - model.baseStats.torque)   * (eRatio * 0.78 + tRatio * 0.14 + cRatio * 0.08));
    let topSpeed = Math.round(model.baseStats.topSpeed + (model.caps.topSpeed - model.baseStats.topSpeed) * (sRatio * 0.78 + eRatio * 0.14 + cRatio * 0.08));
    let avgSpeed = Math.round(model.baseStats.avgSpeed + (model.caps.avgSpeed - model.baseStats.avgSpeed) * (tRatio * 0.74 + sRatio * 0.18 + cRatio * 0.08));
    let booster  = Math.round(model.baseStats.booster  + (model.caps.booster  - model.baseStats.booster)  * (bRatio * 0.80 + cRatio * 0.20));

    // Hard cap each individual stat strictly <= 99 (and model cap)
    torque   = Math.min(99, model.caps.torque, torque);
    topSpeed = Math.min(99, model.caps.topSpeed, topSpeed);
    avgSpeed = Math.min(99, model.caps.avgSpeed, avgSpeed);
    booster  = Math.min(99, model.caps.booster, booster);

    // Trade-off enforcement: if all 4 are >= 95, trim the lowest-priority stat so no car is maxed across the board
    const sum = torque + topSpeed + avgSpeed + booster;
    if (sum > 376) {
      const excess = sum - 376;
      booster = Math.max(70, booster - Math.ceil(excess / 2));
      avgSpeed = Math.max(70, avgSpeed - Math.floor(excess / 2));
    }

    // Modification Tier (1..100) determines whether weapons attach on Level X
    const totalUpgrades = (u.speed || 0) + (u.engine || 0) + (u.transmission || 0) + (u.body || 0) + (u.color || 0);
    const modTier = Math.min(100, Math.max(1, model.baseTier + Math.floor(totalUpgrades * 1.15)));

    return { torque, topSpeed, avgSpeed, booster, modTier };
  }

  /**
   * Level win reward: starts at $500 on Level 1 and doubles every level: 500 * 2^(level-1)
   * Uses pure JS Number safely up to 2^100 (~6.3e32) with compact formatting.
   */
  function getLevelWinReward(levelNum) {
    return 500 * Math.pow(2, Math.max(0, levelNum - 1));
  }

  /**
   * Upgrade part cost: affordable for Levels 1-10, then scales steeply after Level 10
   * so players must strategize upgrades carefully.
   */
  function getUpgradeCost(partId, currentLevel, carBaseTier) {
    const base = partId === 'color' ? 650 : 1100;
    const tierMult = 1 + (carBaseTier || 1) * 0.22;
    if (currentLevel < 4) {
      return Math.round(base * tierMult * Math.pow(1.55, currentLevel));
    }
    // Steep scaling for mid/late-game levels
    return Math.round(base * tierMult * Math.pow(1.92, currentLevel));
  }

  /**
   * Formats huge virtual dollar amounts cleanly without overflow ($500, $12.5K, $4.2M, $1.8B, $9.4T, etc.)
   */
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
