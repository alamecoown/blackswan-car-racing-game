// Blackswan Car Racing v3.0 - Live 3D HDR Reflective Garage Showroom (Three.js)
(function (global) {
  'use strict';

  class GarageShowroom3D {
    constructor(canvas) {
      this.canvas = canvas;
      this.renderer = null;
      this.scene = null;
      this.camera = null;
      this.carMesh = null;
      this.turntable = null;
      this.rafId = null;
      this.active = false;
      this.angle = 0.62;
      this.init();
    }

    init() {
      if (!global.THREE || !this.canvas) return;
      const THREE = global.THREE;
      try {
        this.renderer = new THREE.WebGLRenderer({ canvas: this.canvas, antialias: true, alpha: false, powerPreference: 'high-performance' });
      } catch (_) {
        return;
      }
      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.75));
      this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
      this.renderer.toneMappingExposure = 1.2;

      this.scene = new THREE.Scene();
      this.scene.background = new THREE.Color(0x0d1016);
      this.scene.fog = new THREE.FogExp2(0x0d1016, 0.05);

      // Apply HDR Studio Reflection Map so Clearcoat Supercar Paint Gleams!
      if (global.BS_CarMesh3D && global.BS_CarMesh3D.createHDREnvMap) {
        const env = global.BS_CarMesh3D.createHDREnvMap(this.renderer, '#1e293b', '#e2e8f0', '#0f1218');
        if (env) this.scene.environment = env;
      }

      this.camera = new THREE.PerspectiveCamera(38, 16 / 9, 0.1, 80);
      this.camera.position.set(0, 2.2, 6.75);
      this.camera.lookAt(0, 0.72, 0);

      this.scene.add(new THREE.HemisphereLight(0xe2e8f0, 0x1e2430, 0.95));
      const keyLight = new THREE.DirectionalLight(0xfff5e6, 1.85);
      keyLight.position.set(6, 9, 6);
      this.scene.add(keyLight);

      const rimLight = new THREE.DirectionalLight(0x93c5fd, 1.15);
      rimLight.position.set(-7, 5, -5);
      this.scene.add(rimLight);

      const accentLight = new THREE.PointLight(0xe63946, 0.85, 16);
      accentLight.position.set(0, 3.2, -4.5);
      this.scene.add(accentLight);

      const floor = new THREE.Mesh(
        new THREE.CircleGeometry(18, 36),
        new THREE.MeshStandardMaterial({ color: 0x11151d, metalness: 0.78, roughness: 0.26 })
      );
      floor.rotation.x = -Math.PI / 2;
      this.scene.add(floor);

      this.turntable = new THREE.Group();
      const pad = new THREE.Mesh(
        new THREE.CylinderGeometry(3.35, 3.55, 0.18, 40),
        new THREE.MeshStandardMaterial({ color: 0x1c212b, metalness: 0.82, roughness: 0.24 })
      );
      pad.position.y = 0.09;
      this.turntable.add(pad);

      const ring = new THREE.Mesh(
        new THREE.TorusGeometry(3.40, 0.038, 8, 52),
        new THREE.MeshBasicMaterial({ color: 0xe63946 })
      );
      ring.rotation.x = Math.PI / 2;
      ring.position.y = 0.18;
      this.turntable.add(ring);

      this.scene.add(this.turntable);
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
      // Show burning hood flames in Garage if car is badly damaged (<45%)!
      if (this.carMesh.userData.damageFireRig) {
        this.carMesh.userData.damageFireRig.fireGroup.visible = (typeof conditionPct === 'number' && conditionPct < 45);
      }
      this.turntable.add(this.carMesh);
      this.resize();
      if (!this.active) this.start();
    }

    resize() {
      if (!this.renderer || !this.canvas) return;
      const rect = this.canvas.getBoundingClientRect();
      const w = Math.max(260, Math.floor(rect.width || 360));
      const h = Math.max(170, Math.floor(rect.height || 200));
      this.renderer.setSize(w, h, false);
      this.camera.aspect = w / h;
      this.camera.updateProjectionMatrix();
    }

    start() {
      if (!this.renderer || this.active) return;
      this.active = true;
      const tick = () => {
        if (!this.active) return;
        this.angle += 0.0085;
        if (this.turntable) this.turntable.rotation.y = this.angle;
        if (this.carMesh && this.carMesh.userData.damageFireRig && this.carMesh.userData.damageFireRig.fireGroup.visible) {
          this.carMesh.userData.damageFireRig.flames.forEach((f, idx) => {
            f.scale.y = 0.75 + Math.sin(performance.now() * 0.02 + idx) * 0.35;
          });
        }
        this.renderer.render(this.scene, this.camera);
        this.rafId = requestAnimationFrame(tick);
      };
      tick();
    }

    stop() {
      this.active = false;
      if (this.rafId) { cancelAnimationFrame(this.rafId); this.rafId = null; }
    }
  }

  global.BS_GarageShowroom3D = GarageShowroom3D;
})(window);
