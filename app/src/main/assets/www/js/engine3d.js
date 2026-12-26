// Blackswan Car Racing v3.0 - PBR Wet Asphalt, HDR Reflections, Clear 3D Weapon Billboards, Flip Crashes & Fire VFX
(function (global) {
  'use strict';

  const ROAD_HALF_W = 8.4;
  const ROAD_SEGS = 64;
  const SEG_LEN = 3.8;

  function createPBRAsphaltMaps() {
    const THREE = global.THREE;
    const size = 1024;
    const cColor = document.createElement('canvas');
    cColor.width = size; cColor.height = size;
    const ctx = cColor.getContext('2d');

    const cRough = document.createElement('canvas');
    cRough.width = size; cRough.height = size;
    const rCtx = cRough.getContext('2d');

    // Albedo base dark asphalt
    ctx.fillStyle = '#202329';
    ctx.fillRect(0, 0, size, size);
    // Roughness base (mid-high matte asphalt)
    rCtx.fillStyle = '#b8b8b8';
    rCtx.fillRect(0, 0, size, size);

    // Fine mineral aggregate grain
    for (let i = 0; i < 9000; i++) {
      const x = Math.random() * size;
      const y = Math.random() * size;
      const v = 24 + Math.floor(Math.random() * 28);
      ctx.fillStyle = 'rgb(' + v + ',' + v + ',' + (v + 4) + ')';
      ctx.fillRect(x, y, 2, 2);
      const rv = 150 + Math.floor(Math.random() * 80);
      rCtx.fillStyle = 'rgb(' + rv + ',' + rv + ',' + rv + ')';
      rCtx.fillRect(x, y, 3, 3);
    }

    // Damp reflective tire tracks & subtle wet sheen puddles (low roughness = glossy reflection!)
    ctx.fillStyle = 'rgba(0,0,0,0.22)';
    rCtx.fillStyle = '#3c3c3c'; // wet specular sheen
    [190, 390, 630, 830].forEach(lx => {
      ctx.fillRect(lx - 36, 0, 72, size);
      rCtx.fillRect(lx - 42, 0, 84, size);
    });

    // Red & white motorsport curbs
    for (let y = 0; y < size; y += 128) {
      ctx.fillStyle = (y / 128) % 2 === 0 ? '#b91c1c' : '#e5e7eb';
      ctx.fillRect(0, y, 42, 128);
      ctx.fillRect(size - 42, y, 42, 128);
    }

    // Crisp solid white edge lines
    ctx.fillStyle = '#f1f5f9';
    ctx.fillRect(50, 0, 12, size);
    ctx.fillRect(size - 62, 0, 12, size);

    // Double yellow highway centerline
    ctx.fillStyle = '#d97706';
    ctx.fillRect(498, 0, 10, size);
    ctx.fillRect(516, 0, 10, size);

    // Dashed white lane dividers
    ctx.fillStyle = 'rgba(241,245,249,0.88)';
    for (let y = 40; y < size; y += 256) {
      ctx.fillRect(276, y, 12, 132);
      ctx.fillRect(736, y, 12, 132);
    }

    const map = new THREE.CanvasTexture(cColor);
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.anisotropy = 4;

    const roughnessMap = new THREE.CanvasTexture(cRough);
    roughnessMap.wrapS = roughnessMap.wrapT = THREE.RepeatWrapping;
    roughnessMap.anisotropy = 4;

    return { map, roughnessMap };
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
    const tex = new global.THREE.CanvasTexture(c);
    tex.wrapS = tex.wrapT = global.THREE.RepeatWrapping;
    tex.repeat.set(22, 22);
    return tex;
  }

  function createBuildingTexture(isNight) {
    const c = document.createElement('canvas');
    c.width = 128; c.height = 256;
    const ctx = c.getContext('2d');
    ctx.fillStyle = isNight ? '#121722' : '#3a4250';
    ctx.fillRect(0, 0, 128, 256);
    for (let y = 10; y < 248; y += 16) {
      for (let x = 8; x < 120; x += 18) {
        const lit = Math.random() > (isNight ? 0.35 : 0.7);
        ctx.fillStyle = lit ? (isNight ? '#fde68a' : '#cbd5e1') : '#1e2430';
        ctx.fillRect(x, y, 10, 9);
      }
    }
    const tex = new global.THREE.CanvasTexture(c);
    tex.wrapS = tex.wrapT = global.THREE.RepeatWrapping;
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
    return new global.THREE.CanvasTexture(c);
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
    return new global.THREE.CanvasTexture(c);
  }

  class RacingEngine3D {
    constructor(canvas, callbacks) {
      this.canvas = canvas;
      this.cb = callbacks || {};
      this.rafId = null;
      this.lastTime = 0;
      this.running = false;
      this.paused = false;

      // Controls (Keyboard + Analog Virtual Joystick)
      this.keys = { left: false, right: false, brake: false, boost: false };
      this.joystickX = 0; // -1.0 .. +1.0 proportional steering
      this.joystickY = 0; // -1.0 (accel) .. +1.0 (brake)

      this.renderer = null;
      this.scene = null;
      this.camera = null;
      this.asphaltMaps = null;
      this.quality = 'high';
      this.pipeline = null;
      this.sunLight = null;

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
      this.smokeAccum = 0;
      this.camRoll = 0;
      this.camX = 0;
      this.coastal = null;
      this.crowdStands = [];
      this.heliRockets = [];
      this.speedLines = null;
      this.lastGear = 0;
      this.launchPlayed = false;
    }

    curveX(dist) {
      const ci = this.level ? this.level.curveIntensity : 0.4;
      return Math.sin(dist * 0.0042) * 26 * ci + Math.sin(dist * 0.0017) * 18 * ci;
    }

    elevY(dist) {
      const ci = this.level ? this.level.curveIntensity : 0.4;
      return Math.sin(dist * 0.0055) * 3.2 * ci;
    }

    worldPos(dist, laneNorm) {
      const rel = dist - this.player.dist;
      const baseCurve = this.curveX(this.player.dist);
      const baseElev = this.elevY(this.player.dist);
      const cx = (this.curveX(dist) - baseCurve) + laneNorm * (ROAD_HALF_W - 1.4);
      const cy = (this.elevY(dist) - baseElev);
      return { x: cx, y: cy, z: -rel };
    }

    initRenderer() {
      const THREE = global.THREE;
      if (!this.renderer) {
        this.renderer = new THREE.WebGLRenderer({
          canvas: this.canvas,
          antialias: true,
          powerPreference: 'high-performance'
        });
        const qCfg = global.BS_HdriPBR3D ? global.BS_HdriPBR3D.getQualityConfig(this.quality) : { maxDpr: 1.5, shadows: true };
        this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, qCfg.maxDpr));
        this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
        this.renderer.toneMappingExposure = 0.88;
        if (THREE.sRGBEncoding) this.renderer.outputEncoding = THREE.sRGBEncoding;
        this.renderer.physicallyCorrectLights = true;
        this.renderer.shadowMap.enabled = qCfg.shadows;
        this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
      }
      if (!this.asphaltMaps) {
        this.asphaltMaps = createPBRAsphaltMaps();
      }
    }

    buildScene() {
      const THREE = global.THREE;
      const pal = this.level.palette;

      this.pipeline = null;
      this.scene = new THREE.Scene();
      this.scene.background = new THREE.Color(pal.fog);
      this.scene.fog = new THREE.FogExp2(new THREE.Color(pal.fog), pal.fogDensity);

      const qCfg = global.BS_HdriPBR3D ? global.BS_HdriPBR3D.getQualityConfig(this.quality) : { maxDpr: 1.5, shadows: true, shadowSize: 1024 };
      // Instant procedural HDR fallback -> immediately upgraded to real Poly Haven .hdr skybox!
      if (global.BS_CarMesh3D && global.BS_CarMesh3D.createHDREnvMap) {
        const env = global.BS_CarMesh3D.createHDREnvMap(this.renderer, pal.skyTop, pal.skyHorizon, pal.ground);
        if (env) this.scene.environment = env;
      }

      this.camera = new THREE.PerspectiveCamera(62, 16 / 9, 0.25, 340);
      this.camera.position.set(0, 3.6, 8.2);
      this.camera.lookAt(0, 1.4, -28);

      const skyGeo = new THREE.SphereGeometry(280, 20, 14);
      const skyMat = new THREE.MeshBasicMaterial({
        map: createSkyDomeTexture(pal.skyTop, pal.skyHorizon),
        side: THREE.BackSide,
        fog: false
      });
      this.skyDome = new THREE.Mesh(skyGeo, skyMat);
      this.scene.add(this.skyDome);

      // Apply Real Photographic Poly Haven .hdr Skybox & Reflection Map for this biome
      if (global.BS_HdriPBR3D) {
        const biomeKey = global.BS_HdriPBR3D.pickBiomeHdri(pal);
        global.BS_HdriPBR3D.applyHdriToScene(this.renderer, this.scene, biomeKey, {
          setBackground: true,
          hideSkyDome: this.skyDome
        });
      }

      this.scene.add(new THREE.HemisphereLight(new THREE.Color(pal.ambient), new THREE.Color(pal.ground), pal.night ? 0.55 : 0.72));
      const sun = new THREE.DirectionalLight(new THREE.Color(pal.sunColor), (pal.sunIntensity || 1.2) * 1.45);
      sun.position.set(34, 32, 14);
      sun.castShadow = qCfg.shadows;
      const smSize = qCfg.name === 'balanced' ? 512 : 2048;
      sun.shadow.mapSize.set(smSize, smSize);
      sun.shadow.camera.near = 2;
      sun.shadow.camera.far = 140;
      const sd = 42;
      sun.shadow.camera.left = -sd;
      sun.shadow.camera.right = sd;
      sun.shadow.camera.top = sd;
      sun.shadow.camera.bottom = -sd;
      sun.shadow.bias = -0.0006;
      this.sunLight = sun;
      this.scene.add(sun);

      this.policeLight = new THREE.PointLight(0xff1e27, 0, 32);
      this.scene.add(this.policeLight);

      // Dynamic orange fire light when player's car is burning!
      this.fireLight = new THREE.PointLight(0xff5500, 0, 16);
      this.scene.add(this.fireLight);

      this.groundTex = createTerrainTexture(pal.ground);
      const groundMat = new THREE.MeshStandardMaterial({ map: this.groundTex, roughness: 0.96, metalness: 0.02, envMapIntensity: 0.22 });
      this.groundMesh = new THREE.Mesh(new THREE.PlaneGeometry(520, 520), groundMat);
      this.groundMesh.rotation.x = -Math.PI / 2;
      this.groundMesh.position.set(0, -1.6, -120);
      this.groundMesh.receiveShadow = true;
      this.scene.add(this.groundMesh);
      if (global.BS_EnvAssets3D) {
        global.BS_EnvAssets3D.applyPBRTerrain(groundMat, pal);
      }
      this.vfx = global.BS_VFX3D ? new global.BS_VFX3D.VFXSystem3D(this.scene) : null;


      // Continuous Curved 3D Wet-Reflective PBR Road Ribbon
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
        map: this.asphaltMaps.map,
        roughnessMap: this.asphaltMaps.roughnessMap,
        bumpMap: this.asphaltMaps.roughnessMap,
        bumpScale: 0.06,
        roughness: pal.weather === 'rain' ? 0.45 : 0.72,
        metalness: pal.weather === 'rain' ? 0.35 : 0.16
      });
      this.roadMesh = new THREE.Mesh(this.roadGeo, roadMat);
      this.roadMesh.frustumCulled = false;
      this.roadMesh.receiveShadow = true;
      this.scene.add(this.roadMesh);

      // Upgrade road material to real Poly Haven 2K Photographic PBR Wet Asphalt (Albedo + Normal + Roughness)
      if (global.BS_HdriPBR3D) {
        global.BS_HdriPBR3D.loadPBRAsphalt(this.renderer).then((pbr) => {
          if (!pbr || !this.roadMesh || !this.roadMesh.material) return;
          const m = this.roadMesh.material;
          m.map = pbr.map;
          m.normalMap = pbr.normalMap;
          m.normalScale = new THREE.Vector2(0.85, 0.85);
          m.roughnessMap = pbr.roughnessMap;
          m.bumpMap = null;
          m.roughness = pal.weather === 'rain' ? 0.34 : 0.58;
          m.envMapIntensity = pal.weather === 'rain' ? 1.15 : 0.72;
          m.metalness = pal.weather === 'rain' ? 0.42 : 0.22;
          m.needsUpdate = true;
          this.asphaltMaps = pbr;
        });
      }

      // Guardrails
      this.railMat = new THREE.MeshStandardMaterial({ color: 0x9ca3af, metalness: 0.78, roughness: 0.32 });
      this.leftRailGeo = new THREE.BufferGeometry();
      this.rightRailGeo = new THREE.BufferGeometry();
      this.leftRailGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array((ROAD_SEGS + 1) * 2 * 3), 3));
      this.rightRailGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array((ROAD_SEGS + 1) * 2 * 3), 3));
      this.leftRailGeo.setIndex(indices);
      this.rightRailGeo.setIndex(indices);
      this.leftRail = new THREE.Mesh(this.leftRailGeo, this.railMat);
      this.rightRail = new THREE.Mesh(this.rightRailGeo, this.railMat);
      this.leftRail.frustumCulled = false;
      this.rightRail.frustumCulled = false;
      this.scene.add(this.leftRail, this.rightRail);

      this.buildSceneryPool(pal);

      this.startGantry = this.createGantryMesh('START • ' + this.level.name.toUpperCase());
      this.finishGantry = this.createGantryMesh('FINISH LINE • BLACKSWAN');
      this.coastal = null;
      if (global.BS_Coastal3D && global.BS_Coastal3D.isCoastalLevel(this.level)) {
        this.coastal = global.BS_Coastal3D.buildCoastalWorld(this);
      }
      this.buildCrowd();
      this.buildSpeedLines();

      this.scene.add(this.startGantry, this.finishGantry);
      [this.startGantry, this.finishGantry].forEach(gt => gt.traverse(o => { if (o.isMesh) { o.castShadow = true; } }));

      // Indestructible Heavy Concrete Highway Barricade Geometry
      this.hurdleGeo = new THREE.BoxGeometry(3.4, 1.18, 1.05);
      this.hurdleMat = new THREE.MeshStandardMaterial({ color: 0x64748b, roughness: 0.85, metalness: 0.15 });
      this.hurdleWarnMat = new THREE.MeshStandardMaterial({ color: 0xd97706, roughness: 0.5, metalness: 0.25 });
      this.pickupRingGeo = new THREE.RingGeometry(1.15, 1.65, 24);
      this.projGeo = new THREE.SphereGeometry(0.40, 8, 8);
      this.bombGeo = new THREE.SphereGeometry(0.55, 10, 10);
      this.bombMat = new THREE.MeshStandardMaterial({ color: 0x18181b, metalness: 0.7, roughness: 0.3 });
      this.targetRingGeo = new THREE.RingGeometry(1.6, 2.5, 24);
      this.targetRingMat = new THREE.MeshBasicMaterial({ color: 0xef4444, side: THREE.DoubleSide, transparent: true, opacity: 0.78 });
      this.particleGeo = new THREE.BoxGeometry(0.44, 0.44, 0.44);
    }

    createGantryMesh(label) {
      const THREE = global.THREE;
      const g = new THREE.Group();
      const steel = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.78, roughness: 0.28 });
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
      const bldgMat = new THREE.MeshStandardMaterial({ map: bldgTex, roughness: 0.58, metalness: 0.32 });
      const trunkMat = new THREE.MeshStandardMaterial({ color: 0x4a3525, roughness: 0.9 });
      const leafColor = pal.scenery === 'snow_pines' ? 0xcfdbe6 : (pal.scenery === 'palms' ? 0x2f6b32 : 0x234729);
      const leafMat = new THREE.MeshStandardMaterial({ color: leafColor, roughness: 0.85 });
      const rockMat = new THREE.MeshStandardMaterial({ color: pal.scenery === 'desert' ? 0x8c5638 : 0x4b5563, roughness: 0.92 });
      const poleMat = new THREE.MeshStandardMaterial({ color: 0x64748b, metalness: 0.75, roughness: 0.28 });
      const bulbMat = new THREE.MeshBasicMaterial({ color: pal.night ? 0xfde68a : 0xe2e8f0 });

      for (let i = 0; i < 44; i++) {
        const side = i % 2 === 0 ? -1 : 1;
        let prop = new THREE.Group();
        const isLight = (i % 5 === 0);
        const isSkylineBldg = (pal.scenery === 'buildings') ? !isLight : (i % 4 === 3);

        if (global.BS_EnvAssets3D) {
          if (isLight) {
            prop = global.BS_EnvAssets3D.createRealisticStreetlight(side, !!pal.night);
          } else if (isSkylineBldg) {
            prop = global.BS_EnvAssets3D.createRealisticBuilding(i, !!pal.night, i + 1);
          } else {
            const tKind = pal.scenery === 'snow_pines' ? 'snow_pines' : (pal.scenery === 'palms' ? 'palms' : 'lush');
            prop = global.BS_EnvAssets3D.createRealisticTree(tKind, i + 1);
          }
        }

        // Place trees close enough to cast crisp leafy shadows onto the shoulder & wet asphalt, buildings behind them!
        const offsetFromRoad = isLight
          ? (ROAD_HALF_W + 1.5)
          : (isSkylineBldg ? (ROAD_HALF_W + 15.5 + (i % 4) * 5.0) : (ROAD_HALF_W + 3.2 + (i % 4) * 2.4));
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
      const startHp = Math.max(25, Math.min(100, typeof config.initialCondition === 'number' ? config.initialCondition : 100));

      const playerMesh = global.BS_CarMesh3D.createCarMesh({
        color: config.carColor || config.carModel.defaultColor,
        style: config.carModel.style || 'diablo',
        upgradeLevel: stats.modTier,
        isPlayer: true
      });
      this.scene.add(playerMesh);
      if (global.BS_ModelLoader3D && global.BS_ModelLoader3D.applyVisualDamage) global.BS_ModelLoader3D.applyVisualDamage(playerMesh, startHp);

      this.player = {
        id: this.profileId,
        name: config.displayName || this.profileId,
        x: 0,
        dist: 0,
        speed: 0,
        baseSpeed: baseCruise,
        accel: 24 + stats.torque * 0.35,
        color: config.carColor || config.carModel.defaultColor,
        style: config.carModel.style || 'diablo',
        modTier: stats.modTier,
        hp: startHp,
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
        flipTimer: 0,
        flipDir: 1,
        wingHeight: 0,
        jumpHeight: 0,
        koCount: 0,
        mesh: playerMesh
      };

      const roster = (config.roster || []).filter(r => !r.isSelf).slice(0, 9);
      const realisticColors = ['#1e3a5f', '#4b5563', '#e5e7eb', '#14532d', '#c2410c', '#b89b5e', '#181a20', '#9ca3af', '#991b1b'];
      const styles = ['diablo', 'coupe', 'muscle', 'super', 'hyper'];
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

      if (this.level.hasPolice && this.level.policeClass) {
        const pCount = this.level.level >= 60 ? 3 : 2;
        for (let i = 0; i < pCount; i++) this.spawnPoliceCar(-35 - i * 75);
      }

      if (this.level.hasHelicopter) {
        const hMesh = global.BS_CarMesh3D.createHelicopterMesh();
        this.scene.add(hMesh);
        this.helicopter = { x: 0, dir: 1, rotorAngle: 0, bombTimer: 3.5, mesh: hMesh };
      }

      this.nextHurdleDist = 140;
      this.nextPickupDist = 85;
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

      // Indestructible Solid Concrete Highway Barricades
      while (this.nextHurdleDist < horizon && this.nextHurdleDist < trackLen - 120) {
        const g = new THREE.Group();
        const block = new THREE.Mesh(this.hurdleGeo, this.hurdleMat);
        block.position.y = 0.59;
        const stripe = new THREE.Mesh(new THREE.BoxGeometry(3.46, 0.28, 1.09), this.hurdleWarnMat);
        stripe.position.y = 0.85;
        g.add(block, stripe);
        this.scene.add(g);

        this.hurdles.push({
          dist: this.nextHurdleDist,
          x: (Math.random() * 1.45) - 0.725,
          hitCooldown: 0,
          mesh: g
        });
        const gap = Math.max(92, 220 - this.level.hurdleDensity * 105) + Math.random() * 85;
        this.nextHurdleDist += gap;
      }

      // Clear, Unmistakable 3D Weapon Icon Billboard Sprites + Glowing Base Ring
      while (this.nextPickupDist < horizon && this.nextPickupDist < trackLen - 150) {
        const pool = this.level.weapons;
        const wId = pool[Math.floor(Math.random() * pool.length)];
        const weaponObj = global.BS_WEAPON_MAP[wId] || global.BS_WEAPONS[0];

        const group = new THREE.Group();
        // Glowing base ring on asphalt
        const ring = new THREE.Mesh(
          this.pickupRingGeo,
          new THREE.MeshBasicMaterial({ color: new THREE.Color(weaponObj.color), side: THREE.DoubleSide, transparent: true, opacity: 0.75 })
        );
        ring.rotation.x = -Math.PI / 2;
        ring.position.y = 0.08;
        group.add(ring);

        // Large unmistakable 3D Billboard Sprite showing exact weapon icon + label
        const tex = global.BS_WeaponIcons ? global.BS_WeaponIcons.getWeaponTexture(weaponObj) : null;
        const spriteMat = new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false });
        const sprite = new THREE.Sprite(spriteMat);
        sprite.scale.set(3.4, 3.4, 1);
        sprite.position.y = 2.15;
        group.add(sprite);

        this.scene.add(group);
        this.pickups.push({
          dist: this.nextPickupDist,
          x: (Math.random() * 1.36) - 0.68,
          weapon: weaponObj,
          collected: false,
          pulse: Math.random() * 6.28,
          mesh: group,
          sprite
        });
        this.nextPickupDist += 145 + Math.random() * 95;
      }
    }

    rebuildPipeline() {
      if (!this.renderer || !this.scene || !this.camera) return;
      const qCfg = global.BS_HdriPBR3D ? global.BS_HdriPBR3D.getQualityConfig(this.quality) : { maxDpr: 1.5, shadows: true };
      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, qCfg.maxDpr));
      this.renderer.shadowMap.enabled = qCfg.shadows;
      if (this.sunLight) this.sunLight.castShadow = qCfg.shadows;
      this.pipeline = global.BS_HdriPBR3D
        ? global.BS_HdriPBR3D.createBloomPipeline(this.renderer, this.scene, this.camera, this.viewW || 640, this.viewH || 360, this.quality)
        : null;
    }

    setQuality(quality) {
      this.quality = quality || 'high';
      this.rebuildPipeline();
      this.resize();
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
      if (!this.pipeline && this.scene) {
        this.rebuildPipeline();
      } else if (this.pipeline && this.pipeline.composer) {
        this.pipeline.composer.setSize(w, h);
      }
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
      if (this.rafId) { cancelAnimationFrame(this.rafId); this.rafId = null; }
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

    createMissileMesh(colorHex) {
      const THREE = global.THREE;
      const g = new THREE.Group();
      const body = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.13, 1.3, 10), new THREE.MeshStandardMaterial({ color: new THREE.Color(colorHex || '#d1d5db'), metalness: 0.8, roughness: 0.3 }));
      body.rotation.x = Math.PI / 2;
      const nose = new THREE.Mesh(new THREE.ConeGeometry(0.13, 0.45, 10), new THREE.MeshStandardMaterial({ color: 0xb91c1c, metalness: 0.5, roughness: 0.4 }));
      nose.rotation.x = -Math.PI / 2; nose.position.z = -0.87;
      const tail = new THREE.Mesh(new THREE.ConeGeometry(0.2, 0.7, 10), new THREE.MeshBasicMaterial({ color: 0xffa033, transparent: true, opacity: 0.9, blending: THREE.AdditiveBlending, depthWrite: false }));
      tail.rotation.x = Math.PI / 2; tail.position.z = 0.95;
      g.add(body, nose, tail);
      return g;
    }

    buildCrowd() {
      this.crowdStands = [];
      if (!global.BS_EnvAssets3D || !global.BS_EnvAssets3D.createGrandstand) return;
      [-1, 1].forEach(side => {
        [16, this.level.trackLengthMeters].forEach((d, gi) => {
          const st = global.BS_EnvAssets3D.createGrandstand(side, side + gi * 3 + 2);
          this.scene.add(st);
          this.crowdStands.push({ mesh: st, side, dist: d + (gi ? 6 : -4), off: ROAD_HALF_W + 5.2 });
          const rm = global.BS_EnvAssets3D.createRaceModel(side, gi + (side > 0 ? 1 : 0));
          this.scene.add(rm);
          this.crowdStands.push({ mesh: rm, side, dist: d + (gi ? 2 : -8), off: ROAD_HALF_W + 2.4 });
        });
      });
    }

    buildSpeedLines() {
      const THREE = global.THREE;
      const g = new THREE.Group();
      const mat = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false });
      const lines = [];
      for (let i = 0; i < 26; i++) {
        const ln = new THREE.Mesh(new THREE.PlaneGeometry(0.05, 5 + Math.random() * 5), mat);
        const a = Math.random() * Math.PI * 2;
        const r = 7 + Math.random() * 6;
        ln.position.set(Math.cos(a) * r, 0.6 + Math.abs(Math.sin(a)) * r * 0.8, -Math.random() * 40);
        g.add(ln); lines.push(ln);
      }
      g.visible = false;
      this.scene.add(g);
      this.speedLines = { group: g, mat, lines };
    }

    updateCrowdAndSpeedLines(dt, t) {
      const p = this.player;
      const baseCurve = this.curveX(p.dist);
      const baseElev = this.elevY(p.dist);
      for (const cs of this.crowdStands) {
        const rel = cs.dist - p.dist;
        cs.mesh.visible = rel > -30 && rel < 260;
        cs.mesh.position.set((this.curveX(cs.dist) - baseCurve) + cs.side * cs.off, this.elevY(cs.dist) - baseElev, -rel);
        if (cs.mesh.visible && global.BS_EnvAssets3D.animateCrowd) global.BS_EnvAssets3D.animateCrowd(cs.mesh, t);
      }
      if (this.speedLines) {
        const sr = p.speed / Math.max(1, p.baseSpeed);
        const target = (this.countdown <= 0 && (sr > 1.0 || p.isBoosting)) ? Math.min(0.42, (sr - 1.0) * 0.6 + (p.isBoosting ? 0.25 : 0)) : 0;
        this.speedLines.mat.opacity += (target - this.speedLines.mat.opacity) * Math.min(1, dt * 5);
        this.speedLines.group.position.set(p.mesh.position.x, p.mesh.position.y, 0);
        for (const ln of this.speedLines.lines) {
          ln.position.z += (40 + p.speed * 1.6) * dt;
          if (ln.position.z > 8) ln.position.z = -45;
        }
      }
    }

    launchHeliRocket() {
      const p = this.player;
      const mesh = this.createMissileMesh('#e5e7eb');
      this.scene.add(mesh);
      const start = this.worldPos(p.dist + 3, p.x);
      this.heliRockets.push({ mesh, t: 0, dur: 1.05, sx: start.x, sy: start.y + 1.2, sz: start.z });
      this.showBanner('🚀 ANTI-AIR LOCK! Missile launched at Police Helicopter!', '#38bdf8', 1.6);
    }

    updateHeliRockets(dt) {
      if (!this.heliRockets.length) return;
      const p = this.player;
      for (const r of this.heliRockets) {
        r.t += dt;
        const k = Math.min(1, r.t / r.dur);
        let tx = 0, ty = 16, tz = -40;
        if (this.helicopter) {
          const hp = this.worldPos(p.dist + 48, this.helicopter.x);
          tx = hp.x; ty = hp.y + 15.5; tz = hp.z;
        }
        const arc = Math.sin(k * Math.PI) * 3.0;
        const nx = r.sx + (tx - r.sx) * k;
        const ny = r.sy + (ty - r.sy) * k + arc;
        const nz = r.sz + (tz - r.sz) * k;
        r.mesh.position.set(nx, ny, nz);
        if (this.vfx) this.vfx.emitRocketSmoke({ x: nx, y: ny, z: nz + 1.0 }, 1.1);
        if (k >= 1 && !r.done) {
          r.done = true;
          if (this.vfx) this.vfx.spawnShrapnelBlast({ x: nx, y: ny - 1, z: nz }, 2.0);
          global.BS_Sound.playExplosion();
          this.screenShake = 0.6;
          if (this.helicopter) {
            this.helicopter.hitCount = (this.helicopter.hitCount || 0) + 1;
            this.helicopter.bombTimer = Math.max(this.helicopter.bombTimer, 6.5);
            this.helicopter.dir = -this.helicopter.dir;
            if (this.helicopter.hitCount >= 2) {
              this.helicopter.retreated = true;
              this.scene.remove(this.helicopter.mesh);
              this.helicopter = null;
              this.showBanner('🚁💥 POLICE HELICOPTER HIT & DRIVEN BACK!', '#f4a261', 2.4);
            } else {
              this.showBanner('🚁💥 DIRECT HIT! Helicopter bomb run interrupted!', '#f4a261', 2.0);
            }
          }
        }
      }
      this.heliRockets = this.heliRockets.filter(r => { if (r.done) { this.scene.remove(r.mesh); return false; } return true; });
    }

    spawn3DBurst(pos3D, colorHex, count, riseOnly) {
      const THREE = global.THREE;
      const mat = new THREE.MeshBasicMaterial({ color: new THREE.Color(colorHex || '#f97316') });
      for (let i = 0; i < count; i++) {
        const m = new THREE.Mesh(this.particleGeo, mat);
        m.position.set(pos3D.x + (Math.random() - 0.5) * 1.1, pos3D.y + 0.9, pos3D.z + (Math.random() - 0.5) * 1.4);
        this.scene.add(m);
        this.particles.push({
          mesh: m,
          vx: (Math.random() - 0.5) * (riseOnly ? 3.5 : 18),
          vy: riseOnly ? (2.5 + Math.random() * 4.5) : (4 + Math.random() * 14),
          vz: riseOnly ? (4 + Math.random() * 6) : ((Math.random() - 0.5) * 18),
          gravity: riseOnly ? -2 : 26,
          life: riseOnly ? (0.45 + Math.random() * 0.3) : (0.45 + Math.random() * 0.45)
        });
      }
    }

    // Trigger Real 3D Car Flip / Barrel-Roll Crash
    triggerPlayerCrash(damageAmt, reasonMsg, forceFlip) {
      const p = this.player;
      p.hp = Math.max(0, p.hp - damageAmt);
      p.speed *= 0.36;
      p.stunTimer = 0.9;
      p.invulnTimer = 1.6;
      this.screenShake = 0.95;
      global.BS_Sound.playCrash();
      if (window.AndroidBridge && window.AndroidBridge.vibrate) window.AndroidBridge.vibrate(140);

      if (forceFlip || p.speed > 28) {
        p.flipTimer = 1.15;
        p.flipDir = Math.random() > 0.5 ? 1 : -1;
      }

      const pos = this.worldPos(p.dist, p.x);
      if (this.vfx) {
        this.vfx.spawnCollisionSparks(pos, 26);
        if (p.hp <= 0) this.vfx.spawnExplosion(pos, 1.35);
      } else {
        this.spawn3DBurst(pos, '#f97316', 18, false);
      }
      if (global.BS_ModelLoader3D && global.BS_ModelLoader3D.applyVisualDamage) {
        global.BS_ModelLoader3D.applyVisualDamage(p.mesh, p.hp);
      }
      this.showBanner(reasonMsg + ' (-' + damageAmt + '% Hull)', '#e63946', 2.2);

      if (p.hp <= 0) {
        global.BS_Sound.playExplosion();
        this.finishRace(true);
      }
    }

    hitTarget(targetWrapper, mode, color) {
      const t = targetWrapper.ref;
      if (mode === 'ko') {
        if (targetWrapper.kind === 'police') {
          t.hp -= 1;
          if (t.hp <= 0) {
            t.koTimer = 6.5; t.hp = t.maxHp; this.player.koCount++;
            global.BS_Sound.playExplosion();
            this.showBanner('💥 POLICE ' + t.cls.name.toUpperCase() + ' KNOCKED OUT!', '#e63946', 2.0);
          } else { t.slowTimer = 2.5; }
        } else {
          t.koTimer = 5.0; this.player.koCount++;
          global.BS_Sound.playExplosion();
          this.showBanner('💥 ' + t.name + ' KNOCKED OUT!', '#e63946', 1.8);
        }
        this.screenShake = 0.7;
      } else if (mode === 'net_trap') {
        t.netTimer = 4.5; t.speed *= 0.25;
        this.showBanner('🕸️ ' + (targetWrapper.kind === 'police' ? 'POLICE' : t.name) + ' TRAPPED IN NET!', '#f4a261', 1.8);
      } else if (mode === 'freeze') {
        t.freezeTimer = 4.0; t.netTimer = 4.0; t.speed = 0;
      } else if (mode === 'emp' || mode === 'slow') {
        t.slowTimer = 4.2;
      } else if (mode === 'shove') {
        t.x = Math.max(-0.9, Math.min(0.9, t.x + (t.x >= this.player.x ? 0.55 : -0.55)));
        t.slowTimer = 2.5;
      }
      if (this.vfx && mode === 'ko') this.vfx.spawnShrapnelBlast(this.worldPos(t.dist, t.x), 1.6);
      else this.spawn3DBurst(this.worldPos(t.dist, t.x), color || '#f97316', 14, false);
    }

    triggerAction() {
      if (!this.running || this.paused || this.countdown > 0 || this.finished) return;
      const p = this.player;
      if (!p.weapon) {
        this.showBanner('Drive through a road weapon icon to arm your car!', '#94a3b8', 1.6);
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
          const mesh = this.createMissileMesh(eff === 'net_trap' || eff === 'freeze' ? w.color : '#d1d5db');
          this.scene.add(mesh);
          this.projectiles.push({
            type: eff === 'cluster' ? 'rocket' : eff,
            x: p.x + off, dist: p.dist + 5, speed: p.speed + 185,
            color: w.color, target: this.lockedTarget, life: 2.2, mesh
          });
        });
        if ((eff === 'rocket' || eff === 'cluster') && this.helicopter && !this.helicopter.retreated) {
          this.launchHeliRocket();
        }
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
            this.showBanner('🦘 HYPER JUMP! LEAPT TO 2ND PLACE!', '#f4a261', 2.4);
          } else { p.dist += 140; }
        } else { p.dist += 110; }
        this.spawn3DBurst(this.worldPos(p.dist, p.x), '#f4a261', 16, false);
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
          if (eff === 'magnet') { p.dist = Math.max(p.dist + 65, this.lockedTarget.dist + 22); this.lockedTarget.slowTimer = 3.0; }
          else { this.lockedTarget.slowTimer = 3.5; p.boostGas = Math.min(p.maxBoostGas, p.boostGas + 3.5); }
        } else { p.dist += 55; }
        this.showBanner(w.icon + ' ' + w.name + '!', w.color, 1.4);
      } else if (eff === 'surge') {
        p.dist += 95; p.speed = Math.max(p.speed, p.baseSpeed * 1.8);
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
        if (this.pipeline && this.pipeline.composer) { this.pipeline.composer.render(); } else { this.renderer.render(this.scene, this.camera); }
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
          if (this.lastCountdownInt === 4 && global.BS_Sound.playCrowdCheer) global.BS_Sound.playCrowdCheer(0.75);
          if (cInt === 0 && global.BS_Sound.playLaunchBurnout) global.BS_Sound.playLaunchBurnout();
        }
        return;
      }
      if (this.finished) return;

      this.elapsed += dt;

      if (p.weapon) {
        p.weaponTimer -= dt;
        if (p.weaponCooldown > 0) p.weaponCooldown = Math.max(0, p.weaponCooldown - dt);
        if (p.weapon.effectType === 'repair') {
          p.hp = Math.min(p.maxHp, p.hp + dt * 14);
          p.boostGas = Math.min(p.maxBoostGas, p.boostGas + dt * 0.8);
        }
        if (p.weapon.effectType === 'overdrive') p.boostGas = Math.min(p.maxBoostGas, p.boostGas + dt * 1.4);
        if (p.weaponTimer <= 0) { p.weapon = null; p.weaponTimer = 0; }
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
      if (p.flipTimer > 0) p.flipTimer = Math.max(0, p.flipTimer - dt);

      // Proportional Analog Joystick + Keyboard Steering
      let steer = this.joystickX;
      if (this.keys.left) steer = -1;
      if (this.keys.right) steer = 1;
      const isBraking = this.keys.brake || this.joystickY > 0.45;

      if (isAutoAlign) {
        let desiredX = 0;
        const nearHurdle = this.hurdles.find(h => h.dist > p.dist && h.dist - p.dist < 140 && Math.abs(h.x - p.x) < 0.38);
        if (nearHurdle) desiredX = nearHurdle.x > 0 ? -0.58 : 0.58;
        p.x += (desiredX - p.x) * Math.min(1, dt * 8);
      } else if (p.flipTimer <= 0) {
        p.x += steer * dt * 1.85;
      }
      p.x = Math.max(-0.88, Math.min(0.88, p.x));
      this.camRoll += ((-steer * 0.05) - this.camRoll) * Math.min(1, dt * 8);

      // 3X Power Booster (10s max gas)
      const wantsBoost = this.keys.boost && p.boostGas > 0.05 && p.stunTimer <= 0 && p.flipTimer <= 0;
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
      if (isBraking) targetSpeed *= 0.45;
      if (p.slowTimer > 0) targetSpeed *= 0.52;
      if (p.stunTimer > 0 || p.flipTimer > 0) targetSpeed *= 0.28;

      p.speed += (targetSpeed - p.speed) * Math.min(1, dt * (p.isBoosting ? 5.5 : 2.8));
      p.dist += p.speed * dt;

      // Realistic Volumetric Engine Smoke (<70% HP) & Burning Hood Fire (<45% HP)
      if (this.vfx) this.vfx.update(dt);
      if (global.BS_ModelLoader3D && global.BS_ModelLoader3D.applyVisualDamage && p.hp < 65) {
        global.BS_ModelLoader3D.applyVisualDamage(p.mesh, p.hp);
      }
      this.smokeAccum += dt;
      if (p.hp < 70 && this.smokeAccum > 0.085) {
        this.smokeAccum = 0;
        const pos = this.worldPos(p.dist, p.x);
        if (this.vfx) {
          if (p.hp < 45) this.vfx.emitCarFire(pos, Math.max(8, p.speed * 0.45));
          else this.vfx.emitCarSmoke(pos, Math.max(6, p.speed * 0.4));
        } else {
          this.spawn3DBurst(pos, '#374151', 2, true);
        }
      }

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
        pk.pulse += dt * 4.2;
        if (Math.abs(pk.dist - p.dist) < 12 && Math.abs(pk.x - p.x) < 0.32) {
          pk.collected = true;
          this.scene.remove(pk.mesh);
          if (p.modTier < this.level.requiredModTier) {
            global.BS_Sound.playDenied();
            this.showBanner('⚠️ Car modification too low for Stage ' + this.level.level + ' weapons! Upgrade in Garage.', '#f4a261', 3.0);
          } else {
            p.weapon = pk.weapon;
            p.weaponTimer = pk.weapon.duration || 20;
            p.weaponCooldown = 0;
            global.BS_Sound.playPickup();
            this.showBanner(pk.weapon.icon + ' ' + pk.weapon.name + ' EQUIPPED (20s)!', pk.weapon.color, 2.2);
            this.spawn3DBurst(this.worldPos(pk.dist, pk.x), pk.weapon.color, 10, false);
          }
        }
      }
      this.pickups = this.pickups.filter(pk => {
        if (pk.collected || pk.dist < p.dist - 35) { this.scene.remove(pk.mesh); return false; }
        return true;
      });

      // INDESTRUCTIBLE Hurdles: hurdle stays solid, car takes real damage & flips!
      for (const h of this.hurdles) {
        if (h.hitCooldown > 0) h.hitCooldown = Math.max(0, h.hitCooldown - dt);
        if (h.hitCooldown <= 0 && Math.abs(h.dist - p.dist) < 9.5 && Math.abs(h.x - p.x) < 0.27) {
          if (isInvisible || isFlying || p.jumpHeight > 0.25 || isAutoAlign) continue;
          h.hitCooldown = 2.0; // hurdle remains intact on track!
          if (isShielded || isRamArmor) {
            this.spawn3DBurst(this.worldPos(h.dist, h.x), '#38bdf8', 10, false);
            global.BS_Sound.playCrash();
          } else if (p.invulnTimer <= 0) {
            this.triggerPlayerCrash(18, '💥 CRASHED INTO BARRICADE!', true);
            if (this.finished) return;
          }
        }
      }
      this.hurdles = this.hurdles.filter(h => {
        if (h.dist < p.dist - 40) { this.scene.remove(h.mesh); return false; }
        return true;
      });

      // Opponents
      for (const o of this.opponents) {
        if (o.koTimer > 0) {
          o.koTimer = Math.max(0, o.koTimer - dt);
          o.speed *= 0.92; o.dist += o.speed * dt;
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
              o.koTimer = 4.0; this.player.koCount++;
              global.BS_Sound.playExplosion();
              this.showBanner('⚙️ RAMMED ' + o.name + ' OFF TRACK!', '#f4a261', 1.5);
            } else if (!isShielded && p.invulnTimer <= 0) {
              p.x = Math.max(-0.88, Math.min(0.88, p.x + (p.x >= o.x ? 0.16 : -0.16)));
              p.hp = Math.max(0, p.hp - 6);
              p.speed *= 0.82;
              p.invulnTimer = 0.7;
              global.BS_Sound.playCrash();
              this.screenShake = 0.35;
              if (p.hp <= 0) { this.finishRace(true); return; }
            }
          }
        }
      }

      // Police Chases (Levels 11-100)
      let closestPoliceDist = Infinity;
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

        const absD = Math.abs(pol.dist - p.dist);
        if (absD < closestPoliceDist) {
          closestPoliceDist = absD;
          closestPolicePos = this.worldPos(pol.dist, pol.x);
        }

        if (absD < 8 && Math.abs(pol.x - p.x) < 0.27) {
          if (!isInvisible && !isFlying && p.jumpHeight < 0.2) {
            if (isRamArmor) {
              pol.koTimer = 6.0; this.player.koCount++;
              global.BS_Sound.playExplosion();
              this.showBanner('💥 SMASHED POLICE ' + pol.cls.name + '!', '#f4a261', 1.8);
            } else if (!isShielded && p.invulnTimer <= 0) {
              this.triggerPlayerCrash(20, '🚨 RAMMED BY POLICE ' + pol.cls.name.toUpperCase() + '!', true);
              if (this.finished) return;
            }
          }
        }
      }

      const policeProximity = closestPoliceDist < 150 ? Math.max(0, 1 - closestPoliceDist / 150) : 0;
      if (policeProximity > 0.05 && closestPolicePos) {
        const flash = Math.sin(this.elapsed * 14) > 0;
        this.policeLight.color.setHex(flash ? 0xff1e27 : 0x2563eb);
        this.policeLight.intensity = 3.2;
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
            fuse: 1.55, maxFuse: 1.55, exploded: false, mesh: bMesh, ringMesh: rMesh
          });
          global.BS_Sound.playBombWhistle();
        }
      }

      for (const b of this.bombs) {
        b.fuse -= dt;
        if (b.fuse <= 0 && !b.exploded) {
          b.exploded = true;
          this.scene.remove(b.mesh, b.ringMesh);
          if (this.vfx) this.vfx.spawnShrapnelBlast(this.worldPos(b.dist, b.x), 1.9); else this.spawn3DBurst(this.worldPos(b.dist, b.x), '#f97316', 22, false);
          global.BS_Sound.playExplosion();
          this.screenShake = 0.9;
          if (Math.abs(b.dist - p.dist) < 16 && Math.abs(b.x - p.x) < 0.34) {
            if (!isInvisible && !isFlying && !isShielded) {
              this.triggerPlayerCrash(100, '💣 BLASTED BY HELICOPTER BOMB!', true);
              return;
            }
          }
        }
      }
      this.bombs = this.bombs.filter(b => !b.exploded);

      // Projectiles & Hazards
      for (const pr of this.projectiles) {
        pr.life -= dt; pr.dist += pr.speed * dt;
        if (this.vfx) {
          const tp = this.worldPos(pr.dist - 2.5, pr.x);
          this.vfx.emitRocketSmoke({ x: tp.x, y: tp.y + 1.0, z: tp.z }, 1.0);
        }
        if (pr.target && pr.target.ref.koTimer <= 0) pr.x += (pr.target.ref.x - pr.x) * Math.min(1, dt * 6.5);
        for (const t of this.getAllTargets()) {
          if (Math.abs(t.dist - pr.dist) < 12 && Math.abs(t.x - pr.x) < 0.32) {
            this.hitTarget(t, pr.type === 'rocket' ? 'ko' : pr.type, pr.color);
            pr.life = 0; break;
          }
        }
      }
      this.projectiles = this.projectiles.filter(pr => {
        if (pr.life <= 0) {
          if (this.vfx && pr.type === 'rocket') this.vfx.spawnShrapnelBlast(this.worldPos(pr.dist, pr.x), 1.5);
          this.scene.remove(pr.mesh); return false;
        }
        return true;
      });
      this.updateHeliRockets(dt);

      for (const hz of this.hazards) {
        hz.life -= dt;
        for (const t of this.getAllTargets()) {
          if (Math.abs(t.dist - hz.dist) < 10 && Math.abs(t.x - hz.x) < 0.28) {
            this.hitTarget(t, 'slow', hz.color); hz.life = 0; break;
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
        pt.vy -= (pt.gravity !== undefined ? pt.gravity : 26) * dt;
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

      // Dynamic Multi-Channel Audio Update (V12 Engine, Nitro, Tire Screech, Burning Fire, Police Siren, Helicopter)
      global.BS_Sound.updateDynamic({
        speedRatio: p.speed / Math.max(1, p.baseSpeed),
        isBoosting: p.isBoosting,
        steerIntensity: steer,
        isBurning: p.hp < 45,
        policeProximity,
        hasHeli: !!this.helicopter,
        isBraking: !!(this.keys.brake || this.joystickY > 0.45),
        speedKmh: p.speed * 3.6
      });
      // Audible gear-shift pop + turbo blow-off on each upshift
      const gear = Math.min(6, Math.floor((p.speed / Math.max(1, p.baseSpeed)) * 2.4 / 0.55) + 1);
      if (this.countdown <= 0 && gear > this.lastGear && this.lastGear > 0 && global.BS_Sound.playGearShift) global.BS_Sound.playGearShift();
      this.lastGear = gear;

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
      if (this.groundTex) this.groundTex.offset.y = -p.dist * 0.015;

      // Sync Player 3D Car + Real Flip/Barrel-Roll Crash Animation!
      const pPos = this.worldPos(p.dist, p.x);
      let flipY = 0, flipRotZ = 0, flipRotX = 0;
      if (p.flipTimer > 0) {
        const prog = 1 - (p.flipTimer / 1.15); // 0..1
        flipY = Math.sin(prog * Math.PI) * 3.8;
        flipRotZ = p.flipDir * prog * Math.PI * 2; // full 360° barrel roll!
        flipRotX = Math.sin(prog * Math.PI) * 0.65;
      }
      p.mesh.position.set(pPos.x, pPos.y + p.wingHeight * 3.8 + p.jumpHeight * 4.8 + flipY, 0);
      p.mesh.rotation.z = p.flipTimer > 0 ? flipRotZ : (this.camRoll * 1.45);
      p.mesh.rotation.x = p.flipTimer > 0 ? flipRotX : 0;

      const ud = p.mesh.userData;
      const wheelSpin = p.speed * dt * 1.4;
      ud.wheels.forEach(w => { w.rotation.x -= wheelSpin; });
      ud.flames.forEach(f => {
        f.visible = !f.userData.legacyHidden && p.isBoosting;
        if (p.isBoosting) f.scale.set(1, 1, 0.8 + Math.random() * 0.7);
      });
      if (ud.jetPlumes) {
        const fast = p.speed > p.baseSpeed * 0.82;
        ud.jetPlumes.forEach(pl => {
          pl.visible = p.isBoosting || fast;
          const len = p.isBoosting ? (1.15 + Math.random() * 0.45) : (0.35 + Math.random() * 0.1);
          pl.scale.set(p.isBoosting ? 1.15 : 0.7, p.isBoosting ? 1.15 : 0.7, len);
        });
      }
      if (ud.weaponPods) ud.weaponPods.forEach(pd => { pd.visible = !!p.weapon; });

      // Active 3D Burning Fire Flames on Car Hood/Engine when HP < 45%
      if (ud.damageFireRig) {
        const burning = p.hp < 45;
        ud.damageFireRig.fireGroup.visible = !this.vfx && burning;
        if (burning) {
          ud.damageFireRig.flames.forEach((f, idx) => {
            f.scale.y = 0.7 + Math.random() * 0.7;
            f.rotation.y += dt * (4 + idx);
          });
          this.fireLight.intensity = 2.4 + Math.random() * 1.4;
          this.fireLight.position.set(pPos.x, pPos.y + 1.8, -0.5);
        } else {
          this.fireLight.intensity = 0;
        }
      }

      const eff = p.weapon ? p.weapon.effectType : null;
      if (ud.weaponRig) {
        ud.weaponRig.launcher.visible = !!(p.weapon && p.weapon.targeted);
        ud.weaponRig.wings.visible = p.wingHeight > 0.08;
        ud.weaponRig.shield.visible = eff === 'shield';
        if (eff === 'shield') ud.weaponRig.shield.rotation.y += dt * 1.8;
      }
      ud.paintMat.transparent = (eff === 'invisible');
      ud.paintMat.opacity = (eff === 'invisible') ? 0.30 : 1.0;

      // Smooth 3D Chase Camera + Dynamic Boost FOV + Shake
      const targetFov = p.isBoosting ? 88 : 68;
      this.camera.fov += (targetFov - this.camera.fov) * Math.min(1, dt * 6);
      this.camera.updateProjectionMatrix();

      this.camX += (pPos.x * 0.82 - this.camX) * Math.min(1, dt * 8);
      const shakeX = this.screenShake > 0 ? (Math.random() - 0.5) * this.screenShake : 0;
      const shakeY = this.screenShake > 0 ? (Math.random() - 0.5) * this.screenShake : 0;
      this.camera.position.set(this.camX + shakeX + this.camRoll * 6.0 + 1.7, pPos.y + 2.55 + p.wingHeight * 2.2 + shakeY, 6.6);
      this.camera.lookAt(pPos.x * 0.65 - 0.4, pPos.y + 1.0 + p.wingHeight * 1.6, -24);
      this.camera.rotation.z += this.camRoll * 1.8;

      const startPos = this.worldPos(16, 0);
      this.startGantry.visible = (startPos.z > -220 && startPos.z < 20);
      this.startGantry.position.set(startPos.x, startPos.y, startPos.z);

      const finPos = this.worldPos(this.level.trackLengthMeters, 0);
      this.finishGantry.visible = (finPos.z > -240 && finPos.z < 25);
      this.finishGantry.position.set(finPos.x, finPos.y, finPos.z);

      const nowT = performance.now() * 0.001;
      if (global.BS_Coastal3D && this.coastal) global.BS_Coastal3D.updateCoastalWorld(this, this.coastal, dt);
      if (this.coastal && this.skyDome) this.skyDome.visible = false;
      this.updateCrowdAndSpeedLines(dt, nowT);

      for (const sc of this.sceneryPool) {
        while (sc.dist < p.dist - 25) sc.dist += 44 * 11;
        const rel = sc.dist - p.dist;
        const baseCurve = this.curveX(p.dist);
        const baseElev = this.elevY(p.dist);
        sc.mesh.position.set((this.curveX(sc.dist) - baseCurve) + sc.side * sc.offsetFromRoad, this.elevY(sc.dist) - baseElev, -rel);
      }

      for (const o of this.opponents) {
        const pos = this.worldPos(o.dist, o.x);
        const visible = pos.z > -235 && pos.z < 22;
        o.mesh.visible = visible;
        if (!visible) continue;
        o.mesh.position.set(pos.x, pos.y + (o.koTimer > 0 ? Math.abs(Math.sin(o.koTimer * 4)) * 1.5 : 0), pos.z);
        o.mesh.rotation.z = o.koTimer > 0 ? o.koTimer * 5.0 : 0;
        o.mesh.userData.wheels.forEach(w => { w.rotation.x -= o.speed * dt * 1.3; });
        o.mesh.userData.netCage.visible = o.netTimer > 0;
      }

      for (const pol of this.police) {
        const pos = this.worldPos(pol.dist, pol.x);
        const visible = pos.z > -235 && pos.z < 22;
        pol.mesh.visible = visible;
        if (!visible) continue;
        pol.mesh.position.set(pos.x, pos.y + (pol.koTimer > 0 ? Math.abs(Math.sin(pol.koTimer * 4)) * 1.6 : 0), pos.z);
        pol.mesh.rotation.z = pol.koTimer > 0 ? -pol.koTimer * 4.5 : 0;
        pol.mesh.userData.wheels.forEach(w => { w.rotation.x -= pol.speed * dt * 1.3; });
        pol.mesh.userData.netCage.visible = pol.netTimer > 0;
        const flash = Math.sin(pol.sirenPhase) > 0;
        pol.mesh.userData.redMat.color.setHex(flash ? 0xff1e27 : 0x3b070a);
        pol.mesh.userData.blueMat.color.setHex(flash ? 0x0a1c42 : 0x2563eb);
      }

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

      for (const h of this.hurdles) {
        const pos = this.worldPos(h.dist, h.x);
        h.mesh.position.set(pos.x, pos.y, pos.z);
      }
      for (const pk of this.pickups) {
        const pos = this.worldPos(pk.dist, pk.x);
        pk.mesh.position.set(pos.x, pos.y, pos.z);
        if (pk.sprite) pk.sprite.position.y = 2.15 + Math.sin(pk.pulse) * 0.25;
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
      if (!wasBusted && global.BS_Sound.playCrowdCheer) global.BS_Sound.playCrowdCheer(1.0);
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
          remainingHp: Math.max(0, Math.round(this.player.hp)),
          level: this.level
        });
      }
    }

    emitHud() {
      if (!this.cb.onHud) return;
      const p = this.player;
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

      ctx.fillStyle = 'rgba(255,245,220,0.08)';
      ctx.beginPath(); ctx.moveTo(110, 0); ctx.lineTo(20, H); ctx.lineTo(200, H); ctx.closePath(); ctx.fill();
      ctx.beginPath(); ctx.moveTo(370, 0); ctx.lineTo(280, H); ctx.lineTo(460, H); ctx.closePath(); ctx.fill();

      ctx.fillStyle = '#141820';
      ctx.fillRect(0, H - 62, W, 62);
      ctx.strokeStyle = '#d97706';
      ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(0, H - 62); ctx.lineTo(W, H - 62); ctx.stroke();

      const cx = W * 0.5, cy = H - 48;
      ctx.fillStyle = opts.carColor || '#d97706';
      ctx.beginPath();
      ctx.moveTo(cx - 84, cy); ctx.lineTo(cx - 64, cy - 34); ctx.lineTo(cx + 64, cy - 34); ctx.lineTo(cx + 84, cy);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#0f172a';
      ctx.beginPath();
      ctx.moveTo(cx - 42, cy - 32); ctx.lineTo(cx - 22, cy - 56); ctx.lineTo(cx + 22, cy - 56); ctx.lineTo(cx + 42, cy - 32);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#fff8e7';
      ctx.fillRect(cx - 72, cy - 16, 18, 6);
      ctx.fillRect(cx + 54, cy - 16, 18, 6);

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
        ctx.strokeStyle = '#cbd5e1'; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(dir * 9, -46); ctx.lineTo(dir * 30, -78); ctx.stroke();
        ctx.fillStyle = '#f8fafc'; ctx.fillRect(dir * 30, -82, dir * 18, 12);
        ctx.fillStyle = '#11141a'; ctx.fillRect(dir * 30, -82, dir * 9, 6); ctx.fillRect(dir * 39, -76, dir * 9, 6);
        ctx.restore();
      };
      drawModel(cx - 122, cy + 4, 1);
      drawModel(cx + 122, cy + 4, -1);

      ctx.strokeStyle = '#d97706';
      ctx.lineWidth = 3;
      ctx.strokeRect(8, 8, W - 16, H - 16);
      ctx.fillStyle = '#f8fafc';
      ctx.font = 'bold 17px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText('OFFICIAL PODIUM PHOTO  •  #' + (opts.position || 1) + ' PLACE', W * 0.5, 34);
      ctx.fillStyle = '#f4a261';
      ctx.font = 'bold 13px sans-serif';
      ctx.fillText((opts.playerName || 'RACER') + '  •  STAGE ' + opts.levelNum + ' — ' + opts.levelName, W * 0.5, 56);
      ctx.fillStyle = 'rgba(203,213,225,0.75)';
      ctx.font = '11px sans-serif';
      ctx.fillText('BLACKSWAN TEAM  •  www.blackswanofficial.xyz', W * 0.5, H - 18);
    }
  }

  global.BS_RacingEngine = RacingEngine3D;
})(window);
