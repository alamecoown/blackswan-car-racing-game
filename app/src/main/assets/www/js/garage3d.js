// Blackswan Car Racing v4.0 - Photorealistic 3D HDRI Studio Showroom + UnrealBloom (Three.js)
(function (global) {
  'use strict';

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

      // Glossy wet-slate showroom floor
      const floor = new THREE.Mesh(
        new THREE.CircleGeometry(18, 44),
        new THREE.MeshStandardMaterial({ color: 0x0a0d14, metalness: 0.28, roughness: 0.62, envMapIntensity: 0.25 })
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
