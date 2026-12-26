// Blackswan Car Racing - Procedural Web Audio API Sound Engine
(function (global) {
  'use strict';

  class SoundEngine {
    constructor() {
      this.ctx = null;
      this.enabled = true;
      this.engineOsc = null;
      this.engineGain = null;
      this.sirenOsc = null;
      this.sirenGain = null;
      this.heliInterval = null;
      this.isRunning = false;
    }

    init() {
      if (!this.ctx) {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (AC) this.ctx = new AC();
      }
      if (this.ctx && this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
    }

    setEnabled(val) {
      this.enabled = !!val;
      if (!this.enabled) {
        this.stopRaceLoop();
      }
    }

    startRaceLoop() {
      if (!this.enabled) return;
      this.init();
      if (!this.ctx || this.isRunning) return;
      this.isRunning = true;

      // Continuous engine hum
      this.engineOsc = this.ctx.createOscillator();
      this.engineGain = this.ctx.createGain();
      const filter = this.ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.value = 340;
      this.engineOsc.type = 'sawtooth';
      this.engineOsc.frequency.value = 65;
      this.engineGain.gain.value = 0.055;
      this.engineOsc.connect(filter);
      filter.connect(this.engineGain);
      this.engineGain.connect(this.ctx.destination);
      this.engineOsc.start();
    }

    updateEngine(speedRatio, isBoosting, hasPolice, hasHeli) {
      if (!this.enabled || !this.ctx || !this.engineOsc) return;
      const now = this.ctx.currentTime;
      const baseFreq = 58 + Math.min(1.6, speedRatio) * 115 + (isBoosting ? 75 : 0);
      this.engineOsc.frequency.setTargetAtTime(baseFreq, now, 0.06);
      this.engineGain.gain.setTargetAtTime(isBoosting ? 0.095 : 0.05, now, 0.06);

      // Police siren toggle
      if (hasPolice && !this.sirenOsc) {
        this.sirenOsc = this.ctx.createOscillator();
        this.sirenGain = this.ctx.createGain();
        this.sirenOsc.type = 'triangle';
        this.sirenGain.gain.value = 0.028;
        this.sirenOsc.connect(this.sirenGain);
        this.sirenGain.connect(this.ctx.destination);
        this.sirenOsc.start();
      } else if (!hasPolice && this.sirenOsc) {
        try { this.sirenOsc.stop(); } catch (_) {}
        this.sirenOsc = null;
        this.sirenGain = null;
      }
      if (this.sirenOsc) {
        const wail = 640 + Math.sin(now * 6.5) * 240;
        this.sirenOsc.frequency.setTargetAtTime(wail, now, 0.04);
      }

      // Helicopter rotor pulse
      if (hasHeli && !this.heliInterval) {
        this.heliInterval = setInterval(() => {
          if (this.enabled && this.isRunning) this.playRotorTick();
        }, 145);
      } else if (!hasHeli && this.heliInterval) {
        clearInterval(this.heliInterval);
        this.heliInterval = null;
      }
    }

    stopRaceLoop() {
      this.isRunning = false;
      if (this.engineOsc) { try { this.engineOsc.stop(); } catch (_) {} this.engineOsc = null; }
      if (this.sirenOsc) { try { this.sirenOsc.stop(); } catch (_) {} this.sirenOsc = null; }
      if (this.heliInterval) { clearInterval(this.heliInterval); this.heliInterval = null; }
    }

    playRotorTick() {
      if (!this.enabled || !this.ctx) return;
      const now = this.ctx.currentTime;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(95, now);
      osc.frequency.exponentialRampToValueAtTime(42, now + 0.07);
      gain.gain.setValueAtTime(0.035, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.08);
      osc.connect(gain);
      gain.connect(this.ctx.destination);
      osc.start(now);
      osc.stop(now + 0.085);
    }

    playTone(freqStart, freqEnd, dur, type, vol) {
      if (!this.enabled) return;
      this.init();
      if (!this.ctx) return;
      const now = this.ctx.currentTime;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = type || 'sine';
      osc.frequency.setValueAtTime(freqStart, now);
      if (freqEnd !== freqStart) {
        osc.frequency.exponentialRampToValueAtTime(Math.max(20, freqEnd), now + dur);
      }
      gain.gain.setValueAtTime(vol || 0.12, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
      osc.connect(gain);
      gain.connect(this.ctx.destination);
      osc.start(now);
      osc.stop(now + dur + 0.01);
    }

    playNoise(dur, vol) {
      if (!this.enabled) return;
      this.init();
      if (!this.ctx) return;
      const bufferSize = Math.floor(this.ctx.sampleRate * dur);
      const buffer = this.ctx.createBuffer(1, bufferSize, this.ctx.sampleRate);
      const data = buffer.getChannelData(0);
      for (let i = 0; i < bufferSize; i++) data[i] = Math.random() * 2 - 1;
      const noise = this.ctx.createBufferSource();
      noise.buffer = buffer;
      const filter = this.ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.value = 900;
      const gain = this.ctx.createGain();
      const now = this.ctx.currentTime;
      gain.gain.setValueAtTime(vol || 0.16, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
      noise.connect(filter);
      filter.connect(gain);
      gain.connect(this.ctx.destination);
      noise.start(now);
    }

    playPickup() {
      this.playTone(520, 1040, 0.16, 'triangle', 0.14);
      setTimeout(() => this.playTone(780, 1320, 0.18, 'sine', 0.11), 70);
    }

    playDenied() {
      this.playTone(220, 140, 0.22, 'sawtooth', 0.12);
    }

    playWeaponFire(effectType) {
      if (effectType === 'rocket' || effectType === 'cluster') {
        this.playTone(320, 90, 0.28, 'sawtooth', 0.15);
        this.playNoise(0.22, 0.14);
      } else if (effectType === 'laser' || effectType === 'lightning') {
        this.playTone(1400, 320, 0.18, 'square', 0.11);
      } else if (effectType === 'net_trap' || effectType === 'freeze') {
        this.playTone(760, 260, 0.25, 'triangle', 0.13);
      } else if (effectType === 'jump_second' || effectType === 'surge') {
        this.playTone(260, 1180, 0.3, 'sine', 0.15);
      } else {
        this.playTone(580, 290, 0.2, 'triangle', 0.12);
      }
    }

    playExplosion() {
      this.playNoise(0.45, 0.24);
      this.playTone(140, 32, 0.42, 'sawtooth', 0.18);
    }

    playBombWhistle() {
      this.playTone(950, 260, 0.45, 'sine', 0.08);
    }

    playBoost() {
      this.playTone(180, 620, 0.28, 'sawtooth', 0.12);
      this.playNoise(0.25, 0.1);
    }

    playCountdown(isGo) {
      this.playTone(isGo ? 980 : 520, isGo ? 1180 : 520, isGo ? 0.32 : 0.16, 'triangle', 0.15);
    }

    playVictory() {
      const notes = [523, 659, 784, 1046];
      notes.forEach((n, idx) => {
        setTimeout(() => this.playTone(n, n, 0.24, 'triangle', 0.14), idx * 120);
      });
    }
  }

  global.BS_Sound = new SoundEngine();
})(window);
