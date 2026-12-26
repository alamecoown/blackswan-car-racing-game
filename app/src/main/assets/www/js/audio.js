// Blackswan Car Racing v3.0 - Loud, Realistic Sample-Based Dynamic WebAudio Engine
(function (global) {
  'use strict';

  function b64ToArrayBuffer(b64) {
    const bin = atob(b64);
    const len = bin.length;
    const bytes = new Uint8Array(len);
    for (let i = 0; i < len; i++) bytes[i] = bin.charCodeAt(i);
    return bytes.buffer;
  }

  class SoundEngine {
    constructor() {
      this.ctx = null;
      this.master = null;
      this.buffers = {};
      this.decoding = false;
      this.decoded = false;
      this.enabled = true;
      this.isRunning = false;
      this.loops = {}; // key -> { src, gain, filter? }
      this.bindUnlockGestures();
    }

    bindUnlockGestures() {
      const unlock = () => {
        this.init();
      };
      if (typeof document !== 'undefined') {
        ['touchstart', 'pointerdown', 'click', 'keydown'].forEach(ev => {
          document.addEventListener(ev, unlock, { passive: true });
        });
      }
    }

    init() {
      if (!this.ctx) {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (!AC) return;
        this.ctx = new AC();
        this.master = this.ctx.createGain();
        this.master.gain.value = this.enabled ? 0.92 : 0.0;
        this.master.connect(this.ctx.destination);
      }
      if (this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
      if (!this.decoded && !this.decoding && global.BS_AUDIO_B64) {
        this.decoding = true;
        const entries = Object.entries(global.BS_AUDIO_B64);
        Promise.all(entries.map(([key, b64]) => {
          return new Promise((resolve) => {
            try {
              const ab = b64ToArrayBuffer(b64);
              this.ctx.decodeAudioData(ab, (buf) => {
                this.buffers[key] = buf;
                resolve();
              }, () => resolve());
            } catch (_) {
              resolve();
            }
          });
        })).then(() => {
          this.decoded = true;
          this.decoding = false;
          if (this.isRunning && this.enabled) {
            this.ensureRaceLoops();
          }
        });
      }
    }

    setEnabled(val) {
      this.enabled = !!val;
      if (this.master && this.ctx) {
        this.master.gain.setTargetAtTime(this.enabled ? 0.92 : 0.0, this.ctx.currentTime, 0.03);
      }
      if (!this.enabled) {
        this.stopRaceLoop();
      }
    }

    startLoop(key, initialGain, useFilter) {
      if (!this.ctx || !this.buffers[key] || this.loops[key]) return;
      const src = this.ctx.createBufferSource();
      src.buffer = this.buffers[key];
      src.loop = true;
      const gain = this.ctx.createGain();
      gain.gain.value = initialGain || 0.0001;
      let filter = null;
      if (useFilter) {
        filter = this.ctx.createBiquadFilter();
        filter.type = 'lowpass';
        filter.frequency.value = 600;
        src.connect(filter);
        filter.connect(gain);
      } else {
        src.connect(gain);
      }
      gain.connect(this.master);
      src.start(0);
      this.loops[key] = { src, gain, filter };
    }

    ensureRaceLoops() {
      this.startLoop('engine_v12', 0.36, true);
      this.startLoop('nitro_roar', 0.0001, false);
      this.startLoop('tire_screech', 0.0001, false);
      this.startLoop('fire_burn', 0.0001, false);
      this.startLoop('police_siren', 0.0001, false);
      this.startLoop('heli_rotor', 0.0001, false);
      this.startLoop('wind_rush', 0.0001, false);
      this.startLoop('brake_squeal', 0.0001, false);
    }

    startRaceLoop() {
      this.isRunning = true;
      if (!this.enabled) return;
      this.init();
      if (this.decoded) this.ensureRaceLoops();
    }

    updateDynamic(opts) {
      // opts: { speedRatio, isBoosting, steerIntensity, isBurning, policeProximity (0..1), hasHeli }
      if (!this.enabled || !this.ctx || !this.isRunning) return;
      if (this.decoded && !this.loops.engine_v12) this.ensureRaceLoops();
      const now = this.ctx.currentTime;

      const sr = Math.max(0, Math.min(2.6, opts.speedRatio || 0));
      // Simulated 6-speed gearbox RPM sawtooth for realistic shifting
      const gearMod = (sr * 2.4) % 0.55;
      const engineRate = 0.68 + sr * 0.58 + gearMod * 0.32 + (opts.isBoosting ? 0.38 : 0);

      if (this.loops.engine_v12) {
        this.loops.engine_v12.src.playbackRate.setTargetAtTime(Math.min(2.4, engineRate), now, 0.05);
        this.loops.engine_v12.gain.gain.setTargetAtTime(0.32 + Math.min(0.28, sr * 0.16), now, 0.06);
        if (this.loops.engine_v12.filter) {
          this.loops.engine_v12.filter.frequency.setTargetAtTime(480 + sr * 1400 + (opts.isBoosting ? 900 : 0), now, 0.06);
        }
      }
      if (this.loops.nitro_roar) {
        this.loops.nitro_roar.gain.gain.setTargetAtTime(opts.isBoosting ? 0.48 : 0.0001, now, 0.06);
      }
      if (this.loops.tire_screech) {
        const sc = (sr > 0.45 && Math.abs(opts.steerIntensity || 0) > 0.55) ? Math.min(0.32, Math.abs(opts.steerIntensity) * 0.28) : 0.0001;
        this.loops.tire_screech.gain.gain.setTargetAtTime(sc, now, 0.06);
      }
      if (this.loops.fire_burn) {
        this.loops.fire_burn.gain.gain.setTargetAtTime(opts.isBurning ? 0.52 : 0.0001, now, 0.08);
      }
      if (this.loops.police_siren) {
        const pGain = (opts.policeProximity > 0.05) ? (0.14 + opts.policeProximity * 0.36) : 0.0001;
        this.loops.police_siren.gain.gain.setTargetAtTime(pGain, now, 0.08);
      }
      if (this.loops.heli_rotor) {
        this.loops.heli_rotor.gain.gain.setTargetAtTime(opts.hasHeli ? 0.40 : 0.0001, now, 0.10);
      }
      // Tire grip / screech proportional to steering angle (softer grip scrub on gentle turns)
      if (this.loops.tire_screech) {
        const st = Math.abs(opts.steerIntensity || 0);
        const sc = (sr > 0.35 && st > 0.25) ? Math.min(0.36, (st - 0.25) * 0.42 * Math.min(1.4, sr)) : 0.0001;
        this.loops.tire_screech.gain.gain.setTargetAtTime(sc, now, 0.05);
      }
      // High-speed wind rush scaling above ~200 km/h
      if (this.loops.wind_rush) {
        const kmh = typeof opts.speedKmh === 'number' ? opts.speedKmh : sr * 220;
        const wg = kmh > 200 ? Math.min(0.42, (kmh - 200) / 160 * 0.42 + 0.06) : 0.0001;
        this.loops.wind_rush.gain.gain.setTargetAtTime(wg, now, 0.12);
        this.loops.wind_rush.src.playbackRate.setTargetAtTime(0.85 + Math.min(0.6, Math.max(0, kmh - 200) / 250), now, 0.15);
      }
      // Brake squeal / hiss when braking
      if (this.loops.brake_squeal) {
        const bg = (opts.isBraking && sr > 0.25) ? 0.34 : 0.0001;
        this.loops.brake_squeal.gain.gain.setTargetAtTime(bg, now, 0.05);
      }
    }

    playCrowdCheer(vol) { this.playSample('crowd_cheer', vol || 0.85, 1.0); }
    playGarageWrench() { this.playSample('garage_wrench', 0.85, 1.0); }
    playPaintSpray() { this.playSample('paint_spray', 0.8, 1.0); }
    playGearShift() { this.playSample('gear_shift', 0.6, 0.95 + Math.random() * 0.1); }
    playLaunchBurnout() { this.playSample('launch_burnout', 0.7, 1.0); }
    playUiClick() { this.playSample('ui_click', 0.55, 1.0); }
    playJetIgnition() { this.playSample('jet_ignition', 0.9, 1.0); }

    stopRaceLoop() {
      this.isRunning = false;
      Object.keys(this.loops).forEach(k => {
        try { this.loops[k].src.stop(); } catch (_) {}
      });
      this.loops = {};
    }

    playSample(key, vol, rate) {
      if (!this.enabled) return;
      this.init();
      if (!this.ctx || !this.buffers[key]) return;
      const src = this.ctx.createBufferSource();
      src.buffer = this.buffers[key];
      if (rate) src.playbackRate.value = rate;
      const g = this.ctx.createGain();
      g.gain.value = vol || 0.7;
      src.connect(g);
      g.connect(this.master);
      src.start(0);
    }

    playTone(f1, f2, dur, type, vol) {
      if (!this.enabled) return;
      this.init();
      if (!this.ctx) return;
      const now = this.ctx.currentTime;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = type || 'triangle';
      osc.frequency.setValueAtTime(f1, now);
      if (f2 !== f1) osc.frequency.exponentialRampToValueAtTime(Math.max(20, f2), now + dur);
      gain.gain.setValueAtTime(vol || 0.25, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
      osc.connect(gain);
      gain.connect(this.master);
      osc.start(now);
      osc.stop(now + dur + 0.02);
    }

    playCrash() { this.playSample('crash_metal', 0.92, 0.95 + Math.random() * 0.15); }
    playExplosion() { this.playSample('explosion', 0.95, 0.95 + Math.random() * 0.1); }
    playBombWhistle() { this.playSample('bomb_whistle', 0.58, 1.0); }
    playPickup() { this.playSample('weapon_pickup', 0.75, 1.0); }
    playBoost() { this.playSample('jet_ignition', 0.9, 1.0); this.playSample('nitro_roar', 0.4, 1.1); }
    playDenied() { this.playTone(210, 130, 0.24, 'sawtooth', 0.28); }
    playCountdown(isGo) { this.playTone(isGo ? 980 : 520, isGo ? 1200 : 520, isGo ? 0.34 : 0.16, 'triangle', 0.32); }

    playWeaponFire(effectType) {
      if (effectType === 'rocket' || effectType === 'cluster') {
        this.playSample('rocket_launch', 0.85, 1.0);
      } else if (effectType === 'laser' || effectType === 'lightning') {
        this.playTone(1500, 280, 0.22, 'sawtooth', 0.30);
      } else if (effectType === 'net_trap' || effectType === 'freeze') {
        this.playTone(840, 220, 0.28, 'triangle', 0.30);
      } else if (effectType === 'jump_second' || effectType === 'surge') {
        this.playTone(240, 1180, 0.32, 'sine', 0.34);
      } else {
        this.playSample('rocket_launch', 0.65, 1.2);
      }
    }

    playVictory() {
      [523, 659, 784, 1046].forEach((n, idx) => {
        setTimeout(() => this.playTone(n, n, 0.26, 'triangle', 0.28), idx * 120);
      });
    }
  }

  global.BS_Sound = new SoundEngine();
})(window);
