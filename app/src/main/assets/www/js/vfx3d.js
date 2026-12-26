// Blackswan Car Racing v5.0 - Realistic Volumetric Fire, Billowing Smoke, Explosions & Collision Sparks
(function (global) {
  'use strict';

  const vfxTex = {};

  function createFlameTexture() {
    if (vfxTex.flame) return vfxTex.flame;
    const THREE = global.THREE;
    const s = 256;
    const c = document.createElement('canvas'); c.width = s; c.height = s;
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, s, s);

    // Multi-lobed organic fiery flame tongue (white-hot core -> yellow -> fiery orange -> crimson edge)
    const lobes = [
      { x: 128, y: 150, rx: 68, ry: 88 },
      { x: 102, y: 118, rx: 46, ry: 72 },
      { x: 154, y: 115, rx: 44, ry: 68 },
      { x: 128, y: 82,  rx: 38, ry: 66 }
    ];
    lobes.forEach(lb => {
      const g = ctx.createRadialGradient(lb.x, lb.y + 12, 4, lb.x, lb.y, lb.ry);
      g.addColorStop(0.00, 'rgba(255, 255, 235, 1.0)');
      g.addColorStop(0.22, 'rgba(255, 218, 70, 0.96)');
      g.addColorStop(0.52, 'rgba(255, 102, 16, 0.80)');
      g.addColorStop(0.80, 'rgba(185, 28, 12, 0.35)');
      g.addColorStop(1.00, 'rgba(60, 0, 0, 0.0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.ellipse(lb.x, lb.y, lb.rx, lb.ry, 0, 0, Math.PI * 2);
      ctx.fill();
    });

    const tex = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
    vfxTex.flame = tex;
    return tex;
  }

  function createSmokeTexture() {
    if (vfxTex.smoke) return vfxTex.smoke;
    const THREE = global.THREE;
    const s = 256;
    const c = document.createElement('canvas'); c.width = s; c.height = s;
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, s, s);

    // Soft organic turbulent dark billowing smoke cloud
    const puffs = [
      { x: 128, y: 128, r: 86, a: 0.72 },
      { x: 96,  y: 112, r: 64, a: 0.60 },
      { x: 162, y: 118, r: 62, a: 0.58 },
      { x: 122, y: 158, r: 58, a: 0.55 },
      { x: 138, y: 92,  r: 54, a: 0.52 }
    ];
    puffs.forEach(p => {
      const g = ctx.createRadialGradient(p.x, p.y, 8, p.x, p.y, p.r);
      g.addColorStop(0.0, 'rgba(28, 32, 38, ' + p.a + ')');
      g.addColorStop(0.55, 'rgba(42, 46, 54, ' + (p.a * 0.6) + ')');
      g.addColorStop(1.0, 'rgba(20, 22, 26, 0.0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
      ctx.fill();
    });

    const tex = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
    vfxTex.smoke = tex;
    return tex;
  }

  function createSparkTexture() {
    if (vfxTex.spark) return vfxTex.spark;
    const THREE = global.THREE;
    const s = 128;
    const c = document.createElement('canvas'); c.width = s; c.height = s;
    const ctx = c.getContext('2d');
    const g = ctx.createRadialGradient(64, 64, 2, 64, 64, 58);
    g.addColorStop(0.0, 'rgba(255, 255, 255, 1.0)');
    g.addColorStop(0.28, 'rgba(255, 220, 110, 0.95)');
    g.addColorStop(0.65, 'rgba(255, 110, 20, 0.45)');
    g.addColorStop(1.0, 'rgba(255, 60, 0, 0.0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, s, s);
    const tex = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
    vfxTex.spark = tex;
    return tex;
  }


  function createWhiteSmokeTexture() {
    if (vfxTex.white) return vfxTex.white;
    const THREE = global.THREE;
    const s = 256;
    const c = document.createElement('canvas'); c.width = s; c.height = s;
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, s, s);
    const puffs = [
      { x: 128, y: 128, r: 92, a: 0.95 }, { x: 92, y: 112, r: 62, a: 0.85 }, { x: 166, y: 116, r: 60, a: 0.85 },
      { x: 118, y: 164, r: 58, a: 0.8 }, { x: 146, y: 90, r: 54, a: 0.8 }, { x: 80, y: 150, r: 44, a: 0.7 }, { x: 180, y: 156, r: 42, a: 0.7 }
    ];
    puffs.forEach(p => {
      const g = ctx.createRadialGradient(p.x - p.r * 0.2, p.y - p.r * 0.25, 4, p.x, p.y, p.r);
      g.addColorStop(0.0, 'rgba(255,255,255,' + p.a + ')');
      g.addColorStop(0.55, 'rgba(236,240,245,' + (p.a * 0.75) + ')');
      g.addColorStop(0.85, 'rgba(200,208,218,' + (p.a * 0.3) + ')');
      g.addColorStop(1.0, 'rgba(190,198,210,0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2); ctx.fill();
    });
    const tex = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
    vfxTex.white = tex;
    return tex;
  }

  class VFXSystem3D {
    constructor(scene) {
      this.scene = scene;
      this.items = [];
      this.debrisGeo = new global.THREE.BoxGeometry(0.26, 0.08, 0.34);
      this.debrisMat = new global.THREE.MeshStandardMaterial({ color: 0x1e242d, metalness: 0.72, roughness: 0.38 });
    }

    _spawnSprite(tex, pos, opts) {
      const THREE = global.THREE;
      const mat = new THREE.SpriteMaterial({
        map: tex,
        color: opts.color || 0xffffff,
        transparent: true,
        opacity: opts.opacity !== undefined ? opts.opacity : 0.95,
        blending: opts.additive ? THREE.AdditiveBlending : THREE.NormalBlending,
        depthWrite: false
      });
      const sp = new THREE.Sprite(mat);
      sp.position.set(pos.x, pos.y, pos.z);
      const sz = opts.size || 1.2;
      sp.scale.set(sz * (opts.aspect || 1), sz, 1);
      if (opts.rot !== undefined) mat.rotation = opts.rot;
      this.scene.add(sp);
      this.items.push({
        kind: 'sprite',
        mesh: sp,
        mat,
        vx: opts.vx || 0,
        vy: opts.vy || 0,
        vz: opts.vz || 0,
        gravity: opts.gravity || 0,
        grow: opts.grow || 0,
        spin: opts.spin || 0,
        bounce: !!opts.bounce,
        age: 0,
        life: opts.life || 0.6,
        startOpacity: mat.opacity
      });
    }

    // Continuous Realistic Car Engine Smoke (<70% HP)
    emitCarSmoke(pos, windZ) {
      const wz = windZ || 8;
      this._spawnSprite(createSmokeTexture(), {
        x: pos.x + (Math.random() - 0.5) * 0.75,
        y: pos.y + 0.95,
        z: pos.z - 0.85 + (Math.random() - 0.5) * 0.5
      }, {
        size: 1.05 + Math.random() * 0.45,
        opacity: 0.65,
        vx: (Math.random() - 0.5) * 1.6,
        vy: 1.8 + Math.random() * 1.6,
        vz: wz * 0.22 + Math.random() * 2.5,
        grow: 2.4,
        spin: (Math.random() - 0.5) * 2.2,
        life: 0.75 + Math.random() * 0.35
      });
    }

    // Continuous Realistic Volumetric Hood Fire + Glowing Embers (<45% HP)
    emitCarFire(pos, windZ) {
      const wz = windZ || 8;
      for (let i = 0; i < 2; i++) {
        this._spawnSprite(createFlameTexture(), {
          x: pos.x + (Math.random() - 0.5) * 0.95,
          y: pos.y + 0.88 + Math.random() * 0.25,
          z: pos.z - 1.15 + (Math.random() - 0.5) * 0.65
        }, {
          additive: true,
          size: 1.15 + Math.random() * 0.65,
          opacity: 0.96,
          vx: (Math.random() - 0.5) * 1.4,
          vy: 2.6 + Math.random() * 2.4,
          vz: wz * 0.18 + Math.random() * 2.0,
          grow: 1.3,
          spin: (Math.random() - 0.5) * 3.0,
          life: 0.32 + Math.random() * 0.18
        });
      }
      // Flying glowing ember
      this._spawnSprite(createSparkTexture(), {
        x: pos.x + (Math.random() - 0.5) * 0.9,
        y: pos.y + 1.1,
        z: pos.z - 1.0
      }, {
        additive: true,
        size: 0.36 + Math.random() * 0.22,
        vx: (Math.random() - 0.5) * 5.0,
        vy: 3.5 + Math.random() * 4.5,
        vz: wz * 0.35 + 3.0,
        gravity: 8,
        life: 0.45 + Math.random() * 0.25
      });
      this.emitCarSmoke(pos, wz);
    }

    // High-Velocity Collision Sparks + Flying Tumbling Debris Shards
    spawnCollisionSparks(pos, count) {
      const THREE = global.THREE;
      const n = count || 22;
      for (let i = 0; i < n; i++) {
        this._spawnSprite(createSparkTexture(), {
          x: pos.x + (Math.random() - 0.5) * 1.2,
          y: pos.y + 0.65 + Math.random() * 0.5,
          z: pos.z - 0.8 + (Math.random() - 0.5) * 1.2
        }, {
          additive: true,
          size: 0.32 + Math.random() * 0.36,
          vx: (Math.random() - 0.5) * 18,
          vy: 3.5 + Math.random() * 9.5,
          vz: (Math.random() - 0.5) * 16 + 4,
          gravity: 22,
          bounce: true,
          life: 0.38 + Math.random() * 0.35
        });
      }
      // 7 tumbling dark carbon/metal debris shards
      for (let d = 0; d < 7; d++) {
        const m = new THREE.Mesh(this.debrisGeo, this.debrisMat);
        m.position.set(pos.x + (Math.random() - 0.5) * 1.1, pos.y + 0.8, pos.z - 0.9);
        this.scene.add(m);
        this.items.push({
          kind: 'debris',
          mesh: m,
          vx: (Math.random() - 0.5) * 15,
          vy: 5 + Math.random() * 8,
          vz: (Math.random() - 0.5) * 14 + 3,
          rx: (Math.random() - 0.5) * 14,
          ry: (Math.random() - 0.5) * 14,
          gravity: 24,
          bounce: true,
          age: 0,
          life: 0.85 + Math.random() * 0.4
        });
      }
    }

    // Multi-Stage Realistic Explosion (Core Flash + Fireball Plumes + Black Smoke Column + Sparks + Shockwave)
    spawnExplosion(pos, scale) {
      const THREE = global.THREE;
      const sc = scale || 1.0;

      // 1. Blinding white-orange core flash (triggers UnrealBloom!)
      this._spawnSprite(createFlameTexture(), { x: pos.x, y: pos.y + 1.2, z: pos.z }, {
        additive: true, size: 3.8 * sc, opacity: 1.0, grow: 7.5 * sc, life: 0.22
      });

      // 2. 10 expanding fiery fireball plumes
      for (let i = 0; i < 10; i++) {
        this._spawnSprite(createFlameTexture(), {
          x: pos.x + (Math.random() - 0.5) * 1.6 * sc,
          y: pos.y + 0.8 + Math.random() * 1.2,
          z: pos.z + (Math.random() - 0.5) * 1.6 * sc
        }, {
          additive: true,
          size: (1.8 + Math.random() * 1.4) * sc,
          vx: (Math.random() - 0.5) * 11 * sc,
          vy: (3.2 + Math.random() * 6.5) * sc,
          vz: (Math.random() - 0.5) * 11 * sc,
          grow: 3.6 * sc,
          spin: (Math.random() - 0.5) * 4,
          life: 0.42 + Math.random() * 0.28
        });
      }

      // 3. 8 rising thick black smoke clouds
      for (let i = 0; i < 8; i++) {
        this._spawnSprite(createSmokeTexture(), {
          x: pos.x + (Math.random() - 0.5) * 1.8 * sc,
          y: pos.y + 1.2 + Math.random() * 1.2,
          z: pos.z + (Math.random() - 0.5) * 1.8 * sc
        }, {
          size: (2.0 + Math.random() * 1.4) * sc,
          opacity: 0.78,
          vx: (Math.random() - 0.5) * 6 * sc,
          vy: (3.0 + Math.random() * 4.5) * sc,
          vz: (Math.random() - 0.5) * 6 * sc,
          grow: 4.0 * sc,
          spin: (Math.random() - 0.5) * 2,
          life: 0.85 + Math.random() * 0.45
        });
      }

      // 4. Expanding fiery shockwave ring on the asphalt
      const ringGeo = new THREE.RingGeometry(0.6, 1.35, 28);
      const ringMat = new THREE.MeshBasicMaterial({
        color: 0xffa040, transparent: true, opacity: 0.9, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, depthWrite: false
      });
      const ring = new THREE.Mesh(ringGeo, ringMat);
      ring.rotation.x = -Math.PI / 2;
      ring.position.set(pos.x, pos.y + 0.16, pos.z);
      this.scene.add(ring);
      this.items.push({
        kind: 'ring', mesh: ring, mat: ringMat, geo: ringGeo, grow: 16 * sc, age: 0, life: 0.38, startOpacity: 0.9
      });

      // 5. High-velocity bouncing sparks + debris
      this.spawnCollisionSparks(pos, Math.round(26 * sc));
    }


    // Thick billowing puffy WHITE volumetric missile smoke trail
    emitRocketSmoke(pos, scale) {
      const sc = scale || 1;
      this._spawnSprite(createWhiteSmokeTexture(), {
        x: pos.x + (Math.random() - 0.5) * 0.35,
        y: pos.y + (Math.random() - 0.5) * 0.3,
        z: pos.z + (Math.random() - 0.5) * 0.35
      }, {
        size: (1.0 + Math.random() * 0.5) * sc,
        opacity: 0.92,
        vx: (Math.random() - 0.5) * 0.8,
        vy: 0.35 + Math.random() * 0.6,
        vz: (Math.random() - 0.5) * 0.8,
        grow: 2.2 * sc,
        spin: (Math.random() - 0.5) * 1.8,
        life: 1.25 + Math.random() * 0.55
      });
      // glowing fiery thruster tail puff
      if (Math.random() < 0.6) {
        this._spawnSprite(createFlameTexture(), { x: pos.x, y: pos.y, z: pos.z - 0.3 }, {
          additive: true, size: 0.7 * sc, opacity: 0.85, grow: -0.4, life: 0.16
        });
      }
    }

    // Massive fiery shrapnel explosion: layered fireballs + radiating dark debris + tall smoke column
    spawnShrapnelBlast(pos, scale) {
      const THREE = global.THREE;
      const sc = scale || 1.6;
      this.spawnExplosion(pos, sc);
      for (let i = 0; i < 8; i++) {
        this._spawnSprite(createFlameTexture(), {
          x: pos.x + (Math.random() - 0.5) * 2.4 * sc,
          y: pos.y + 1.0 + Math.random() * 2.2 * sc,
          z: pos.z + (Math.random() - 0.5) * 2.4 * sc
        }, {
          additive: true, size: (2.2 + Math.random() * 1.8) * sc,
          vx: (Math.random() - 0.5) * 7 * sc, vy: 2.5 + Math.random() * 5,
          vz: (Math.random() - 0.5) * 7 * sc, grow: 3.2 * sc, spin: (Math.random() - 0.5) * 3,
          life: 0.55 + Math.random() * 0.35
        });
      }
      // dark flying shrapnel / debris chunks radiating outward
      const chunkGeo = new THREE.BoxGeometry(0.34, 0.26, 0.42);
      const chunkMat = new THREE.MeshStandardMaterial({ color: 0x1a1a1c, metalness: 0.4, roughness: 0.7 });
      for (let d = 0; d < 22; d++) {
        const m = new THREE.Mesh(chunkGeo, chunkMat);
        m.position.set(pos.x, pos.y + 1.2, pos.z);
        this.scene.add(m);
        const a = Math.random() * Math.PI * 2;
        const sp = (7 + Math.random() * 13) * sc;
        this.items.push({
          kind: 'debris', mesh: m, vx: Math.cos(a) * sp, vy: 7 + Math.random() * 12, vz: Math.sin(a) * sp,
          rx: (Math.random() - 0.5) * 18, ry: (Math.random() - 0.5) * 18, gravity: 22, bounce: true, age: 0, life: 1.2 + Math.random() * 0.6
        });
      }
      // tall rising dark smoke plume
      for (let i = 0; i < 10; i++) {
        this._spawnSprite(createSmokeTexture(), {
          x: pos.x + (Math.random() - 0.5) * 1.6, y: pos.y + 1.5 + i * 0.55 * sc, z: pos.z + (Math.random() - 0.5) * 1.6
        }, {
          size: (2.2 + Math.random() * 1.2) * sc, opacity: 0.82,
          vx: (Math.random() - 0.5) * 1.5, vy: 3.5 + Math.random() * 3, vz: (Math.random() - 0.5) * 1.5,
          grow: 2.6 * sc, spin: (Math.random() - 0.5) * 1.5, life: 1.6 + Math.random() * 0.8
        });
      }
    }

    update(dt) {
      for (let i = this.items.length - 1; i >= 0; i--) {
        const it = this.items[i];
        it.age += dt;
        const t = it.age / it.life;
        if (t >= 1) {
          this.scene.remove(it.mesh);
          if (it.mat) it.mat.dispose();
          if (it.geo) it.geo.dispose();
          this.items.splice(i, 1);
          continue;
        }
        if (it.kind === 'ring') {
          const sc = 1 + it.age * it.grow;
          it.mesh.scale.set(sc, sc, 1);
          it.mat.opacity = it.startOpacity * (1 - t);
          continue;
        }
        it.vy -= (it.gravity || 0) * dt;
        it.mesh.position.x += it.vx * dt;
        it.mesh.position.y += it.vy * dt;
        it.mesh.position.z += it.vz * dt;
        if (it.bounce && it.mesh.position.y < 0.08) {
          it.mesh.position.y = 0.08;
          it.vy = Math.abs(it.vy) * 0.45;
          it.vx *= 0.72;
          it.vz *= 0.72;
        }
        if (it.kind === 'sprite') {
          if (it.grow) {
            const ds = it.grow * dt;
            it.mesh.scale.x += ds;
            it.mesh.scale.y += ds;
          }
          if (it.spin) it.mat.rotation += it.spin * dt;
          it.mat.opacity = it.startOpacity * (1 - t * t);
        } else if (it.kind === 'debris') {
          it.mesh.rotation.x += it.rx * dt;
          it.mesh.rotation.y += it.ry * dt;
        }
      }
    }
  }

  global.BS_VFX3D = {
    VFXSystem3D,
    createFlameTexture,
    createSmokeTexture,
    createSparkTexture,
    createWhiteSmokeTexture
  };
})(window);
