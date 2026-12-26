// Blackswan Car Racing v5.0 - Photorealistic 3D Trees, PBR Architectural Buildings & Real PBR Terrain
(function (global) {
  'use strict';

  const texCache = {};

  function loadImageTex(url, isColor, repeatX, repeatY) {
    const THREE = global.THREE;
    const key = url + '|' + (isColor ? 'c' : 'd') + '|' + repeatX + 'x' + repeatY;
    if (texCache[key]) return texCache[key];
    const loader = new THREE.TextureLoader();
    const tex = loader.load(url);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(repeatX || 1, repeatY || 1);
    if (isColor && THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
    texCache[key] = tex;
    return tex;
  }

  // Real Poly Haven 1K Photographic PBR Roadside Terrain
  function applyPBRTerrain(groundMat, palette) {
    if (!global.THREE || !groundMat) return;
    const THREE = global.THREE;
    const isSandy = palette && (palette.scenery === 'desert' || palette.scenery === 'palms' || (palette.ground && palette.ground.toLowerCase().includes('a')));
    const prefix = isSandy ? 'textures/terrain_sand' : 'textures/terrain_grass';

    groundMat.map = loadImageTex(prefix + '_diff.jpg', true, 26, 26);
    groundMat.normalMap = loadImageTex(prefix + '_nor.jpg', false, 26, 26);
    groundMat.normalScale = new THREE.Vector2(1.1, 1.1);
    groundMat.roughnessMap = loadImageTex(prefix + '_rough.jpg', false, 26, 26);
    groundMat.roughness = 0.94;
    groundMat.metalness = 0.02;
    groundMat.envMapIntensity = 0.24;
    if (palette && palette.scenery === 'snow_pines') {
      groundMat.color = new THREE.Color(0xdbeafe);
    } else if (palette && palette.night) {
      groundMat.color = new THREE.Color(0x526075);
    } else {
      groundMat.color = new THREE.Color(0xbfc8b8);
    }
    groundMat.needsUpdate = true;
  }

  // High-Res 512x512 Alpha-Cutout Photorealistic Organic Foliage Cluster Textures (NO Cones!)
  function getFoliageTexture(kind) {
    const key = 'foliage_' + kind;
    if (texCache[key]) return texCache[key];
    const THREE = global.THREE;
    const size = 512;
    const c = document.createElement('canvas');
    c.width = size; c.height = size;
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, size, size);

    // Deterministic pseudo-random for crisp reproducible foliage
    let seed = kind === 'palm' ? 1337 : (kind === 'snow' ? 4242 : 7711);
    const rand = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; };

    if (kind === 'palm') {
      // Realistic arching palm frond with central rib & dozens of individual leaflets
      ctx.strokeStyle = '#3b5e28';
      ctx.lineWidth = 10;
      ctx.beginPath();
      ctx.moveTo(size * 0.5, size * 0.94);
      ctx.quadraticCurveTo(size * 0.5, size * 0.45, size * 0.5, size * 0.06);
      ctx.stroke();

      for (let i = 0; i < 38; i++) {
        const t = i / 37;
        const y = size * (0.88 - t * 0.78);
        const len = size * (0.14 + Math.sin(t * Math.PI) * 0.34);
        [-1, 1].forEach(side => {
          const ang = side * (0.45 + t * 0.35 + (rand() - 0.5) * 0.12);
          ctx.save();
          ctx.translate(size * 0.5, y);
          ctx.rotate(ang);
          const grad = ctx.createLinearGradient(0, 0, side * len, 0);
          grad.addColorStop(0, '#1e421a');
          grad.addColorStop(0.55, '#346b27');
          grad.addColorStop(1, '#5d943c');
          ctx.fillStyle = grad;
          ctx.beginPath();
          ctx.moveTo(0, -5);
          ctx.quadraticCurveTo(side * len * 0.55, -13, side * len, 0);
          ctx.quadraticCurveTo(side * len * 0.55, 11, 0, 5);
          ctx.closePath();
          ctx.fill();
          ctx.restore();
        });
      }
    } else {
      // Lush deciduous / pine organic multi-layered leaf cluster with sunlit outer leaves & deep inner shadows
      const cx = size * 0.5, cy = size * 0.5;
      // Woody twigs underneath
      ctx.strokeStyle = '#3b2818';
      ctx.lineWidth = 7;
      for (let b = 0; b < 7; b++) {
        const a = (b / 7) * Math.PI * 2 + rand() * 0.4;
        ctx.beginPath();
        ctx.moveTo(cx, cy);
        ctx.lineTo(cx + Math.cos(a) * 160, cy + Math.sin(a) * 160);
        ctx.stroke();
      }
      // 260 layered individual organic leaves
      const darkCols = kind === 'snow' ? ['#29403c', '#36524e', '#45635e'] : ['#143018', '#1b3d1e', '#214a22'];
      const midCols  = kind === 'snow' ? ['#51706b', '#6d8a86', '#8ca6a4'] : ['#2b5e29', '#35702f', '#3d7d34'];
      const hiCols   = kind === 'snow' ? ['#cbd5e1', '#e2e8f0', '#f1f5f9'] : ['#4e8f3c', '#63a649', '#78b856'];

      for (let i = 0; i < 260; i++) {
        const r = Math.pow(rand(), 0.62) * 208;
        const a = rand() * Math.PI * 2;
        const lx = cx + Math.cos(a) * r;
        const ly = cy + Math.sin(a) * r;
        const layer = i / 260;
        const palette = layer < 0.38 ? darkCols : (layer < 0.78 ? midCols : hiCols);
        ctx.save();
        ctx.translate(lx, ly);
        ctx.rotate(a + (rand() - 0.5) * 1.4);
        const lw = 18 + rand() * 24;
        const lh = 9 + rand() * 14;
        ctx.fillStyle = palette[Math.floor(rand() * palette.length)];
        ctx.beginPath();
        ctx.ellipse(0, 0, lw, lh, 0, 0, Math.PI * 2);
        ctx.fill();
        // Subtle sunlit leaf vein highlight
        if (layer > 0.55) {
          ctx.strokeStyle = 'rgba(220,255,190,0.22)';
          ctx.lineWidth = 1.5;
          ctx.beginPath();
          ctx.moveTo(-lw * 0.7, 0);
          ctx.lineTo(lw * 0.7, 0);
          ctx.stroke();
        }
        ctx.restore();
      }
    }

    const tex = new THREE.CanvasTexture(c);
    if (THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
    texCache[key] = tex;
    return tex;
  }

  let sharedBarkMat = null;
  function getBarkMaterial() {
    if (sharedBarkMat) return sharedBarkMat;
    const THREE = global.THREE;
    sharedBarkMat = new THREE.MeshStandardMaterial({
      map: loadImageTex('textures/bark_diff.jpg', true, 1, 3),
      normalMap: loadImageTex('textures/bark_nor.jpg', false, 1, 3),
      normalScale: new THREE.Vector2(1.2, 1.2),
      roughness: 0.92,
      metalness: 0.02,
      envMapIntensity: 0.25
    });
    return sharedBarkMat;
  }

  const foliageMats = {};
  function getFoliageMaterial(kind) {
    if (foliageMats[kind]) return foliageMats[kind];
    const THREE = global.THREE;
    foliageMats[kind] = new THREE.MeshStandardMaterial({
      map: getFoliageTexture(kind),
      alphaTest: 0.42,
      side: THREE.DoubleSide,
      roughness: 0.82,
      metalness: 0.02,
      envMapIntensity: 0.35
    });
    return foliageMats[kind];
  }

  // Create Realistic Multi-Branch 3D Tree with Photographic Bark + Alpha-Cutout Layered Canopy & Shadows!
  function createRealisticTree(kind, variantSeed) {
    const THREE = global.THREE;
    const g = new THREE.Group();
    const barkMat = getBarkMaterial();
    const fKind = kind === 'palms' ? 'palm' : (kind === 'snow_pines' ? 'snow' : 'lush');
    const leafMat = getFoliageMaterial(fKind);
    const s = 0.88 + ((variantSeed % 5) * 0.09);

    if (fKind === 'palm') {
      // Gently curved segmented realistic palm trunk
      let curY = 0, curX = 0;
      const segs = 5;
      for (let i = 0; i < segs; i++) {
        const segH = 1.65 * s;
        const rBot = (0.36 - i * 0.04) * s;
        const rTop = (0.32 - i * 0.04) * s;
        const seg = new THREE.Mesh(new THREE.CylinderGeometry(rTop, rBot, segH, 8), barkMat);
        seg.position.set(curX, curY + segH * 0.5, 0);
        seg.rotation.z = -0.05 * (i + 1);
        seg.castShadow = true;
        seg.receiveShadow = true;
        g.add(seg);
        curY += segH * 0.96;
        curX += 0.12 * (i + 1) * s;
      }
      // 9 arching photorealistic palm fronds radiating from crown
      const frondGeo = new THREE.PlaneGeometry(2.8 * s, 5.2 * s, 1, 3);
      const pos = frondGeo.attributes.position;
      for (let i = 0; i < pos.count; i++) {
        const py = pos.getY(i);
        const droop = Math.pow(Math.max(0, (py + 2.6 * s) / (5.2 * s)), 2) * 1.6 * s;
        pos.setZ(i, -droop);
      }
      frondGeo.computeVertexNormals();
      for (let f = 0; f < 9; f++) {
        const holder = new THREE.Group();
        holder.position.set(curX, curY, 0);
        holder.rotation.y = (f / 9) * Math.PI * 2 + (variantSeed * 0.5);
        const fr = new THREE.Mesh(frondGeo, leafMat);
        fr.rotation.x = -Math.PI * 0.34 - (f % 2) * 0.14;
        fr.position.set(0, 0.4 * s, 2.3 * s);
        fr.castShadow = true;
        fr.receiveShadow = true;
        holder.add(fr);
        g.add(holder);
      }
    } else {
      // Multi-branch curved hardwood / alpine tree with real bark & lush 3D alpha-cutout canopy
      const trunkH = 4.4 * s;
      const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.24 * s, 0.44 * s, trunkH, 9), barkMat);
      trunk.position.y = trunkH * 0.5 - 0.4;
      trunk.rotation.z = ((variantSeed % 3) - 1) * 0.04;
      trunk.castShadow = true;
      trunk.receiveShadow = true;
      g.add(trunk);

      // 5 spreading 3D branches
      const branchTips = [[0, trunkH + 2.2 * s, 0]];
      for (let b = 0; b < 5; b++) {
        const ang = (b / 5) * Math.PI * 2 + variantSeed * 0.7;
        const bLen = (2.1 + (b % 2) * 0.7) * s;
        const br = new THREE.Mesh(new THREE.CylinderGeometry(0.08 * s, 0.17 * s, bLen, 7), barkMat);
        const startY = (2.8 + (b % 3) * 0.6) * s;
        br.position.set(Math.cos(ang) * bLen * 0.38, startY + bLen * 0.34, Math.sin(ang) * bLen * 0.38);
        br.rotation.z = -Math.cos(ang) * 0.68;
        br.rotation.x = Math.sin(ang) * 0.68;
        br.castShadow = true;
        g.add(br);
        branchTips.push([Math.cos(ang) * bLen * 0.85, startY + bLen * 0.78, Math.sin(ang) * bLen * 0.85]);
      }

      // Lush intersecting cross-card foliage clusters at every branch tip + upper crown
      const cardGeo = new THREE.PlaneGeometry(3.5 * s, 3.5 * s);
      branchTips.forEach(([tx, ty, tz], idx) => {
        const cScale = idx === 0 ? 1.25 : (0.85 + (idx % 3) * 0.14);
        for (let k = 0; k < 3; k++) {
          const card = new THREE.Mesh(cardGeo, leafMat);
          card.position.set(tx, ty + (k === 2 ? 0.35 * s : 0), tz);
          card.scale.setScalar(cScale);
          if (k === 0) card.rotation.y = idx * 0.9;
          else if (k === 1) card.rotation.y = idx * 0.9 + Math.PI * 0.5;
          else { card.rotation.x = -Math.PI * 0.35; card.rotation.y = idx * 1.3; }
          card.castShadow = true;
          card.receiveShadow = true;
          g.add(card);
        }
      });
    }

    return g;
  }

  // High-Res 512x1024 Architectural PBR Building Facade Generator (Albedo + Roughness + Bump + Emissive!)
  const bldgMatCache = {};
  function getBuildingMaterial(styleIdx, isNight) {
    const key = 'bldg_' + (styleIdx % 3) + '_' + (isNight ? 'n' : 'd');
    if (bldgMatCache[key]) return bldgMatCache[key];
    const THREE = global.THREE;
    const W = 512, H = 1024;

    const cDiff = document.createElement('canvas'); cDiff.width = W; cDiff.height = H;
    const ctxD = cDiff.getContext('2d');
    const cRough = document.createElement('canvas'); cRough.width = W; cRough.height = H;
    const ctxR = cRough.getContext('2d');
    const cEmiss = document.createElement('canvas'); cEmiss.width = W; cEmiss.height = H;
    const ctxE = cEmiss.getContext('2d');

    const style = styleIdx % 3;
    // Base wall color & matte roughness
    const wallHex = style === 0 ? '#1b2432' : (style === 1 ? '#3b4252' : '#4a433d');
    ctxD.fillStyle = wallHex; ctxD.fillRect(0, 0, W, H);
    ctxR.fillStyle = '#c8c8c8'; ctxR.fillRect(0, 0, W, H); // matte concrete/stone mullions
    ctxE.fillStyle = '#000000'; ctxE.fillRect(0, 0, W, H);

    // Architectural horizontal floor spandrels
    const floors = 16;
    const cols = style === 0 ? 8 : 6;
    const floorH = H / floors;
    const colW = W / cols;

    let seed = (styleIdx + 1) * 919;
    const rand = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; };

    for (let r = 0; r < floors; r++) {
      const y = r * floorH;
      // Floor slab ledge shadow
      ctxD.fillStyle = 'rgba(0,0,0,0.32)';
      ctxD.fillRect(0, y, W, 6);

      for (let col = 0; col < cols; col++) {
        const x = col * colW;
        const padX = style === 0 ? 4 : 8;
        const padY = style === 0 ? 8 : 11;
        const ww = colW - padX * 2;
        const wh = floorH - padY * 2;

        // Window glass albedo (sky reflection tint vs lit warm interior)
        const litChance = isNight ? 0.58 : 0.22;
        const isLit = rand() < litChance || (r === floors - 1); // ground lobby always lit!
        const g = ctxD.createLinearGradient(x + padX, y + padY, x + padX, y + padY + wh);
        if (isLit) {
          g.addColorStop(0, '#f5d08a');
          g.addColorStop(1, '#b88642');
        } else {
          g.addColorStop(0, style === 0 ? '#2b4560' : '#263445');
          g.addColorStop(1, '#0f1722');
        }
        ctxD.fillStyle = g;
        ctxD.fillRect(x + padX, y + padY, ww, wh);

        // Glass panes are mirror-smooth (low roughness = dark in roughnessMap -> crisp HDRI sky reflections!)
        ctxR.fillStyle = '#181818';
        ctxR.fillRect(x + padX, y + padY, ww, wh);

        // Warm interior glow in emissiveMap (triggers subtle UnrealBloom at dusk/night!)
        if (isLit) {
          ctxE.fillStyle = (r === floors - 1) ? '#fde68a' : (rand() > 0.35 ? '#f5b963' : '#93c5fd');
          ctxE.fillRect(x + padX + 2, y + padY + 2, ww - 4, wh - 4);
        }
      }
    }

    const diffTex = new THREE.CanvasTexture(cDiff);
    if (THREE.sRGBEncoding) diffTex.encoding = THREE.sRGBEncoding;
    const roughTex = new THREE.CanvasTexture(cRough);
    const emissTex = new THREE.CanvasTexture(cEmiss);
    if (THREE.sRGBEncoding) emissTex.encoding = THREE.sRGBEncoding;

    const mat = new THREE.MeshStandardMaterial({
      map: diffTex,
      roughnessMap: roughTex,
      bumpMap: roughTex,
      bumpScale: 0.08,
      emissive: new THREE.Color(0xffffff),
      emissiveMap: emissTex,
      emissiveIntensity: isNight ? 1.35 : 0.42,
      roughness: 0.85,
      metalness: style === 0 ? 0.55 : 0.28,
      envMapIntensity: style === 0 ? 1.35 : 0.75
    });
    bldgMatCache[key] = mat;
    return mat;
  }

  let roofMat = null;
  let beaconMat = null;
  function createRealisticBuilding(styleIdx, isNight, seed) {
    const THREE = global.THREE;
    const g = new THREE.Group();
    if (!roofMat) roofMat = new THREE.MeshStandardMaterial({ color: 0x262c36, roughness: 0.82, metalness: 0.35 });
    if (!beaconMat) beaconMat = new THREE.MeshStandardMaterial({ color: 0xff2a3b, emissive: 0xff1e27, emissiveIntensity: 3.0 });

    const mat = getBuildingMaterial(styleIdx, isNight);
    const bw = 8.5 + (seed % 4) * 2.4;
    const bh = 18 + (seed % 6) * 5.8;
    const bd = 8.5 + (seed % 3) * 2.4;

    // Main architectural tower
    const main = new THREE.Mesh(new THREE.BoxGeometry(bw, bh, bd), mat);
    main.position.y = bh * 0.5 - 1.4;
    main.castShadow = true;
    main.receiveShadow = true;
    g.add(main);

    // Stepped upper penthouse setback
    const topH = 4.2 + (seed % 3) * 2.2;
    const top = new THREE.Mesh(new THREE.BoxGeometry(bw * 0.68, topH, bd * 0.68), mat);
    top.position.y = bh - 1.4 + topH * 0.5;
    top.castShadow = true;
    top.receiveShadow = true;
    g.add(top);

    // Rooftop parapet trim + HVAC mechanical unit
    const parapet = new THREE.Mesh(new THREE.BoxGeometry(bw + 0.4, 0.55, bd + 0.4), roofMat);
    parapet.position.y = bh - 1.2;
    g.add(parapet);

    const hvac = new THREE.Mesh(new THREE.BoxGeometry(bw * 0.3, 1.4, bd * 0.28), roofMat);
    hvac.position.set(bw * 0.14, bh - 1.4 + topH + 0.7, -bd * 0.12);
    g.add(hvac);

    // Tall spire antenna + blooming red aviation warning light on tall skyscrapers
    if (bh > 26) {
      const spire = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.16, 7.5, 6), roofMat);
      spire.position.set(0, bh - 1.4 + topH + 3.75, 0);
      g.add(spire);
      const beacon = new THREE.Mesh(new THREE.SphereGeometry(0.24, 8, 8), beaconMat);
      beacon.position.set(0, bh - 1.4 + topH + 7.6, 0);
      g.add(beacon);
    }

    // Ground-floor modern entrance canopy overhang
    const canopy = new THREE.Mesh(new THREE.BoxGeometry(bw * 0.75, 0.38, 2.2), roofMat);
    canopy.position.set(0, 3.2, bd * 0.5 + 0.9);
    g.add(canopy);

    return g;
  }

  function createRealisticStreetlight(side, isNight) {
    const THREE = global.THREE;
    const g = new THREE.Group();
    const poleMat = new THREE.MeshStandardMaterial({ color: 0x475569, metalness: 0.82, roughness: 0.26 });
    const lampMat = new THREE.MeshStandardMaterial({
      color: 0xfff7ed,
      emissive: isNight ? 0xfde68a : 0xe2e8f0,
      emissiveIntensity: isNight ? 2.8 : 0.65
    });
    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.15, 8.2, 8), poleMat);
    pole.position.y = 4.1;
    pole.castShadow = true;
    const arm = new THREE.Mesh(new THREE.BoxGeometry(2.6, 0.11, 0.11), poleMat);
    arm.position.set(-side * 1.25, 8.05, 0);
    arm.castShadow = true;
    const hood = new THREE.Mesh(new THREE.BoxGeometry(0.82, 0.14, 0.42), poleMat);
    hood.position.set(-side * 2.35, 8.0, 0);
    const bulb = new THREE.Mesh(new THREE.BoxGeometry(0.68, 0.10, 0.32), lampMat);
    bulb.position.set(-side * 2.35, 7.90, 0);
    g.add(pole, arm, hood, bulb);
    return g;
  }

  global.BS_EnvAssets3D = {
    applyPBRTerrain,
    createRealisticTree,
    createRealisticBuilding,
    createRealisticStreetlight
  };
})(window);
