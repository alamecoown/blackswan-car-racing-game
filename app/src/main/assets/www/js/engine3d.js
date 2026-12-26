// Blackswan Car Racing v2.0 - Real 3D WebGL Racing Engine (Three.js, NFS III Motorsport Style)
(function (global) {
  'use strict';

  const ROAD_HALF_W = 8.4; // 16.8m wide 4-lane highway
  const ROAD_SEGS = 64;
  const SEG_LEN = 3.8;     // ~243m visible road ribbon

  function createAsphaltTexture() {
    const c = document.createElement('canvas');
    c.width = 512; c.height = 512;
    const ctx = c.getContext('2d');

    // Base dark grainy asphalt
    ctx.fillStyle = '#25282e';
    ctx.fillRect(0, 0, 512, 512);

    // Subtle aggregate grain & tire wear
    for (let i = 0; i < 4500; i++) {
      const v = 28 + Math.floor(Math.random() * 24);
      ctx.fillStyle = 'rgb(' + v + ',' + v + ',' + (v + 3) + ')';
      ctx.fillRect(Math.random() * 512, Math.random() * 512, 2, 2);
    }
    // Subtle darker tire tracks in lanes
    ctx.fillStyle = 'rgba(0,0,0,0.16)';
    [95, 195, 315, 415].forEach(lx => ctx.fillRect(lx - 18, 0, 36, 512));

    // Red & white motorsport apex curbs on outer shoulders
    for (let y = 0; y < 512; y += 64) {
      ctx.fillStyle = (y / 64) % 2 === 0 ? '#b91c1c' : '#e5e7eb';
      ctx.fillRect(0, y, 22, 64);
      ctx.fillRect(490, y, 22, 64);
    }

    // Crisp solid white edge lines
    ctx.fillStyle = '#e5e7eb';
    ctx.fillRect(26, 0, 6, 512);
    ctx.fillRect(480, 0, 6, 512);

    // Double yellow center highway line
    ctx.fillStyle = '#d97706';
    ctx.fillRect(249, 0, 5, 512);
    ctx.fillRect(258, 0, 5, 512);

    // White dashed lane dividers
    ctx.fillStyle = 'rgba(229,231,235,0.85)';
    for (let y = 24; y < 512; y += 128) {
      ctx.fillRect(138, y, 6, 68);
      ctx.fillRect(368, y, 6, 68);
    }

    const tex = new THREE.CanvasTexture(c);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.anisotropy = 4;
    return tex;
  }

  function createTerrainTexture(baseHex) {
    const c = document.createElement('canvas');
    c.width = 256; c.height = 256;
    const ctx = c.getContext('2d');
    ctx.fillStyle = baseHex || '#3e5e38';
    ctx.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 1800; i++) {
      ctx.fillStyle = Math.random() > 0.5 ? 'rgba(255,255,255,0.06)' : 'rgba(0,0,0,0.09)';
      ctx.fillRect(Math.random() * 256, Math.random() * 256, 4, 4);
    }
    const tex = new THREE.CanvasTexture(c);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(22, 22);
    return tex;
  }

  function createBuildingTexture(isNight) {
    const c = document.createElement('canvas');
    c.width = 128; c.height = 256;
    const ctx = c.getContext('2d');
    ctx.fillStyle = isNight ? '#141923' : '#3a4250';
    ctx.fillRect(0, 0, 128, 256);
    for (let y = 10; y < 248; y += 16) {
      for (let x = 8; x < 120; x += 18) {
        const lit = Math.random() > (isNight ? 0.35 : 0.7);
        ctx.fillStyle = lit ? (isNight ? '#fde68a' : '#cbd5e1') : '#1e2430';
        ctx.fillRect(x, y, 10, 9);
      }
    }
    const tex = new THREE.CanvasTexture(c);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    return tex;
  }

  function createCheckeredBannerTexture(label) {
    const c = document.createElement('canvas');
    c.width = 512; c.height = 96;
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#11141a';
    ctx.fillRect(0, 0, 512, 96);
    for (let x = 0; x < 512; x += 24) {
      ctx.fillStyle = ((x / 24) % 2 === 0) ? '#f8fafc' : '#11141a';
      ctx.fillRect(x, 0, 24, 18);
      ctx.fillRect(x, 78, 24, 18);
    }
    ctx.fillStyle = '#f8fafc';
    ctx.font = 'bold 28px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(label || 'BLACKSWAN MOTORSPORT', 256, 48);
    return new THREE.CanvasTexture(c);
  }

  function createSkyDomeTexture(topHex, horHex) {
    const c = document.createElement('canvas');
    c.width = 32; c.height = 256;
    const ctx = c.getContext('2d');
    const g = ctx.createLinearGradient(0, 0, 0, 256);
    g.addColorStop(0, topHex);
    g.addColorStop(0.58, horHex);
    g.addColorStop(1, horHex);
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, 32, 256);
    return new THREE.CanvasTexture(c);
  }

  class RacingEngine3D {
    constructor(canvas, callbacks) {
      this.canvas = canvas;
      this.cb = callbacks || {};
      this.rafId = null;
      this.lastTime = 0;
      this.running = false;
      this.paused = false;

      this.keys = { left: false, right: false, boost: false };
      this.touchSteer = 0;

      // Three.js core
      this.renderer = null;
      this.scene = null;
      this.camera = null;
      this.asphaltTex = null;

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
      this.sceneryPool = [];

      this.elapsed = 0;
      this.countdown = 3.2;
      this.lastCountdownInt = 4;
      this.finished = false;
      this.busted = false;
      this.bannerMsg = '';
      this.bannerColor = '#f4a261';
      this.bannerTimer = 0;
      this.screenShake = 0;
      this.lockedTarget = null;
      this.mpSyncAccum = 0;
      this.camRoll = 0;
      this.camX = 0;
    }

    // Track curvature & rolling elevation functions (world space)
    curveX(dist) {
      const ci = this.level ? this.level.curveIntensity : 0.4;
      return Math.sin(dist * 0.0042) * 26 * ci + Math.sin(dist * 0.0017) * 18 * ci;
    }

    elevY(dist) {
      const ci = this.level ? this.level.curveIntensity : 0.4;
      return Math.sin(dist * 0.0055) * 3.2 * ci;
    }

    // Convert (dist, laneNorm -1..1) relative to player.dist into 3D scene coords
    // Player sits at z = 0, looking toward -Z (forward along road)
    worldPos(dist, laneNorm) {
      const rel = dist - this.player.dist;
      const baseCurve = this.curveX(this.player.dist);
      const baseElev = this.elevY(this.player.dist);
      const cx = (this.curveX(dist) - baseCurve) + laneNorm * (ROAD_HALF_W - 1.4);
      const cy = (this.elevY(dist) - baseElev);
      const cz = -rel;
      return { x: cx, y: cy, z: cz };
    }

    initRenderer() {
      const THREE = global.THREE;
      if (!this.renderer) {
        this.renderer = new THREE.WebGLRenderer({
          canvas: this.canvas,
          antialias: true,
          powerPreference: 'high-performance'
        });
        this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.75));
        this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
        this.renderer.toneMappingExposure = 1.12;
      }
      if (!this.asphaltTex) {
        this.asphaltTex = createAsphaltTexture();
      }
    }

    buildScene() {
      const THREE = global.THREE;
      const pal = this.level.palette;

      this.scene = new THREE.Scene();
      this.scene.background = new THREE.Color(pal.fog);
      this.scene.fog = new THREE.FogExp2(new THREE.Color(pal.fog), pal.fogDensity);

      this.camera = new THREE.PerspectiveCamera(62, 16 / 9, 0.25, 340);
      this.camera.position.set(0, 3.6, 8.2);
      this.camera.lookAt(0, 1.4, -28);

      // Sky Dome
      const skyGeo = new THREE.SphereGeometry(280, 20, 14);
      const skyMat = new THREE.MeshBasicMaterial({
        map: createSkyDomeTexture(pal.skyTop, pal.skyHorizon),
        side: THREE.BackSide,
        fog: false
      });
      this.skyDome = new THREE.Mesh(skyGeo, skyMat);
      this.scene.add(this.skyDome);

      // Realistic Motorsport Lighting
      this.scene.add(new THREE.HemisphereLight(new THREE.Color(pal.ambient), new THREE.Color(pal.ground), pal.night ? 0.75 : 1.05));
      const sun = new THREE.DirectionalLight(new THREE.Color(pal.sunColor), pal.sunIntensity);
      sun.position.set(35, 65, 25);
      this.scene.add(sun);

      // Police dynamic pursuit light (flashes red/blue when police are near)
      this.policeLight = new THREE.PointLight(0xff1e27, 0, 28);
      this.scene.add(this.policeLight);

      // Ground terrain plane
      this.groundTex = createTerrainTexture(pal.ground);
      const groundMat = new THREE.MeshStandardMaterial({ map: this.groundTex, roughness: 0.95, metalness: 0.02 });
      this.groundMesh = new THREE.Mesh(new THREE.PlaneGeometry(520, 520), groundMat);
      this.groundMesh.rotation.x = -Math.PI / 2;
      this.groundMesh.position.set(0, -1.6, -120);
      this.scene.add(this.groundMesh);

      // Continuous Curved 3D Road Ribbon (in-place BufferGeometry updates)
      this.roadGeo = new THREE.BufferGeometry();
      const verts = new Float32Array((ROAD_SEGS + 1) * 2 * 3);
      const uvs = new Float32Array((ROAD_SEGS + 1) * 2 * 2);
      const indices = [];
      for (let i = 0; i < ROAD_SEGS; i++) {
        const a = i * 2, b = a + 1, c = a + 2, d = a + 3;
        indices.push(a, b, c, b, d, c);
      }
      this.roadGeo.setAttribute('position', new THREE.BufferAttribute(verts, 3));
      this.roadGeo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
      this.roadGeo.setIndex(indices);
      const roadMat = new THREE.MeshStandardMaterial({
        map: this.asphaltTex,
        roughness: pal.weather === 'rain' ? 0.35 : 0.78,
        metalness: pal.weather === 'rain' ? 0.25 : 0.05
      });
      this.roadMesh = new THREE.Mesh(this.roadGeo, roadMat);
      this.roadMesh.frustumCulled = false;
      this.scene.add(this.roadMesh);

      // Left & Right 3D Metallic Guardrails
      this.railMat = new THREE.MeshStandardMaterial({ color: 0x9ca3af, metalness: 0.7, roughness: 0.38 });
      this.leftRailGeo = new THREE.BufferGeometry();
      this.rightRailGeo = new THREE.BufferGeometry();
      const railVertsL = new Float32Array((ROAD_SEGS + 1) * 2 * 3);
      const railVertsR = new Float32Array((ROAD_SEGS + 1) * 2 * 3);
      this.leftRailGeo.setAttribute('position', new THREE.BufferAttribute(railVertsL, 3));
      this.rightRailGeo.setAttribute('position', new THREE.BufferAttribute(railVertsR, 3));
      this.leftRailGeo.setIndex(indices);
      this.rightRailGeo.setIndex(indices);
      this.leftRail = new THREE.Mesh(this.leftRailGeo, this.railMat);
      this.rightRail = new THREE.Mesh(this.rightRailGeo, this.railMat);
      this.leftRail.frustumCulled = false;
      this.rightRail.frustumCulled = false;
      this.scene.add(this.leftRail, this.rightRail);

      // Pooled 3D Roadside Scenery (Trees, Palms, Buildings, Mountains, Streetlights)
      this.buildSceneryPool(pal);

      // Start & Finish Overhead Motorsport Gantries
      this.startGantry = this.createGantryMesh('START • ' + this.level.name.toUpperCase());
      this.finishGantry = this.createGantryMesh('FINISH LINE • BLACKSWAN');
      this.scene.add(this.startGantry, this.finishGantry);

      // Shared geometries/materials for hurdles, pickups, projectiles, particles
      this.hurdleGeo = new THREE.BoxGeometry(3.2, 1.05, 0.9);
      this.hurdleMat = new THREE.MeshStandardMaterial({ color: 0xd97706, roughness: 0.65, metalness: 0.2 });
      this.hurdleStripeMat = new THREE.MeshStandardMaterial({ color: 0xe5e7eb, roughness: 0.6, metalness: 0.1 });
      this.pickupGeo = new THREE.OctahedronGeometry(0.95, 0);
      this.projGeo = new THREE.SphereGeometry(0.38, 8, 8);
      this.bombGeo = new THREE.SphereGeometry(0.55, 10, 10);
      this.bombMat = new THREE.MeshStandardMaterial({ color: 0x18181b, metalness: 0.7, roughness: 0.3 });
      this.targetRingGeo = new THREE.RingGeometry(1.6, 2.5, 24);
      this.targetRingMat = new THREE.MeshBasicMaterial({ color: 0xef4444, side: THREE.DoubleSide, transparent: true, opacity: 0.75 });
      this.particleGeo = new THREE.BoxGeometry(0.45, 0.45, 0.45);
    }

    createGantryMesh(label) {
      const THREE = global.THREE;
      const g = new THREE.Group();
      const steel = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.75, roughness: 0.3 });
      [-ROAD_HALF_W - 1.2, ROAD_HALF_W + 1.2].forEach(px => {
        const pillar = new THREE.Mesh(new THREE.BoxGeometry(0.85, 8.8, 0.85), steel);
        pillar.position.set(px, 4.4, 0);
        g.add(pillar);
      });
      const banner = new THREE.Mesh(
        new THREE.BoxGeometry((ROAD_HALF_W + 1.6) * 2, 2.1, 0.55),
        new THREE.MeshBasicMaterial({ map: createCheckeredBannerTexture(label) })
      );
      banner.position.set(0, 7.6, 0);
      g.add(banner);
      return g;
    }

    buildSceneryPool(pal) {
      const THREE = global.THREE;
      const bldgTex = createBuildingTexture(pal.night);
      const bldgMat = new THREE.MeshStandardMaterial({ map: bldgTex, roughness: 0.6, metalness: 0.3 });
      const trunkMat = new THREE.MeshStandardMaterial({ color: 0x4a3525, roughness: 0.9 });
      const leafColor = pal.scenery === 'snow_pines' ? 0xcfdbe6 : (pal.scenery === 'palms' ? 0x2f6b32 : 0x234729);
      const leafMat = new THREE.MeshStandardMaterial({ color: leafColor, roughness: 0.85 });
      const rockMat = new THREE.MeshStandardMaterial({ color: pal.scenery === 'desert' ? 0x8c5638 : 0x4b5563, roughness: 0.92 });
      const poleMat = new THREE.MeshStandardMaterial({ color: 0x64748b, metalness: 0.7, roughness: 0.3 });
      const bulbMat = new THREE.MeshBasicMaterial({ color: pal.night ? 0xfde68a : 0xe2e8f0 });

      for (let i = 0; i < 44; i++) {
        const side = i % 2 === 0 ? -1 : 1;
        const prop = new THREE.Group();
        const isLight = (i % 4 === 0);

        if (isLight) {
          const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.10, 0.14, 7.5, 6), poleMat);
          pole.position.y = 3.75;
          const arm = new THREE.Mesh(new THREE.BoxGeometry(2.2, 0.12, 0.12), poleMat);
          arm.position.set(-side * 1.0, 7.4, 0);
          const bulb = new THREE.Mesh(new THREE.BoxGeometry(0.65, 0.18, 0.35), bulbMat);
          bulb.position.set(-side * 1.9, 7.25, 0);
          prop.add(pole, arm, bulb);
        } else if (pal.scenery === 'buildings') {
          const bw = 7 + (i % 5) * 2.5;
          const bh = 16 + (i % 7) * 6.5;
          const bd = 7 + (i % 4) * 2;
          const mesh = new THREE.Mesh(new THREE.BoxGeometry(bw, bh, bd), bldgMat);
          mesh.position.y = bh * 0.5 - 1.2;
          prop.add(mesh);
        } else if (pal.scenery === 'desert') {
          const rw = 5 + (i % 5) * 2.2;
          const rh = 6 + (i % 6) * 3.2;
          const mesa = new THREE.Mesh(new THREE.ConeGeometry(rw, rh, 6), rockMat);
          mesa.position.y = rh * 0.45 - 1.2;
          prop.add(mesa);
        } else {
          // Pine / Palm / Snow Pine Tree
          const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.38, 4.2, 6), trunkMat);
          trunk.position.y = 2.1;
          prop.add(trunk);
          const crown1 = new THREE.Mesh(new THREE.ConeGeometry(2.2, 5.2, 7), leafMat);
          crown1.position.y = 5.4;
          const crown2 = new THREE.Mesh(new THREE.ConeGeometry(1.6, 3.8, 7), leafMat);
          crown2.position.y = 7.8;
          prop.add(crown1, crown2);
        }

        const offsetFromRoad = isLight ? (ROAD_HALF_W + 1.6) : (ROAD_HALF_W + 6.5 + (i % 5) * 4.5);
        this.scene.add(prop);
        this.sceneryPool.push({ mesh: prop, side, offsetFromRoad, dist: i * 11 });
      }
    }

    updateRoadGeometry() {
      const posAttr = this.roadGeo.attributes.position;
      const uvAttr = this.roadGeo.attributes.uv;
      const lAttr = this.leftRailGeo.attributes.position;
      const rAttr = this.rightRailGeo.attributes.position;

      const baseDist = this.player.dist - 16;
      const baseCurve = this.curveX(this.player.dist);
      const baseElev = this.elevY(this.player.dist);

      for (let i = 0; i <= ROAD_SEGS; i++) {
        const d = baseDist + i * SEG_LEN;
        const cx = this.curveX(d) - baseCurve;
        const cy = this.elevY(d) - baseElev;
        const cz = -(d - this.player.dist);

        const idx = i * 2;
        posAttr.setXYZ(idx,     cx - ROAD_HALF_W, cy, cz);
        posAttr.setXYZ(idx + 1, cx + ROAD_HALF_W, cy, cz);

        const v = d * 0.085;
        uvAttr.setXY(idx,     0, v);
        uvAttr.setXY(idx + 1, 1, v);

        // Guardrails
        lAttr.setXYZ(idx,     cx - ROAD_HALF_W - 0.35, cy + 0.05, cz);
        lAttr.setXYZ(idx + 1, cx - ROAD_HALF_W - 0.35, cy + 0.92, cz);
        rAttr.setXYZ(idx,     cx + ROAD_HALF_W + 0.35, cy + 0.92, cz);
        rAttr.setXYZ(idx + 1, cx + ROAD_HALF_W + 0.35, cy + 0.05, cz);
      }

      posAttr.needsUpdate = true;
      uvAttr.needsUpdate = true;
      lAttr.needsUpdate = true;
      rAttr.needsUpdate = true;
      this.roadGeo.computeVertexNormals();
    }

    startRace(config) {
      this.stop();
      this.resetState();
      this.initRenderer();

      this.level = config.levelObj;
      this.profileId = config.profileId || 'RACER';
      const stats = config.carStats;

      this.buildScene();
      this.resize();

      const baseCruise = 58 + (stats.topSpeed * 0.42) + (stats.avgSpeed * 0.28) + (this.level.level * 0.48);

      // Build 3D Player Car
      const playerMesh = global.BS_CarMesh3D.createCarMesh({
        color: config.carColor || config.carModel.defaultColor,
        style: config.carModel.style || 'sport',
        upgradeLevel: stats.modTier,
        isPlayer: true
      });
      this.scene.add(playerMesh);

      this.player = {
        id: this.profileId,
        name: config.displayName || this.profileId,
        x: 0,
        dist: 0,
        speed: 0,
        baseSpeed: baseCruise,
        accel: 24 + stats.torque * 0.35,
        color: config.carColor || config.carModel.defaultColor,
        style: config.carModel.style || 'sport',
        modTier: stats.modTier,
        hp: 100,
        maxHp: 100,
        boostGas: 10.0,
        maxBoostGas: 10.0,
        isBoosting: false,
        weapon: null,
        weaponTimer: 0,
        weaponCooldown: 0,
        stunTimer: 0,
        slowTimer: 0,
        invulnTimer: 0,
        wingHeight: 0,
        jumpHeight: 0,
        koCount: 0,
        mesh: playerMesh
      };

      // Spawn 9 3D Opponents in realistic metallic finishes
      const roster = (config.roster || []).filter(r => !r.isSelf).slice(0, 9);
      const realisticColors = ['#1e3a5f', '#4b5563', '#e5e7eb', '#14532d', '#c2410c', '#b89b5e', '#181a20', '#9ca3af', '#991b1b'];
      const styles = ['coupe', 'sport', 'muscle', 'super', 'hyper'];
      for (let i = 0; i < 9; i++) {
        const entry = roster[i] || { id: 'AI_' + (i + 1), name: 'Racer_' + (i + 1), isHuman: false };
        const col = realisticColors[i % realisticColors.length];
        const oppMesh = global.BS_CarMesh3D.createCarMesh({ color: col, style: styles[i % styles.length], upgradeLevel: 4, isPlayer: false });
        this.scene.add(oppMesh);
        const lanePos = ((i % 3) - 1) * 0.55;
        this.opponents.push({
          id: entry.id,
          name: entry.name,
          isHuman: !!entry.isHuman,
          x: lanePos,
          targetX: lanePos,
          dist: 18 + i * 24,
          speed: this.level.aiBaseSpeed * (0.94 + (i % 5) * 0.032),
          baseSpeed: this.level.aiBaseSpeed * (0.94 + (i % 5) * 0.032),
          color: col,
          koTimer: 0,
          netTimer: 0,
          slowTimer: 0,
          freezeTimer: 0,
          laneTimer: 1 + Math.random() * 2,
          mesh: oppMesh
        });
      }

      // 3D Police Chases (Levels 11-100)
      if (this.level.hasPolice && this.level.policeClass) {
        const pCount = this.level.level >= 60 ? 3 : 2;
        for (let i = 0; i < pCount; i++) {
          this.spawnPoliceCar(-35 - i * 75);
        }
      }

      // 3D Police Helicopter (Levels 81-100)
      if (this.level.hasHelicopter) {
        const hMesh = global.BS_CarMesh3D.createHelicopterMesh();
        this.scene.add(hMesh);
        this.helicopter = { x: 0, dir: 1, rotorAngle: 0, bombTimer: 3.5, mesh: hMesh };
      }

      this.nextHurdleDist = 140;
      this.nextPickupDist = 90;
      this.populateTrackAhead();

      this.running = true;
      this.paused = false;
      this.lastTime = performance.now();
      global.BS_Sound.startRaceLoop();
      this.loop(this.lastTime);
    }

    spawnPoliceCar(relDist) {
      const pc = this.level.policeClass;
      const pMesh = global.BS_CarMesh3D.createPoliceMesh(pc);
      this.scene.add(pMesh);
      this.police.push({
        x: (Math.random() - 0.5) * 1.1,
        dist: this.player.dist + relDist,
        speed: this.player.baseSpeed * pc.speedMult,
        hp: pc.hp,
        maxHp: pc.hp,
        cls: pc,
        koTimer: 0,
        slowTimer: 0,
        netTimer: 0,
        sirenPhase: Math.random() * 6.28,
        mesh: pMesh
      });
    }

    populateTrackAhead() {
      const THREE = global.THREE;
      const horizon = this.player.dist + 380;
      const trackLen = this.level.trackLengthMeters;

      while (this.nextHurdleDist < horizon && this.nextHurdleDist < trackLen - 120) {
        const g = new THREE.Group();
        const block = new THREE.Mesh(this.hurdleGeo, this.hurdleMat);
        block.position.y = 0.52;
        const stripe = new THREE.Mesh(new THREE.BoxGeometry(3.26, 0.25, 0.94), this.hurdleStripeMat);
        stripe.position.y = 0.65;
        g.add(block, stripe);
        this.scene.add(g);

        this.hurdles.push({
          dist: this.nextHurdleDist,
          x: (Math.random() * 1.45) - 0.725,
          hit: false,
          mesh: g
        });
        const gap = Math.max(85, 215 - this.level.hurdleDensity * 110) + Math.random() * 85;
        this.nextHurdleDist += gap;
      }

      while (this.nextPickupDist < horizon && this.nextPickupDist < trackLen - 150) {
        const pool = this.level.weapons;
        const wId = pool[Math.floor(Math.random() * pool.length)];
        const weaponObj = global.BS_WEAPON_MAP[wId] || global.BS_WEAPONS[0];

        const pMat = new THREE.MeshStandardMaterial({
          color: new THREE.Color(weaponObj.color),
          emissive: new THREE.Color(weaponObj.color),
          emissiveIntensity: 0.45,
          metalness: 0.6,
          roughness: 0.25
        });
        const mesh = new THREE.Mesh(this.pickupGeo, pMat);
        this.scene.add(mesh);

        this.pickups.push({
          dist: this.nextPickupDist,
          x: (Math.random() * 1.40) - 0.70,
          weapon: weaponObj,
          collected: false,
          pulse: Math.random() * 6.28,
          mesh
        });
        this.nextPickupDist += 150 + Math.random() * 105;
      }
    }

    resize() {
      if (!this.renderer || !this.camera) return;
      const rect = this.canvas.getBoundingClientRect();
      const w = Math.max(320, Math.floor(rect.width || window.innerWidth));
      const h = Math.max(320, Math.floor(rect.height || window.innerHeight));
      this.renderer.setSize(w, h, false);
      this.camera.aspect = w / h;
      this.camera.updateProjectionMatrix();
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
      this.bannerColor = color || '#f4a261';
      this.bannerTimer = duration || 2.6;
    }

    getAllTargets() {
      const list = [];
      this.opponents.forEach(o => { if (o.koTimer <= 0) list.push({ ref: o, kind: 'opponent', dist: o.dist, x: o.x }); });
      this.police.forEach(pol => { if (pol.koTimer <= 0) list.push({ ref: pol, kind: 'police', dist: pol.dist, x: pol.x }); });
      return list;
    }

    spawn3DBurst(pos3D, colorHex, count) {
      const THREE = global.THREE;
      const mat = new THREE.MeshBasicMaterial({ color: new THREE.Color(colorHex || '#f97316') });
      for (let i = 0; i < count; i++) {
        const m = new THREE.Mesh(this.particleGeo, mat);
        m.position.set(pos3D.x, pos3D.y + 0.8, pos3D.z);
        this.scene.add(m);
        this.particles.push({
          mesh: m,
          vx: (Math.random() - 0.5) * 18,
          vy: 3 + Math.random() * 14,
          vz: (Math.random() - 0.5) * 18,
          life: 0.45 + Math.random() * 0.4
        });
      }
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
            this.showBanner('💥 POLICE ' + t.cls.name.toUpperCase() + ' KNOCKED OUT!', '#e63946', 2.0);
          } else {
            t.slowTimer = 2.5;
          }
        } else {
          t.koTimer = 5.0;
          this.player.koCount++;
          global.BS_Sound.playExplosion();
          this.showBanner('💥 ' + t.name + ' KNOCKED OUT!', '#e63946', 1.8);
        }
        this.screenShake = 0.7;
      } else if (mode === 'net_trap') {
        t.netTimer = 4.5;
        t.speed *= 0.25;
        this.showBanner('🕸️ ' + (targetWrapper.kind === 'police' ? 'POLICE' : t.name) + ' TRAPPED IN NET!', '#f4a261', 1.8);
      } else if (mode === 'freeze') {
        t.freezeTimer = 4.0;
        t.netTimer = 4.0;
        t.speed = 0;
      } else if (mode === 'emp' || mode === 'slow') {
        t.slowTimer = 4.2;
      } else if (mode === 'shove') {
        t.x = Math.max(-0.9, Math.min(0.9, t.x + (t.x >= this.player.x ? 0.55 : -0.55)));
        t.slowTimer = 2.5;
      }
      this.spawn3DBurst(this.worldPos(t.dist, t.x), color || '#f97316', 14);
    }

    triggerAction() {
      if (!this.running || this.paused || this.countdown > 0 || this.finished) return;
      const p = this.player;
      if (!p.weapon) {
        this.showBanner('Drive over a glowing 3D weapon beacon on the road to arm your car!', '#94a3b8', 1.6);
        return;
      }
      if (p.weaponCooldown > 0) return;

      const THREE = global.THREE;
      const w = p.weapon;
      p.weaponCooldown = Math.max(0.45, w.cooldown || 1.2);
      global.BS_Sound.playWeaponFire(w.effectType);
      if (window.AndroidBridge && window.AndroidBridge.vibrate) window.AndroidBridge.vibrate(35);

      const eff = w.effectType;
      if (eff === 'rocket' || eff === 'cluster' || eff === 'net_trap' || eff === 'freeze') {
        const lanes = eff === 'cluster' ? [-0.26, 0, 0.26] : [0];
        const pMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(w.color) });
        lanes.forEach(off => {
          const mesh = new THREE.Mesh(this.projGeo, pMat);
          this.scene.add(mesh);
          this.projectiles.push({
            type: eff === 'cluster' ? 'rocket' : eff,
            x: p.x + off,
            dist: p.dist + 5,
            speed: p.speed + 185,
            color: w.color,
            target: this.lockedTarget,
            life: 2.2,
            mesh
          });
        });
        this.showBanner(w.icon + ' ' + w.name + ' FIRED!', w.color, 1.2);
      } else if (eff === 'laser' || eff === 'lightning') {
        if (this.lockedTarget) {
          this.hitTarget(this.lockedTarget, eff === 'lightning' ? 'emp' : 'ko', w.color);
          if (eff === 'lightning') {
            this.getAllTargets().filter(t => t !== this.lockedTarget && Math.abs(t.dist - p.dist) < 160).slice(0, 2)
              .forEach(t => this.hitTarget(t, 'emp', w.color));
          }
        }
        this.showBanner(w.icon + ' ' + w.name + ' STRIKE!', w.color, 1.2);
      } else if (eff === 'jump_second') {
        const pos = this.getPlayerPosition();
        p.jumpHeight = 1.0;
        if (pos > 2) {
          const sorted = this.opponents.slice().sort((a, b) => b.dist - a.dist);
          const secondCar = sorted[1] || sorted[0];
          if (secondCar && secondCar.dist > p.dist) {
            p.dist = secondCar.dist + 18;
            this.showBanner('🦘 HYPER JUMP! TELEPORTED TO 2ND PLACE!', '#f4a261', 2.4);
          } else {
            p.dist += 140;
          }
        } else {
          p.dist += 110;
        }
        this.spawn3DBurst(this.worldPos(p.dist, p.x), '#f4a261', 16);
      } else if (eff === 'slow_nearby' || eff === 'emp' || eff === 'shockwave') {
        let count = 0;
        this.getAllTargets().forEach(t => {
          if (Math.abs(t.dist - p.dist) < 260) {
            this.hitTarget(t, eff === 'shockwave' ? 'shove' : 'slow', w.color);
            count++;
          }
        });
        this.screenShake = 0.55;
        this.showBanner(w.icon + ' ' + w.name + ' hit ' + count + ' cars!', w.color, 1.5);
      } else if (eff === 'drop_hazard') {
        const hzMesh = new THREE.Mesh(
          new THREE.CylinderGeometry(1.8, 1.8, 0.14, 14),
          new THREE.MeshBasicMaterial({ color: new THREE.Color(w.color) })
        );
        this.scene.add(hzMesh);
        this.hazards.push({ x: p.x, dist: p.dist - 6, color: w.color, life: 12, mesh: hzMesh });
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
        } else {
          p.dist += 55;
        }
        this.showBanner(w.icon + ' ' + w.name + '!', w.color, 1.4);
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
        this.sync3D(dt);
        this.renderer.render(this.scene, this.camera);
        this.emitHud();
      }
      this.rafId = requestAnimationFrame((t) => this.loop(t));
    }

    update(dt) {
      const p = this.player;
      if (this.bannerTimer > 0) this.bannerTimer = Math.max(0, this.bannerTimer - dt);
      if (this.screenShake > 0) this.screenShake = Math.max(0, this.screenShake - dt * 2.2);

      if (this.countdown > 0) {
        this.countdown -= dt;
        const cInt = Math.ceil(this.countdown);
        if (cInt !== this.lastCountdownInt && cInt >= 0) {
          this.lastCountdownInt = cInt;
          global.BS_Sound.playCountdown(cInt === 0);
        }
        return;
      }
      if (this.finished) return;

      this.elapsed += dt;

      // Weapon Timer (~20s)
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

      // Steering
      let steer = 0;
      if (this.keys.left || this.touchSteer < 0) steer -= 1;
      if (this.keys.right || this.touchSteer > 0) steer += 1;

      if (isAutoAlign) {
        let desiredX = 0;
        const nearHurdle = this.hurdles.find(h => !h.hit && h.dist > p.dist && h.dist - p.dist < 140 && Math.abs(h.x - p.x) < 0.38);
        if (nearHurdle) desiredX = nearHurdle.x > 0 ? -0.58 : 0.58;
        p.x += (desiredX - p.x) * Math.min(1, dt * 8);
      } else {
        p.x += steer * dt * 1.75;
      }
      p.x = Math.max(-0.88, Math.min(0.88, p.x));
      this.camRoll += ((-steer * 0.045) - this.camRoll) * Math.min(1, dt * 8);

      // 3X Power Booster (10s max gas)
      const wantsBoost = this.keys.boost && p.boostGas > 0.05 && p.stunTimer <= 0;
      if (wantsBoost) {
        if (!p.isBoosting) global.BS_Sound.playBoost();
        p.isBoosting = true;
        p.boostGas = Math.max(0, p.boostGas - dt);
      } else {
        p.isBoosting = false;
        p.boostGas = Math.min(p.maxBoostGas, p.boostGas + dt * 0.22);
      }

      let targetSpeed = p.baseSpeed;
      if (activeEff === 'overdrive') targetSpeed *= 1.32;
      if (p.isBoosting) targetSpeed *= 3.0;
      if (p.slowTimer > 0) targetSpeed *= 0.52;
      if (p.stunTimer > 0) targetSpeed *= 0.25;

      p.speed += (targetSpeed - p.speed) * Math.min(1, dt * (p.isBoosting ? 5.5 : 2.6));
      p.dist += p.speed * dt;

      // Forward Target Lock
      this.lockedTarget = null;
      if (p.weapon && p.weapon.targeted) {
        let bestScore = Infinity;
        for (const c of this.getAllTargets()) {
          const dAhead = c.dist - p.dist;
          const dx = Math.abs(c.x - p.x);
          if (dAhead > 8 && dAhead < 220 && dx < 0.52) {
            const score = dAhead + dx * 140;
            if (score < bestScore) { bestScore = score; this.lockedTarget = c; }
          }
        }
      }

      this.populateTrackAhead();

      // Road Weapon Pickups (with Level Modification Tier Gating!)
      for (const pk of this.pickups) {
        if (pk.collected) continue;
        pk.pulse += dt * 4.5;
        if (Math.abs(pk.dist - p.dist) < 12 && Math.abs(pk.x - p.x) < 0.30) {
          pk.collected = true;
          this.scene.remove(pk.mesh);
          if (p.modTier < this.level.requiredModTier) {
            global.BS_Sound.playDenied();
            this.showBanner('⚠️ Car modification too low for Level ' + this.level.level + ' weapons! Upgrade in Garage.', '#f4a261', 3.0);
          } else {
            p.weapon = pk.weapon;
            p.weaponTimer = pk.weapon.duration || 20;
            p.weaponCooldown = 0;
            global.BS_Sound.playPickup();
            this.showBanner(pk.weapon.icon + ' ' + pk.weapon.name + ' EQUIPPED (20s)!', pk.weapon.color, 2.2);
            this.spawn3DBurst(this.worldPos(pk.dist, pk.x), pk.weapon.color, 10);
          }
        }
      }
      this.pickups = this.pickups.filter(pk => {
        if (pk.collected || pk.dist < p.dist - 35) { this.scene.remove(pk.mesh); return false; }
        return true;
      });

      // Road Hurdles
      for (const h of this.hurdles) {
        if (h.hit) continue;
        if (Math.abs(h.dist - p.dist) < 10 && Math.abs(h.x - p.x) < 0.27) {
          if (isInvisible || isFlying || p.jumpHeight > 0.25 || isAutoAlign) continue;
          h.hit = true;
          this.scene.remove(h.mesh);
          if (isShielded || isRamArmor) {
            this.spawn3DBurst(this.worldPos(h.dist, h.x), '#38bdf8', 10);
          } else {
            p.speed *= 0.42;
            p.stunTimer = 0.65;
            p.hp = Math.max(15, p.hp - 12);
            this.screenShake = 0.6;
            global.BS_Sound.playExplosion();
            this.spawn3DBurst(this.worldPos(h.dist, h.x), '#e63946', 14);
            this.showBanner('💥 BARRIER IMPACT! Dodge road hurdles!', '#e63946', 1.4);
          }
        }
      }
      this.hurdles = this.hurdles.filter(h => {
        if (h.hit || h.dist < p.dist - 35) { this.scene.remove(h.mesh); return false; }
        return true;
      });

      // Opponents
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

        let desired = o.baseSpeed;
        const gap = p.dist - o.dist;
        if (gap > 300) desired *= 1.18;
        else if (gap < -360) desired *= 0.88;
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

        if (Math.abs(o.dist - p.dist) < 7 && Math.abs(o.x - p.x) < 0.25) {
          if (!isInvisible && !isFlying && p.jumpHeight < 0.2) {
            if (isRamArmor) {
              o.koTimer = 4.0;
              this.player.koCount++;
              global.BS_Sound.playExplosion();
              this.showBanner('⚙️ RAMMED ' + o.name + ' OFF TRACK!', '#f4a261', 1.5);
            } else if (!isShielded) {
              p.x = Math.max(-0.88, Math.min(0.88, p.x + (p.x >= o.x ? 0.14 : -0.14)));
              p.speed *= 0.88;
            }
          }
        }
      }

      // Police Chases (Levels 11-100)
      let activePoliceNear = false;
      let closestPolicePos = null;
      for (const pol of this.police) {
        pol.sirenPhase += dt * 12;
        if (pol.koTimer > 0) {
          pol.koTimer = Math.max(0, pol.koTimer - dt);
          pol.speed *= 0.9;
          continue;
        }
        if (pol.slowTimer > 0) pol.slowTimer = Math.max(0, pol.slowTimer - dt);
        if (pol.netTimer > 0) pol.netTimer = Math.max(0, pol.netTimer - dt);

        const rel = pol.dist - p.dist;
        if (rel < -160) pol.dist = p.dist - 120;
        if (rel > 240) pol.dist = p.dist + 180;

        let pSpd = p.baseSpeed * pol.cls.speedMult;
        if (rel < -20) pSpd *= 1.24;
        else if (rel > 50) pSpd *= 0.85;
        if (pol.slowTimer > 0) pSpd *= 0.45;
        if (pol.netTimer > 0) pSpd *= 0.15;

        pol.speed += (pSpd - pol.speed) * Math.min(1, dt * 3);
        pol.dist += pol.speed * dt;
        pol.x += (p.x - pol.x) * Math.min(1, dt * 1.45);

        if (Math.abs(pol.dist - p.dist) < 120) {
          activePoliceNear = true;
          closestPolicePos = this.worldPos(pol.dist, pol.x);
        }

        if (Math.abs(pol.dist - p.dist) < 8 && Math.abs(pol.x - p.x) < 0.27) {
          if (!isInvisible && !isFlying && p.jumpHeight < 0.2) {
            if (isRamArmor) {
              pol.koTimer = 6.0;
              this.player.koCount++;
              global.BS_Sound.playExplosion();
              this.showBanner('💥 SMASHED POLICE ' + pol.cls.name + '!', '#f4a261', 1.8);
            } else if (!isShielded && p.invulnTimer <= 0) {
              p.speed *= 0.55;
              p.hp -= 18;
              p.invulnTimer = 1.4;
              this.screenShake = 0.75;
              global.BS_Sound.playExplosion();
              this.showBanner('🚨 POLICE RAM! Use weapons to knock them out!', '#e63946', 1.8);
              if (p.hp <= 0) { this.finishRace(true); return; }
            }
          }
        }
      }

      if (activePoliceNear && closestPolicePos) {
        const flash = Math.sin(this.elapsed * 14) > 0;
        this.policeLight.color.setHex(flash ? 0xff1e27 : 0x2563eb);
        this.policeLight.intensity = 2.8;
        this.policeLight.position.set(closestPolicePos.x, closestPolicePos.y + 3.2, closestPolicePos.z);
      } else {
        this.policeLight.intensity = 0;
      }

      // Police Helicopter & Bombs (Levels 81-100)
      if (this.helicopter) {
        this.helicopter.rotorAngle += dt * 28;
        this.helicopter.x += this.helicopter.dir * dt * 0.52;
        if (this.helicopter.x > 0.68) this.helicopter.dir = -1;
        if (this.helicopter.x < -0.68) this.helicopter.dir = 1;
        this.helicopter.bombTimer -= dt;
        if (this.helicopter.bombTimer <= 0) {
          this.helicopter.bombTimer = 2.6 + Math.random() * 1.8;
          const bMesh = new THREE.Mesh(this.bombGeo, this.bombMat);
          const rMesh = new THREE.Mesh(this.targetRingGeo, this.targetRingMat);
          rMesh.rotation.x = -Math.PI / 2;
          this.scene.add(bMesh, rMesh);
          this.bombs.push({
            x: Math.max(-0.75, Math.min(0.75, p.x + (Math.random() - 0.5) * 0.5)),
            dist: p.dist + 115 + Math.random() * 65,
            fuse: 1.55,
            maxFuse: 1.55,
            exploded: false,
            mesh: bMesh,
            ringMesh: rMesh
          });
          global.BS_Sound.playBombWhistle();
        }
      }

      for (const b of this.bombs) {
        b.fuse -= dt;
        if (b.fuse <= 0 && !b.exploded) {
          b.exploded = true;
          this.scene.remove(b.mesh, b.ringMesh);
          this.spawn3DBurst(this.worldPos(b.dist, b.x), '#f97316', 20);
          global.BS_Sound.playExplosion();
          this.screenShake = 0.85;
          if (Math.abs(b.dist - p.dist) < 16 && Math.abs(b.x - p.x) < 0.34) {
            if (!isInvisible && !isFlying && !isShielded) {
              p.hp = 0;
              this.showBanner('💣 BLASTED BY POLICE HELICOPTER BOMB!', '#e63946', 3.0);
              this.finishRace(true);
              return;
            }
          }
        }
      }
      this.bombs = this.bombs.filter(b => !b.exploded);

      // Projectiles
      for (const pr of this.projectiles) {
        pr.life -= dt;
        pr.dist += pr.speed * dt;
        if (pr.target && pr.target.ref.koTimer <= 0) {
          pr.x += (pr.target.ref.x - pr.x) * Math.min(1, dt * 6.5);
        }
        for (const t of this.getAllTargets()) {
          if (Math.abs(t.dist - pr.dist) < 12 && Math.abs(t.x - pr.x) < 0.32) {
            this.hitTarget(t, pr.type === 'rocket' ? 'ko' : pr.type, pr.color);
            pr.life = 0;
            break;
          }
        }
      }
      this.projectiles = this.projectiles.filter(pr => {
        if (pr.life <= 0) { this.scene.remove(pr.mesh); return false; }
        return true;
      });

      // Hazards
      for (const hz of this.hazards) {
        hz.life -= dt;
        for (const t of this.getAllTargets()) {
          if (Math.abs(t.dist - hz.dist) < 10 && Math.abs(t.x - hz.x) < 0.28) {
            this.hitTarget(t, 'slow', hz.color);
            hz.life = 0;
            break;
          }
        }
      }
      this.hazards = this.hazards.filter(hz => {
        if (hz.life <= 0) { this.scene.remove(hz.mesh); return false; }
        return true;
      });

      // 3D Particles
      for (const pt of this.particles) {
        pt.life -= dt;
        pt.vy -= 26 * dt;
        pt.mesh.position.x += pt.vx * dt;
        pt.mesh.position.y += pt.vy * dt;
        pt.mesh.position.z += pt.vz * dt;
        pt.mesh.rotation.x += dt * 5;
        pt.mesh.rotation.y += dt * 4;
      }
      this.particles = this.particles.filter(pt => {
        if (pt.life <= 0) { this.scene.remove(pt.mesh); return false; }
        return true;
      });

      global.BS_Sound.updateEngine(p.speed / Math.max(1, p.baseSpeed), p.isBoosting, activePoliceNear, !!this.helicopter);

      this.mpSyncAccum += dt;
      if (this.mpSyncAccum > 0.25) {
        this.mpSyncAccum = 0;
        global.BS_Multiplayer.sendPosition(this.profileId, p.dist, p.x, p.speed);
      }

      if (p.dist >= this.level.trackLengthMeters) {
        this.finishRace(false);
      }
    }

    sync3D(dt) {
      const p = this.player;
      this.updateRoadGeometry();

      // Scroll ground texture subtly
      if (this.groundTex) this.groundTex.offset.y = -p.dist * 0.015;

      // Sync Player 3D Car
      const pPos = this.worldPos(p.dist, p.x);
      p.mesh.position.set(pPos.x, pPos.y + p.wingHeight * 3.8 + p.jumpHeight * 4.8, 0);
      p.mesh.rotation.z = this.camRoll * 1.4;

      const ud = p.mesh.userData;
      const wheelSpin = p.speed * dt * 1.4;
      ud.wheels.forEach(w => { w.rotation.x -= wheelSpin; });
      ud.flames.forEach(f => {
        f.visible = p.isBoosting;
        if (p.isBoosting) f.scale.set(1, 1, 0.8 + Math.random() * 0.65);
      });

      // Player 3D weapon hardware visuals
      const eff = p.weapon ? p.weapon.effectType : null;
      if (ud.weaponRig) {
        ud.weaponRig.launcher.visible = !!(p.weapon && p.weapon.targeted);
        ud.weaponRig.wings.visible = p.wingHeight > 0.08;
        ud.weaponRig.shield.visible = eff === 'shield';
        if (eff === 'shield') ud.weaponRig.shield.rotation.y += dt * 1.8;
      }
      // Invisibility ghost shader
      if (eff === 'invisible') {
        ud.paintMat.transparent = true;
        ud.paintMat.opacity = 0.32;
      } else {
        ud.paintMat.transparent = false;
        ud.paintMat.opacity = 1.0;
      }

      // Smooth 3D Chase Camera + Dynamic Boost FOV + Shake
      const targetFov = p.isBoosting ? 77 : 62;
      this.camera.fov += (targetFov - this.camera.fov) * Math.min(1, dt * 6);
      this.camera.updateProjectionMatrix();

      this.camX += (pPos.x * 0.82 - this.camX) * Math.min(1, dt * 8);
      const shakeX = this.screenShake > 0 ? (Math.random() - 0.5) * this.screenShake : 0;
      const shakeY = this.screenShake > 0 ? (Math.random() - 0.5) * this.screenShake : 0;
      this.camera.position.set(this.camX + shakeX, pPos.y + 3.45 + p.wingHeight * 2.2 + shakeY, 8.1);
      this.camera.lookAt(pPos.x * 0.65, pPos.y + 1.35 + p.wingHeight * 1.6, -26);
      this.camera.rotation.z += this.camRoll;

      // Sync Start & Finish Gantries
      const startPos = this.worldPos(16, 0);
      this.startGantry.visible = (startPos.z > -220 && startPos.z < 20);
      this.startGantry.position.set(startPos.x, startPos.y, startPos.z);

      const finPos = this.worldPos(this.level.trackLengthMeters, 0);
      this.finishGantry.visible = (finPos.z > -240 && finPos.z < 25);
      this.finishGantry.position.set(finPos.x, finPos.y, finPos.z);

      // Sync Pooled Roadside Scenery
      for (const sc of this.sceneryPool) {
        while (sc.dist < p.dist - 25) sc.dist += 44 * 11;
        const rel = sc.dist - p.dist;
        const baseCurve = this.curveX(p.dist);
        const baseElev = this.elevY(p.dist);
        const cx = (this.curveX(sc.dist) - baseCurve) + sc.side * sc.offsetFromRoad;
        const cy = this.elevY(sc.dist) - baseElev;
        sc.mesh.position.set(cx, cy, -rel);
      }

      // Sync Opponents
      for (const o of this.opponents) {
        const pos = this.worldPos(o.dist, o.x);
        const visible = pos.z > -235 && pos.z < 22;
        o.mesh.visible = visible;
        if (!visible) continue;
        o.mesh.position.set(pos.x, pos.y, pos.z);
        o.mesh.rotation.y = o.koTimer > 0 ? o.koTimer * 3.5 : 0;
        o.mesh.userData.wheels.forEach(w => { w.rotation.x -= o.speed * dt * 1.3; });
        o.mesh.userData.netCage.visible = o.netTimer > 0;
      }

      // Sync Police Cars
      for (const pol of this.police) {
        const pos = this.worldPos(pol.dist, pol.x);
        const visible = pos.z > -235 && pos.z < 22;
        pol.mesh.visible = visible;
        if (!visible) continue;
        pol.mesh.position.set(pos.x, pos.y, pos.z);
        pol.mesh.rotation.y = pol.koTimer > 0 ? -pol.koTimer * 3.2 : 0;
        pol.mesh.userData.wheels.forEach(w => { w.rotation.x -= pol.speed * dt * 1.3; });
        pol.mesh.userData.netCage.visible = pol.netTimer > 0;
        const flash = Math.sin(pol.sirenPhase) > 0;
        pol.mesh.userData.redMat.color.setHex(flash ? 0xff1e27 : 0x3b070a);
        pol.mesh.userData.blueMat.color.setHex(flash ? 0x0a1c42 : 0x2563eb);
      }

      // Sync Helicopter & Bombs
      if (this.helicopter) {
        const hPos = this.worldPos(p.dist + 48, this.helicopter.x);
        this.helicopter.mesh.position.set(hPos.x, hPos.y + 15.5, hPos.z);
        this.helicopter.mesh.userData.rotorGroup.rotation.y = this.helicopter.rotorAngle;
      }
      for (const b of this.bombs) {
        const pos = this.worldPos(b.dist, b.x);
        const prog = 1 - (b.fuse / b.maxFuse);
        b.mesh.position.set(pos.x, pos.y + (1 - prog) * 16 + 0.5, pos.z);
        b.ringMesh.position.set(pos.x, pos.y + 0.08, pos.z);
        const sc = 0.6 + prog * 0.6;
        b.ringMesh.scale.set(sc, sc, 1);
      }

      // Sync Hurdles, Pickups, Projectiles, Hazards
      for (const h of this.hurdles) {
        const pos = this.worldPos(h.dist, h.x);
        h.mesh.position.set(pos.x, pos.y, pos.z);
      }
      for (const pk of this.pickups) {
        const pos = this.worldPos(pk.dist, pk.x);
        pk.mesh.position.set(pos.x, pos.y + 1.25 + Math.sin(pk.pulse) * 0.28, pos.z);
        pk.mesh.rotation.y += dt * 2.4;
      }
      for (const pr of this.projectiles) {
        const pos = this.worldPos(pr.dist, pr.x);
        pr.mesh.position.set(pos.x, pos.y + 1.0, pos.z);
      }
      for (const hz of this.hazards) {
        const pos = this.worldPos(hz.dist, hz.x);
        hz.mesh.position.set(pos.x, pos.y + 0.07, pos.z);
      }
    }

    finishRace(wasBusted) {
      this.finished = true;
      this.busted = !!wasBusted;
      global.BS_Sound.stopRaceLoop();
      const pos = wasBusted ? 10 : this.getPlayerPosition();
      if (!wasBusted && pos <= 3) global.BS_Sound.playVictory();
      else global.BS_Sound.playExplosion();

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

      // Project 3D target lock to screen coords for tactical crosshair
      let aimX = 0.5, aimY = 0.42;
      const showReticle = !!(p.weapon && p.weapon.targeted);
      if (showReticle && this.lockedTarget && this.camera) {
        const tp = this.worldPos(this.lockedTarget.dist, this.lockedTarget.x);
        const v = new global.THREE.Vector3(tp.x, tp.y + 1.1, tp.z);
        v.project(this.camera);
        aimX = Math.max(0.1, Math.min(0.9, (v.x + 1) * 0.5));
        aimY = Math.max(0.15, Math.min(0.75, (-v.y + 1) * 0.5));
      }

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
        showReticle,
        lockedTarget: !!this.lockedTarget,
        aimX,
        aimY,
        countdown: this.countdown,
        bannerMsg: this.bannerTimer > 0 ? this.bannerMsg : '',
        bannerColor: this.bannerColor
      });
    }

    // Realistic Motorsport Podium Winner Photo Frame
    static renderWinnerPhoto(canvas, opts) {
      const ctx = canvas.getContext('2d');
      const W = canvas.width = 480;
      const H = canvas.height = 250;

      const bg = ctx.createLinearGradient(0, 0, 0, H);
      bg.addColorStop(0, '#0f131a');
      bg.addColorStop(0.6, '#1b2230');
      bg.addColorStop(1, '#0c0e12');
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, W, H);

      // Stadium floodlight beams
      ctx.fillStyle = 'rgba(255,245,220,0.08)';
      ctx.beginPath(); ctx.moveTo(110, 0); ctx.lineTo(20, H); ctx.lineTo(200, H); ctx.closePath(); ctx.fill();
      ctx.beginPath(); ctx.moveTo(370, 0); ctx.lineTo(280, H); ctx.lineTo(460, H); ctx.closePath(); ctx.fill();

      // Asphalt podium floor
      ctx.fillStyle = '#141820';
      ctx.fillRect(0, H - 62, W, 62);
      ctx.strokeStyle = '#d97706';
      ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(0, H - 62); ctx.lineTo(W, H - 62); ctx.stroke();

      // Metallic Winner Car silhouette
      const cx = W * 0.5, cy = H - 48;
      ctx.fillStyle = opts.carColor || '#b91c1c';
      ctx.beginPath();
      ctx.moveTo(cx - 82, cy); ctx.lineTo(cx - 64, cy - 36); ctx.lineTo(cx + 64, cy - 36); ctx.lineTo(cx + 82, cy);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#0f172a';
      ctx.beginPath();
      ctx.moveTo(cx - 42, cy - 34); ctx.lineTo(cx - 24, cy - 58); ctx.lineTo(cx + 24, cy - 58); ctx.lineTo(cx + 42, cy - 34);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#fff8e7';
      ctx.fillRect(cx - 72, cy - 16, 18, 6);
      ctx.fillRect(cx + 54, cy - 16, 18, 6);

      // Draw celebratory race models beside the winner car
      const drawModel = (mx, my, dir) => {
        ctx.save();
        ctx.translate(mx, my);
        ctx.fillStyle = '#2b1810';
        ctx.beginPath(); ctx.arc(0, -68, 12, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#f2c6a0';
        ctx.beginPath(); ctx.arc(0, -65, 9, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#b91c1c';
        ctx.beginPath(); ctx.moveTo(-9, -54); ctx.lineTo(9, -54); ctx.lineTo(13, -24); ctx.lineTo(-13, -24); ctx.closePath(); ctx.fill();
        ctx.strokeStyle = '#f2c6a0'; ctx.lineWidth = 4;
        ctx.beginPath(); ctx.moveTo(-5, -24); ctx.lineTo(-6, 0); ctx.moveTo(5, -24); ctx.lineTo(6, 0); ctx.stroke();
        // Checkered flag
        ctx.strokeStyle = '#cbd5e1'; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(dir * 9, -46); ctx.lineTo(dir * 30, -78); ctx.stroke();
        ctx.fillStyle = '#f8fafc'; ctx.fillRect(dir * 30, -82, dir * 18, 12);
        ctx.fillStyle = '#11141a'; ctx.fillRect(dir * 30, -82, dir * 9, 6); ctx.fillRect(dir * 39, -76, dir * 9, 6);
        ctx.restore();
      };
      drawModel(cx - 122, cy + 4, 1);
      drawModel(cx + 122, cy + 4, -1);

      // Crisp Motorsport Photo Frame
      ctx.strokeStyle = '#d97706';
      ctx.lineWidth = 3;
      ctx.strokeRect(8, 8, W - 16, H - 16);
      ctx.fillStyle = '#f8fafc';
      ctx.font = 'bold 17px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText('OFFICIAL PODIUM PHOTO  •  #' + (opts.position || 1) + ' PLACE', W * 0.5, 34);
      ctx.fillStyle = '#f4a261';
      ctx.font = 'bold 13px sans-serif';
      ctx.fillText((opts.playerName || 'RACER') + '  •  LEVEL ' + opts.levelNum + ' — ' + opts.levelName, W * 0.5, 56);
      ctx.fillStyle = 'rgba(203,213,225,0.75)';
      ctx.font = '11px sans-serif';
      ctx.fillText('BLACKSWAN TEAM  •  www.blackswanofficial.xyz', W * 0.5, H - 18);
    }
  }

  global.BS_RacingEngine = RacingEngine3D;
})(window);
