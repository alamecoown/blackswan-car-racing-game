// Blackswan Car Racing v4.0 - Photorealistic 3D HDRI Studio Showroom + UnrealBloom (Three.js)
(function (global) {
  'use strict';


  function labelTexture(text, bg, fg) {
    const THREE = global.THREE;
    const c = document.createElement('canvas'); c.width = 256; c.height = 128;
    const ctx = c.getContext('2d');
    ctx.fillStyle = bg; ctx.fillRect(0, 0, 256, 128);
    ctx.fillStyle = fg; ctx.font = 'bold 44px sans-serif'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText(text, 128, 66);
    const t = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) t.encoding = THREE.sRGBEncoding;
    return t;
  }

  function buildWorkshop(scene) {
    const THREE = global.THREE;
    const steel = new THREE.MeshStandardMaterial({ color: 0x3a414c, metalness: 0.85, roughness: 0.32 });
    const darkSteel = new THREE.MeshStandardMaterial({ color: 0x1d222a, metalness: 0.7, roughness: 0.45 });
    const redPaint = new THREE.MeshPhysicalMaterial({ color: 0xb91c1c, metalness: 0.55, roughness: 0.32, clearcoat: 0.8 });
    const chrome = new THREE.MeshStandardMaterial({ color: 0xd1d5db, metalness: 0.95, roughness: 0.18 });
    const rubber = new THREE.MeshStandardMaterial({ color: 0x111214, roughness: 0.92 });
    const shadow = (o) => { o.castShadow = true; o.receiveShadow = true; return o; };

    // Back wall + side wall with panel lines
    const wallMat = new THREE.MeshStandardMaterial({ color: 0x2a303a, roughness: 0.8, metalness: 0.15 });
    const back = new THREE.Mesh(new THREE.BoxGeometry(26, 7.5, 0.4), wallMat);
    back.position.set(0, 3.75, -9.2); back.receiveShadow = true; scene.add(back);
    const side = new THREE.Mesh(new THREE.BoxGeometry(0.4, 7.5, 20), wallMat);
    side.position.set(-12.5, 3.75, 0); side.receiveShadow = true; scene.add(side);
    const stripe = new THREE.Mesh(new THREE.BoxGeometry(26, 0.35, 0.05), new THREE.MeshStandardMaterial({ color: 0xe63946, emissive: 0x7f1d1d, emissiveIntensity: 0.6 }));
    stripe.position.set(0, 5.6, -8.98); scene.add(stripe);

    // Wall-mounted pegboard with wrenches/tools
    const peg = new THREE.Mesh(new THREE.BoxGeometry(5.2, 2.6, 0.08), new THREE.MeshStandardMaterial({ color: 0x6b4f2a, roughness: 0.85 }));
    peg.position.set(-3.4, 3.6, -8.95); scene.add(peg);
    for (let i = 0; i < 9; i++) {
      const x = -5.6 + i * 0.55;
      const handle = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.95 + (i % 3) * 0.18, 0.05), chrome);
      handle.position.set(x, 3.55, -8.88); scene.add(handle);
      const head = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.035, 6, 12), chrome);
      head.position.set(x, 4.1 + (i % 3) * 0.09, -8.88); scene.add(head);
      const jaw = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.07, 0.05), chrome);
      jaw.position.set(x, 3.02 - (i % 3) * 0.09, -8.88); scene.add(jaw);
    }
    // screwdrivers row
    for (let i = 0; i < 6; i++) {
      const sd = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.55, 6), new THREE.MeshStandardMaterial({ color: i % 2 ? 0xf59e0b : 0xef4444 }));
      sd.position.set(6.2 + i * 0.3, 4.3, -8.9); scene.add(sd);
    }

    // Two red rolling tool chests with drawers
    [[-7.6, -7.6, 0.25], [8.2, -7.2, -0.3]].forEach(([cx, cz, ry], ci) => {
      const chest = new THREE.Group();
      const body = shadow(new THREE.Mesh(new THREE.BoxGeometry(2.2, 2.1, 1.1), redPaint));
      body.position.y = 1.2; chest.add(body);
      for (let d = 0; d < 6; d++) {
        const drawer = new THREE.Mesh(new THREE.BoxGeometry(2.05, 0.26, 0.04), new THREE.MeshPhysicalMaterial({ color: 0x991b1b, metalness: 0.5, roughness: 0.3, clearcoat: 0.6 }));
        drawer.position.set(0, 0.42 + d * 0.31, 0.57); chest.add(drawer);
        const hnd = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.05, 0.05), chrome);
        hnd.position.set(0, 0.42 + d * 0.31, 0.61); chest.add(hnd);
      }
      const top = shadow(new THREE.Mesh(new THREE.BoxGeometry(2.3, 0.08, 1.2), steel));
      top.position.y = 2.29; chest.add(top);
      [[-0.9, -0.4], [0.9, -0.4], [-0.9, 0.4], [0.9, 0.4]].forEach(([wx, wz]) => {
        const wheel = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.13, 0.08, 10), rubber);
        wheel.rotation.z = Math.PI / 2; wheel.position.set(wx, 0.13, wz); chest.add(wheel);
      });
      if (ci === 0) { // tools lying on top
        const wr = new THREE.Mesh(new THREE.BoxGeometry(0.7, 0.04, 0.1), chrome);
        wr.position.set(-0.3, 2.36, 0.1); wr.rotation.y = 0.4; chest.add(wr);
      }
      chest.position.set(cx, 0, cz); chest.rotation.y = ry;
      scene.add(chest);
    });

    // Two-post hydraulic car lift pillars
    [-4.6, 4.6].forEach(px => {
      const post = shadow(new THREE.Mesh(new THREE.BoxGeometry(0.42, 5.2, 0.5), new THREE.MeshPhysicalMaterial({ color: 0x1d4ed8, metalness: 0.6, roughness: 0.35, clearcoat: 0.5 })));
      post.position.set(px, 2.6, -5.6); scene.add(post);
      const base = shadow(new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.12, 1.1), darkSteel));
      base.position.set(px, 0.06, -5.6); scene.add(base);
      const carriage = new THREE.Mesh(new THREE.BoxGeometry(0.6, 0.3, 0.62), steel);
      carriage.position.set(px, 1.1, -5.6); scene.add(carriage);
      [-1, 1].forEach(a => {
        const arm = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.1, 1.9), steel);
        arm.position.set(px + (px > 0 ? -0.55 : 0.55), 1.05, -5.6 + a * 0.75);
        arm.rotation.y = a * 0.55 * (px > 0 ? 1 : -1);
        scene.add(arm);
      });
      const hyd = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.07, 2.2, 8), chrome);
      hyd.position.set(px, 1.4, -5.3); scene.add(hyd);
    });
    const beam = new THREE.Mesh(new THREE.BoxGeometry(9.6, 0.3, 0.4), steel);
    beam.position.set(0, 5.25, -5.6); scene.add(beam);

    // Stacked spare racing tires & alloy wheels
    [[9.6, -3.2], [9.8, 0.4]].forEach(([tx, tz], si) => {
      for (let k = 0; k < 4; k++) {
        const tire = shadow(new THREE.Mesh(new THREE.TorusGeometry(0.52, 0.22, 10, 24), rubber));
        tire.rotation.x = Math.PI / 2;
        tire.position.set(tx, 0.22 + k * 0.44, tz);
        scene.add(tire);
        const rim = new THREE.Mesh(new THREE.CylinderGeometry(0.36, 0.36, 0.3, 16), si ? chrome : new THREE.MeshStandardMaterial({ color: 0x374151, metalness: 0.9, roughness: 0.25 }));
        rim.position.set(tx, 0.22 + k * 0.44, tz); scene.add(rim);
      }
    });

    // Labeled motor oil drums & oil cans
    const drumCols = [[0x1e3a8a, 'MOTOR OIL'], [0xb45309, '5W-30'], [0x065f46, 'RACING']];
    drumCols.forEach(([col, label], i) => {
      const drum = shadow(new THREE.Mesh(new THREE.CylinderGeometry(0.48, 0.48, 1.35, 20), new THREE.MeshPhysicalMaterial({ color: col, metalness: 0.6, roughness: 0.35, clearcoat: 0.5 })));
      drum.position.set(-10.2 + i * 1.15, 0.68, -3.0 + (i % 2) * 0.4); scene.add(drum);
      [0.35, 1.0].forEach(ry => {
        const rib = new THREE.Mesh(new THREE.TorusGeometry(0.49, 0.025, 6, 20), steel);
        rib.rotation.x = Math.PI / 2; rib.position.set(drum.position.x, ry, drum.position.z); scene.add(rib);
      });
      const lab = new THREE.Mesh(new THREE.PlaneGeometry(0.7, 0.35), new THREE.MeshBasicMaterial({ map: labelTexture(label, '#f8fafc', '#111827') }));
      lab.position.set(drum.position.x, 0.72, drum.position.z + 0.485); scene.add(lab);
    });
    for (let i = 0; i < 3; i++) {
      const can = shadow(new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.16, 0.36, 12), new THREE.MeshStandardMaterial({ color: 0xd4af37, metalness: 0.8, roughness: 0.3 })));
      can.position.set(-8.6 + i * 0.38, 0.18, -1.2); scene.add(can);
    }

    // Diagnostic laptop / telemetry cart
    const cart = new THREE.Group();
    const shelfMat = steel;
    [0.25, 1.05, 1.75].forEach(sy => {
      const sh = shadow(new THREE.Mesh(new THREE.BoxGeometry(1.3, 0.06, 0.8), shelfMat));
      sh.position.y = sy; cart.add(sh);
    });
    [[-0.6, -0.35], [0.6, -0.35], [-0.6, 0.35], [0.6, 0.35]].forEach(([lx, lz]) => {
      const leg = new THREE.Mesh(new THREE.BoxGeometry(0.06, 1.8, 0.06), darkSteel);
      leg.position.set(lx, 0.9, lz); cart.add(leg);
      if (sy0(lz)) {}
    });
    [[-0.6, -0.35], [0.6, -0.35], [-0.6, 0.35], [0.6, 0.35]].forEach(([wx, wz]) => {
      const w = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.08, 0.05, 8), rubber);
      w.rotation.z = Math.PI / 2; w.position.set(wx, 0.08, wz); cart.add(w);
    });
    const laptopBase = new THREE.Mesh(new THREE.BoxGeometry(0.8, 0.04, 0.55), darkSteel);
    laptopBase.position.set(0, 1.8, 0); cart.add(laptopBase);
    const screen = new THREE.Mesh(new THREE.BoxGeometry(0.8, 0.52, 0.03), new THREE.MeshStandardMaterial({ color: 0x0b1220, emissive: 0x22d3ee, emissiveIntensity: 0.9, emissiveMap: labelTexture('TELEMETRY', '#06283d', '#67e8f9') }));
    screen.position.set(0, 2.06, -0.26); screen.rotation.x = -0.15; cart.add(screen);
    const diag = new THREE.Mesh(new THREE.BoxGeometry(0.5, 0.3, 0.4), redPaint);
    diag.position.set(0, 1.23, 0); cart.add(diag);
    cart.position.set(6.4, 0, 1.8); cart.rotation.y = -0.7;
    scene.add(cart);

    // Overhead workshop LED light fixtures
    [-3.2, 3.2].forEach(lz => {
      const housing = new THREE.Mesh(new THREE.BoxGeometry(9.5, 0.14, 0.5), darkSteel);
      housing.position.set(0, 6.6, lz); scene.add(housing);
      const led = new THREE.Mesh(new THREE.BoxGeometry(9.2, 0.04, 0.38), new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xf1f5ff, emissiveIntensity: 2.6 }));
      led.position.set(0, 6.51, lz); scene.add(led);
    });
    const ledLight = new THREE.PointLight(0xeaf2ff, 1.6, 22);
    ledLight.position.set(0, 6.2, 0); scene.add(ledLight);
  }
  function sy0() { return false; }

  class GarageShowroom3D {
    constructor(canvas) {
      this.canvas = canvas;
      this.renderer = null;
      this.scene = null;
      this.camera = null;
      this.pipeline = null;
      this.carMesh = null;
      this.turntable = null;
      this.keyLight = null;
      this.rafId = null;
      this.active = false;
      this.angle = 0.62;
      this.quality = 'high';
      this.vfx = null;
      this.conditionPct = 100;
      this.vfxAccum = 0;
      this.init();
    }

    init() {
      if (!global.THREE || !this.canvas) return;
      const THREE = global.THREE;
      const cfg = global.BS_HdriPBR3D ? global.BS_HdriPBR3D.getQualityConfig(this.quality) : { maxDpr: 1.5, shadows: true, shadowSize: 1024 };

      try {
        this.renderer = new THREE.WebGLRenderer({ canvas: this.canvas, antialias: true, alpha: false, powerPreference: 'high-performance' });
      } catch (_) {
        return;
      }
      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cfg.maxDpr));
      this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
      this.renderer.toneMappingExposure = 0.84;
      if (THREE.sRGBEncoding) this.renderer.outputEncoding = THREE.sRGBEncoding;
      this.renderer.physicallyCorrectLights = true;
      this.renderer.shadowMap.enabled = cfg.shadows;
      this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;

      this.scene = new THREE.Scene();
      this.scene.background = new THREE.Color(0x0b0e14);
      this.scene.fog = new THREE.FogExp2(0x0b0e14, 0.042);

      // Instant procedural HDR fallback -> immediately upgraded to real Poly Haven studio_showroom.hdr!
      if (global.BS_CarMesh3D && global.BS_CarMesh3D.createHDREnvMap) {
        const env = global.BS_CarMesh3D.createHDREnvMap(this.renderer, '#1e293b', '#e2e8f0', '#0f1218');
        if (env) this.scene.environment = env;
      }
      if (global.BS_HdriPBR3D) {
        global.BS_HdriPBR3D.applyHdriToScene(this.renderer, this.scene, 'studio', { setBackground: false });
      }

      this.camera = new THREE.PerspectiveCamera(36, 16 / 9, 0.1, 80);
      this.camera.position.set(0, 2.15, 6.7);
      this.camera.lookAt(0, 0.72, 0);

      this.scene.add(new THREE.HemisphereLight(0xcbd5e1, 0x0f141e, 0.55));

      this.keyLight = new THREE.DirectionalLight(0xfff6e9, 1.55);
      this.keyLight.position.set(6, 9.5, 6.5);
      this.keyLight.castShadow = cfg.shadows;
      this.keyLight.shadow.mapSize.set(cfg.shadowSize, cfg.shadowSize);
      this.keyLight.shadow.camera.near = 1;
      this.keyLight.shadow.camera.far = 26;
      const d = 4.6;
      this.keyLight.shadow.camera.left = -d;
      this.keyLight.shadow.camera.right = d;
      this.keyLight.shadow.camera.top = d;
      this.keyLight.shadow.camera.bottom = -d;
      this.keyLight.shadow.bias = -0.0005;
      this.scene.add(this.keyLight);

      const rimLight = new THREE.DirectionalLight(0x60a5fa, 0.95);
      rimLight.position.set(-7, 5, -5.5);
      this.scene.add(rimLight);

      const accentLight = new THREE.PointLight(0xe63946, 2.2, 14);
      accentLight.position.set(0, 3.2, -4.5);
      this.scene.add(accentLight);

      // Glossy reflective epoxy garage floor
      const floor = new THREE.Mesh(
        new THREE.CircleGeometry(22, 56),
        new THREE.MeshPhysicalMaterial({ color: 0x1a1f27, metalness: 0.35, roughness: 0.18, clearcoat: 1.0, clearcoatRoughness: 0.08, envMapIntensity: 0.9 })
      );
      floor.rotation.x = -Math.PI / 2;
      floor.receiveShadow = true;
      this.scene.add(floor);

      this.turntable = new THREE.Group();
      const pad = new THREE.Mesh(
        new THREE.CylinderGeometry(3.35, 3.55, 0.18, 48),
        new THREE.MeshStandardMaterial({ color: 0x141922, metalness: 0.48, roughness: 0.42, envMapIntensity: 0.40 })
      );
      pad.position.y = 0.09;
      pad.receiveShadow = true;
      this.turntable.add(pad);

      // Blooming emissive crimson showroom ring
      const ring = new THREE.Mesh(
        new THREE.TorusGeometry(3.40, 0.036, 10, 64),
        new THREE.MeshStandardMaterial({ color: 0xff2a3b, emissive: 0xe63946, emissiveIntensity: 2.2, roughness: 0.2 })
      );
      ring.rotation.x = Math.PI / 2;
      ring.position.y = 0.18;
      this.turntable.add(ring);

      this.scene.add(this.turntable);
      buildWorkshop(this.scene);
      this.camera.position.set(0.6, 2.9, 8.6);
      this.camera.lookAt(0, 0.9, -1.2);
      this.vfx = global.BS_VFX3D ? new global.BS_VFX3D.VFXSystem3D(this.scene) : null;
      this.rebuildPipeline();
    }

    rebuildPipeline() {
      if (!this.renderer || !this.scene || !this.camera) return;
      const rect = this.canvas.getBoundingClientRect();
      const w = Math.max(300, Math.floor(rect.width || 480));
      const h = Math.max(180, Math.floor(rect.height || 260));
      const cfg = global.BS_HdriPBR3D ? global.BS_HdriPBR3D.getQualityConfig(this.quality) : { maxDpr: 1.5, shadows: true };
      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cfg.maxDpr));
      this.renderer.shadowMap.enabled = cfg.shadows;
      if (this.keyLight) this.keyLight.castShadow = cfg.shadows;
      this.pipeline = global.BS_HdriPBR3D
        ? global.BS_HdriPBR3D.createBloomPipeline(this.renderer, this.scene, this.camera, w, h, this.quality)
        : null;
    }

    playWorkshopFx(kind) {
      if (!this.vfx) return;
      if (kind === 'paint') {
        for (let i = 0; i < 10; i++) this.vfx.emitCarSmoke({ x: 1.6 + Math.random() * 0.4, y: 0.9 + Math.random() * 0.5, z: 0.4 }, 0.5);
      } else {
        this.vfx.spawnCollisionSparks({ x: -1.4, y: 0.2, z: 1.2 }, 26);
        this.vfx.spawnCollisionSparks({ x: 1.2, y: 0.3, z: -1.0 }, 18);
      }
    }

    setQuality(quality) {
      this.quality = quality || 'high';
      this.rebuildPipeline();
      this.resize();
    }

    setCar(model, colorHex, upgrades, conditionPct) {
      if (!this.scene || !global.BS_CarMesh3D) return;
      if (this.carMesh) {
        this.turntable.remove(this.carMesh);
        this.carMesh = null;
      }
      const totalUpg = upgrades ? ((upgrades.speed || 0) + (upgrades.body || 0)) : 0;
      this.carMesh = global.BS_CarMesh3D.createCarMesh({
        color: colorHex || model.defaultColor,
        style: model.style || 'diablo',
        upgradeLevel: totalUpg,
        isPlayer: true
      });
      this.carMesh.position.y = 0.18;
      this.conditionPct = typeof conditionPct === 'number' ? conditionPct : 100;
      if (global.BS_ModelLoader3D && global.BS_ModelLoader3D.applyVisualDamage) {
        global.BS_ModelLoader3D.applyVisualDamage(this.carMesh, this.conditionPct);
      }
      if (this.carMesh.userData.damageFireRig) {
        this.carMesh.userData.damageFireRig.fireGroup.visible = !this.vfx && (this.conditionPct < 45);
      }
      this.turntable.add(this.carMesh);
      this.resize();
      if (!this.active) this.start();
    }

    resize() {
      if (!this.renderer || !this.canvas) return;
      const rect = this.canvas.getBoundingClientRect();
      const w = Math.max(300, Math.floor(rect.width || 480));
      const h = Math.max(180, Math.floor(rect.height || 260));
      this.renderer.setSize(w, h, false);
      if (this.pipeline && this.pipeline.composer) {
        this.pipeline.composer.setSize(w, h);
      }
      if (this.camera) {
        this.camera.aspect = w / h;
        this.camera.updateProjectionMatrix();
      }
    }

    start() {
      if (!this.renderer || this.active) return;
      this.active = true;
      const tick = () => {
        if (!this.active) return;
        this.rafId = requestAnimationFrame(tick);
        this.angle += 0.0065;
        if (this.turntable) this.turntable.rotation.y = this.angle;
        if (this.vfx) {
          this.vfx.update(0.016);
          if (this.conditionPct < 70) {
            this.vfxAccum += 0.016;
            if (this.vfxAccum > 0.10) {
              this.vfxAccum = 0;
              const hx = -Math.sin(this.angle) * 1.1;
              const hz = -Math.cos(this.angle) * 1.1;
              if (this.conditionPct < 45) this.vfx.emitCarFire({ x: hx, y: 0.2, z: hz }, 1.0);
              else this.vfx.emitCarSmoke({ x: hx, y: 0.2, z: hz }, 1.0);
            }
          }
        }
        if (this.carMesh && this.carMesh.userData.damageFireRig && this.carMesh.userData.damageFireRig.fireGroup.visible) {
          const t = performance.now() * 0.015;
          this.carMesh.userData.damageFireRig.flames.forEach((f, idx) => {
            f.scale.set(0.85 + Math.sin(t + idx) * 0.22, 0.8 + Math.cos(t * 1.4 + idx) * 0.32, 0.85 + Math.sin(t + idx) * 0.22);
          });
        }
        if (this.pipeline && this.pipeline.composer) {
          this.pipeline.composer.render();
        } else {
          this.renderer.render(this.scene, this.camera);
        }
      };
      this.rafId = requestAnimationFrame(tick);
    }

    stop() {
      this.active = false;
      if (this.rafId) {
        cancelAnimationFrame(this.rafId);
        this.rafId = null;
      }
    }
  }

  global.BS_GarageShowroom3D = GarageShowroom3D;
})(window);
