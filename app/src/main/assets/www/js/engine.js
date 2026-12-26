// Blackswan Car Racing - 60 FPS Canvas Racing, Weapons, Police & Helicopter Engine
(function (global) {
  'use strict';

  class RacingEngine {
    constructor(canvas, callbacks) {
      this.canvas = canvas;
      this.ctx = canvas.getContext('2d');
      this.cb = callbacks || {};
      this.rafId = null;
      this.lastTime = 0;
      this.running = false;
      this.paused = false;

      // Controls
      this.keys = { left: false, right: false, boost: false };
      this.touchSteer = 0; // -1, 0, 1

      this.resetState();
    }

    resetState() {
      this.level = null;
      this.player = null;
      this.opponents = [];
      this.police = [];
      this.hurdles = [];
      this.pickups = [];
      this.projectiles = [];
      this.hazards = [];
      this.particles = [];
      this.bombs = [];
      this.helicopter = null;
      this.weatherParticles = [];

      this.elapsed = 0;
      this.countdown = 3.2; // 3..2..1..GO!
      this.lastCountdownInt = 4;
      this.finished = false;
      this.busted = false;
      this.bannerMsg = '';
      this.bannerColor = '#00f5ff';
      this.bannerTimer = 0;
      this.screenShake = 0;
      this.roadCurveOffset = 0;
      this.lockedTarget = null;
      this.mpSyncAccum = 0;
    }

    startRace(config) {
      // config: { levelObj, carModel, carColor, carStats, roster, profileId }
      this.stop();
      this.resetState();
      this.resize();

      this.level = config.levelObj;
      this.profileId = config.profileId || 'RACER';
      const stats = config.carStats;

      // Tune player base speed so a well-upgraded car finishes the 3-4 minute track right on target
      const baseCruise = 58 + (stats.topSpeed * 0.42) + (stats.avgSpeed * 0.28) + (this.level.level * 0.48);

      this.player = {
        id: this.profileId,
        name: config.displayName || this.profileId,
        x: 0, // normalized road lane position -1..1
        dist: 0,
        speed: 0,
        baseSpeed: baseCruise,
        accel: 24 + stats.torque * 0.35,
        color: config.carColor || config.carModel.defaultColor,
        style: config.carModel.style || 'sport',
        modTier: stats.modTier,
        hp: 100,
        maxHp: 100,
        // 3X Power Booster: 10 seconds max capacity
        boostGas: 10.0,
        maxBoostGas: 10.0,
        isBoosting: false,
        // Active weapon (~20 seconds)
        weapon: null,
        weaponTimer: 0,
        weaponCooldown: 0,
        // Effects
        stunTimer: 0,
        slowTimer: 0,
        invulnTimer: 0,
        wingHeight: 0,
        jumpHeight: 0,
        koCount: 0
      };

      // Spawn 9 opponents (from multiplayer roster or AI bots)
      const roster = (config.roster || []).filter(r => !r.isSelf).slice(0, 9);
      const aiColors = ['#ff007f', '#facc15', '#ef4444', '#a855f7', '#22c55e', '#f97316', '#38bdf8', '#ec4899', '#14b8a6'];
      for (let i = 0; i < 9; i++) {
        const entry = roster[i] || { id: 'AI_' + (i + 1), name: 'Racer_' + (i + 1), carColor: aiColors[i % aiColors.length], isHuman: false };
        const lanePos = ((i % 3) - 1) * 0.52;
        this.opponents.push({
          id: entry.id,
          name: entry.name,
          isHuman: !!entry.isHuman,
          x: lanePos,
          targetX: lanePos,
          dist: 18 + i * 24,
          speed: this.level.aiBaseSpeed * (0.94 + (i % 5) * 0.032),
          baseSpeed: this.level.aiBaseSpeed * (0.94 + (i % 5) * 0.032),
          color: entry.carColor || aiColors[i % aiColors.length],
          koTimer: 0,
          netTimer: 0,
          slowTimer: 0,
          freezeTimer: 0,
          laneTimer: 1 + Math.random() * 2
        });
      }

      // Initialize Police Chases (Levels 11-100)
      if (this.level.hasPolice && this.level.policeClass) {
        const pCount = this.level.level >= 60 ? 3 : 2;
        for (let i = 0; i < pCount; i++) {
          this.spawnPoliceCar(-40 - i * 85);
        }
      }

      // Initialize Police Helicopter (Levels 81-100)
      if (this.level.hasHelicopter) {
        this.helicopter = {
          x: 0,
          y: 0.16,
          dir: 1,
          rotorAngle: 0,
          bombTimer: 3.5
        };
      }

      // Populate initial road hurdles & weapon pickups ahead
      this.nextHurdleDist = 140;
      this.nextPickupDist = 90;
      this.populateTrackAhead();

      // Weather particles
      for (let i = 0; i < 45; i++) {
        this.weatherParticles.push({
          x: Math.random(),
          y: Math.random(),
          speed: 0.4 + Math.random() * 0.9,
          size: 1.5 + Math.random() * 2.5
        });
      }

      this.running = true;
      this.paused = false;
      this.lastTime = performance.now();
      global.BS_Sound.startRaceLoop();
      this.loop(this.lastTime);
    }

    spawnPoliceCar(relDist) {
      const pc = this.level.policeClass;
      this.police.push({
        x: (Math.random() - 0.5) * 1.2,
        dist: this.player.dist + relDist,
        speed: this.player.baseSpeed * pc.speedMult,
        hp: pc.hp,
        maxHp: pc.hp,
        cls: pc,
        koTimer: 0,
        slowTimer: 0,
        netTimer: 0,
        sirenPhase: Math.random() * 6.28
      });
    }

    populateTrackAhead() {
      const horizon = this.player.dist + 1600;
      const trackLen = this.level.trackLengthMeters;

      while (this.nextHurdleDist < horizon && this.nextHurdleDist < trackLen - 120) {
        const types = ['barrier', 'cones', 'laser_gate'];
        this.hurdles.push({
          dist: this.nextHurdleDist,
          x: (Math.random() * 1.5) - 0.75,
          type: types[Math.floor(Math.random() * types.length)],
          hit: false
        });
        const gap = Math.max(85, 220 - this.level.hurdleDensity * 115) + Math.random() * 90;
        this.nextHurdleDist += gap;
      }

      while (this.nextPickupDist < horizon && this.nextPickupDist < trackLen - 150) {
        const pool = this.level.weapons;
        const wId = pool[Math.floor(Math.random() * pool.length)];
        const weaponObj = global.BS_WEAPON_MAP[wId] || global.BS_WEAPONS[0];
        this.pickups.push({
          dist: this.nextPickupDist,
          x: (Math.random() * 1.45) - 0.725,
          weapon: weaponObj,
          collected: false,
          pulse: Math.random() * 6.28
        });
        this.nextPickupDist += 155 + Math.random() * 110;
      }
    }

    resize() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const rect = this.canvas.getBoundingClientRect();
      const w = Math.max(320, Math.floor(rect.width || window.innerWidth));
      const h = Math.max(320, Math.floor(rect.height || window.innerHeight));
      this.canvas.width = Math.floor(w * dpr);
      this.canvas.height = Math.floor(h * dpr);
      this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      this.viewW = w;
      this.viewH = h;
    }

    setPaused(val) {
      this.paused = !!val;
      if (this.paused) {
        global.BS_Sound.stopRaceLoop();
      } else if (this.running && !this.finished) {
        global.BS_Sound.startRaceLoop();
        this.lastTime = performance.now();
      }
    }

    stop() {
      this.running = false;
      if (this.rafId) {
        cancelAnimationFrame(this.rafId);
        this.rafId = null;
      }
      global.BS_Sound.stopRaceLoop();
    }

    showBanner(msg, color, duration) {
      this.bannerMsg = msg;
      this.bannerColor = color || '#00f5ff';
      this.bannerTimer = duration || 2.6;
    }

    // Triggered by on-screen ACTION button or Space key
    triggerAction() {
      if (!this.running || this.paused || this.countdown > 0 || this.finished) return;
      const p = this.player;
      if (!p.weapon) {
        this.showBanner('Drive over a road weapon icon to arm your car!', '#94a3b8', 1.6);
        return;
      }
      if (p.weaponCooldown > 0) return;

      const w = p.weapon;
      p.weaponCooldown = Math.max(0.45, w.cooldown || 1.2);
      global.BS_Sound.playWeaponFire(w.effectType);
      if (window.AndroidBridge && window.AndroidBridge.vibrate) window.AndroidBridge.vibrate(35);

      const eff = w.effectType;
      if (eff === 'rocket' || eff === 'cluster') {
        const lanes = eff === 'cluster' ? [-0.28, 0, 0.28] : [0];
        lanes.forEach(off => {
          this.projectiles.push({
            type: 'rocket',
            x: p.x + off,
            dist: p.dist + 16,
            speed: p.speed + 190,
            color: w.color,
            target: this.lockedTarget,
            life: 2.2
          });
        });
        this.showBanner(w.icon + ' ' + w.name + ' FIRED!', w.color, 1.2);
      } else if (eff === 'laser' || eff === 'lightning') {
        this.projectiles.push({
          type: eff,
          x: p.x,
          dist: p.dist + 10,
          target: this.lockedTarget,
          color: w.color,
          life: 0.35
        });
        if (this.lockedTarget) {
          this.hitTarget(this.lockedTarget, eff === 'lightning' ? 'emp' : 'ko', w.color);
          if (eff === 'lightning') {
            // Chain to up to 2 more nearby cars
            const extras = this.getAllTargets().filter(t => t !== this.lockedTarget && Math.abs(t.dist - p.dist) < 160).slice(0, 2);
            extras.forEach(t => this.hitTarget(t, 'emp', w.color));
          }
        }
        this.showBanner(w.icon + ' ' + w.name + ' STRIKE!', w.color, 1.2);
      } else if (eff === 'net_trap' || eff === 'freeze') {
        this.projectiles.push({
          type: eff,
          x: p.x,
          dist: p.dist + 16,
          speed: p.speed + 180,
          color: w.color,
          target: this.lockedTarget,
          life: 2.0
        });
        this.showBanner(w.icon + ' ' + w.name + ' LAUNCHED!', w.color, 1.2);
      } else if (eff === 'jump_second') {
        const pos = this.getPlayerPosition();
        p.jumpHeight = 1.0;
        if (pos > 2) {
          const sorted = this.opponents.slice().sort((a, b) => b.dist - a.dist);
          const secondCar = sorted[1] || sorted[0];
          if (secondCar && secondCar.dist > p.dist) {
            p.dist = secondCar.dist + 18;
            this.showBanner('🦘 HYPER JUMP! TELEPORTED TO 2ND PLACE!', '#facc15', 2.4);
          } else {
            p.dist += 140;
            this.showBanner('🦘 HYPER JUMP SURGE!', '#facc15', 1.8);
          }
        } else {
          p.dist += 110;
          this.showBanner('🦘 HYPER JUMP BOOST!', '#facc15', 1.6);
        }
        this.spawnBurst(this.laneToScreenX(p.x, 0), this.viewH * 0.74, '#facc15', 22);
      } else if (eff === 'slow_nearby' || eff === 'emp' || eff === 'shockwave') {
        const targets = this.getAllTargets();
        let count = 0;
        targets.forEach(t => {
          if (Math.abs(t.dist - p.dist) < 260) {
            this.hitTarget(t, eff === 'shockwave' ? 'shove' : 'slow', w.color);
            count++;
          }
        });
        this.screenShake = 8;
        this.showBanner(w.icon + ' ' + w.name + ' hit ' + count + ' cars!', w.color, 1.5);
      } else if (eff === 'drop_hazard') {
        this.hazards.push({ x: p.x, dist: p.dist - 12, color: w.color, icon: w.icon, life: 12 });
        this.showBanner(w.icon + ' ' + w.name + ' DEPLOYED!', w.color, 1.2);
      } else if (eff === 'magnet' || eff === 'syphon') {
        if (this.lockedTarget) {
          if (eff === 'magnet') {
            p.dist = Math.max(p.dist + 65, this.lockedTarget.dist + 22);
            this.lockedTarget.slowTimer = 3.0;
          } else {
            this.lockedTarget.slowTimer = 3.5;
            p.boostGas = Math.min(p.maxBoostGas, p.boostGas + 3.5);
          }
          this.showBanner(w.icon + ' ' + w.name + ' LOCKED!', w.color, 1.4);
        } else {
          p.dist += 55;
        }
      } else if (eff === 'surge') {
        p.dist += 95;
        p.speed = Math.max(p.speed, p.baseSpeed * 1.8);
        this.showBanner(w.icon + ' ' + w.name + '!', w.color, 1.4);
      } else if (eff === 'decoy') {
        this.police.forEach(pol => { pol.slowTimer = 4.5; });
        this.showBanner('🪞 HOLOGRAM DECOY! Police distracted!', w.color, 1.6);
      } else {
        this.showBanner(w.icon + ' ' + w.name + ' ACTIVE!', w.color, 1.2);
      }
    }

    getAllTargets() {
      const list = [];
      this.opponents.forEach(o => { if (o.koTimer <= 0) list.push({ ref: o, kind: 'opponent', dist: o.dist, x: o.x }); });
      this.police.forEach(pol => { if (pol.koTimer <= 0) list.push({ ref: pol, kind: 'police', dist: pol.dist, x: pol.x }); });
      return list;
    }

    hitTarget(targetWrapper, mode, color) {
      const t = targetWrapper.ref;
      if (mode === 'ko') {
        if (targetWrapper.kind === 'police') {
          t.hp -= 1;
          if (t.hp <= 0) {
            t.koTimer = 6.5;
            t.hp = t.maxHp;
            this.player.koCount++;
            global.BS_Sound.playExplosion();
            this.showBanner('💥 POLICE ' + t.cls.name.toUpperCase() + ' KNOCKED OUT!', '#ff007f', 2.0);
          } else {
            t.slowTimer = 2.5;
          }
        } else {
          t.koTimer = 5.0;
          this.player.koCount++;
          global.BS_Sound.playExplosion();
          this.showBanner('💥 ' + t.name + ' KNOCKED OUT!', '#ff3b30', 1.8);
        }
        this.screenShake = 10;
      } else if (mode === 'net_trap') {
        t.netTimer = 4.5;
        t.speed *= 0.25;
        this.showBanner('🕸️ ' + (targetWrapper.kind === 'police' ? 'POLICE' : t.name) + ' TRAPPED IN NET!', '#f472b6', 1.8);
      } else if (mode === 'freeze') {
        t.freezeTimer = 4.0;
        t.netTimer = 4.0;
        t.speed = 0;
      } else if (mode === 'emp' || mode === 'slow') {
        t.slowTimer = 4.2;
      } else if (mode === 'shove') {
        t.x += (t.x >= this.player.x ? 0.55 : -0.55);
        t.x = Math.max(-0.9, Math.min(0.9, t.x));
        t.slowTimer = 2.5;
      }
      const screenY = this.distToScreenY(t.dist - this.player.dist);
      this.spawnBurst(this.laneToScreenX(t.x, t.dist - this.player.dist), screenY, color || '#ff3b30', 18);
    }

    spawnBurst(sx, sy, color, count) {
      for (let i = 0; i < count; i++) {
        const ang = Math.random() * Math.PI * 2;
        const spd = 40 + Math.random() * 190;
        this.particles.push({
          x: sx, y: sy,
          vx: Math.cos(ang) * spd,
          vy: Math.sin(ang) * spd,
          color: color,
          life: 0.4 + Math.random() * 0.4,
          size: 2.5 + Math.random() * 4
        });
      }
    }

    getPlayerPosition() {
      let pos = 1;
      for (let i = 0; i < this.opponents.length; i++) {
        if (this.opponents[i].dist > this.player.dist) pos++;
      }
      return pos;
    }

    loop(now) {
      if (!this.running) return;
      const dt = Math.min(0.05, (now - this.lastTime) / 1000);
      this.lastTime = now;

      if (!this.paused) {
        this.update(dt);
        this.render();
      }
      this.rafId = requestAnimationFrame((t) => this.loop(t));
    }

    update(dt) {
      const p = this.player;

      if (this.bannerTimer > 0) this.bannerTimer = Math.max(0, this.bannerTimer - dt);
      if (this.screenShake > 0) this.screenShake = Math.max(0, this.screenShake - dt * 28);

      // Starting grid countdown with female race models waving flag
      if (this.countdown > 0) {
        this.countdown -= dt;
        const cInt = Math.ceil(this.countdown);
        if (cInt !== this.lastCountdownInt && cInt >= 0) {
          this.lastCountdownInt = cInt;
          global.BS_Sound.playCountdown(cInt === 0);
        }
        this.emitHud();
        return;
      }

      if (this.finished) return;

      this.elapsed += dt;
      this.roadCurveOffset = Math.sin(p.dist * 0.0024) * this.level.curveIntensity * 95;

      // Active weapon timer (~20s)
      if (p.weapon) {
        p.weaponTimer -= dt;
        if (p.weaponCooldown > 0) p.weaponCooldown = Math.max(0, p.weaponCooldown - dt);
        if (p.weapon.effectType === 'repair') {
          p.hp = Math.min(p.maxHp, p.hp + dt * 12);
          p.boostGas = Math.min(p.maxBoostGas, p.boostGas + dt * 0.8);
        }
        if (p.weapon.effectType === 'overdrive') {
          p.boostGas = Math.min(p.maxBoostGas, p.boostGas + dt * 1.4);
        }
        if (p.weaponTimer <= 0) {
          p.weapon = null;
          p.weaponTimer = 0;
        }
      }

      const activeEff = p.weapon ? p.weapon.effectType : null;
      const isFlying = activeEff === 'wings';
      const isInvisible = activeEff === 'invisible';
      const isAutoAlign = activeEff === 'auto_align';
      const isShielded = activeEff === 'shield';
      const isRamArmor = activeEff === 'ram_armor';

      p.wingHeight += ((isFlying ? 1 : 0) - p.wingHeight) * Math.min(1, dt * 7);
      if (p.jumpHeight > 0) p.jumpHeight = Math.max(0, p.jumpHeight - dt * 1.5);
      if (p.stunTimer > 0) p.stunTimer = Math.max(0, p.stunTimer - dt);
      if (p.slowTimer > 0) p.slowTimer = Math.max(0, p.slowTimer - dt);
      if (p.invulnTimer > 0) p.invulnTimer = Math.max(0, p.invulnTimer - dt);

      // Steering (Manual OR Auto-Align)
      let steer = 0;
      if (this.keys.left || this.touchSteer < 0) steer -= 1;
      if (this.keys.right || this.touchSteer > 0) steer += 1;

      if (isAutoAlign) {
        // Find safest lane away from upcoming hurdles
        let desiredX = 0;
        const nearHurdle = this.hurdles.find(h => !h.hit && h.dist > p.dist && h.dist - p.dist < 170 && Math.abs(h.x - p.x) < 0.36);
        if (nearHurdle) {
          desiredX = nearHurdle.x > 0 ? -0.58 : 0.58;
        }
        p.x += (desiredX - p.x) * Math.min(1, dt * 8);
      } else {
        p.x += steer * dt * 1.75;
        // Slight centrifugal drift on sharp curves
        p.x -= Math.cos(p.dist * 0.0024) * this.level.curveIntensity * 0.09 * dt;
      }
      p.x = Math.max(-0.88, Math.min(0.88, p.x));

      // 3X Power Booster (up to 10 seconds max, rapid gas drain)
      const wantsBoost = this.keys.boost && p.boostGas > 0.05 && p.stunTimer <= 0;
      if (wantsBoost) {
        if (!p.isBoosting) global.BS_Sound.playBoost();
        p.isBoosting = true;
        p.boostGas = Math.max(0, p.boostGas - dt); // 10s full tank drains in 10s
      } else {
        p.isBoosting = false;
        // Slow passive regeneration when not boosting
        p.boostGas = Math.min(p.maxBoostGas, p.boostGas + dt * 0.22);
      }

      // Compute target speed
      let targetSpeed = p.baseSpeed;
      if (activeEff === 'overdrive') targetSpeed *= 1.32;
      if (p.isBoosting) targetSpeed *= 3.0; // True 3X power booster!
      if (p.slowTimer > 0) targetSpeed *= 0.52;
      if (p.stunTimer > 0) targetSpeed *= 0.25;

      p.speed += (targetSpeed - p.speed) * Math.min(1, dt * (p.isBoosting ? 5.5 : 2.6));
      p.dist += p.speed * dt;

      // Update forward aiming reticle target lock
      this.lockedTarget = null;
      if (p.weapon && p.weapon.targeted) {
        let bestScore = Infinity;
        const candidates = this.getAllTargets();
        for (const c of candidates) {
          const dAhead = c.dist - p.dist;
          const dx = Math.abs(c.x - p.x);
          if (dAhead > 10 && dAhead < 340 && dx < 0.48) {
            const score = dAhead + dx * 180;
            if (score < bestScore) {
              bestScore = score;
              this.lockedTarget = c;
            }
          }
        }
      }

      // Populate more track ahead
      this.populateTrackAhead();

      // Update Road Pickups
      for (const pk of this.pickups) {
        if (pk.collected) continue;
        pk.pulse += dt * 4.5;
        if (Math.abs(pk.dist - p.dist) < 22 && Math.abs(pk.x - p.x) < 0.28) {
          pk.collected = true;
          // HARD RULE: Check car modification tier against level requirement!
          if (p.modTier < this.level.requiredModTier) {
            global.BS_Sound.playDenied();
            this.showBanner('⚠️ Car modification too low for Level ' + this.level.level + ' weapons! Upgrade in Garage.', '#f59e0b', 3.0);
          } else {
            p.weapon = pk.weapon;
            p.weaponTimer = pk.weapon.duration || 20;
            p.weaponCooldown = 0;
            global.BS_Sound.playPickup();
            this.showBanner(pk.weapon.icon + ' ' + pk.weapon.name + ' EQUIPPED (20s)!', pk.weapon.color, 2.2);
            this.spawnBurst(this.laneToScreenX(pk.x, 0), this.viewH * 0.74, pk.weapon.color, 16);
          }
        }
      }
      this.pickups = this.pickups.filter(pk => !pk.collected && pk.dist > p.dist - 80);

      // Update Road Hurdles
      for (const h of this.hurdles) {
        if (h.hit) continue;
        if (Math.abs(h.dist - p.dist) < 18 && Math.abs(h.x - p.x) < 0.24) {
          if (isInvisible || isFlying || p.jumpHeight > 0.25 || isAutoAlign) {
            continue;
          }
          h.hit = true;
          if (isShielded || isRamArmor) {
            this.spawnBurst(this.laneToScreenX(h.x, 0), this.viewH * 0.74, '#00f5ff', 14);
          } else {
            p.speed *= 0.42;
            p.stunTimer = 0.65;
            p.hp = Math.max(15, p.hp - 12);
            this.screenShake = 9;
            global.BS_Sound.playExplosion();
            this.spawnBurst(this.laneToScreenX(h.x, 0), this.viewH * 0.74, '#ef4444', 18);
            this.showBanner('💥 HURDLE HIT! Dodge obstacles!', '#ef4444', 1.4);
          }
        }
      }
      this.hurdles = this.hurdles.filter(h => h.dist > p.dist - 90);

      // Update Opponents
      for (const o of this.opponents) {
        if (o.koTimer > 0) {
          o.koTimer = Math.max(0, o.koTimer - dt);
          o.speed *= 0.92;
          o.dist += o.speed * dt;
          continue;
        }
        if (o.netTimer > 0) o.netTimer = Math.max(0, o.netTimer - dt);
        if (o.slowTimer > 0) o.slowTimer = Math.max(0, o.slowTimer - dt);
        if (o.freezeTimer > 0) o.freezeTimer = Math.max(0, o.freezeTimer - dt);

        // Rubber-banding AI keeps races intense for 3-4 minutes
        let desired = o.baseSpeed;
        const gap = p.dist - o.dist;
        if (gap > 320) desired *= 1.18;
        else if (gap < -380) desired *= 0.88;
        if (o.slowTimer > 0) desired *= 0.48;
        if (o.netTimer > 0) desired *= 0.18;
        if (o.freezeTimer > 0) desired = 0;

        o.speed += (desired - o.speed) * Math.min(1, dt * 3);
        o.dist += o.speed * dt;

        o.laneTimer -= dt;
        if (o.laneTimer <= 0) {
          o.targetX = (Math.random() * 1.4) - 0.7;
          o.laneTimer = 1.6 + Math.random() * 2.5;
        }
        o.x += (o.targetX - o.x) * Math.min(1, dt * 2.4);

        // Player-Opponent collision
        if (Math.abs(o.dist - p.dist) < 20 && Math.abs(o.x - p.x) < 0.22) {
          if (!isInvisible && !isFlying && p.jumpHeight < 0.2) {
            if (isRamArmor) {
              o.koTimer = 4.0;
              this.player.koCount++;
              global.BS_Sound.playExplosion();
              this.showBanner('⚙️ RAMMED ' + o.name + ' OFF TRACK!', '#fbbf24', 1.5);
            } else if (!isShielded) {
              const push = p.x >= o.x ? 0.14 : -0.14;
              p.x = Math.max(-0.88, Math.min(0.88, p.x + push));
              p.speed *= 0.88;
            }
          }
        }
      }

      // Update Police Chases (Levels 11-100)
      let activePoliceNear = false;
      for (const pol of this.police) {
        pol.sirenPhase += dt * 11;
        if (pol.koTimer > 0) {
          pol.koTimer = Math.max(0, pol.koTimer - dt);
          pol.speed *= 0.9;
          continue;
        }
        if (pol.slowTimer > 0) pol.slowTimer = Math.max(0, pol.slowTimer - dt);
        if (pol.netTimer > 0) pol.netTimer = Math.max(0, pol.netTimer - dt);

        // Keep police actively chasing around player
        const rel = pol.dist - p.dist;
        if (rel < -220) pol.dist = p.dist - 160;
        if (rel > 360) pol.dist = p.dist + 260;

        let pSpd = p.baseSpeed * pol.cls.speedMult;
        if (rel < -25) pSpd *= 1.24;
        else if (rel > 60) pSpd *= 0.85;
        if (pol.slowTimer > 0) pSpd *= 0.45;
        if (pol.netTimer > 0) pSpd *= 0.15;

        pol.speed += (pSpd - pol.speed) * Math.min(1, dt * 3);
        pol.dist += pol.speed * dt;
        // Steer to intercept player
        pol.x += (p.x - pol.x) * Math.min(1, dt * 1.45);
        if (Math.abs(pol.dist - p.dist) < 200) activePoliceNear = true;

        // Police ram collision
        if (Math.abs(pol.dist - p.dist) < 22 && Math.abs(pol.x - p.x) < 0.24) {
          if (!isInvisible && !isFlying && p.jumpHeight < 0.2) {
            if (isRamArmor) {
              pol.koTimer = 6.0;
              this.player.koCount++;
              global.BS_Sound.playExplosion();
              this.showBanner('💥 SMASHED POLICE ' + pol.cls.name + '!', '#fbbf24', 1.8);
            } else if (!isShielded && p.invulnTimer <= 0) {
              p.speed *= 0.55;
              p.hp -= 18;
              p.invulnTimer = 1.4;
              this.screenShake = 11;
              global.BS_Sound.playExplosion();
              this.showBanner('🚨 POLICE RAM! Use weapons to knock them out!', '#ef4444', 1.8);
              if (p.hp <= 0) {
                this.finishRace(true);
                return;
              }
            }
          }
        }
      }

      // Update Police Helicopter & Bombs (Levels 81-100)
      if (this.helicopter) {
        this.helicopter.rotorAngle += dt * 26;
        this.helicopter.x += this.helicopter.dir * dt * 0.52;
        if (this.helicopter.x > 0.68) this.helicopter.dir = -1;
        if (this.helicopter.x < -0.68) this.helicopter.dir = 1;
        this.helicopter.bombTimer -= dt;
        if (this.helicopter.bombTimer <= 0) {
          this.helicopter.bombTimer = 2.6 + Math.random() * 1.8;
          this.bombs.push({
            x: Math.max(-0.75, Math.min(0.75, p.x + (Math.random() - 0.5) * 0.5)),
            dist: p.dist + 130 + Math.random() * 70,
            fuse: 1.55,
            maxFuse: 1.55,
            exploded: false
          });
          global.BS_Sound.playBombWhistle();
        }
      }

      for (const b of this.bombs) {
        b.fuse -= dt;
        if (b.fuse <= 0 && !b.exploded) {
          b.exploded = true;
          const sy = this.distToScreenY(b.dist - p.dist);
          const sx = this.laneToScreenX(b.x, b.dist - p.dist);
          this.spawnBurst(sx, sy, '#f97316', 28);
          global.BS_Sound.playExplosion();
          this.screenShake = 12;

          if (Math.abs(b.dist - p.dist) < 34 && Math.abs(b.x - p.x) < 0.30) {
            if (!isInvisible && !isFlying && !isShielded) {
              p.hp = 0;
              this.showBanner('💣 BLASTED BY POLICE HELICOPTER BOMB!', '#ef4444', 3.0);
              this.finishRace(true);
              return;
            }
          }
        }
      }
      this.bombs = this.bombs.filter(b => !b.exploded);

      // Update Projectiles
      for (const pr of this.projectiles) {
        pr.life -= dt;
        if (pr.type === 'rocket' || pr.type === 'net_trap' || pr.type === 'freeze') {
          pr.dist += pr.speed * dt;
          if (pr.target && pr.target.ref.koTimer <= 0) {
            pr.x += (pr.target.ref.x - pr.x) * Math.min(1, dt * 6.5);
          }
          const targets = this.getAllTargets();
          for (const t of targets) {
            if (Math.abs(t.dist - pr.dist) < 26 && Math.abs(t.x - pr.x) < 0.28) {
              this.hitTarget(t, pr.type === 'rocket' ? 'ko' : pr.type, pr.color);
              pr.life = 0;
              break;
            }
          }
        }
      }
      this.projectiles = this.projectiles.filter(pr => pr.life > 0);

      // Update Dropped Hazards (Oil, Spikes, Mines, Acid, Fire)
      for (const hz of this.hazards) {
        hz.life -= dt;
        const targets = this.getAllTargets();
        for (const t of targets) {
          if (Math.abs(t.dist - hz.dist) < 20 && Math.abs(t.x - hz.x) < 0.26) {
            this.hitTarget(t, 'slow', hz.color);
            hz.life = 0;
            break;
          }
        }
      }
      this.hazards = this.hazards.filter(hz => hz.life > 0);

      // Update Particles
      for (const pt of this.particles) {
        pt.x += pt.vx * dt;
        pt.y += pt.vy * dt;
        pt.life -= dt;
      }
      this.particles = this.particles.filter(pt => pt.life > 0);

      // Update Weather
      for (const wp of this.weatherParticles) {
        wp.y += wp.speed * dt;
        if (wp.y > 1) { wp.y = 0; wp.x = Math.random(); }
      }

      // Engine Audio Update
      global.BS_Sound.updateEngine(p.speed / Math.max(1, p.baseSpeed), p.isBoosting, activePoliceNear, !!this.helicopter);

      // Multiplayer sync
      this.mpSyncAccum += dt;
      if (this.mpSyncAccum > 0.25) {
        this.mpSyncAccum = 0;
        global.BS_Multiplayer.sendPosition(this.profileId, p.dist, p.x, p.speed);
      }

      // Check Finish Line
      if (p.dist >= this.level.trackLengthMeters) {
        this.finishRace(false);
        return;
      }

      this.emitHud();
    }

    finishRace(wasBusted) {
      this.finished = true;
      this.busted = !!wasBusted;
      global.BS_Sound.stopRaceLoop();
      const pos = wasBusted ? 10 : this.getPlayerPosition();
      if (!wasBusted && pos <= 3) {
        global.BS_Sound.playVictory();
      } else {
        global.BS_Sound.playExplosion();
      }
      this.render();
      if (this.cb.onFinish) {
        this.cb.onFinish({
          won: !wasBusted && pos === 1,
          podium: !wasBusted && pos <= 3,
          busted: !!wasBusted,
          position: pos,
          elapsed: this.elapsed,
          koCount: this.player.koCount,
          level: this.level
        });
      }
    }

    emitHud() {
      if (!this.cb.onHud) return;
      const p = this.player;
      this.cb.onHud({
        position: this.getPlayerPosition(),
        totalRacers: 10,
        speedKmh: Math.round(p.speed * 3.1),
        progress: Math.min(1, p.dist / this.level.trackLengthMeters),
        elapsed: this.elapsed,
        targetSec: this.level.targetDurationSec,
        hp: Math.round(p.hp),
        boostRatio: p.boostGas / p.maxBoostGas,
        boostSec: p.boostGas,
        isBoosting: p.isBoosting,
        weapon: p.weapon,
        weaponTimer: p.weaponTimer,
        lockedTarget: !!this.lockedTarget,
        countdown: this.countdown,
        bannerMsg: this.bannerTimer > 0 ? this.bannerMsg : '',
        bannerColor: this.bannerColor
      });
    }

    // Projection helpers (pseudo-3D perspective road)
    distToScreenY(relDist) {
      const horizonY = this.viewH * 0.24;
      const playerY = this.viewH * 0.76;
      const t = Math.max(-0.25, Math.min(1.15, relDist / 360));
      // Perspective curve
      const proj = 1 - Math.pow(Math.max(0, 1 - t), 1.45);
      return playerY - proj * (playerY - horizonY);
    }

    laneToScreenX(laneX, relDist) {
      const horizonY = this.viewH * 0.24;
      const sy = this.distToScreenY(relDist);
      const depth = Math.max(0.12, (sy - horizonY) / (this.viewH * 0.76 - horizonY));
      const curveShift = this.roadCurveOffset * Math.pow(1 - depth, 1.8);
      const halfRoadW = this.viewW * 0.36 * depth;
      return (this.viewW * 0.5) + curveShift + laneX * halfRoadW;
    }

    depthScale(relDist) {
      const horizonY = this.viewH * 0.24;
      const sy = this.distToScreenY(relDist);
      return Math.max(0.18, (sy - horizonY) / (this.viewH * 0.76 - horizonY));
    }

    render() {
      const ctx = this.ctx;
      const W = this.viewW;
      const H = this.viewH;
      const pal = this.level.palette;
      const p = this.player;

      ctx.save();
      if (this.screenShake > 0.5) {
        ctx.translate((Math.random() - 0.5) * this.screenShake, (Math.random() - 0.5) * this.screenShake);
      }

      // 1. Sky & Biome Horizon
      const horizonY = H * 0.24;
      const skyGrad = ctx.createLinearGradient(0, 0, 0, horizonY);
      skyGrad.addColorStop(0, pal.sky1);
      skyGrad.addColorStop(1, pal.sky2);
      ctx.fillStyle = skyGrad;
      ctx.fillRect(0, 0, W, horizonY + 4);

      // Cyber sun / moon & neon city skyline
      ctx.fillStyle = pal.edge;
      ctx.globalAlpha = 0.22;
      ctx.beginPath();
      ctx.arc(W * 0.5 + this.roadCurveOffset * 0.3, horizonY - 12, Math.min(W, H) * 0.09, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalAlpha = 1;

      ctx.fillStyle = '#090b1a';
      for (let i = 0; i < 16; i++) {
        const bx = (i / 16) * W - ((this.roadCurveOffset * 0.15) % 40);
        const bw = W / 14;
        const bh = 18 + ((i * 29 + this.level.level * 13) % 52);
        ctx.fillRect(bx, horizonY - bh, bw - 3, bh);
        ctx.fillStyle = pal.edge;
        ctx.globalAlpha = 0.35;
        ctx.fillRect(bx + 4, horizonY - bh + 6, bw - 11, 2);
        ctx.globalAlpha = 1;
        ctx.fillStyle = '#090b1a';
      }

      // 2. Ground
      ctx.fillStyle = pal.ground;
      ctx.fillRect(0, horizonY, W, H - horizonY);

      // 3. Perspective Winding Road (segmented strips)
      const strips = 26;
      for (let i = 0; i < strips; i++) {
        const d0 = (i / strips) * 380;
        const d1 = ((i + 1) / strips) * 380;
        const y0 = this.distToScreenY(d0);
        const y1 = this.distToScreenY(d1);
        const lx0 = this.laneToScreenX(-1.05, d0);
        const rx0 = this.laneToScreenX(1.05, d0);
        const lx1 = this.laneToScreenX(-1.05, d1);
        const rx1 = this.laneToScreenX(1.05, d1);

        const stripe = Math.floor((p.dist + d0) / 28) % 2 === 0;
        ctx.fillStyle = stripe ? pal.road : '#121526';
        ctx.beginPath();
        ctx.moveTo(lx0, y0); ctx.lineTo(rx0, y0);
        ctx.lineTo(rx1, y1); ctx.lineTo(lx1, y1);
        ctx.closePath();
        ctx.fill();

        // Neon road edges
        ctx.strokeStyle = stripe ? pal.edge : '#ff007f';
        ctx.lineWidth = Math.max(1.5, 4 * this.depthScale(d0));
        ctx.beginPath();
        ctx.moveTo(lx0, y0); ctx.lineTo(lx1, y1);
        ctx.moveTo(rx0, y0); ctx.lineTo(rx1, y1);
        ctx.stroke();

        // Dashed center lane lines
        if (stripe) {
          ctx.strokeStyle = 'rgba(255,255,255,0.28)';
          ctx.lineWidth = Math.max(1, 2.5 * this.depthScale(d0));
          [-0.33, 0.33].forEach(lane => {
            ctx.beginPath();
            ctx.moveTo(this.laneToScreenX(lane, d0), y0);
            ctx.lineTo(this.laneToScreenX(lane, d1), y1);
            ctx.stroke();
          });
        }
      }

      // 4. Start Gantry & Female Race Models (at start of race)
      if (p.dist < 140) {
        const rel = 18 - p.dist;
        this.drawGantry(rel, 'START • ' + this.level.name.toUpperCase());
        this.drawRaceModel(this.laneToScreenX(-1.18, rel), this.distToScreenY(rel), this.depthScale(rel), true);
        this.drawRaceModel(this.laneToScreenX(1.18, rel), this.distToScreenY(rel), this.depthScale(rel), false);
      }

      // Finish Gantry & Female Race Models (approaching finish)
      const distToFinish = this.level.trackLengthMeters - p.dist;
      if (distToFinish < 360 && distToFinish > -40) {
        this.drawGantry(distToFinish, 'FINISH LINE');
        this.drawRaceModel(this.laneToScreenX(-1.15, distToFinish), this.distToScreenY(distToFinish), this.depthScale(distToFinish), true);
        this.drawRaceModel(this.laneToScreenX(1.15, distToFinish), this.distToScreenY(distToFinish), this.depthScale(distToFinish), false);
      }

      // 5. Dropped Hazards
      for (const hz of this.hazards) {
        const rel = hz.dist - p.dist;
        if (rel < -30 || rel > 360) continue;
        const sx = this.laneToScreenX(hz.x, rel);
        const sy = this.distToScreenY(rel);
        const sc = this.depthScale(rel);
        ctx.fillStyle = hz.color;
        ctx.globalAlpha = 0.65;
        ctx.beginPath();
        ctx.ellipse(sx, sy, 22 * sc, 9 * sc, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.globalAlpha = 1;
      }

      // 6. Road Hurdles
      for (const h of this.hurdles) {
        if (h.hit) continue;
        const rel = h.dist - p.dist;
        if (rel < -10 || rel > 360) continue;
        const sx = this.laneToScreenX(h.x, rel);
        const sy = this.distToScreenY(rel);
        const sc = this.depthScale(rel);
        ctx.fillStyle = h.type === 'laser_gate' ? '#ff007f' : '#f97316';
        ctx.fillRect(sx - 22 * sc, sy - 14 * sc, 44 * sc, 14 * sc);
        ctx.fillStyle = '#fef08a';
        ctx.fillRect(sx - 18 * sc, sy - 11 * sc, 10 * sc, 8 * sc);
        ctx.fillRect(sx + 8 * sc, sy - 11 * sc, 10 * sc, 8 * sc);
      }

      // 7. Road Weapon Pickups
      for (const pk of this.pickups) {
        if (pk.collected) continue;
        const rel = pk.dist - p.dist;
        if (rel < -10 || rel > 360) continue;
        const sx = this.laneToScreenX(pk.x, rel);
        const sy = this.distToScreenY(rel) - Math.sin(pk.pulse) * 5;
        const sc = this.depthScale(rel);
        const r = 17 * sc;

        ctx.save();
        ctx.shadowColor = pk.weapon.color;
        ctx.shadowBlur = 14;
        ctx.fillStyle = 'rgba(7,8,20,0.85)';
        ctx.strokeStyle = pk.weapon.color;
        ctx.lineWidth = Math.max(1.5, 2.5 * sc);
        ctx.beginPath();
        ctx.arc(sx, sy - r, r, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
        ctx.restore();

        ctx.font = Math.max(10, Math.round(16 * sc)) + 'px sans-serif';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(pk.weapon.icon, sx, sy - r);
      }

      // 8. Helicopter Bomb Target Shadows
      for (const b of this.bombs) {
        const rel = b.dist - p.dist;
        if (rel < -20 || rel > 360) continue;
        const sx = this.laneToScreenX(b.x, rel);
        const sy = this.distToScreenY(rel);
        const sc = this.depthScale(rel);
        const prog = 1 - (b.fuse / b.maxFuse);
        ctx.strokeStyle = '#ef4444';
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.arc(sx, sy, (28 * sc) * (1 - prog * 0.4), 0, Math.PI * 2);
        ctx.stroke();
        ctx.fillStyle = 'rgba(239,68,68,0.28)';
        ctx.beginPath();
        ctx.arc(sx, sy, 26 * sc * prog, 0, Math.PI * 2);
        ctx.fill();
        // Falling bomb body
        const bombY = sy - (1 - prog) * 180;
        ctx.fillStyle = '#111827';
        ctx.beginPath();
        ctx.arc(sx, bombY, 7 * sc, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#ef4444';
        ctx.beginPath();
        ctx.arc(sx, bombY - 3 * sc, 3 * sc, 0, Math.PI * 2);
        ctx.fill();
      }

      // 9. Draw Opponents & Police sorted far-to-near
      const drawList = [];
      this.opponents.forEach(o => {
        const rel = o.dist - p.dist;
        if (rel > -45 && rel < 360) drawList.push({ rel, kind: 'opponent', obj: o });
      });
      this.police.forEach(pol => {
        const rel = pol.dist - p.dist;
        if (rel > -45 && rel < 360) drawList.push({ rel, kind: 'police', obj: pol });
      });
      drawList.sort((a, b) => b.rel - a.rel);

      for (const item of drawList) {
        const sx = this.laneToScreenX(item.obj.x, item.rel);
        const sy = this.distToScreenY(item.rel);
        const sc = this.depthScale(item.rel);
        if (item.kind === 'police') {
          this.drawPoliceCar(sx, sy, sc, item.obj);
        } else {
          this.drawCar(sx, sy, sc, item.obj.color, 'sport', false, item.obj.netTimer > 0, item.obj.koTimer > 0);
        }
      }

      // 10. Forward Aiming Reticle / Crosshair (when weapon is mounted)
      if (p.weapon && p.weapon.targeted) {
        const aimRel = this.lockedTarget ? (this.lockedTarget.dist - p.dist) : 135;
        const aimX = this.lockedTarget ? this.laneToScreenX(this.lockedTarget.x, aimRel) : this.laneToScreenX(p.x, aimRel);
        const aimY = this.distToScreenY(aimRel) - 18;
        const locked = !!this.lockedTarget;
        ctx.save();
        ctx.strokeStyle = locked ? '#ff3b30' : '#00f5ff';
        ctx.lineWidth = locked ? 3 : 2;
        ctx.beginPath();
        ctx.arc(aimX, aimY, locked ? 24 : 18, 0, Math.PI * 2);
        ctx.moveTo(aimX - 30, aimY); ctx.lineTo(aimX - 10, aimY);
        ctx.moveTo(aimX + 10, aimY); ctx.lineTo(aimX + 30, aimY);
        ctx.moveTo(aimX, aimY - 30); ctx.lineTo(aimX, aimY - 10);
        ctx.moveTo(aimX, aimY + 10); ctx.lineTo(aimX, aimY + 30);
        ctx.stroke();
        if (locked) {
          ctx.fillStyle = '#ff3b30';
          ctx.font = 'bold 11px sans-serif';
          ctx.textAlign = 'center';
          ctx.fillText('TARGET LOCKED', aimX, aimY - 34);
        }
        ctx.restore();
      }

      // 11. Draw Player Car
      const px = this.laneToScreenX(p.x, 0);
      const py = this.distToScreenY(0) - p.wingHeight * 38 - p.jumpHeight * 56;
      const pActive = p.weapon ? p.weapon.effectType : null;

      // Ground shadow when flying or jumping
      if (p.wingHeight > 0.05 || p.jumpHeight > 0.05) {
        ctx.fillStyle = 'rgba(0,0,0,0.45)';
        ctx.beginPath();
        ctx.ellipse(px, this.distToScreenY(0) + 6, 26, 10, 0, 0, Math.PI * 2);
        ctx.fill();
      }

      ctx.save();
      if (pActive === 'invisible') ctx.globalAlpha = 0.38;

      // Draw Sky Wings if active
      if (p.wingHeight > 0.1) {
        ctx.fillStyle = 'rgba(56,189,248,0.85)';
        ctx.beginPath();
        ctx.moveTo(px - 18, py - 14);
        ctx.lineTo(px - 68 * p.wingHeight, py - 28 * p.wingHeight);
        ctx.lineTo(px - 52 * p.wingHeight, py + 4);
        ctx.closePath();
        ctx.fill();
        ctx.beginPath();
        ctx.moveTo(px + 18, py - 14);
        ctx.lineTo(px + 68 * p.wingHeight, py - 28 * p.wingHeight);
        ctx.lineTo(px + 52 * p.wingHeight, py + 4);
        ctx.closePath();
        ctx.fill();
      }

      this.drawCar(px, py, 1.08, p.color, p.style, p.isBoosting, false, false);

      // Mounted weapon icon on car roof
      if (p.weapon) {
        ctx.fillStyle = p.weapon.color;
        ctx.beginPath();
        ctx.arc(px, py - 28, 12, 0, Math.PI * 2);
        ctx.fill();
        ctx.font = '14px sans-serif';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(p.weapon.icon, px, py - 28);
      }

      // Shield Dome VFX
      if (pActive === 'shield') {
        ctx.strokeStyle = '#00f5ff';
        ctx.lineWidth = 3;
        ctx.fillStyle = 'rgba(0,245,255,0.16)';
        ctx.beginPath();
        ctx.arc(px, py - 16, 42, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
      }
      ctx.restore();

      // 12. Projectiles (Rockets, Lasers, Lightning, Nets)
      for (const pr of this.projectiles) {
        if (pr.type === 'laser' || pr.type === 'lightning') {
          const tx = pr.target ? this.laneToScreenX(pr.target.ref.x, pr.target.ref.dist - p.dist) : px;
          const ty = pr.target ? this.distToScreenY(pr.target.ref.dist - p.dist) - 16 : horizonY;
          ctx.strokeStyle = pr.color;
          ctx.lineWidth = 5;
          ctx.beginPath();
          ctx.moveTo(px, py - 28);
          ctx.lineTo(tx, ty);
          ctx.stroke();
        } else {
          const rel = pr.dist - p.dist;
          const sx = this.laneToScreenX(pr.x, rel);
          const sy = this.distToScreenY(rel) - 12;
          ctx.fillStyle = pr.color;
          ctx.beginPath();
          ctx.arc(sx, sy, 6, 0, Math.PI * 2);
          ctx.fill();
        }
      }

      // 13. Police Helicopter (Levels 81-100)
      if (this.helicopter) {
        const hx = W * 0.5 + this.helicopter.x * (W * 0.36);
        const hy = H * this.helicopter.y;
        this.drawHelicopter(hx, hy, this.helicopter.rotorAngle);
      }

      // 14. Explosion & Boost Particles
      for (const pt of this.particles) {
        ctx.fillStyle = pt.color;
        ctx.globalAlpha = Math.max(0, pt.life * 1.4);
        ctx.beginPath();
        ctx.arc(pt.x, pt.y, pt.size, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.globalAlpha = 1;

      // 15. Weather & 3X Boost Speed Lines
      if (this.level.weather === 'rain' || this.level.weather === 'snow') {
        ctx.strokeStyle = this.level.weather === 'rain' ? 'rgba(125,211,252,0.4)' : 'rgba(255,255,255,0.75)';
        ctx.lineWidth = this.level.weather === 'rain' ? 1.2 : 2.2;
        for (const wp of this.weatherParticles) {
          ctx.beginPath();
          ctx.moveTo(wp.x * W, wp.y * H);
          ctx.lineTo(wp.x * W - 3, wp.y * H + (this.level.weather === 'rain' ? 14 : 3));
          ctx.stroke();
        }
      }
      if (p.isBoosting) {
        ctx.strokeStyle = 'rgba(0,245,255,0.35)';
        ctx.lineWidth = 2;
        for (let i = 0; i < 10; i++) {
          const lx = (i < 5 ? i * 28 : W - (i - 5) * 28);
          const ly = ((performance.now() * 0.8 + i * 97) % H);
          ctx.beginPath();
          ctx.moveTo(lx, ly);
          ctx.lineTo(lx, ly + 42);
          ctx.stroke();
        }
      }

      ctx.restore();
    }

    drawCar(x, y, scale, color, style, isBoosting, isNetted, isKO) {
      const ctx = this.ctx;
      const w = 36 * scale;
      const h = 58 * scale;

      ctx.save();
      ctx.translate(x, y);
      if (isKO) ctx.rotate(0.45);

      // 3X Nitro Flames
      if (isBoosting) {
        ctx.fillStyle = '#00f5ff';
        ctx.beginPath();
        ctx.moveTo(-w * 0.25, 4);
        ctx.lineTo(-w * 0.15, 28 + Math.random() * 14);
        ctx.lineTo(-w * 0.05, 4);
        ctx.fill();
        ctx.fillStyle = '#facc15';
        ctx.beginPath();
        ctx.moveTo(w * 0.05, 4);
        ctx.lineTo(w * 0.15, 28 + Math.random() * 14);
        ctx.lineTo(w * 0.25, 4);
        ctx.fill();
      }

      // Tires
      ctx.fillStyle = '#0b0f19';
      ctx.fillRect(-w * 0.56, -h * 0.78, w * 0.16, h * 0.24);
      ctx.fillRect(w * 0.40, -h * 0.78, w * 0.16, h * 0.24);
      ctx.fillRect(-w * 0.56, -h * 0.24, w * 0.16, h * 0.24);
      ctx.fillRect(w * 0.40, -h * 0.24, w * 0.16, h * 0.24);

      // Main aerodynamic body
      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.moveTo(-w * 0.44, 0);
      ctx.lineTo(-w * 0.48, -h * 0.58);
      ctx.lineTo(-w * 0.30, -h);
      ctx.lineTo(w * 0.30, -h);
      ctx.lineTo(w * 0.48, -h * 0.58);
      ctx.lineTo(w * 0.44, 0);
      ctx.closePath();
      ctx.fill();

      // Windshield & cockpit
      ctx.fillStyle = '#0f172a';
      ctx.beginPath();
      ctx.moveTo(-w * 0.30, -h * 0.32);
      ctx.lineTo(-w * 0.24, -h * 0.72);
      ctx.lineTo(w * 0.24, -h * 0.72);
      ctx.lineTo(w * 0.30, -h * 0.32);
      ctx.closePath();
      ctx.fill();

      // Tail lights & neon underglow
      ctx.fillStyle = '#ff0055';
      ctx.fillRect(-w * 0.38, -h * 0.09, w * 0.22, h * 0.07);
      ctx.fillRect(w * 0.16, -h * 0.09, w * 0.22, h * 0.07);

      // Rear spoiler
      ctx.fillStyle = '#111827';
      ctx.fillRect(-w * 0.46, -h * 0.16, w * 0.92, h * 0.06);

      // Cyber Net Trap overlay
      if (isNetted) {
        ctx.strokeStyle = '#f472b6';
        ctx.lineWidth = 2;
        for (let i = -2; i <= 2; i++) {
          ctx.beginPath();
          ctx.moveTo(i * w * 0.2, -h);
          ctx.lineTo(i * w * 0.2, 4);
          ctx.stroke();
        }
        ctx.beginPath();
        ctx.moveTo(-w * 0.5, -h * 0.5);
        ctx.lineTo(w * 0.5, -h * 0.5);
        ctx.stroke();
      }

      ctx.restore();
    }

    drawPoliceCar(x, y, scale, pol) {
      const ctx = this.ctx;
      const cls = pol.cls;
      const w = cls.width * scale;
      const h = cls.length * scale;

      ctx.save();
      ctx.translate(x, y);
      if (pol.koTimer > 0) ctx.rotate(-0.6);

      ctx.fillStyle = cls.color;
      ctx.fillRect(-w * 0.5, -h, w, h);
      ctx.fillStyle = cls.accent;
      ctx.fillRect(-w * 0.46, -h * 0.62, w * 0.92, h * 0.24);

      // Flashing Red/Blue Lightbar
      const flash = Math.sin(pol.sirenPhase) > 0;
      ctx.fillStyle = flash ? '#ef4444' : '#3b82f6';
      ctx.fillRect(-w * 0.36, -h * 0.55, w * 0.34, h * 0.09);
      ctx.fillStyle = flash ? '#3b82f6' : '#ef4444';
      ctx.fillRect(w * 0.02, -h * 0.55, w * 0.34, h * 0.09);

      if (pol.netTimer > 0) {
        ctx.strokeStyle = '#f472b6';
        ctx.lineWidth = 2;
        ctx.strokeRect(-w * 0.52, -h - 2, w * 1.04, h + 4);
      }
      ctx.restore();
    }

    drawHelicopter(x, y, rotorAngle) {
      const ctx = this.ctx;
      ctx.save();
      ctx.translate(x, y);
      // Fuselage
      ctx.fillStyle = '#0f172a';
      ctx.strokeStyle = '#ef4444';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.ellipse(0, 0, 26, 12, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
      // Tail boom
      ctx.fillStyle = '#1e293b';
      ctx.fillRect(22, -3, 22, 6);
      // Spinning Rotor
      ctx.strokeStyle = 'rgba(226,232,240,0.85)';
      ctx.lineWidth = 3;
      const rx = Math.cos(rotorAngle) * 44;
      const ry = Math.sin(rotorAngle) * 10;
      ctx.beginPath();
      ctx.moveTo(-rx, -ry - 4); ctx.lineTo(rx, ry - 4);
      ctx.stroke();
      // Spotlight
      ctx.fillStyle = 'rgba(239,68,68,0.22)';
      ctx.beginPath();
      ctx.moveTo(-8, 10); ctx.lineTo(-34, 95); ctx.lineTo(34, 95); ctx.lineTo(8, 10);
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    }

    drawGantry(relDist, label) {
      const ctx = this.ctx;
      const lx = this.laneToScreenX(-1.08, relDist);
      const rx = this.laneToScreenX(1.08, relDist);
      const sy = this.distToScreenY(relDist);
      const sc = this.depthScale(relDist);
      const archH = 72 * sc;

      ctx.fillStyle = '#0f172a';
      ctx.fillRect(lx - 6 * sc, sy - archH, 8 * sc, archH);
      ctx.fillRect(rx - 2 * sc, sy - archH, 8 * sc, archH);
      ctx.fillStyle = '#070814';
      ctx.strokeStyle = '#00f5ff';
      ctx.lineWidth = 2;
      ctx.fillRect(lx, sy - archH, rx - lx, 22 * sc);
      ctx.strokeRect(lx, sy - archH, rx - lx, 22 * sc);
      ctx.fillStyle = '#ffd700';
      ctx.font = 'bold ' + Math.max(9, Math.round(12 * sc)) + 'px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText(label, (lx + rx) * 0.5, sy - archH + 15 * sc);
    }

    // Illustrated glamorous female race model waving checkered flag
    drawRaceModel(x, y, scale, waveLeft) {
      const ctx = this.ctx;
      const s = Math.max(0.45, scale);
      ctx.save();
      ctx.translate(x, y);
      ctx.scale(s, s);
      // Hair
      ctx.fillStyle = '#3b1c0a';
      ctx.beginPath();
      ctx.arc(0, -52, 11, 0, Math.PI * 2);
      ctx.fill();
      // Face
      ctx.fillStyle = '#fcd5b5';
      ctx.beginPath();
      ctx.arc(0, -50, 8, 0, Math.PI * 2);
      ctx.fill();
      // Neon racing outfit / dress
      ctx.fillStyle = '#ff007f';
      ctx.beginPath();
      ctx.moveTo(-7, -40); ctx.lineTo(7, -40); ctx.lineTo(11, -18); ctx.lineTo(-11, -18);
      ctx.closePath();
      ctx.fill();
      // Legs & boots
      ctx.strokeStyle = '#fcd5b5';
      ctx.lineWidth = 3.5;
      ctx.beginPath();
      ctx.moveTo(-4, -18); ctx.lineTo(-5, 0);
      ctx.moveTo(4, -18); ctx.lineTo(5, 0);
      ctx.stroke();
      // Waving checkered flag
      const dir = waveLeft ? 1 : -1;
      ctx.strokeStyle = '#e2e8f0';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(dir * 7, -36);
      ctx.lineTo(dir * 24, -62);
      ctx.stroke();
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(dir * 24, -66, dir * 16, 11);
      ctx.fillStyle = '#070814';
      ctx.fillRect(dir * 24, -66, dir * 8, 5.5);
      ctx.fillRect(dir * 32, -60.5, dir * 8, 5.5);
      ctx.restore();
    }

    // Renders the post-race "Winner Photo" celebration frame with models + winner car
    static renderWinnerPhoto(canvas, opts) {
      const ctx = canvas.getContext('2d');
      const W = canvas.width = 480;
      const H = canvas.height = 250;

      // Neon podium backdrop
      const bg = ctx.createLinearGradient(0, 0, W, H);
      bg.addColorStop(0, '#070814');
      bg.addColorStop(0.5, '#1e1040');
      bg.addColorStop(1, '#2d0b3a');
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, W, H);

      // Spotlight beams
      ctx.fillStyle = 'rgba(0,245,255,0.12)';
      ctx.beginPath(); ctx.moveTo(120, 0); ctx.lineTo(40, H); ctx.lineTo(200, H); ctx.closePath(); ctx.fill();
      ctx.fillStyle = 'rgba(255,0,127,0.12)';
      ctx.beginPath(); ctx.moveTo(360, 0); ctx.lineTo(280, H); ctx.lineTo(440, H); ctx.closePath(); ctx.fill();

      // Podium floor
      ctx.fillStyle = '#11162b';
      ctx.fillRect(0, H - 62, W, 62);
      ctx.strokeStyle = '#ffd700';
      ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(0, H - 62); ctx.lineTo(W, H - 62); ctx.stroke();

      // Draw Winner Car in center
      const cx = W * 0.5, cy = H - 50;
      ctx.fillStyle = opts.carColor || '#00f5ff';
      ctx.beginPath();
      ctx.moveTo(cx - 75, cy); ctx.lineTo(cx - 58, cy - 38); ctx.lineTo(cx + 58, cy - 38); ctx.lineTo(cx + 75, cy);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#0f172a';
      ctx.beginPath();
      ctx.moveTo(cx - 40, cy - 36); ctx.lineTo(cx - 24, cy - 60); ctx.lineTo(cx + 24, cy - 60); ctx.lineTo(cx + 40, cy - 36);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#ffd700';
      ctx.fillRect(cx - 66, cy - 16, 18, 7);
      ctx.fillRect(cx + 48, cy - 16, 18, 7);

      // Draw 2 celebratory female race models posing beside the winner's car
      const dummy = new RacingEngine(canvas);
      dummy.drawRaceModel(cx - 118, cy + 4, 1.45, true);
      dummy.drawRaceModel(cx + 118, cy + 4, 1.45, false);

      // Camera flash / Winner Photo overlay frame
      ctx.strokeStyle = '#ffd700';
      ctx.lineWidth = 4;
      ctx.strokeRect(8, 8, W - 16, H - 16);
      ctx.fillStyle = '#ffd700';
      ctx.font = 'bold 18px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText('📸 OFFICIAL WINNER PHOTO • #' + (opts.position || 1) + ' PLACE', W * 0.5, 34);
      ctx.fillStyle = '#00f5ff';
      ctx.font = 'bold 13px sans-serif';
      ctx.fillText((opts.playerName || 'RACER') + '  •  LEVEL ' + opts.levelNum + ' (' + opts.levelName + ')', W * 0.5, 56);
      ctx.fillStyle = 'rgba(255,255,255,0.75)';
      ctx.font = '11px sans-serif';
      ctx.fillText('BLACKSWAN TEAM • www.blackswanofficial.xyz', W * 0.5, H - 18);
    }
  }

  global.BS_RacingEngine = RacingEngine;
})(window);
