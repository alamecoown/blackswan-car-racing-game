// Blackswan Car Racing v2.0 - Live 3D Rotating Garage Showroom (Three.js)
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
      this.angle = 0.55;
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
      this.renderer.toneMappingExposure = 1.15;

      this.scene = new THREE.Scene();
      this.scene.background = new THREE.Color(0x0f1218);
      this.scene.fog = new THREE.FogExp2(0x0f1218, 0.055);

      this.camera = new THREE.PerspectiveCamera(40, 16 / 9, 0.1, 80);
      this.camera.position.set(0, 2.35, 6.9);
      this.camera.lookAt(0, 0.72, 0);

      // Realistic Studio Showroom Lighting
      this.scene.add(new THREE.HemisphereLight(0xdbeafe, 0x1e2430, 0.95));

      const keyLight = new THREE.DirectionalLight(0xfff5e6, 1.75);
      keyLight.position.set(6, 9, 6);
      this.scene.add(keyLight);

      const rimLight = new THREE.DirectionalLight(0x93c5fd, 1.0);
      rimLight.position.set(-7, 5, -5);
      this.scene.add(rimLight);

      const accentLight = new THREE.PointLight(0xe63946, 0.7, 16);
      accentLight.position.set(0, 3.2, -4.5);
      this.scene.add(accentLight);

      // Dark reflective showroom floor
      const floor = new THREE.Mesh(
        new THREE.CircleGeometry(18, 36),
        new THREE.MeshStandardMaterial({ color: 0x12151c, metalness: 0.72, roughness: 0.32 })
      );
      floor.rotation.x = -Math.PI / 2;
      this.scene.add(floor);

      // Brushed titanium rotating turntable
      this.turntable = new THREE.Group();
      const pad = new THREE.Mesh(
        new THREE.CylinderGeometry(3.25, 3.45, 0.18, 36),
        new THREE.MeshStandardMaterial({ color: 0x1d222c, metalness: 0.78, roughness: 0.28 })
      );
      pad.position.y = 0.09;
      this.turntable.add(pad);

      const ring = new THREE.Mesh(
        new THREE.TorusGeometry(3.30, 0.035, 8, 48),
        new THREE.MeshBasicMaterial({ color: 0xe63946 })
      );
      ring.rotation.x = Math.PI / 2;
      ring.position.y = 0.18;
      this.turntable.add(ring);

      this.scene.add(this.turntable);
    }

    setCar(model, colorHex, upgrades) {
      if (!this.scene || !global.BS_CarMesh3D) return;
      if (this.carMesh) {
        this.turntable.remove(this.carMesh);
        this.carMesh = null;
      }
      const totalUpg = upgrades ? ((upgrades.speed || 0) + (upgrades.body || 0)) : 0;
      this.carMesh = global.BS_CarMesh3D.createCarMesh({
        color: colorHex || model.defaultColor,
        style: model.style || 'sport',
        upgradeLevel: totalUpg,
        isPlayer: false
      });
      this.carMesh.position.y = 0.18;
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
        this.renderer.render(this.scene, this.camera);
        this.rafId = requestAnimationFrame(tick);
      };
      tick();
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
