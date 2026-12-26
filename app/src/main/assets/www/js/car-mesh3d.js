// Blackswan Car Racing v3.0 - Exotic Diablo V12 Sculpted 3D Supercars, PBR Clearcoat, HDR EnvMap & Fire VFX
(function (global) {
  'use strict';

  let shadowTex = null;

  function getShadowTexture() {
    if (shadowTex) return shadowTex;
    const c = document.createElement('canvas');
    c.width = 128; c.height = 128;
    const ctx = c.getContext('2d');
    const g = ctx.createRadialGradient(64, 64, 14, 64, 64, 62);
    g.addColorStop(0, 'rgba(0,0,0,0.85)');
    g.addColorStop(0.65, 'rgba(0,0,0,0.48)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, 128, 128);
    shadowTex = new global.THREE.CanvasTexture(c);
    return shadowTex;
  }

  // Generates a realistic equirectangular HDR-style environment reflection map via PMREMGenerator
  function createHDREnvMap(renderer, topHex, horHex, groundHex) {
    const THREE = global.THREE;
    if (!renderer || !THREE.PMREMGenerator) return null;
    try {
      const c = document.createElement('canvas');
      c.width = 512; c.height = 256;
      const ctx = c.getContext('2d');
      const g = ctx.createLinearGradient(0, 0, 0, 256);
      g.addColorStop(0, topHex || '#1e3557');
      g.addColorStop(0.46, horHex || '#e08b55');
      g.addColorStop(0.52, '#ffffff'); // bright horizon specular band for glossy car reflections
      g.addColorStop(0.58, groundHex || '#181c24');
      g.addColorStop(1, '#090b10');
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, 512, 256);

      // Studio / Sun bright reflection highlights
      ctx.fillStyle = 'rgba(255,250,235,0.92)';
      ctx.fillRect(70, 38, 120, 22);
      ctx.fillRect(310, 44, 110, 18);

      const equirect = new THREE.CanvasTexture(c);
      equirect.mapping = THREE.EquirectangularReflectionMapping;
      const pmrem = new THREE.PMREMGenerator(renderer);
      pmrem.compileEquirectangularShader();
      const envRT = pmrem.fromEquirectangular(equirect);
      equirect.dispose();
      pmrem.dispose();
      return envRT.texture;
    } catch (_) {
      return null;
    }
  }

  function createWheel(radius, width) {
    const THREE = global.THREE;
    const g = new THREE.Group();
    const tireMat = new THREE.MeshStandardMaterial({ color: 0x14161b, roughness: 0.85, metalness: 0.12 });
    const rimMat = new THREE.MeshStandardMaterial({ color: 0xdbe2ea, roughness: 0.18, metalness: 0.94 });
    const spokeMat = new THREE.MeshStandardMaterial({ color: 0x262c36, roughness: 0.3, metalness: 0.82 });
    const caliperMat = new THREE.MeshStandardMaterial({ color: 0xdc2626, roughness: 0.35, metalness: 0.65 }); // Red Brembo caliper

    const tire = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius, width, 20), tireMat);
    tire.rotation.z = Math.PI / 2;
    g.add(tire);

    const rim = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.68, radius * 0.68, width + 0.02, 16), rimMat);
    rim.rotation.z = Math.PI / 2;
    g.add(rim);

    // 5-Spoke star alloy pattern
    const spokeGeo = new THREE.BoxGeometry(width + 0.035, radius * 1.24, 0.055);
    for (let i = 0; i < 5; i++) {
      const sp = new THREE.Mesh(spokeGeo, spokeMat);
      sp.rotation.x = (i * Math.PI) / 5;
      g.add(sp);
    }

    // Visible Red Brake Caliper
    const caliper = new THREE.Mesh(new THREE.BoxGeometry(width * 0.7, radius * 0.42, radius * 0.28), caliperMat);
    caliper.position.set(0, 0.04, -radius * 0.36);
    g.add(caliper);

    return g;
  }

  function createSculptedWedgeBody(wid, len, style, paintMat) {
    const THREE = global.THREE;
    // Build a smooth beveled side-profile extruded across car width for true Lamborghini Diablo / Exotic wedge silhouette!
    const shape = new THREE.Shape();
    const hl = len * 0.5;
    if (style === 'diablo' || style === 'super' || style === 'hyper' || style === 'f1') {
      // Iconic low-slung Diablo V12 wedge profile (X = along length, Y = height)
      shape.moveTo(-hl, 0.16);              // front splitter tip
      shape.lineTo(-hl + 0.35, 0.46);       // razor-sharp front nose
      shape.lineTo(-hl * 0.36, 0.74);       // low sloped hood
      shape.lineTo(-hl * 0.04, 1.12);       // steep panoramic windshield apex
      shape.lineTo(hl * 0.36, 1.08);        // flat low exotic roofline
      shape.lineTo(hl * 0.88, 0.78);        // fastback louvred V12 engine deck
      shape.lineTo(hl, 0.68);               // rear tail edge
      shape.lineTo(hl, 0.18);               // rear diffuser base
      shape.closePath();
    } else if (style === 'muscle') {
      shape.moveTo(-hl, 0.20);
      shape.lineTo(-hl + 0.15, 0.68);
      shape.lineTo(-hl * 0.22, 0.78);
      shape.lineTo(-hl * 0.02, 1.24);
      shape.lineTo(hl * 0.46, 1.22);
      shape.lineTo(hl * 0.82, 0.82);
      shape.lineTo(hl, 0.74);
      shape.lineTo(hl, 0.20);
      shape.closePath();
    } else {
      // Widebody GT-R Coupe profile
      shape.moveTo(-hl, 0.18);
      shape.lineTo(-hl + 0.22, 0.58);
      shape.lineTo(-hl * 0.28, 0.76);
      shape.lineTo(-hl * 0.02, 1.20);
      shape.lineTo(hl * 0.42, 1.18);
      shape.lineTo(hl * 0.86, 0.80);
      shape.lineTo(hl, 0.70);
      shape.lineTo(hl, 0.18);
      shape.closePath();
    }

    const extrudeSettings = {
      depth: wid * 0.84,
      bevelEnabled: true,
      bevelThickness: 0.16,
      bevelSize: 0.09,
      bevelSegments: 3
    };
    const geo = new THREE.ExtrudeGeometry(shape, extrudeSettings);
    // Center along Z (which becomes X after rotating -90° around Y so nose points -Z)
    geo.translate(0, 0, -wid * 0.42);
    geo.rotateY(-Math.PI / 2);
    geo.computeVertexNormals();
    return new THREE.Mesh(geo, paintMat);
  }

  function createCarMesh(opts) {
    const THREE = global.THREE;
    const style = (opts && opts.style) || 'diablo';
    const colorHex = (opts && opts.color) || '#d97706';
    const upgLv = (opts && opts.upgradeLevel) || 0;
    const isPlayer = !!(opts && opts.isPlayer);

    const root = new THREE.Group();

    let len = 4.78, wid = 2.18, wheelR = 0.39;
    if (style === 'muscle') { len = 4.88; wid = 2.14; wheelR = 0.41; }
    else if (style === 'coupe') { len = 4.65; wid = 2.10; wheelR = 0.39; }
    else if (style === 'f1') { len = 4.98; wid = 2.24; wheelR = 0.41; }

    // Realistic PBR Clearcoat Automotive Paint
    const paintMat = THREE.MeshPhysicalMaterial
      ? new THREE.MeshPhysicalMaterial({
          color: new THREE.Color(colorHex),
          metalness: 0.86,
          roughness: 0.17,
          clearcoat: 1.0,
          clearcoatRoughness: 0.06
        })
      : new THREE.MeshStandardMaterial({ color: new THREE.Color(colorHex), metalness: 0.84, roughness: 0.18 });

    const carbonMat = new THREE.MeshStandardMaterial({ color: 0x13161c, metalness: 0.55, roughness: 0.42 });
    const glassMat = new THREE.MeshPhysicalMaterial
      ? new THREE.MeshPhysicalMaterial({ color: 0x070c16, metalness: 0.94, roughness: 0.06, clearcoat: 1.0 })
      : new THREE.MeshStandardMaterial({ color: 0x070c16, metalness: 0.94, roughness: 0.06 });
    const chromeMat = new THREE.MeshStandardMaterial({ color: 0xe2e8f0, metalness: 0.96, roughness: 0.12 });
    const headMat = new THREE.MeshBasicMaterial({ color: 0xfff8e7 });
    const tailMat = new THREE.MeshBasicMaterial({ color: 0xff1e27 });

    // Ground Contact Shadow
    const shadow = new THREE.Mesh(
      new THREE.PlaneGeometry(wid * 1.44, len * 1.24),
      new THREE.MeshBasicMaterial({ map: getShadowTexture(), transparent: true, depthWrite: false })
    );
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 0.02;
    root.add(shadow);

    const chassisGroup = new THREE.Group();
    root.add(chassisGroup);

    // Sculpted Exotic Wedge Body (Beveled ExtrudeGeometry)
    const bodyMesh = createSculptedWedgeBody(wid, len, style, paintMat);
    bodyMesh.position.y = 0.18;
    chassisGroup.add(bodyMesh);

    // Widebody Fender Flares & Side Air Intakes (Signature Diablo / Supercar Look)
    [-1, 1].forEach(side => {
      // Aggressive side air intake duct
      const intake = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.34, 1.05), carbonMat);
      intake.position.set(side * (wid * 0.49), 0.62, 0.42);
      chassisGroup.add(intake);

      // Carbon side skirt
      const skirt = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.12, len * 0.62), carbonMat);
      skirt.position.set(side * (wid * 0.50), 0.28, 0.0);
      chassisGroup.add(skirt);

      // Aerodynamic mirror
      const mir = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.10, 0.18), paintMat);
      mir.position.set(side * (wid * 0.50), 0.96, -0.58);
      chassisGroup.add(mir);
    });

    // Panoramic Sloped Tinted Windshield & Side Glass
    const windshield = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.72, 0.08, 1.22), glassMat);
    windshield.position.set(0, 1.08, -0.46);
    windshield.rotation.x = 0.36;
    chassisGroup.add(windshield);

    const sideGlass = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.80, 0.32, 1.55), glassMat);
    sideGlass.position.set(0, 1.06, 0.25);
    chassisGroup.add(sideGlass);

    // Louvred Rear V12 Engine Deck + Visible Metallic V12 Intake Manifolds under glass
    const deckGlass = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.56, 0.06, 1.15), glassMat);
    deckGlass.position.set(0, 1.06, 1.28);
    deckGlass.rotation.x = -0.22;
    chassisGroup.add(deckGlass);

    const v12Mat = new THREE.MeshStandardMaterial({ color: 0xb91c1c, metalness: 0.85, roughness: 0.22 });
    [-0.22, 0.22].forEach(vx => {
      const bank = new THREE.Mesh(new THREE.BoxGeometry(0.20, 0.14, 0.88), v12Mat);
      bank.position.set(vx, 0.95, 1.24);
      chassisGroup.add(bank);
    });

    // Front Carbon Splitter & Aggressive Rear Diffuser Fins
    const splitter = new THREE.Mesh(new THREE.BoxGeometry(wid * 1.05, 0.08, 0.46), carbonMat);
    splitter.position.set(0, 0.26, -len * 0.48);
    chassisGroup.add(splitter);

    const diffuser = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.98, 0.22, 0.32), carbonMat);
    diffuser.position.set(0, 0.32, len * 0.49);
    chassisGroup.add(diffuser);

    // Wide GT Rear Wing / Spoiler (scales with upgrades)
    const wingScale = 1 + Math.min(0.20, upgLv * 0.012);
    const wingY = 1.22 + Math.min(0.16, upgLv * 0.008);
    const wingBlade = new THREE.Mesh(new THREE.BoxGeometry(wid * 1.02 * wingScale, 0.06, 0.38), carbonMat);
    wingBlade.position.set(0, wingY, len * 0.44);
    wingBlade.rotation.x = 0.09;
    chassisGroup.add(wingBlade);
    [-1, 1].forEach(side => {
      const strut = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.38, 0.20), carbonMat);
      strut.position.set(side * wid * 0.34, wingY - 0.18, len * 0.44);
      chassisGroup.add(strut);
      const endPlate = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.28, 0.44), paintMat);
      endPlate.position.set(side * wid * 0.51 * wingScale, wingY, len * 0.44);
      chassisGroup.add(endPlate);
    });

    // Recessed Exotic LED Headlights & Full-Width Crimson Taillight Bar
    [-1, 1].forEach(side => {
      const hl = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.12, 0.12), headMat);
      hl.position.set(side * (wid * 0.32), 0.62, -len * 0.475);
      chassisGroup.add(hl);
    });
    const tailBar = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.84, 0.12, 0.08), tailMat);
    tailBar.position.set(0, 0.78, len * 0.502);
    chassisGroup.add(tailBar);

    // Quad Chrome Exhaust Tips + Animated 3D Nitro Afterburner Cones
    const flames = [];
    const flameOuterMat = new THREE.MeshBasicMaterial({ color: 0xf59e0b, transparent: true, opacity: 0.92 });
    const flameCoreMat = new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.96 });
    [-0.46, -0.26, 0.26, 0.46].forEach(ex => {
      const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.065, 0.065, 0.28, 10), chromeMat);
      pipe.rotation.x = Math.PI / 2;
      pipe.position.set(ex, 0.34, len * 0.52);
      chassisGroup.add(pipe);
    });
    [-0.36, 0.36].forEach(ex => {
      const fg = new THREE.Group();
      const outer = new THREE.Mesh(new THREE.ConeGeometry(0.18, 1.65, 8), flameOuterMat);
      outer.rotation.x = Math.PI / 2; outer.position.z = 0.82;
      const core = new THREE.Mesh(new THREE.ConeGeometry(0.10, 1.05, 8), flameCoreMat);
      core.rotation.x = Math.PI / 2; core.position.z = 0.52;
      fg.add(outer, core);
      fg.position.set(ex, 0.34, len * 0.54);
      fg.visible = false;
      chassisGroup.add(fg);
      flames.push(fg);
    });

    // 4 Rotating Alloy Wheels with Red Brembo Calipers
    const wheels = [];
    [
      [-wid * 0.48, wheelR, -len * 0.31],
      [ wid * 0.48, wheelR, -len * 0.31],
      [-wid * 0.48, wheelR,  len * 0.31],
      [ wid * 0.48, wheelR,  len * 0.31]
    ].forEach(([wx, wy, wz]) => {
      const w = createWheel(wheelR, 0.34);
      w.position.set(wx, wy, wz);
      root.add(w);
      wheels.push(w);
    });

    // Player 3D Weapon Hardware + 3D Engine Burning Fire Rig
    let weaponRig = null;
    let damageFireRig = null;
    if (isPlayer) {
      const launcher = new THREE.Group();
      const mount = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.16, 0.56), carbonMat);
      launcher.add(mount);
      [-0.14, 0.14].forEach(lx => {
        const tube = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.095, 1.05, 10), chromeMat);
        tube.rotation.x = Math.PI / 2;
        tube.position.set(lx, 0.13, -0.08);
        launcher.add(tube);
      });
      launcher.position.set(0, 1.38, 0.18);
      launcher.visible = false;
      chassisGroup.add(launcher);

      const wings = new THREE.Group();
      const wingMat = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.85, roughness: 0.2 });
      [-1, 1].forEach(side => {
        const blade = new THREE.Mesh(new THREE.BoxGeometry(2.5, 0.06, 0.88), wingMat);
        blade.position.set(side * (wid * 0.5 + 1.2), 0.85, 0.15);
        blade.rotation.z = side * 0.08;
        blade.rotation.y = -side * 0.18;
        wings.add(blade);
      });
      wings.visible = false;
      chassisGroup.add(wings);

      const shield = new THREE.Mesh(
        new THREE.SphereGeometry(2.95, 18, 14),
        new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.22, wireframe: true })
      );
      shield.position.y = 1.0;
      shield.visible = false;
      chassisGroup.add(shield);

      weaponRig = { launcher, wings, shield };

      // 3D Hood/Engine Burning Fire Flames (visible when HP < 45%)
      const fireGroup = new THREE.Group();
      const fMat1 = new THREE.MeshBasicMaterial({ color: 0xff4500, transparent: true, opacity: 0.88 });
      const fMat2 = new THREE.MeshBasicMaterial({ color: 0xfacc15, transparent: true, opacity: 0.92 });
      const f1 = new THREE.Mesh(new THREE.ConeGeometry(0.45, 1.35, 7), fMat1);
      f1.position.set(-0.22, 1.15, -1.1);
      const f2 = new THREE.Mesh(new THREE.ConeGeometry(0.38, 1.15, 7), fMat2);
      f2.position.set(0.20, 1.10, -0.95);
      const f3 = new THREE.Mesh(new THREE.ConeGeometry(0.42, 1.25, 7), fMat1);
      f3.position.set(0.0, 1.25, 1.15); // Rear V12 engine fire too!
      fireGroup.add(f1, f2, f3);
      fireGroup.visible = false;
      chassisGroup.add(fireGroup);
      damageFireRig = { fireGroup, flames: [f1, f2, f3] };
    }

    const netCage = new THREE.Mesh(
      new THREE.BoxGeometry(wid * 1.18, 1.4, len * 1.08),
      new THREE.MeshBasicMaterial({ color: 0xf43f5e, wireframe: true, transparent: true, opacity: 0.85 })
    );
    netCage.position.y = 0.85;
    netCage.visible = false;
    chassisGroup.add(netCage);

    root.userData = { paintMat, chassisGroup, wheels, flames, weaponRig, damageFireRig, netCage, shadow };
    return root;
  }

  function createPoliceMesh(policeClass) {
    const THREE = global.THREE;
    const pc = policeClass || { width: 2.05, length: 4.7, height: 1.45, color: '#111827', accent: '#f8fafc', style: 'sedan' };
    const root = new THREE.Group();

    const darkMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(pc.color), metalness: 0.72, roughness: 0.25 });
    const whiteMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(pc.accent), metalness: 0.55, roughness: 0.30 });
    const glassMat = new THREE.MeshStandardMaterial({ color: 0x0b1220, metalness: 0.92, roughness: 0.08 });
    const steelMat = new THREE.MeshStandardMaterial({ color: 0x27272a, metalness: 0.82, roughness: 0.35 });
    const wheelR = pc.style === 'truck' || pc.style === 'van' ? 0.46 : 0.38;

    const shadow = new THREE.Mesh(
      new THREE.PlaneGeometry(pc.width * 1.38, pc.length * 1.2),
      new THREE.MeshBasicMaterial({ map: getShadowTexture(), transparent: true, depthWrite: false })
    );
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 0.02;
    root.add(shadow);

    const chassis = new THREE.Group();
    root.add(chassis);

    const bodyH = pc.height * 0.48;
    const cabH = pc.height * 0.42;

    const body = new THREE.Mesh(new THREE.BoxGeometry(pc.width, bodyH, pc.length), darkMat);
    body.position.y = wheelR + bodyH * 0.42;
    chassis.add(body);

    const doors = new THREE.Mesh(new THREE.BoxGeometry(pc.width + 0.03, bodyH * 0.85, pc.length * 0.42), whiteMat);
    doors.position.set(0, wheelR + bodyH * 0.42, 0.1);
    chassis.add(doors);

    const cabLen = (pc.style === 'suv' || pc.style === 'van' || pc.style === 'truck') ? pc.length * 0.66 : pc.length * 0.48;
    const cabin = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.84, cabH, cabLen), glassMat);
    cabin.position.set(0, wheelR + bodyH * 0.85 + cabH * 0.42, 0.12);
    chassis.add(cabin);

    const roof = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.80, 0.08, cabLen * 0.86), whiteMat);
    roof.position.set(0, wheelR + bodyH * 0.85 + cabH * 0.88, 0.12);
    chassis.add(roof);

    const bullbar = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.84, 0.34, 0.20), steelMat);
    bullbar.position.set(0, wheelR + 0.18, -pc.length * 0.52);
    chassis.add(bullbar);

    const barY = wheelR + bodyH * 0.85 + cabH * 0.96;
    const redMat = new THREE.MeshBasicMaterial({ color: 0xff1e27 });
    const blueMat = new THREE.MeshBasicMaterial({ color: 0x2563eb });
    const redLight = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.34, 0.18, 0.26), redMat);
    redLight.position.set(-pc.width * 0.18, barY, 0.05);
    const blueLight = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.34, 0.18, 0.26), blueMat);
    blueLight.position.set(pc.width * 0.18, barY, 0.05);
    chassis.add(redLight, blueLight);

    const hlMat = new THREE.MeshBasicMaterial({ color: 0xfff8e7 });
    const tlMat = new THREE.MeshBasicMaterial({ color: 0xef4444 });
    [-1, 1].forEach(side => {
      const hl = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.14, 0.08), hlMat);
      hl.position.set(side * pc.width * 0.32, wheelR + bodyH * 0.5, -pc.length * 0.505);
      chassis.add(hl);
      const tl = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.14, 0.08), tlMat);
      tl.position.set(side * pc.width * 0.32, wheelR + bodyH * 0.5, pc.length * 0.505);
      chassis.add(tl);
    });

    const wheels = [];
    [
      [-pc.width * 0.48, wheelR, -pc.length * 0.32],
      [ pc.width * 0.48, wheelR, -pc.length * 0.32],
      [-pc.width * 0.48, wheelR,  pc.length * 0.32],
      [ pc.width * 0.48, wheelR,  pc.length * 0.32]
    ].forEach(([wx, wy, wz]) => {
      const w = createWheel(wheelR, 0.34);
      w.position.set(wx, wy, wz);
      root.add(w);
      wheels.push(w);
    });

    const netCage = new THREE.Mesh(
      new THREE.BoxGeometry(pc.width * 1.18, pc.height * 1.1, pc.length * 1.08),
      new THREE.MeshBasicMaterial({ color: 0xf43f5e, wireframe: true, transparent: true, opacity: 0.85 })
    );
    netCage.position.y = pc.height * 0.55;
    netCage.visible = false;
    chassis.add(netCage);

    root.userData = { chassisGroup: chassis, wheels, redMat, blueMat, netCage };
    return root;
  }

  function createHelicopterMesh() {
    const THREE = global.THREE;
    const g = new THREE.Group();
    const bodyMat = new THREE.MeshStandardMaterial({ color: 0x181c24, metalness: 0.78, roughness: 0.28 });
    const glassMat = new THREE.MeshStandardMaterial({ color: 0x0f172a, metalness: 0.92, roughness: 0.08 });
    const stripeMat = new THREE.MeshStandardMaterial({ color: 0xdc2626, metalness: 0.55, roughness: 0.32 });

    const hull = new THREE.Mesh(new THREE.BoxGeometry(2.2, 1.5, 5.2), bodyMat);
    g.add(hull);
    const cockpit = new THREE.Mesh(new THREE.BoxGeometry(2.0, 1.0, 1.8), glassMat);
    cockpit.position.set(0, -0.05, -2.4);
    cockpit.rotation.x = 0.25;
    g.add(cockpit);
    const stripe = new THREE.Mesh(new THREE.BoxGeometry(2.26, 0.22, 4.6), stripeMat);
    stripe.position.y = -0.25;
    g.add(stripe);

    const tail = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.55, 5.0), bodyMat);
    tail.position.set(0, 0.25, 4.6);
    g.add(tail);
    const fin = new THREE.Mesh(new THREE.BoxGeometry(0.18, 1.6, 0.9), stripeMat);
    fin.position.set(0, 0.8, 6.8);
    g.add(fin);

    const rotorGroup = new THREE.Group();
    rotorGroup.position.set(0, 1.15, 0);
    const bladeGeo = new THREE.BoxGeometry(9.8, 0.08, 0.34);
    const bladeMat = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.65, roughness: 0.35 });
    const b1 = new THREE.Mesh(bladeGeo, bladeMat);
    const b2 = new THREE.Mesh(bladeGeo, bladeMat);
    b2.rotation.y = Math.PI / 2;
    rotorGroup.add(b1, b2);
    g.add(rotorGroup);

    const cone = new THREE.Mesh(
      new THREE.ConeGeometry(4.2, 16, 14, 1, true),
      new THREE.MeshBasicMaterial({ color: 0xfff5cc, transparent: true, opacity: 0.14, side: THREE.DoubleSide, depthWrite: false })
    );
    cone.position.set(0, -8.5, -1.8);
    g.add(cone);

    g.userData = { rotorGroup };
    return g;
  }

  global.BS_CarMesh3D = {
    createHDREnvMap,
    createCarMesh,
    createPoliceMesh,
    createHelicopterMesh
  };
})(window);
