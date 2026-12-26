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

    oldChassis.add(glbHolder);
    root.userData.paintMat = paintMat;
    if (glbWheels.length > 0) {
      root.userData.wheels = glbWheels;
    }
    root.userData.isGlbUpgraded = true;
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
    isLoaded: () => !!baseFerrariScene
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
