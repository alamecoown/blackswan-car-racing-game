// Blackswan Car Racing v3.0 - High-Res Tactical Weapon Icon & 3D Road Billboard Generator
(function (global) {
  'use strict';

  const SHORT_LABELS = {
    rocket_launcher: 'ROCKET',
    invisibility: 'INVISIBLE',
    wings: 'SKY WINGS',
    jump: 'JUMP 2ND',
    auto_align: 'AUTO-ALIGN',
    speed_drain: 'SLOW-MO',
    net_trap: 'NET TRAP',
    emp_pulse: 'EMP PULSE',
    oil_slick: 'OIL SLICK',
    laser_beam: 'LASER',
    shield_dome: 'SHIELD',
    spike_strip: 'SPIKES',
    freeze_ray: 'FREEZE',
    sonic_boom: 'SONIC',
    plasma_mine: 'MINE',
    magnet_pull: 'MAGNET',
    chain_lightning: 'LIGHTNING',
    smoke_screen: 'SMOKE',
    railgun: 'RAILGUN',
    saw_blades: 'BLADES',
    hologram_decoy: 'DECOY',
    acid_trail: 'ACID',
    shockwave_ram: 'RAM ARMOR',
    homing_drones: 'DRONES',
    time_warp: 'TIME WARP',
    turbo_vortex: 'VORTEX',
    fire_trail: 'FIRE TRAIL',
    ice_wall: 'ICE WALL',
    cyber_hack: 'HACK',
    bouncer_bumper: 'BOUNCER',
    vortex_cannon: 'VORTEX',
    twin_turrets: 'TURRETS',
    mortar_strike: 'MORTAR',
    phase_dash: 'PHASE',
    energy_whip: 'WHIP',
    nano_repair: 'REPAIR',
    overdrive_core: 'OVERDRIVE',
    flashbang: 'FLASH',
    stasis_field: 'STASIS',
    cluster_missiles: 'CLUSTER',
    grapple_hook: 'GRAPPLE',
    earthquake_slam: 'SEISMIC',
    solar_flare: 'SOLAR',
    phantom_clone: 'PHANTOM',
    cryo_mines: 'CRYO MINE',
    quantum_blink: 'WARP 2ND',
    thermal_seeker: 'SEEKER',
    ion_beam: 'ION BEAM',
    gravity_well: 'GRAVITY',
    nitro_syphon: 'SYPHON',
    rail_shield: 'ARMOR',
    acid_rain: 'ACID RAIN',
    pulse_grenade: 'GRENADE',
    mirror_shield: 'MIRROR',
    hyper_drill: 'DRILL'
  };

  function drawTacticalGlyph(ctx, effectType, color) {
    ctx.save();
    ctx.translate(128, 102);
    ctx.strokeStyle = '#ffffff';
    ctx.fillStyle = color || '#e63946';
    ctx.lineWidth = 6;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';

    if (effectType === 'rocket' || effectType === 'cluster') {
      // Unmistakable Rocket Launcher / Missile Silhouette
      ctx.rotate(-0.45);
      ctx.fillStyle = '#f8fafc';
      ctx.beginPath();
      ctx.moveTo(0, -56); ctx.lineTo(20, -24); ctx.lineTo(20, 30); ctx.lineTo(-20, 30); ctx.lineTo(-20, -24);
      ctx.closePath(); ctx.fill(); ctx.stroke();
      // Red warhead nose
      ctx.fillStyle = '#e63946';
      ctx.beginPath(); ctx.moveTo(0, -56); ctx.lineTo(18, -26); ctx.lineTo(-18, -26); ctx.closePath(); ctx.fill();
      // Tail fins
      ctx.beginPath();
      ctx.moveTo(-20, 10); ctx.lineTo(-36, 36); ctx.lineTo(-20, 30);
      ctx.moveTo(20, 10); ctx.lineTo(36, 36); ctx.lineTo(20, 30);
      ctx.fill();
      // Exhaust flame
      ctx.fillStyle = '#f59e0b';
      ctx.beginPath(); ctx.moveTo(-12, 32); ctx.lineTo(0, 58); ctx.lineTo(12, 32); ctx.closePath(); ctx.fill();
    } else if (effectType === 'invisible') {
      // Ghosted Translucent Car Silhouette
      ctx.globalAlpha = 0.72;
      ctx.setLineDash([8, 6]);
      ctx.strokeStyle = '#cbd5e1';
      ctx.fillStyle = 'rgba(148,163,184,0.35)';
      ctx.beginPath();
      ctx.roundRect(-42, -16, 84, 34, 10);
      ctx.fill(); ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(-24, -16); ctx.lineTo(-14, -38); ctx.lineTo(18, -38); ctx.lineTo(28, -16);
      ctx.closePath(); ctx.fill(); ctx.stroke();
      ctx.setLineDash([]);
      ctx.globalAlpha = 1;
      // Eye / Ghost gleam
      ctx.fillStyle = '#38bdf8';
      ctx.beginPath(); ctx.arc(-16, 2, 7, 0, Math.PI * 2); ctx.arc(16, 2, 7, 0, Math.PI * 2); ctx.fill();
    } else if (effectType === 'wings') {
      // Spread Carbon Jet Wings
      ctx.fillStyle = '#38bdf8';
      ctx.beginPath();
      ctx.moveTo(0, -10); ctx.lineTo(-68, -42); ctx.lineTo(-54, 18); ctx.lineTo(-10, 12);
      ctx.lineTo(0, 26); ctx.lineTo(10, 12); ctx.lineTo(54, 18); ctx.lineTo(68, -42);
      ctx.closePath(); ctx.fill(); ctx.stroke();
    } else if (effectType === 'jump_second') {
      // Upward Double Chevron Leap Arrow + "2ND"
      ctx.strokeStyle = '#facc15';
      ctx.lineWidth = 10;
      ctx.beginPath();
      ctx.moveTo(-34, 18); ctx.lineTo(0, -22); ctx.lineTo(34, 18);
      ctx.moveTo(-28, 42); ctx.lineTo(0, 8); ctx.lineTo(28, 42);
      ctx.stroke();
      ctx.fillStyle = '#ffffff';
      ctx.font = '900 22px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText('2ND', 0, -32);
    } else if (effectType === 'auto_align') {
      // Steering Wheel + Center Lock Target
      ctx.strokeStyle = '#22c55e';
      ctx.lineWidth = 8;
      ctx.beginPath(); ctx.arc(0, 0, 42, 0, Math.PI * 2); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(-42, 0); ctx.lineTo(42, 0); ctx.moveTo(0, 0); ctx.lineTo(0, 42); ctx.stroke();
      ctx.fillStyle = '#ffffff';
      ctx.beginPath(); ctx.arc(0, 0, 11, 0, Math.PI * 2); ctx.fill();
    } else if (effectType === 'slow_nearby' || effectType === 'freeze') {
      // Chrono Clock / Freeze Crystal
      ctx.strokeStyle = '#38bdf8';
      ctx.lineWidth = 7;
      ctx.beginPath(); ctx.arc(0, 0, 42, 0, Math.PI * 2); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, -26); ctx.moveTo(0, 0); ctx.lineTo(22, 12); ctx.stroke();
    } else if (effectType === 'net_trap') {
      // Crossed Tactical Energy Net Grid
      ctx.strokeStyle = '#f43f5e';
      ctx.lineWidth = 5;
      for (let i = -36; i <= 36; i += 18) {
        ctx.beginPath(); ctx.moveTo(i, -40); ctx.lineTo(i, 40); ctx.stroke();
        ctx.beginPath(); ctx.moveTo(-40, i); ctx.lineTo(40, i); ctx.stroke();
      }
      ctx.strokeStyle = '#ffffff';
      ctx.strokeRect(-40, -40, 80, 80);
    } else if (effectType === 'shield') {
      // Heavy Armored Shield Crest
      ctx.fillStyle = '#0ea5e9';
      ctx.beginPath();
      ctx.moveTo(0, -48); ctx.lineTo(40, -28); ctx.lineTo(34, 18); ctx.lineTo(0, 50); ctx.lineTo(-34, 18); ctx.lineTo(-40, -28);
      ctx.closePath(); ctx.fill(); ctx.stroke();
    } else if (effectType === 'emp' || effectType === 'lightning') {
      // High-Voltage Lightning Bolt
      ctx.fillStyle = '#facc15';
      ctx.beginPath();
      ctx.moveTo(12, -52); ctx.lineTo(-28, 4); ctx.lineTo(2, 4); ctx.lineTo(-14, 52); ctx.lineTo(30, -8); ctx.lineTo(0, -8);
      ctx.closePath(); ctx.fill(); ctx.stroke();
    } else if (effectType === 'laser') {
      // Crosshair Laser Beam
      ctx.strokeStyle = '#ef4444';
      ctx.lineWidth = 8;
      ctx.beginPath(); ctx.moveTo(-46, 36); ctx.lineTo(46, -36); ctx.stroke();
      ctx.strokeStyle = '#ffffff';
      ctx.lineWidth = 4;
      ctx.beginPath(); ctx.arc(0, 0, 32, 0, Math.PI * 2); ctx.stroke();
    } else if (effectType === 'repair') {
      // Medical / Wrench Cross
      ctx.fillStyle = '#22c55e';
      ctx.fillRect(-14, -42, 28, 84);
      ctx.fillRect(-42, -14, 84, 28);
      ctx.strokeRect(-14, -42, 28, 84);
    } else {
      // Tactical Star / Gear Emblem for remaining specialty weapons
      ctx.fillStyle = color || '#f4a261';
      ctx.beginPath();
      for (let i = 0; i < 8; i++) {
        const a = (i * Math.PI) / 4;
        const r = i % 2 === 0 ? 44 : 22;
        if (i === 0) ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r);
        else ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
      }
      ctx.closePath(); ctx.fill(); ctx.stroke();
    }
    ctx.restore();
  }

  function renderIconCanvas(weapon) {
    const c = document.createElement('canvas');
    c.width = 256; c.height = 256;
    const ctx = c.getContext('2d');

    const col = (weapon && weapon.color) || '#e63946';
    const label = SHORT_LABELS[weapon.id] || weapon.name.split(' ')[0].toUpperCase().slice(0, 10);

    // Outer tactical circular badge
    const grad = ctx.createRadialGradient(128, 108, 18, 128, 108, 98);
    grad.addColorStop(0, 'rgba(24,28,38,0.96)');
    grad.addColorStop(1, 'rgba(10,12,18,0.92)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(128, 104, 88, 0, Math.PI * 2);
    ctx.fill();

    // High-contrast colored border ring
    ctx.strokeStyle = col;
    ctx.lineWidth = 10;
    ctx.beginPath();
    ctx.arc(128, 104, 88, 0, Math.PI * 2);
    ctx.stroke();

    // Crisp vector tactical glyph
    drawTacticalGlyph(ctx, weapon.effectType, col);

    // Bold readable label pill underneath
    ctx.fillStyle = '#0c0e12';
    ctx.strokeStyle = col;
    ctx.lineWidth = 4;
    ctx.beginPath();
    ctx.roundRect(14, 196, 228, 48, 12);
    ctx.fill();
    ctx.stroke();

    ctx.fillStyle = '#ffffff';
    ctx.font = '900 28px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(label, 128, 221);

    return c;
  }

  const texCache = {};
  const urlCache = {};

  function getWeaponTexture(weapon) {
    if (!weapon) return null;
    if (!texCache[weapon.id]) {
      const c = renderIconCanvas(weapon);
      const tex = new global.THREE.CanvasTexture(c);
      tex.needsUpdate = true;
      texCache[weapon.id] = tex;
    }
    return texCache[weapon.id];
  }

  function getWeaponDataUrl(weapon) {
    if (!weapon) return '';
    if (!urlCache[weapon.id]) {
      const c = renderIconCanvas(weapon);
      urlCache[weapon.id] = c.toDataURL ? c.toDataURL('image/png') : '';
    }
    return urlCache[weapon.id];
  }

  global.BS_WeaponIcons = {
    getWeaponTexture,
    getWeaponDataUrl,
    SHORT_LABELS
  };
})(window);
