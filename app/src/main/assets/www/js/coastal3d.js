// Blackswan Car Racing v6.0 - Sunlit Coastal Ocean Overpass, Distant Glass Skyline & Cumulus Sky
(function (global) {
  'use strict';

  let skyTex = null, oceanNor = null, skylineTex = null, concreteTex = null, surfTex = null, hillTex = null;

  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function rng(seed) { let s = seed; return () => { s = (s * 16807) % 2147483647; return (s - 1) / 2147483646; }; }

  // Bright crisp blue sky with fluffy white cumulus clouds
  function getSkyTexture() {
    if (skyTex) return skyTex;
    const THREE = global.THREE;
    const W = 2048, H = 1024;
    const c = canvas(W, H), ctx = c.getContext('2d');
    const g = ctx.createLinearGradient(0, 0, 0, H);
    g.addColorStop(0.0, '#0b5fc4');
    g.addColorStop(0.28, '#1f7fe0');
    g.addColorStop(0.46, '#62b0f0');
    g.addColorStop(0.54, '#bfe0fa');
    g.addColorStop(0.62, '#8fb6cf');
    g.addColorStop(1.0, '#3f7f9c');
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
    const r = rng(2026);
    const puff = (x, y, rad, alpha) => {
      const pg = ctx.createRadialGradient(x - rad * 0.25, y - rad * 0.35, rad * 0.1, x, y, rad);
      pg.addColorStop(0, 'rgba(255,255,255,' + alpha + ')');
      pg.addColorStop(0.6, 'rgba(250,252,255,' + (alpha * 0.82) + ')');
      pg.addColorStop(0.88, 'rgba(214,228,242,' + (alpha * 0.35) + ')');
      pg.addColorStop(1, 'rgba(200,220,240,0)');
      ctx.fillStyle = pg;
      ctx.beginPath(); ctx.arc(x, y, rad, 0, Math.PI * 2); ctx.fill();
    };
    for (let k = 0; k < 26; k++) {
      const cx = r() * W, cy = H * (0.12 + r() * 0.34), sc = 0.6 + r() * 1.1;
      const n = 7 + Math.floor(r() * 6);
      for (let p = 0; p < n; p++) {
        const px = cx + (p - n / 2) * 26 * sc + (r() - 0.5) * 20;
        const py = cy - Math.sin((p / n) * Math.PI) * 34 * sc + (r() - 0.5) * 12;
        puff(px, py, (30 + r() * 34) * sc, 0.95);
      }
      // flat shaded underside
      ctx.fillStyle = 'rgba(150,175,200,0.18)';
      ctx.beginPath(); ctx.ellipse(cx, cy + 26 * sc, n * 15 * sc, 10 * sc, 0, 0, Math.PI * 2); ctx.fill();
    }
    skyTex = new THREE.CanvasTexture(c);
    skyTex.mapping = THREE.EquirectangularReflectionMapping;
    if (THREE.sRGBEncoding) skyTex.encoding = THREE.sRGBEncoding;
    return skyTex;
  }

  // Tileable ripple normal map for animated ocean
  function getOceanNormal() {
    if (oceanNor) return oceanNor;
    const THREE = global.THREE;
    const S = 256;
    const c = canvas(S, S), ctx = c.getContext('2d');
    const img = ctx.createImageData(S, S);
    const h = (x, y) => {
      const u = (x / S) * Math.PI * 2, v = (y / S) * Math.PI * 2;
      return Math.sin(u * 3 + Math.sin(v * 2) * 1.3) * 0.5 + Math.sin(v * 5 + u * 2) * 0.35 + Math.sin(u * 9 - v * 7) * 0.15;
    };
    for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
      const dx = h(x + 1, y) - h(x - 1, y), dy = h(x, y + 1) - h(x, y - 1);
      let nx = -dx * 1.6, ny = -dy * 1.6, nz = 1;
      const l = Math.hypot(nx, ny, nz); nx /= l; ny /= l; nz /= l;
      const i = (y * S + x) * 4;
      img.data[i] = (nx * 0.5 + 0.5) * 255; img.data[i + 1] = (ny * 0.5 + 0.5) * 255; img.data[i + 2] = (nz * 0.5 + 0.5) * 255; img.data[i + 3] = 255;
    }
    ctx.putImageData(img, 0, 0);
    oceanNor = new THREE.CanvasTexture(c);
    oceanNor.wrapS = oceanNor.wrapT = THREE.RepeatWrapping;
    oceanNor.repeat.set(60, 40);
    return oceanNor;
  }

  // Panoramic distant glass city skyline (transparent background) rising across the bay
  function getSkylineTexture() {
    if (skylineTex) return skylineTex;
    const THREE = global.THREE;
    const W = 2048, H = 512;
    const c = canvas(W, H), ctx = c.getContext('2d');
    ctx.clearRect(0, 0, W, H);
    const r = rng(777);
    const tower = (x, w, h, tint, layer) => {
      const top = H - h;
      const g = ctx.createLinearGradient(x, 0, x + w, 0);
      if (layer === 0) { g.addColorStop(0, '#7f9fbf'); g.addColorStop(0.5, '#a9c3da'); g.addColorStop(1, '#6d8dab'); }
      else { g.addColorStop(0, tint); g.addColorStop(0.45, '#d6e8f6'); g.addColorStop(0.55, '#9fc0dc'); g.addColorStop(1, '#4f7396'); }
      ctx.fillStyle = g;
      ctx.fillRect(x, top, w, h);
      // glass window grid
      ctx.fillStyle = layer === 0 ? 'rgba(40,70,100,0.18)' : 'rgba(20,50,85,0.28)';
      for (let yy = top + 6; yy < H - 4; yy += 9) ctx.fillRect(x + 2, yy, w - 4, 2);
      ctx.fillStyle = 'rgba(255,255,255,0.22)';
      for (let xx = x + 4; xx < x + w - 3; xx += 7) ctx.fillRect(xx, top + 3, 1.5, h - 3);
      // sunlit edge highlight
      ctx.fillStyle = 'rgba(255,255,255,0.45)'; ctx.fillRect(x, top, 2, h);
      return top;
    };
    // far hazy layer
    for (let x = -20; x < W; x += 30 + r() * 40) tower(x, 26 + r() * 40, 70 + r() * 150, '', 0);
    // main skyline cluster
    let x = -10;
    while (x < W) {
      const w = 34 + r() * 62;
      const centerBoost = 1 - Math.abs((x / W) - 0.5) * 0.9;
      const h = (120 + r() * 250) * (0.55 + centerBoost * 0.75);
      const tints = ['#8fb4d4', '#7aa3c6', '#a3c4de', '#6b95b8'];
      const top = tower(x, w, h, tints[Math.floor(r() * tints.length)], 1);
      const kind = r();
      if (kind < 0.25) { // stepped crown
        ctx.fillStyle = '#8fb2cf'; ctx.fillRect(x + w * 0.2, top - 26, w * 0.6, 26);
      } else if (kind < 0.45) { // spire
        ctx.fillStyle = '#c9dbea'; ctx.fillRect(x + w * 0.48, top - 60, 3, 60);
      } else if (kind < 0.6) { // slanted roof
        ctx.fillStyle = '#7ea4c4'; ctx.beginPath(); ctx.moveTo(x, top); ctx.lineTo(x + w, top - 30); ctx.lineTo(x + w, top); ctx.closePath(); ctx.fill();
      }
      x += w + 6 + r() * 22;
    }
    // atmospheric haze at the base (sea-level mist)
    const hz = ctx.createLinearGradient(0, H - 90, 0, H);
    hz.addColorStop(0, 'rgba(200,225,240,0)'); hz.addColorStop(1, 'rgba(205,228,242,0.75)');
    ctx.fillStyle = hz; ctx.fillRect(0, H - 90, W, 90);
    skylineTex = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) skylineTex.encoding = THREE.sRGBEncoding;
    return skylineTex;
  }

  function getConcreteTexture() {
    if (concreteTex) return concreteTex;
    const THREE = global.THREE;
    const S = 512;
    const c = canvas(S, S), ctx = c.getContext('2d');
    ctx.fillStyle = '#b9bcc0'; ctx.fillRect(0, 0, S, S);
    const r = rng(99);
    for (let i = 0; i < 9000; i++) {
      const v = 150 + r() * 70;
      ctx.fillStyle = 'rgba(' + v + ',' + v + ',' + (v + 2) + ',' + (0.15 + r() * 0.3) + ')';
      ctx.fillRect(r() * S, r() * S, 1 + r() * 3, 1 + r() * 3);
    }
    // form-work panel seams & weathering streaks
    ctx.strokeStyle = 'rgba(90,94,100,0.55)'; ctx.lineWidth = 3;
    for (let x = 0; x <= S; x += 128) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, S); ctx.stroke(); }
    ctx.strokeStyle = 'rgba(90,94,100,0.35)'; ctx.beginPath(); ctx.moveTo(0, S * 0.5); ctx.lineTo(S, S * 0.5); ctx.stroke();
    for (let i = 0; i < 40; i++) {
      const x = r() * S;
      const g = ctx.createLinearGradient(0, 0, 0, S);
      g.addColorStop(0, 'rgba(70,72,76,0.22)'); g.addColorStop(1, 'rgba(70,72,76,0)');
      ctx.fillStyle = g; ctx.fillRect(x, 0, 2 + r() * 5, S);
    }
    concreteTex = new THREE.CanvasTexture(c);
    concreteTex.wrapS = concreteTex.wrapT = THREE.RepeatWrapping;
    if (THREE.sRGBEncoding) concreteTex.encoding = THREE.sRGBEncoding;
    return concreteTex;
  }

  function getSurfTexture() {
    if (surfTex) return surfTex;
    const THREE = global.THREE;
    const W = 256, H = 256;
    const c = canvas(W, H), ctx = c.getContext('2d');
    const g = ctx.createLinearGradient(0, 0, W, 0);
    g.addColorStop(0.0, 'rgba(255,255,255,0)');
    g.addColorStop(0.35, 'rgba(255,255,255,0.85)');
    g.addColorStop(0.5, 'rgba(255,255,255,0.55)');
    g.addColorStop(0.62, 'rgba(236,214,170,1)');
    g.addColorStop(1.0, 'rgba(222,198,150,1)');
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
    surfTex = new THREE.CanvasTexture(c);
    surfTex.wrapS = THREE.ClampToEdgeWrapping; surfTex.wrapT = THREE.RepeatWrapping;
    if (THREE.sRGBEncoding) surfTex.encoding = THREE.sRGBEncoding;
    return surfTex;
  }

  function isCoastalLevel(level) {
    if (!level) return false;
    if (level.level === 1) return true;
    const pal = level.palette || {};
    if (pal.night) return false;
    return pal.scenery === 'palms';
  }

  // Build the coastal overpass world. Returns an object updated every frame.
  function buildCoastalWorld(engine) {
    const THREE = global.THREE;
    const scene = engine.scene;
    const pal = engine.level.palette;

    // Sky: bright blue cumulus dome (overrides HDRI background, keeps HDRI reflections on cars)
    const dome = new THREE.Mesh(
      new THREE.SphereGeometry(300, 32, 20),
      new THREE.MeshBasicMaterial({ map: getSkyTexture(), side: THREE.BackSide, fog: false, depthWrite: false })
    );
    dome.renderOrder = -10;
    scene.add(dome);
    engine.skyDome.visible = false;
    engine.groundMesh.visible = false;
    scene.background = getSkyTexture();
    engine.coastalDome = dome;
    scene.fog = new THREE.FogExp2(new THREE.Color('#b9ddf2'), 0.00115);
    // HDRI may arrive later and set scene.background; keep dome visible on top.

    // Turquoise ocean on the LEFT side of the overpass
    const oceanNorTex = getOceanNormal();
    const waterCanvas = canvas(512, 512);
    const wctx = waterCanvas.getContext('2d');
    const wg = wctx.createLinearGradient(0, 0, 512, 0);
    wg.addColorStop(0, '#0a6ea8');
    wg.addColorStop(0.45, '#12a7c8');
    wg.addColorStop(0.78, '#1ec8d4');
    wg.addColorStop(1, '#2ad6d2');
    wctx.fillStyle = wg; wctx.fillRect(0, 0, 512, 512);
    const wr = rng(4242);
    for (let i = 0; i < 1400; i++) {
      wctx.strokeStyle = 'rgba(220,255,255,' + (0.05 + wr() * 0.16) + ')';
      wctx.lineWidth = 1;
      const x = wr() * 512, y = wr() * 512;
      wctx.beginPath(); wctx.moveTo(x, y); wctx.lineTo(x + 8 + wr() * 22, y + (wr() - 0.5) * 3); wctx.stroke();
    }
    const waterTex = new THREE.CanvasTexture(waterCanvas);
    waterTex.wrapS = waterTex.wrapT = THREE.RepeatWrapping;
    if (THREE.sRGBEncoding) waterTex.encoding = THREE.sRGBEncoding;
    const oceanMat = new THREE.MeshBasicMaterial({ map: waterTex, color: 0xffffff, fog: true });
    const ocean = new THREE.Mesh(new THREE.PlaneGeometry(900, 1400), oceanMat);
    ocean.rotation.x = -Math.PI / 2;
    ocean.position.set(-462, -1.55, -400);
    scene.add(ocean);

    // Deep-blue horizon band far out
    const deepMat = new THREE.MeshBasicMaterial({ color: 0x0b5f96, fog: true });
    const deep = new THREE.Mesh(new THREE.PlaneGeometry(2400, 900), deepMat);
    deep.rotation.x = -Math.PI / 2;
    deep.position.set(-900, -3.3, -900);
    scene.add(deep);

    // Coastal surf + sandy beach line
    const surf = new THREE.Mesh(new THREE.PlaneGeometry(7, 1400), new THREE.MeshBasicMaterial({ map: getSurfTexture(), transparent: true, opacity: 0.72, depthWrite: false }));
    surf.rotation.x = -Math.PI / 2;
    surf.position.set(-78, -1.72, -400);
    scene.add(surf);

    // Distant panoramic glass skyline across the bay (left-front horizon)
    const skyline = new THREE.Mesh(
      new THREE.PlaneGeometry(520, 150),
      new THREE.MeshBasicMaterial({ map: getSkylineTexture(), transparent: true, fog: false, depthWrite: false })
    );
    skyline.position.set(-170, 40, -330);
    skyline.rotation.y = 0.42;
    scene.add(skyline);
    const skyline2 = new THREE.Mesh(
      new THREE.PlaneGeometry(520, 120),
      new THREE.MeshBasicMaterial({ map: getSkylineTexture(), transparent: true, fog: false, depthWrite: false, opacity: 0.85 })
    );
    skyline2.position.set(-40, 40, -600);
    scene.add(skyline2);

    // Lush sunlit green rocky hillside on the RIGHT
    const hillMat = new THREE.MeshStandardMaterial({ color: 0x6f8f45, roughness: 0.95 });
    const loaderT = new THREE.TextureLoader();
    loaderT.load('textures/terrain_grass_diff.jpg', (t) => { t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(6, 6); if (THREE.sRGBEncoding) t.encoding = THREE.sRGBEncoding; hillMat.map = t; hillMat.needsUpdate = true; });
    if (global.BS_EnvAssets3D) {
      // reuse photographic grass terrain if loaded
    }
    const hills = [];
    for (let i = 0; i < 7; i++) {
      const hr = 16 + (i % 3) * 7;
      const hill = new THREE.Mesh(new THREE.SphereGeometry(hr, 18, 12), hillMat);
      hill.scale.set(1.5, 0.5 + (i % 2) * 0.2, 2.6);
      scene.add(hill);
      hills.push({ mesh: hill, dist: i * 95, off: 58 + (i % 3) * 18 });
    }

    // Concrete parapet walls along both edges (replace steel guardrails)
    const concTex = getConcreteTexture();
    const parapetMat = new THREE.MeshStandardMaterial({ map: concTex, color: 0xd6d8da, roughness: 0.86, metalness: 0.02 });
    engine.railMat.map = concTex;
    engine.railMat.color = new THREE.Color(0xd0d3d6);
    engine.railMat.metalness = 0.02;
    engine.railMat.roughness = 0.88;
    engine.railMat.needsUpdate = true;
    const capGeoL = new THREE.BufferGeometry();
    const capGeoR = new THREE.BufferGeometry();
    const n = (64 + 1) * 2;
    capGeoL.setAttribute('position', new THREE.BufferAttribute(new Float32Array(n * 3), 3));
    capGeoR.setAttribute('position', new THREE.BufferAttribute(new Float32Array(n * 3), 3));
    capGeoL.setIndex(engine.roadGeo.index);
    capGeoR.setIndex(engine.roadGeo.index);
    const capL = new THREE.Mesh(capGeoL, parapetMat);
    const capR = new THREE.Mesh(capGeoR, parapetMat);
    capL.frustumCulled = capR.frustumCulled = false;
    capL.castShadow = capR.castShadow = true;
    capL.receiveShadow = capR.receiveShadow = true;
    scene.add(capL, capR);
    engine.leftRail.castShadow = engine.rightRail.castShadow = true;
    engine.leftRail.receiveShadow = engine.rightRail.receiveShadow = true;

    return { dome, ocean, oceanNorTex, surf, skyline, skyline2, hills, capGeoL, capGeoR, t: 0 };
  }

  function updateCoastalWorld(engine, cw, dt) {
    if (!cw) return;
    const p = engine.player;
    cw.t += dt;
    // animated scrolling ripple normals + surf
    cw.oceanNorTex.offset.x = (cw.t * 0.012) % 1;
    cw.oceanNorTex.offset.y = ((p.dist * 0.002) + cw.t * 0.006) % 1;
    if (engine.coastalDome) engine.coastalDome.position.z = 0;

    // Raise & thicken parapets: reuse rail vertices, extend upward and add top caps
    const baseCurve = engine.curveX(p.dist);
    const baseElev = engine.elevY(p.dist);
    const baseDist = p.dist - 16;
    const lp = engine.leftRailGeo.attributes.position;
    const rp = engine.rightRailGeo.attributes.position;
    const cl = cw.capGeoL.attributes.position;
    const cr = cw.capGeoR.attributes.position;
    for (let i = 0; i <= 64; i++) {
      const d = baseDist + i * 3.8;
      const cx = engine.curveX(d) - baseCurve;
      const cy = engine.elevY(d) - baseElev;
      const cz = -(d - p.dist);
      const a = i * 2;
      lp.setXYZ(a, cx - 8.75, cy - 0.1, cz);
      lp.setXYZ(a + 1, cx - 8.75, cy + 1.25, cz);
      rp.setXYZ(a, cx + 8.75, cy + 1.25, cz);
      rp.setXYZ(a + 1, cx + 8.75, cy - 0.1, cz);
      cl.setXYZ(a, cx - 9.05, cy + 1.27, cz);
      cl.setXYZ(a + 1, cx - 8.45, cy + 1.27, cz);
      cr.setXYZ(a, cx + 8.45, cy + 1.27, cz);
      cr.setXYZ(a + 1, cx + 9.05, cy + 1.27, cz);
    }
    lp.needsUpdate = rp.needsUpdate = cl.needsUpdate = cr.needsUpdate = true;
    engine.leftRailGeo.computeVertexNormals();
    engine.rightRailGeo.computeVertexNormals();

    for (const h of cw.hills) {
      while (h.dist < p.dist - 120) h.dist += 7 * 95;
      const rel = h.dist - p.dist;
      h.mesh.position.set((engine.curveX(h.dist) - baseCurve) + h.off, engine.elevY(h.dist) - baseElev - 4, -rel);
    }
    // keep skyline anchored to horizon ahead
    cw.skyline.position.x = -250 + (engine.curveX(p.dist + 400) - baseCurve) * 0.3;
    cw.skyline2.position.x = -40 + (engine.curveX(p.dist + 400) - baseCurve) * 0.3;
  }

  global.BS_Coastal3D = { isCoastalLevel, buildCoastalWorld, updateCoastalWorld, getSkyTexture };
})(window);
