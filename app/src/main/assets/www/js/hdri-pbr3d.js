// Blackswan Car Racing v4.0 - Real Poly Haven HDRI Skyboxes, 2K PBR Asphalt & UnrealBloom Composer
(function (global) {
  'use strict';

  const HDRI_PATHS = {
    studio: 'hdri/studio_showroom.hdr',
    sunset: 'hdri/sunset_highway.hdr',
    night:  'hdri/night_city.hdr',
    day:    'hdri/alpine_day.hdr',
    desert: 'hdri/desert_dusk.hdr'
  };

  // Cache raw RGBE DataTextures so multiple renderers (Garage & Race) reuse decoded HDRI data
  const rawHdriCache = {};
  const rawHdriPromises = {};

  function pickBiomeHdri(palette) {
    if (!palette) return 'sunset';
    if (palette.night) return 'night';
    const sky = (palette.skyHorizon || '').toLowerCase();
    const gnd = (palette.ground || '').toLowerCase();
    // Warm orange/crimson horizons -> sunset or desert
    if (sky.includes('f') && (sky.includes('9') || sky.includes('8') || sky.includes('7') || sky.includes('6'))) {
      if (gnd.includes('a') || gnd.includes('9') || gnd.includes('8') || gnd.includes('7')) return 'desert';
      return 'sunset';
    }
    if (palette.weather === 'rain' || palette.weather === 'storm') return 'night';
    return 'day';
  }

  function loadRawHdri(key) {
    const THREE = global.THREE;
    if (!THREE || !THREE.RGBELoader) return Promise.resolve(null);
    if (rawHdriCache[key]) return Promise.resolve(rawHdriCache[key]);
    if (rawHdriPromises[key]) return rawHdriPromises[key];

    const url = HDRI_PATHS[key] || HDRI_PATHS.sunset;
    rawHdriPromises[key] = new Promise((resolve) => {
      const loader = new THREE.RGBELoader();
      if (THREE.HalfFloatType) loader.setDataType(THREE.HalfFloatType);
      loader.load(
        url,
        (tex) => {
          tex.mapping = THREE.EquirectangularReflectionMapping;
          rawHdriCache[key] = tex;
          resolve(tex);
        },
        undefined,
        () => resolve(null)
      );
    });
    return rawHdriPromises[key];
  }

  function applyHdriToScene(renderer, scene, key, options) {
    const THREE = global.THREE;
    if (!THREE || !renderer || !scene) return Promise.resolve(null);
    const opts = options || {};
    return loadRawHdri(key).then((rawTex) => {
      if (!rawTex) return null;
      try {
        const pmrem = new THREE.PMREMGenerator(renderer);
        pmrem.compileEquirectangularShader();
        const envRT = pmrem.fromEquirectangular(rawTex);
        scene.environment = envRT.texture;
        if (opts.setBackground) {
          scene.background = rawTex;
          if (opts.hideSkyDome) opts.hideSkyDome.visible = false;
        }
        pmrem.dispose();
        return envRT.texture;
      } catch (_) {
        return null;
      }
    });
  }

  // Real 2K Photographic PBR Asphalt Loader with Crisp Highway Lane Markings Composited onto Albedo
  let pbrAsphaltPromise = null;
  function loadPBRAsphalt(renderer) {
    const THREE = global.THREE;
    if (!THREE) return Promise.resolve(null);
    if (pbrAsphaltPromise) return pbrAsphaltPromise;

    const maxAniso = (renderer && renderer.capabilities && renderer.capabilities.getMaxAnisotropy)
      ? Math.min(8, renderer.capabilities.getMaxAnisotropy())
      : 4;

    const loadImg = (src) => new Promise((resolve) => {
      const img = new Image();
      img.crossOrigin = 'anonymous';
      img.onload = () => resolve(img);
      img.onerror = () => resolve(null);
      img.src = src;
    });

    pbrAsphaltPromise = Promise.all([
      loadImg('textures/asphalt_diff.jpg'),
      loadImg('textures/asphalt_nor.jpg'),
      loadImg('textures/asphalt_rough.jpg')
    ]).then(([diffImg, norImg, roughImg]) => {
      if (!diffImg || !norImg || !roughImg) return null;

      // Composite crisp highway lane markings & damp tire tracks onto real 2K photographic asphalt
      const size = 1024;
      const c = document.createElement('canvas');
      c.width = size; c.height = size;
      const ctx = c.getContext('2d');
      ctx.drawImage(diffImg, 0, 0, size, size);

      // Subtle dark wet-tarmac grade so headlights & reflections pop like Unreal Engine
      ctx.fillStyle = 'rgba(10, 13, 20, 0.38)';
      ctx.fillRect(0, 0, size, size);

      // Realistic polished tire wear tracks in each of the 4 lanes
      [148, 384, 640, 876].forEach(lx => {
        const g = ctx.createLinearGradient(lx - 72, 0, lx + 72, 0);
        g.addColorStop(0, 'rgba(0,0,0,0)');
        g.addColorStop(0.5, 'rgba(4,6,10,0.34)');
        g.addColorStop(1, 'rgba(0,0,0,0)');
        ctx.fillStyle = g;
        ctx.fillRect(lx - 72, 0, 144, size);
      });

      // Crisp double-amber outer highway shoulder lines + white rumble curbs
      ctx.fillStyle = 'rgba(235, 240, 248, 0.92)';
      ctx.fillRect(24, 0, 18, size);
      ctx.fillRect(size - 42, 0, 18, size);
      ctx.fillStyle = 'rgba(245, 158, 11, 0.88)';
      ctx.fillRect(52, 0, 10, size);
      ctx.fillRect(size - 62, 0, 10, size);

      // Dashed white lane dividers (3 inner dividers for 4 highway lanes)
      ctx.fillStyle = 'rgba(240, 244, 250, 0.85)';
      [256, 512, 768].forEach(dx => {
        for (let y = 24; y < size; y += 168) {
          ctx.fillRect(dx - 7, y, 14, 92);
        }
      });

      const albedoTex = new THREE.CanvasTexture(c);
      albedoTex.wrapS = THREE.RepeatWrapping;
      albedoTex.wrapT = THREE.RepeatWrapping;
      albedoTex.repeat.set(1, 16);
      albedoTex.anisotropy = maxAniso;
      if (THREE.sRGBEncoding) albedoTex.encoding = THREE.sRGBEncoding;

      const normalTex = new THREE.Texture(norImg);
      normalTex.needsUpdate = true;
      normalTex.wrapS = THREE.RepeatWrapping;
      normalTex.wrapT = THREE.RepeatWrapping;
      normalTex.repeat.set(2, 32);
      normalTex.anisotropy = maxAniso;

      const roughTex = new THREE.Texture(roughImg);
      roughTex.needsUpdate = true;
      roughTex.wrapS = THREE.RepeatWrapping;
      roughTex.wrapT = THREE.RepeatWrapping;
      roughTex.repeat.set(2, 32);
      roughTex.anisotropy = maxAniso;

      return { map: albedoTex, normalMap: normalTex, roughnessMap: roughTex };
    });

    return pbrAsphaltPromise;
  }

  // Quality presets: 'ultra' | 'high' | 'balanced'
  function getQualityConfig(quality) {
    const q = (quality || 'high').toLowerCase();
    if (q === 'ultra') {
      return { name: 'ultra', maxDpr: 2.0, bloom: true, bloomStrength: 0.46, bloomRadius: 0.40, bloomThreshold: 0.94, shadows: true, shadowSize: 1024 };
    }
    if (q === 'balanced') {
      return { name: 'balanced', maxDpr: 1.25, bloom: false, bloomStrength: 0, bloomRadius: 0, bloomThreshold: 1.0, shadows: false, shadowSize: 512 };
    }
    return { name: 'high', maxDpr: 1.5, bloom: true, bloomStrength: 0.38, bloomRadius: 0.36, bloomThreshold: 0.96, shadows: true, shadowSize: 1024 };
  }

  function createBloomPipeline(renderer, scene, camera, width, height, quality) {
    const THREE = global.THREE;
    const cfg = getQualityConfig(quality);
    if (!cfg.bloom || !THREE || !THREE.EffectComposer || !THREE.RenderPass || !THREE.UnrealBloomPass) {
      return null;
    }
    try {
      const composer = new THREE.EffectComposer(renderer);
      const renderPass = new THREE.RenderPass(scene, camera);
      const bloomPass = new THREE.UnrealBloomPass(
        new THREE.Vector2(Math.max(256, width), Math.max(256, height)),
        cfg.bloomStrength,
        cfg.bloomRadius,
        cfg.bloomThreshold
      );
      composer.addPass(renderPass);
      composer.addPass(bloomPass);
      composer.setSize(Math.max(256, width), Math.max(256, height));
      return { composer, renderPass, bloomPass };
    } catch (_) {
      return null;
    }
  }

  // Pre-warm studio HDRI early so Garage looks photorealistic right away
  function preloadCoreAssets() {
    loadRawHdri('studio');
    loadRawHdri('sunset');
  }

  global.BS_HdriPBR3D = {
    HDRI_PATHS,
    pickBiomeHdri,
    loadRawHdri,
    applyHdriToScene,
    loadPBRAsphalt,
    getQualityConfig,
    createBloomPipeline,
    preloadCoreAssets
  };
})(window);
