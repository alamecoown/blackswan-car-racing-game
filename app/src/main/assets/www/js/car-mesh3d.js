// Blackswan Car Racing v2.0 - Realistic Multi-Part Three.js 3D Car, Police & Helicopter Builder
(function (global) {
  'use strict';

  let shadowTex = null;

  function getShadowTexture() {
    if (shadowTex) return shadowTex;
    const c = document.createElement('canvas');
    c.width = 128; c.height = 128;
    const ctx = c.getContext('2d');
    const g = ctx.createRadialGradient(64, 64, 14, 64, 64, 62);
    g.addColorStop(0, 'rgba(0,0,0,0.82)');
    g.addColorStop(0.65, 'rgba(0,0,0,0.45)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, 128, 128);
    shadowTex = new THREE.CanvasTexture(c);
    return shadowTex;
  }

  function createWheel(radius, width) {
    const g = new THREE.Group();
    const tireMat = new THREE.MeshStandardMaterial({ color: 0x16181d, roughness: 0.85, metalness: 0.1 });
    const rimMat = new THREE.MeshStandardMaterial({ color: 0xcbd5e1, roughness: 0.25, metalness: 0.88 });
    const hubMat = new THREE.MeshStandardMaterial({ color: 0x1f2937, roughness: 0.4, metalness: 0.6 });

    const tire = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius, width, 16), tireMat);
    tire.rotation.z = Math.PI / 2;
    g.add(tire);

    const rim = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.64, radius * 0.64, width + 0.02, 12), rimMat);
    rim.rotation.z = Math.PI / 2;
    g.add(rim);

    // Spokes
    const spokeGeo = new THREE.BoxGeometry(width + 0.03, radius * 1.12, 0.055);
    for (let i = 0; i < 3; i++) {
      const sp = new THREE.Mesh(spokeGeo, hubMat);
      sp.rotation.x = (i * Math.PI) / 3;
      g.add(sp);
    }
    return g;
  }

  function createCarMesh(opts) {
    const THREE = global.THREE;
    const style = (opts && opts.style) || 'sport';
    const colorHex = (opts && opts.color) || '#b91c1c';
    const upgLv = (opts && opts.upgradeLevel) || 0;
    const isPlayer = !!(opts && opts.isPlayer);

    const root = new THREE.Group();

    // Proportions by car class/style
    let len = 4.55, wid = 2.04, bodyH = 0.56, cabH = 0.50, cabLen = 2.15, cabZ = 0.18, wheelR = 0.38;
    if (style === 'muscle') { len = 4.85; wid = 2.12; bodyH = 0.62; cabH = 0.50; cabLen = 2.1; cabZ = 0.25; wheelR = 0.40; }
    else if (style === 'super') { len = 4.65; wid = 2.16; bodyH = 0.48; cabH = 0.42; cabLen = 1.95; cabZ = 0.10; wheelR = 0.39; }
    else if (style === 'hyper') { len = 4.75; wid = 2.20; bodyH = 0.44; cabH = 0.40; cabLen = 1.85; cabZ = 0.08; wheelR = 0.39; }
    else if (style === 'f1') { len = 4.95; wid = 2.22; bodyH = 0.40; cabH = 0.36; cabLen = 1.65; cabZ = 0.20; wheelR = 0.41; }

    const paintMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(colorHex),
      metalness: 0.72,
      roughness: 0.22
    });
    const carbonMat = new THREE.MeshStandardMaterial({ color: 0x171a20, metalness: 0.45, roughness: 0.48 });
    const glassMat = new THREE.MeshStandardMaterial({ color: 0x0b1220, metalness: 0.92, roughness: 0.08 });
    const chromeMat = new THREE.MeshStandardMaterial({ color: 0xd1d5db, metalness: 0.92, roughness: 0.18 });
    const headMat = new THREE.MeshBasicMaterial({ color: 0xfff8e7 });
    const tailMat = new THREE.MeshBasicMaterial({ color: 0xff1e27 });

    // Contact shadow plane
    const shadow = new THREE.Mesh(
      new THREE.PlaneGeometry(wid * 1.38, len * 1.22),
      new THREE.MeshBasicMaterial({ map: getShadowTexture(), transparent: true, depthWrite: false })
    );
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 0.02;
    root.add(shadow);

    const chassisGroup = new THREE.Group();
    root.add(chassisGroup);

    // Lower sculpted body
    const lowerBody = new THREE.Mesh(new THREE.BoxGeometry(wid, bodyH, len), paintMat);
    lowerBody.position.y = wheelR + bodyH * 0.42;
    chassisGroup.add(lowerBody);

    // Sloped front nose / hood
    const nose = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.94, bodyH * 0.62, len * 0.30), paintMat);
    nose.position.set(0, wheelR + bodyH * 0.42, -len * 0.36);
    nose.rotation.x = 0.14;
    chassisGroup.add(nose);

    // Carbon front splitter & rear diffuser
    const splitter = new THREE.Mesh(new THREE.BoxGeometry(wid * 1.04, 0.10, 0.42), carbonMat);
    splitter.position.set(0, wheelR * 0.58, -len * 0.49);
    chassisGroup.add(splitter);

    const diffuser = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.96, 0.18, 0.28), carbonMat);
    diffuser.position.set(0, wheelR * 0.66, len * 0.49);
    chassisGroup.add(diffuser);

    // Side skirts
    const skirtGeo = new THREE.BoxGeometry(0.10, 0.14, len * 0.62);
    [-1, 1].forEach(side => {
      const sk = new THREE.Mesh(skirtGeo, carbonMat);
      sk.position.set(side * (wid * 0.50), wheelR * 0.64, 0);
      chassisGroup.add(sk);
    });

    // Aerodynamic cockpit / greenhouse
    const cabin = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.78, cabH, cabLen), glassMat);
    cabin.position.set(0, wheelR + bodyH * 0.85 + cabH * 0.35, cabZ);
    chassisGroup.add(cabin);

    // Painted roof cap
    const roof = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.74, 0.08, cabLen * 0.64), paintMat);
    roof.position.set(0, wheelR + bodyH * 0.85 + cabH * 0.84, cabZ + 0.08);
    chassisGroup.add(roof);

    // Hood scoop / intake vent
    const scoop = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.32, 0.10, 0.72), carbonMat);
    scoop.position.set(0, wheelR + bodyH * 0.88, -len * 0.24);
    chassisGroup.add(scoop);

    // Side mirrors
    [-1, 1].forEach(side => {
      const mir = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.10, 0.16), paintMat);
      mir.position.set(side * (wid * 0.50), wheelR + bodyH + 0.14, -cabLen * 0.26);
      chassisGroup.add(mir);
    });

    // Rear GT Wing / Spoiler (scales up with upgrades)
    const wingScale = 1 + Math.min(0.22, upgLv * 0.015);
    const wingY = wheelR + bodyH + 0.24 + Math.min(0.18, upgLv * 0.01);
    const wingBlade = new THREE.Mesh(new THREE.BoxGeometry(wid * 0.96 * wingScale, 0.06, 0.34), carbonMat);
    wingBlade.position.set(0, wingY, len * 0.44);
    wingBlade.rotation.x = 0.08;
    chassisGroup.add(wingBlade);
    [-1, 1].forEach(side => {
      const strut = new THREE.Mesh(new THREE.BoxGeometry(0.06, wingY - (wheelR + bodyH * 0.8), 0.18), carbonMat);
      strut.position.set(side * wid * 0.34, (wingY + wheelR + bodyH * 0.8) * 0.5, len * 0.44);
      chassisGroup.add(strut);
      const endPlate = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.24, 0.40), paintMat);
      endPlate.position.set(side * wid * 0.48 * wingScale, wingY, len * 0.44);
      chassisGroup.add(endPlate);
    });

    // Headlights & Taillights
    [-1, 1].forEach(side => {
      const hl = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.13, 0.08), headMat);
      hl.position.set(side * (wid * 0.32), wheelR + bodyH * 0.52, -len * 0.505);
      chassisGroup.add(hl);

      const tl = new THREE.Mesh(new THREE.BoxGeometry(0.48, 0.12, 0.08), tailMat);
      tl.position.set(side * (wid * 0.31), wheelR + bodyH * 0.56, len * 0.505);
      chassisGroup.add(tl);
    });

    // Dual Chrome Exhaust Pipes + 3D Nitro Flame Cones
    const flames = [];
    const flameMat = new THREE.MeshBasicMaterial({ color: 0xf59e0b, transparent: true, opacity: 0.9 });
    const flameInnerMat = new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.95 });
    [-0.36, 0.36].forEach(ex => {
      const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.075, 0.075, 0.28, 10), chromeMat);
      pipe.rotation.x = Math.PI / 2;
      pipe.position.set(ex, wheelR * 0.64, len * 0.52);
      chassisGroup.add(pipe);

      const flameGroup = new THREE.Group();
      const outerCone = new THREE.Mesh(new THREE.ConeGeometry(0.14, 1.35, 8), flameMat);
      outerCone.rotation.x = Math.PI / 2;
      outerCone.position.z = 0.68;
      const innerCone = new THREE.Mesh(new THREE.ConeGeometry(0.08, 0.85, 8), flameInnerMat);
      innerCone.rotation.x = Math.PI / 2;
      innerCone.position.z = 0.44;
      flameGroup.add(outerCone, innerCone);
      flameGroup.position.set(ex, wheelR * 0.64, len * 0.55);
      flameGroup.visible = false;
      chassisGroup.add(flameGroup);
      flames.push(flameGroup);
    });

    // 4 Rotating Wheels
    const wheels = [];
    const wheelPositions = [
      [-wid * 0.48, wheelR, -len * 0.31],
      [ wid * 0.48, wheelR, -len * 0.31],
      [-wid * 0.48, wheelR,  len * 0.31],
      [ wid * 0.48, wheelR,  len * 0.31]
    ];
    wheelPositions.forEach(([wx, wy, wz]) => {
      const w = createWheel(wheelR, 0.32);
      w.position.set(wx, wy, wz);
      root.add(w);
      wheels.push(w);
    });

    // --- Optional 3D Weapon Hardware (Player Car) ---
    let weaponRig = null;
    if (isPlayer) {
      // 1. Roof Twin-Tube Rocket Launcher
      const launcher = new THREE.Group();
      const mount = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.16, 0.55), carbonMat);
      launcher.add(mount);
      [-0.14, 0.14].forEach(lx => {
        const tube = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.09, 0.95, 10), chromeMat);
        tube.rotation.x = Math.PI / 2;
        tube.position.set(lx, 0.12, -0.08);
        launcher.add(tube);
      });
      launcher.position.set(0, wheelR + bodyH + cabH + 0.05, cabZ);
      launcher.visible = false;
      chassisGroup.add(launcher);

      // 2. Carbon-Fiber Sky Wings
      const wings = new THREE.Group();
      const wingMat = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.82, roughness: 0.22 });
      [-1, 1].forEach(side => {
        const blade = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.06, 0.85), wingMat);
        blade.position.set(side * (wid * 0.5 + 1.15), wheelR + bodyH * 0.85, 0.15);
        blade.rotation.z = side * 0.08;
        blade.rotation.y = -side * 0.18;
        wings.add(blade);
      });
      wings.visible = false;
      chassisGroup.add(wings);

      // 3. Aegis Shield Dome
      const shield = new THREE.Mesh(
        new THREE.SphereGeometry(2.85, 18, 14),
        new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.22, wireframe: true })
      );
      shield.position.y = 1.0;
      shield.visible = false;
      chassisGroup.add(shield);

      weaponRig = { launcher, wings, shield };
    }

    // Cyber Net Trap cage (for opponent/police targets)
    const netCage = new THREE.Mesh(
      new THREE.BoxGeometry(wid * 1.18, 1.4, len * 1.08),
      new THREE.MeshBasicMaterial({ color: 0xf43f5e, wireframe: true, transparent: true, opacity: 0.85 })
    );
    netCage.position.y = 0.85;
    netCage.visible = false;
    chassisGroup.add(netCage);

    root.userData = {
      paintMat,
      chassisGroup,
      wheels,
      flames,
      weaponRig,
      netCage,
      shadow
    };

    return root;
  }

  function createPoliceMesh(policeClass) {
    const THREE = global.THREE;
    const pc = policeClass || { width: 2.05, length: 4.7, height: 1.45, color: '#111827', accent: '#f8fafc', style: 'sedan' };
    const root = new THREE.Group();

    const darkMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(pc.color), metalness: 0.6, roughness: 0.32 });
    const whiteMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(pc.accent), metalness: 0.45, roughness: 0.35 });
    const glassMat = new THREE.MeshStandardMaterial({ color: 0x0b1220, metalness: 0.9, roughness: 0.1 });
    const steelMat = new THREE.MeshStandardMaterial({ color: 0x27272a, metalness: 0.8, roughness: 0.4 });
    const wheelR = pc.style === 'truck' || pc.style === 'van' ? 0.46 : 0.38;

    const shadow = new THREE.Mesh(
      new THREE.PlaneGeometry(pc.width * 1.35, pc.length * 1.18),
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

    // Classic Black & White / Tactical Door Panels
    const doors = new THREE.Mesh(new THREE.BoxGeometry(pc.width + 0.03, bodyH * 0.85, pc.length * 0.42), whiteMat);
    doors.position.set(0, wheelR + bodyH * 0.42, 0.1);
    chassis.add(doors);

    // Cabin
    const cabLen = (pc.style === 'suv' || pc.style === 'van' || pc.style === 'truck') ? pc.length * 0.66 : pc.length * 0.48;
    const cabin = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.84, cabH, cabLen), glassMat);
    cabin.position.set(0, wheelR + bodyH * 0.85 + cabH * 0.42, 0.12);
    chassis.add(cabin);

    const roof = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.80, 0.08, cabLen * 0.86), whiteMat);
    roof.position.set(0, wheelR + bodyH * 0.85 + cabH * 0.88, 0.12);
    chassis.add(roof);

    // Steel Front Pursuit Bullbar
    const bullbar = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.82, 0.32, 0.18), steelMat);
    bullbar.position.set(0, wheelR + 0.18, -pc.length * 0.52);
    chassis.add(bullbar);

    // Flashing Red & Blue 3D Roof Lightbar
    const barY = wheelR + bodyH * 0.85 + cabH * 0.96;
    const redMat = new THREE.MeshBasicMaterial({ color: 0xff1e27 });
    const blueMat = new THREE.MeshBasicMaterial({ color: 0x2563eb });
    const redLight = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.34, 0.16, 0.24), redMat);
    redLight.position.set(-pc.width * 0.18, barY, 0.05);
    const blueLight = new THREE.Mesh(new THREE.BoxGeometry(pc.width * 0.34, 0.16, 0.24), blueMat);
    blueLight.position.set(pc.width * 0.18, barY, 0.05);
    chassis.add(redLight, blueLight);

    // Headlights & Taillights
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
    const bodyMat = new THREE.MeshStandardMaterial({ color: 0x181c24, metalness: 0.72, roughness: 0.3 });
    const glassMat = new THREE.MeshStandardMaterial({ color: 0x0f172a, metalness: 0.9, roughness: 0.1 });
    const stripeMat = new THREE.MeshStandardMaterial({ color: 0xdc2626, metalness: 0.5, roughness: 0.35 });

    const hull = new THREE.Mesh(new THREE.BoxGeometry(2.2, 1.5, 5.2), bodyMat);
    g.add(hull);
    const cockpit = new THREE.Mesh(new THREE.BoxGeometry(2.0, 1.0, 1.8), glassMat);
    cockpit.position.set(0, -0.05, -2.4);
    cockpit.rotation.x = 0.25;
    g.add(cockpit);
    const stripe = new THREE.Mesh(new THREE.BoxGeometry(2.26, 0.22, 4.6), stripeMat);
    stripe.position.y = -0.25;
    g.add(stripe);

    // Tail boom & vertical fin
    const tail = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.55, 5.0), bodyMat);
    tail.position.set(0, 0.25, 4.6);
    g.add(tail);
    const fin = new THREE.Mesh(new THREE.BoxGeometry(0.18, 1.6, 0.9), stripeMat);
    fin.position.set(0, 0.8, 6.8);
    g.add(fin);

    // Main spinning rotor
    const rotorGroup = new THREE.Group();
    rotorGroup.position.set(0, 1.15, 0);
    const bladeGeo = new THREE.BoxGeometry(9.5, 0.08, 0.32);
    const bladeMat = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.6, roughness: 0.4 });
    const b1 = new THREE.Mesh(bladeGeo, bladeMat);
    const b2 = new THREE.Mesh(bladeGeo, bladeMat);
    b2.rotation.y = Math.PI / 2;
    rotorGroup.add(b1, b2);
    g.add(rotorGroup);

    // Downward tactical searchlight cone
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
    createCarMesh,
    createPoliceMesh,
    createHelicopterMesh
  };
})(window);
