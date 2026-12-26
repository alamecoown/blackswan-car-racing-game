// Blackswan Car Racing v4.0 - Real High-Poly .glb Supercar Loader, Aero Bodykits & Live Hot-Swap
(function (global) {
  'use strict';

  let baseFerrariScene = null;
  let baseNorm = null; // { scale, centerX, minY, centerZ }
  let loadPromise = null;
  const pendingUpgrades = [];

  // Per-model bespoke proportions & carbon-fiber aero bodykits so every car looks distinct & exotic!
  const STYLE_KITS = {
    diablo:  { sx: 1.07, sy: 0.93, sz: 1.03, wing: 'diablo',   splitter: true,  scoop: false, fin: false, rimColor: 0xd1d5db },
    gtr:     { sx: 1.04, sy: 1.02, sz: 0.98, wing: 'swan',     splitter: true,  scoop: true,  fin: false, rimColor: 0xd4af37 },
    hyper:   { sx: 1.08, sy: 0.90, sz: 1.08, wing: 'split',    splitter: true,  scoop: false, fin: true,  rimColor: 0x38bdf8 },
    coupe:   { sx: 1.01, sy: 0.99, sz: 0.99, wing: 'lip',      splitter: false, scoop: false, fin: false, rimColor: 0xe2e8f0 },
    muscle:  { sx: 1.06, sy: 1.05, sz: 1.01, wing: 'lip',      splitter: true,  scoop: true,  fin: false, rimColor: 0x9ca3af },
    gt:      { sx: 1.05, sy: 0.95, sz: 1.04, wing: 'swan',     splitter: true,  scoop: false, fin: false, rimColor: 0xf59e0b },
    cyber:   { sx: 1.09, sy: 0.92, sz: 1.06, wing: 'diablo',   splitter: true,  scoop: true,  fin: true,  rimColor: 0xe63946 },
    police:  { sx: 1.05, sy: 1.03, sz: 1.02, wing: 'lip',      splitter: false, scoop: false, fin: false, rimColor: 0x1f2937 }
  };

  function preloadModels() {
    const THREE = global.THREE;
    if (!THREE || !THREE.GLTFLoader) return Promise.resolve(false);
    if (baseFerrariScene) return Promise.resolve(true);
    if (loadPromise) return loadPromise;

    loadPromise = new Promise((resolve) => {
      try {
        const loader = new THREE.GLTFLoader();
        if (THREE.DRACOLoader) {
          const draco = new THREE.DRACOLoader();
          draco.setDecoderPath('js/draco/');
          loader.setDRACOLoader(draco);
        }
        loader.load(
          'models/ferrari.glb',
          (gltf) => {
            baseFerrariScene = gltf.scene;
            // Compute exact normalized bounding box so car length = 4.65 units, bottom at Y=0
            baseFerrariScene.updateMatrixWorld(true);
            const box = new THREE.Box3().setFromObject(baseFerrariScene);
            const size = new THREE.Vector3();
            const center = new THREE.Vector3();
            box.getSize(size);
            box.getCenter(center);
            const targetLen = 4.65;
            const scale = targetLen / Math.max(0.01, size.z);
            baseNorm = { scale, cx: center.x, minY: box.min.y, cz: center.z };

            // Hot-swap any cars already placed in Garage or Race!
            while (pendingUpgrades.length > 0) {
              const job = pendingUpgrades.shift();
              try { applyGlbToRoot(job.root, job.opts); } catch (_) {}
            }
            resolve(true);
          },
          undefined,
          () => resolve(false)
        );
      } catch (_) {
        resolve(false);
      }
    });
    return loadPromise;
  }

  
  // Generate realistic organic scorch, soot & metallic scratch overlay texture
  let cachedScorchTex = null;
  let cachedCrackTex = null;
  function getScorchTexture() {
    if (cachedScorchTex) return cachedScorchTex;
    const THREE = global.THREE;
    const s = 256;
    const c = document.createElement('canvas'); c.width = s; c.height = s;
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, s, s);
    // Charred black impact soot across front nose/hood
    const g = ctx.createRadialGradient(128, 70, 10, 128, 120, 118);
    g.addColorStop(0.0, 'rgba(10, 10, 12, 0.96)');
    g.addColorStop(0.45, 'rgba(24, 20, 18, 0.78)');
    g.addColorStop(0.80, 'rgba(42, 34, 28, 0.32)');
    g.addColorStop(1.0, 'rgba(0, 0, 0, 0.0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, s, s);
    // Bare-metal impact scrape & scratch streaks
    ctx.strokeStyle = 'rgba(210, 218, 228, 0.78)';
    for (let i = 0; i < 18; i++) {
      ctx.lineWidth = 1.2 + (i % 3) * 0.9;
      const sx = 45 + (i * 19) % 165;
      const sy = 24 + (i * 23) % 110;
      ctx.beginPath();
      ctx.moveTo(sx, sy);
      ctx.lineTo(sx + ((i % 2 === 0 ? 1 : -1) * (18 + (i % 4) * 10)), sy + 32 + (i % 5) * 12);
      ctx.stroke();
    }
    cachedScorchTex = new THREE.CanvasTexture(c);
    return cachedScorchTex;
  }

  function getCrackTexture() {
    if (cachedCrackTex) return cachedCrackTex;
    const THREE = global.THREE;
    const s = 256;
    const c = document.createElement('canvas'); c.width = s; c.height = s;
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, s, s);
    // Subtle dark soot halo + sharp white spiderweb windshield impact cracks
    const g = ctx.createRadialGradient(148, 132, 6, 148, 132, 95);
    g.addColorStop(0, 'rgba(20, 24, 30, 0.62)');
    g.addColorStop(1, 'rgba(0, 0, 0, 0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, s, s);
    ctx.strokeStyle = 'rgba(238, 246, 255, 0.88)';
    ctx.lineWidth = 1.8;
    for (let i = 0; i < 14; i++) {
      const a = (i / 14) * Math.PI * 2 + 0.15;
      ctx.beginPath();
      ctx.moveTo(148, 132);
      ctx.lineTo(148 + Math.cos(a) * (48 + (i % 3) * 28), 132 + Math.sin(a) * (44 + (i % 4) * 22));
      ctx.stroke();
    }
    [22, 46, 72].forEach(r => {
      ctx.beginPath();
      ctx.arc(148, 132, r, 0, Math.PI * 2);
      ctx.stroke();
    });
    cachedCrackTex = new THREE.CanvasTexture(c);
    return cachedCrackTex;
  }

  function applyVisualDamage(root, hpPct) {
    if (!root || !root.userData) return;
    const hp = Math.max(0, Math.min(100, typeof hpPct === 'number' ? hpPct : 100));
    root.userData.lastDamageHp = hp;
    const dm = root.userData.damageVisuals;
    const paint = root.userData.paintMat;

    if (paint) {
      if (hp >= 85) {
        paint.roughness = 0.14;
        if ('clearcoat' in paint) paint.clearcoat = 1.0;
      } else if (hp >= 60) {
        paint.roughness = 0.28;
        if ('clearcoat' in paint) paint.clearcoat = 0.62;
      } else if (hp >= 40) {
        paint.roughness = 0.44;
        if ('clearcoat' in paint) paint.clearcoat = 0.30;
      } else {
        paint.roughness = 0.64;
        if ('clearcoat' in paint) paint.clearcoat = 0.10;
      }
    }

    if (!dm) return;
    // Progressive hood/nose scorch & metal scratches
    if (dm.scorchMesh && dm.scorchMat) {
      dm.scorchMesh.visible = hp < 85;
      dm.scorchMat.opacity = hp < 40 ? 0.96 : (hp < 60 ? 0.76 : 0.46);
    }
    // Cracked & smoked windshield below 45% HP
    if (dm.crackMesh && dm.crackMat) {
      dm.crackMesh.visible = hp < 45;
      dm.crackMat.opacity = hp < 25 ? 0.92 : 0.75;
    }
    // Bent / deformed front carbon splitter below 60% HP
    if (dm.splitter) {
      if (hp < 60) {
        dm.splitter.rotation.z = hp < 40 ? 0.16 : 0.09;
        dm.splitter.rotation.x = 0.08;
        dm.splitter.position.y = 0.11;
      } else {
        dm.splitter.rotation.set(0, 0, 0);
        dm.splitter.position.y = 0.14;
      }
    }
    // Damaged / flickering headlights below 60% HP
    if (dm.headMat) {
      if (hp >= 60) {
        dm.headMat.emissiveIntensity = 2.4;
      } else if (hp >= 40) {
        dm.headMat.emissiveIntensity = (Math.sin(performance.now() * 0.025) > 0.2) ? 1.5 : 0.35;
      } else {
        dm.headMat.emissiveIntensity = (Math.sin(performance.now() * 0.04) > 0.65) ? 0.9 : 0.12;
      }
    }
  }

  function buildAeroBodykit(kit, paintMat, isPolice) {
    const THREE = global.THREE;
    const aero = new THREE.Group();
    const carbonMat = new THREE.MeshPhysicalMaterial({
      color: 0x161a22,
      metalness: 0.45,
      roughness: 0.30,
      clearcoat: 0.9,
      clearcoatRoughness: 0.14
    });

    if (kit.splitter) {
      const sp = new THREE.Mesh(new THREE.BoxGeometry(2.14, 0.06, 0.44), carbonMat);
      sp.position.set(0, 0.14, -2.24);
      sp.castShadow = true;
      sp.userData.isFrontSplitter = true;
      aero.add(sp);
      // Side carbon skirts
      [-1.04, 1.04].forEach(sx => {
        const sk = new THREE.Mesh(new THREE.BoxGeometry(0.10, 0.07, 2.35), carbonMat);
        sk.position.set(sx, 0.15, 0.02);
        aero.add(sk);
      });
    }

    if (kit.wing === 'diablo') {
      // Sleek carbon-fiber Lamborghini Diablo GT rear wing
      const blade = new THREE.Mesh(new THREE.BoxGeometry(2.04, 0.055, 0.30), carbonMat);
      blade.position.set(0, 1.10, 1.98);
      blade.rotation.x = 0.08;
      blade.castShadow = true;
      aero.add(blade);
      [-0.68, 0.68].forEach(px => {
        const pillar = new THREE.Mesh(new THREE.BoxGeometry(0.055, 0.28, 0.18), carbonMat);
        pillar.position.set(px, 0.95, 1.98);
        aero.add(pillar);
      });
      [-1.02, 1.02].forEach(ex => {
        const endp = new THREE.Mesh(new THREE.BoxGeometry(0.045, 0.22, 0.36), paintMat);
        endp.position.set(ex, 1.10, 1.98);
        aero.add(endp);
      });
    } else if (kit.wing === 'swan') {
      // GT-R swan-neck carbon motorsport wing
      const blade = new THREE.Mesh(new THREE.BoxGeometry(2.12, 0.07, 0.34), carbonMat);
      blade.position.set(0, 1.30, 2.06);
      blade.rotation.x = 0.12;
      blade.castShadow = true;
      aero.add(blade);
      [-0.56, 0.56].forEach(px => {
        const pillar = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.48, 0.18), carbonMat);
        pillar.position.set(px, 1.05, 2.04);
        aero.add(pillar);
      });
    } else if (kit.wing === 'split') {
      // Venom Hyper-S active twin rear wing + glowing rear diffuser
      const blade = new THREE.Mesh(new THREE.BoxGeometry(2.26, 0.07, 0.42), carbonMat);
      blade.position.set(0, 1.22, 2.12);
      blade.rotation.x = 0.14;
      blade.castShadow = true;
      aero.add(blade);
      const glow = new THREE.Mesh(
        new THREE.BoxGeometry(1.45, 0.07, 0.06),
        new THREE.MeshStandardMaterial({ color: 0xff2a3b, emissive: 0xff1e27, emissiveIntensity: 2.6 })
      );
      glow.position.set(0, 0.28, 2.28);
      aero.add(glow);
    }

    if (kit.scoop) {
      const sc = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.18, 0.72), carbonMat);
      sc.position.set(0, 1.28, 0.18);
      aero.add(sc);
    }

    if (kit.fin) {
      const fin = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.38, 1.35), carbonMat);
      fin.position.set(0, 1.22, 1.15);
      aero.add(fin);
    }

    if (isPolice) {
      // Heavy Front Tactical Bullbar
      const bullMat = new THREE.MeshStandardMaterial({ color: 0x11151d, metalness: 0.85, roughness: 0.28 });
      const bar = new THREE.Mesh(new THREE.BoxGeometry(1.72, 0.14, 0.16), bullMat);
      bar.position.set(0, 0.44, -2.32);
      aero.add(bar);
      [-0.52, 0.52].forEach(bx => {
        const up = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.52, 0.16), bullMat);
        up.position.set(bx, 0.48, -2.30);
        aero.add(up);
      });
    }

    return aero;
  }


  // v6.0: Twin sculpted titanium jet-turbine thrusters + cyan/orange afterburner plumes + side-fender weapon pods
  function buildJetTurbines(isPlayer) {
    const THREE = global.THREE;
    const rig = new THREE.Group();
    const titan = new THREE.MeshPhysicalMaterial({ color: 0x5b6470, metalness: 0.95, roughness: 0.28, clearcoat: 0.5, envMapIntensity: 1.1 });
    const dark = new THREE.MeshStandardMaterial({ color: 0x1b1f26, metalness: 0.85, roughness: 0.35 });
    const chrome = new THREE.MeshPhysicalMaterial({ color: 0xaab2bc, metalness: 1.0, roughness: 0.14, envMapIntensity: 1.2 });
    const plasma = new THREE.MeshStandardMaterial({ color: 0x67e8f9, emissive: 0x22d3ee, emissiveIntensity: 3.2, roughness: 0.2 });
    const plumes = [];
    const pods = [];
    [-0.62, 0.62].forEach((jx) => {
      const jet = new THREE.Group();
      // ribbed conical outer nozzle housing (opens toward rear +Z)
      const housing = new THREE.Mesh(new THREE.CylinderGeometry(0.40, 0.30, 1.35, 20, 1, true), titan);
      housing.rotation.x = Math.PI / 2;
      housing.material.side = THREE.DoubleSide;
      housing.castShadow = true;
      jet.add(housing);
      for (let r = 0; r < 4; r++) {
        const rib = new THREE.Mesh(new THREE.TorusGeometry(0.33 + r * 0.022, 0.028, 6, 22), chrome);
        rib.position.z = -0.5 + r * 0.34;
        jet.add(rib);
      }
      const lip = new THREE.Mesh(new THREE.TorusGeometry(0.40, 0.045, 8, 26), chrome);
      lip.position.z = 0.68;
      jet.add(lip);
      // inner dark throat
      const throat = new THREE.Mesh(new THREE.CylinderGeometry(0.35, 0.26, 1.2, 18, 1, true), dark);
      throat.rotation.x = Math.PI / 2;
      throat.material = dark;
      jet.add(throat);
      // turbine blades
      const hub = new THREE.Mesh(new THREE.ConeGeometry(0.09, 0.3, 10), chrome);
      hub.rotation.x = -Math.PI / 2;
      hub.position.z = 0.25;
      jet.add(hub);
      for (let b = 0; b < 9; b++) {
        const blade = new THREE.Mesh(new THREE.BoxGeometry(0.26, 0.025, 0.08), titan);
        const a = (b / 9) * Math.PI * 2;
        blade.position.set(Math.cos(a) * 0.17, Math.sin(a) * 0.17, 0.22);
        blade.rotation.z = a;
        blade.rotation.x = 0.5;
        jet.add(blade);
      }
      // glowing electric cyan plasma ring inside exhaust core
      const ring = new THREE.Mesh(new THREE.TorusGeometry(0.27, 0.05, 8, 26), plasma);
      ring.position.z = 0.6;
      jet.add(ring);
      const core = new THREE.Mesh(new THREE.CircleGeometry(0.24, 20), new THREE.MeshStandardMaterial({ color: 0x0b1220, metalness: 0.6, roughness: 0.4 }));
      core.position.z = 0.5;
      jet.add(core);

      // Afterburner plumes: fiery orange-gold outer + electric cyan-blue plasma inner core
      const plume = new THREE.Group();
      const outer = new THREE.Mesh(new THREE.ConeGeometry(0.26, 2.3, 14, 1, true),
        new THREE.MeshBasicMaterial({ color: 0xff8a1f, transparent: true, opacity: 0.82, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
      outer.rotation.x = -Math.PI / 2; outer.position.z = 1.15;
      const mid = new THREE.Mesh(new THREE.ConeGeometry(0.17, 1.7, 12, 1, true),
        new THREE.MeshBasicMaterial({ color: 0xffd166, transparent: true, opacity: 0.85, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
      mid.rotation.x = -Math.PI / 2; mid.position.z = 0.85;
      const inner = new THREE.Mesh(new THREE.ConeGeometry(0.14, 1.7, 12),
        new THREE.MeshBasicMaterial({ color: 0x7df9ff, transparent: true, opacity: 0.95, blending: THREE.AdditiveBlending, depthWrite: false }));
      inner.rotation.x = -Math.PI / 2; inner.position.z = 0.85;
      plume.add(outer, mid, inner);
      plume.position.z = 0.7;
      plume.visible = false;
      jet.add(plume);
      plumes.push(plume);

      jet.position.set(jx, 1.02, 1.95);
      rig.add(jet);
    });

    if (isPlayer) {
      // Sleek metallic side-fender weapon pods with forward rocket tubes
      [-1.12, 1.12].forEach((px) => {
        const pod = new THREE.Group();
        const body = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.17, 1.05, 12), titan);
        body.rotation.x = Math.PI / 2;
        body.castShadow = true;
        pod.add(body);
        const nose = new THREE.Mesh(new THREE.ConeGeometry(0.15, 0.32, 12), chrome);
        nose.rotation.x = -Math.PI / 2;
        nose.position.z = -0.68;
        pod.add(nose);
        [-0.06, 0.06].forEach(tx => {
          const tube = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.045, 0.2, 8), dark);
          tube.rotation.x = Math.PI / 2;
          tube.position.set(tx, 0.0, -0.5);
          pod.add(tube);
        });
        const fin = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.2, 0.3), dark);
        fin.position.set(0, 0.2, 0.4);
        pod.add(fin);
        const strut = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.06, 0.3), dark);
        strut.position.set(px > 0 ? -0.16 : 0.16, -0.1, 0.05);
        pod.add(strut);
        pod.position.set(px, 0.78, -0.35);
        rig.add(pod);
        pods.push(pod);
      });
    }
    return { rig, plumes, pods };
  }

  // Two-tone Silver & Motorsport Orange livery panels
  function buildTwoToneLivery() {
    const THREE = global.THREE;
    const g = new THREE.Group();
    const orange = new THREE.MeshPhysicalMaterial({ color: 0xf26a1b, metalness: 0.8, roughness: 0.18, clearcoat: 1.0, clearcoatRoughness: 0.05, envMapIntensity: 1.5 });
    const roof = new THREE.Mesh(new THREE.BoxGeometry(1.25, 0.04, 1.35), orange);
    roof.position.set(0, 1.27, 0.05);
    g.add(roof);
    [-0.98, 0.98].forEach(sx => {
      const q = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.42, 1.5), orange);
      q.position.set(sx, 0.86, 1.15);
      g.add(q);
      const f = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.30, 1.1), orange);
      f.position.set(sx * 0.97, 0.66, -1.35);
      g.add(f);
    });
    const deck = new THREE.Mesh(new THREE.BoxGeometry(1.7, 0.04, 0.9), orange);
    deck.position.set(0, 1.12, 1.45);
    g.add(deck);
    const nose = new THREE.Mesh(new THREE.BoxGeometry(0.55, 0.03, 1.3), orange);
    nose.position.set(0, 0.66, -1.6);
    g.add(nose);
    return g;
  }

  function applyGlbToRoot(root, opts) {
    if (!baseFerrariScene || !baseNorm || !root || !root.userData) return;
    const THREE = global.THREE;
    const isPolice = !!opts.isPolice;
    const kit = STYLE_KITS[isPolice ? 'police' : (opts.style || 'diablo')] || STYLE_KITS.diablo;

    const oldChassis = root.userData.chassisGroup;
    if (!oldChassis) return;

    // Remove procedural body & old wheels (keep flames, weaponRig, damageFireRig, netCage, lightbar!)
    const keepSet = new Set();
    if (root.userData.flames) root.userData.flames.forEach(f => keepSet.add(f));
    if (root.userData.weaponRig) {
      const wr = root.userData.weaponRig;
      if (wr.launcher) keepSet.add(wr.launcher);
      if (wr.wings) keepSet.add(wr.wings);
      if (wr.shield) keepSet.add(wr.shield);
    }
    if (root.userData.damageFireRig && root.userData.damageFireRig.fireGroup) {
      keepSet.add(root.userData.damageFireRig.fireGroup);
    }

    // Preserve Police lightbar meshes if present
    const toRemoveChassis = [];
    oldChassis.children.forEach(ch => {
      if (!keepSet.has(ch) && !ch.userData.isPoliceLightbar) {
        toRemoveChassis.push(ch);
      }
    });
    toRemoveChassis.forEach(ch => oldChassis.remove(ch));

    // Remove old procedural wheel groups from root
    if (root.userData.wheels) {
      root.userData.wheels.forEach(w => {
        if (w && w.parent === root) root.remove(w);
      });
    }

    // Clone real high-poly Ferrari 458 .glb
    const clone = baseFerrariScene.clone(true);
    const glbHolder = new THREE.Group();
    const s = baseNorm.scale;
    clone.scale.set(s * kit.sx, s * kit.sy, s * kit.sz);
    clone.position.set(-baseNorm.cx * s * kit.sx, -baseNorm.minY * s * kit.sy, -baseNorm.cz * s * kit.sz);
    glbHolder.add(clone);

    // Rich Automotive Clearcoat Metallic Paint Material
    const bodyColor = new THREE.Color(opts.color || (isPolice ? '#111827' : '#d62828'));
    const paintMat = new THREE.MeshPhysicalMaterial({
      color: bodyColor,
      metalness: isPolice ? 0.65 : 0.88,
      roughness: isPolice ? 0.24 : 0.14,
      clearcoat: 1.0,
      clearcoatRoughness: 0.05,
      envMapIntensity: 1.55
    });

    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0x0b1220,
      metalness: 0.15,
      roughness: 0.06,
      transmission: 0.35,
      transparent: true,
      opacity: 0.82,
      clearcoat: 1.0,
      envMapIntensity: 1.8
    });

    // High-emissive headlights & crimson taillights so UnrealBloomPass radiates cinematic glow!
    const headEmissiveMat = new THREE.MeshStandardMaterial({
      color: 0xffffff,
      emissive: 0xeef6ff,
      emissiveIntensity: 2.4,
      roughness: 0.1
    });
    const tailEmissiveMat = new THREE.MeshStandardMaterial({
      color: 0xff1e27,
      emissive: 0xff1a24,
      emissiveIntensity: 2.6,
      roughness: 0.15
    });
    const rimMat = new THREE.MeshStandardMaterial({
      color: kit.rimColor,
      metalness: 0.92,
      roughness: 0.18,
      envMapIntensity: 1.5
    });
    const carbonMat = new THREE.MeshPhysicalMaterial({
      color: 0x151922,
      metalness: 0.45,
      roughness: 0.28,
      clearcoat: 0.85
    });

    const glbWheels = [];
    clone.traverse((obj) => {
      if (obj.name === 'wheel_fl' || obj.name === 'wheel_fr' || obj.name === 'wheel_rl' || obj.name === 'wheel_rr') {
        glbWheels.push(obj);
      }
      if (!obj.isMesh) return;
      obj.castShadow = true;
      obj.receiveShadow = true;

      const matName = (obj.material && obj.material.name) ? obj.material.name : '';
      const nodeName = (obj.name || '').toLowerCase();

      if (matName === 'Body_Color' || nodeName === 'body') {
        obj.material = paintMat;
      } else if (matName === 'Glass_Gray' || nodeName === 'glass') {
        obj.material = glassMat;
      } else if (matName === 'Taillight_Glass' || nodeName === 'lights_red') {
        obj.material = tailEmissiveMat;
      } else if (matName === 'Projector_Glass' || matName === 'Turn_Signal_LED' || nodeName === 'lights' || nodeName === 'leds') {
        obj.material = headEmissiveMat;
      } else if (nodeName.startsWith('rim_')) {
        obj.material = rimMat;
      } else if (matName === 'Carbon_Fiber' || nodeName.includes('carbon')) {
        obj.material = carbonMat;
      } else if (obj.material) {
        // Clone shared material & enhance reflections
        obj.material = obj.material.clone();
        if ('envMapIntensity' in obj.material) obj.material.envMapIntensity = 1.25;
      }
    });

    // Attach bespoke carbon-fiber aero bodykit!
    const aeroKit = buildAeroBodykit(kit, paintMat, isPolice);
    glbHolder.add(aeroKit);

    // Attach progressive visual damage overlays (hood/nose scorch & scratches + cracked windshield)
    const scorchMat = new THREE.MeshBasicMaterial({ map: getScorchTexture(), transparent: true, opacity: 0, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 });
    const scorchMesh = new THREE.Mesh(new THREE.PlaneGeometry(1.75, 1.85), scorchMat);
    scorchMesh.rotation.x = -Math.PI / 2 + 0.16;
    scorchMesh.position.set(0, 0.80, -1.32);
    scorchMesh.visible = false;
    glbHolder.add(scorchMesh);

    const crackMat = new THREE.MeshBasicMaterial({ map: getCrackTexture(), transparent: true, opacity: 0, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 });
    const crackMesh = new THREE.Mesh(new THREE.PlaneGeometry(1.36, 0.92), crackMat);
    crackMesh.rotation.x = -Math.PI * 0.34;
    crackMesh.position.set(0, 1.07, -0.44);
    crackMesh.visible = false;
    glbHolder.add(crackMesh);

    let splitterRef = null;
    aeroKit.children.forEach(ch => { if (ch.userData && ch.userData.isFrontSplitter) splitterRef = ch; });
    root.userData.damageVisuals = { scorchMesh, scorchMat, crackMesh, crackMat, splitter: splitterRef, headMat: headEmissiveMat };

    // If Police cruiser, ensure glowing blooming lightbar sits cleanly on top of the .glb roof
    if (isPolice && root.userData.redMat && root.userData.blueMat) {
      const barGroup = new THREE.Group();
      barGroup.userData.isPoliceLightbar = true;
      const base = new THREE.Mesh(
        new THREE.BoxGeometry(1.18, 0.08, 0.28),
        new THREE.MeshStandardMaterial({ color: 0x11151d, metalness: 0.7, roughness: 0.3 })
      );
      base.position.set(0, 1.26, 0.05);
      // Upgrade police red/blue materials to emissive bloom-ready materials!
      root.userData.redMat.emissive = new THREE.Color(0xff1e27);
      root.userData.redMat.emissiveIntensity = 2.8;
      root.userData.blueMat.emissive = new THREE.Color(0x2563eb);
      root.userData.blueMat.emissiveIntensity = 2.8;
      const redL = new THREE.Mesh(new THREE.BoxGeometry(0.52, 0.14, 0.26), root.userData.redMat);
      redL.position.set(-0.30, 1.33, 0.05);
      const blueL = new THREE.Mesh(new THREE.BoxGeometry(0.52, 0.14, 0.26), root.userData.blueMat);
      blueL.position.set(0.30, 1.33, 0.05);
      barGroup.add(base, redL, blueL);
      glbHolder.add(barGroup);
    }

    // v6.0 detailing
    if (!isPolice) {
      const jt = buildJetTurbines(!!opts.isPlayer);
      jt.rig.scale.setScalar(0.62 / baseNorm.scale);
      clone.add(jt.rig);
      root.userData.jetPlumes = jt.plumes;
      root.userData.weaponPods = jt.pods;
      // hide legacy cone flames; jet plumes replace them
      if (root.userData.flames) root.userData.flames.forEach(f => { f.visible = false; f.userData.legacyHidden = true; });
      if ((opts.color || '').toLowerCase() === '#c9ced6') {
        const liv = buildTwoToneLivery();
        liv.scale.setScalar(1 / baseNorm.scale);
        clone.add(liv);
      }
    } else {
      // Sleek black police interceptors: dual orange exhaust flames
      const ex = [];
      [-0.45, 0.45].forEach(px => {
        const fl = new THREE.Mesh(new THREE.ConeGeometry(0.13, 0.9, 10),
          new THREE.MeshBasicMaterial({ color: 0xff8a1f, transparent: true, opacity: 0.85, blending: THREE.AdditiveBlending, depthWrite: false }));
        fl.rotation.x = -Math.PI / 2;
        fl.position.set(px, 0.36, 2.75);
        fl.scale.setScalar(1 / baseNorm.scale);
        clone.add(fl);
        ex.push(fl);
      });
      root.userData.policeFlames = ex;
    }

    oldChassis.add(glbHolder);
    root.userData.paintMat = paintMat;
    if (glbWheels.length > 0) {
      root.userData.wheels = glbWheels;
    }
    root.userData.isGlbUpgraded = true;
    if (typeof root.userData.lastDamageHp === 'number') applyVisualDamage(root, root.userData.lastDamageHp);
  }

  // Wrap BS_CarMesh3D.createCarMesh and createPoliceMesh so EVERY car uses the real .glb supercar!
  function hookCarMesh3D() {
    if (!global.BS_CarMesh3D || global.BS_CarMesh3D._v4Hooked) return;
    const origCreateCar = global.BS_CarMesh3D.createCarMesh;
    const origCreatePolice = global.BS_CarMesh3D.createPoliceMesh;

    global.BS_CarMesh3D.createCarMesh = function (opts) {
      const root = origCreateCar(opts);
      const o = Object.assign({ isPolice: false }, opts || {});
      if (baseFerrariScene) {
        applyGlbToRoot(root, o);
      } else {
        pendingUpgrades.push({ root, opts: o });
        preloadModels();
      }
      return root;
    };

    global.BS_CarMesh3D.createPoliceMesh = function (policeClass) {
      const root = origCreatePolice(policeClass);
      const o = { isPolice: true, style: 'police', color: (policeClass && policeClass.color) ? policeClass.color : '#111827' };
      if (baseFerrariScene) {
        applyGlbToRoot(root, o);
      } else {
        pendingUpgrades.push({ root, opts: o });
        preloadModels();
      }
      return root;
    };

    global.BS_CarMesh3D._v4Hooked = true;
  }

  global.BS_ModelLoader3D = {
    preloadModels,
    hookCarMesh3D,
    isLoaded: () => !!baseFerrariScene,
    applyVisualDamage
  };

  // Auto-hook immediately if car-mesh3d.js is already loaded, and begin preloading .glb!
  hookCarMesh3D();
  if (typeof window !== 'undefined') {
    window.addEventListener('DOMContentLoaded', () => {
      hookCarMesh3D();
      preloadModels();
    });
  }
})(window);
