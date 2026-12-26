// Blackswan Car Racing v2.0 - Main Application Controller (with Live 3D Garage & 3D Aiming Reticle)
(function (global) {
  'use strict';

  const STORAGE_KEY = 'blackswan_car_racing_v1';
  let state = loadState();
  let engine = null;
  let garage3d = null;
  let activeScreen = 'splash';
  let selectedRaceLevel = 1;
  let activeRoster = null;

  function defaultState() {
    return {
      signedUp: false,
      gmail: '',
      displayName: '',
      profileId: '',
      balance: 20000,
      completedLevels: 0,
      currentLevel: 1,
      ownedCars: ['bs_gt_starter'],
      selectedCarId: 'bs_gt_starter',
      carColor: '#b91c1c',
      upgrades: {
        bs_gt_starter: { speed: 0, engine: 0, transmission: 0, body: 0, color: 0 }
      },
      friends: [],
      referralsCount: 0,
      claimedTx: [],
      soundEnabled: true
    };
  }

  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = Object.assign(defaultState(), JSON.parse(raw));
        // Migrate old neon cyan starter paint to realistic Motorsport Crimson
        if (parsed.carColor === '#00f5ff') parsed.carColor = '#b91c1c';
        return parsed;
      }
    } catch (_) {}
    return defaultState();
  }

  function saveState() {
    try { localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); } catch (_) {}
  }

  function $(id) { return document.getElementById(id); }

  function showScreen(name) {
    if (activeScreen === 'garage' && name !== 'garage' && garage3d) {
      garage3d.stop();
    }
    activeScreen = name;
    document.querySelectorAll('.screen').forEach(s => s.classList.remove('active'));
    const el = $('screen-' + name);
    if (el) el.classList.add('active');
    if (name === 'hub') renderHub();
    else if (name === 'levels') renderLevels();
    else if (name === 'garage') renderGarage();
    else if (name === 'weapons') renderWeapons();
    else if (name === 'multiplayer') renderMultiplayer();
    else if (name === 'friends') renderFriends();
    else if (name === 'store') renderStore();
    else if (name === 'profile') renderProfile();
  }

  function getCarUpgrades(carId) {
    if (!state.upgrades[carId]) {
      state.upgrades[carId] = { speed: 0, engine: 0, transmission: 0, body: 0, color: 0 };
    }
    return state.upgrades[carId];
  }

  function getCurrentCarStats() {
    return global.BS_computeCarStats(state.selectedCarId, getCarUpgrades(state.selectedCarId));
  }

  function getRankAndStars() {
    const stars = Math.min(10, Math.floor(state.completedLevels / 10));
    const rankName = global.BS_RANKS[Math.min(global.BS_RANKS.length - 1, stars)];
    return { stars, rankName };
  }

  function updateSoundUI() {
    global.BS_Sound.setEnabled(state.soundEnabled);
    const label = state.soundEnabled ? '🔊 SOUND: ON' : '🔇 SOUND: OFF';
    const icon = state.soundEnabled ? '🔊' : '🔇';
    if ($('btn-hub-sound')) $('btn-hub-sound').textContent = icon;
    if ($('btn-toggle-sound')) $('btn-toggle-sound').textContent = label;
    if ($('btn-pause-sound')) $('btn-pause-sound').textContent = label;
  }

  // --- HUB ---
  function renderHub() {
    const { stars, rankName } = getRankAndStars();
    const lvlNum = Math.min(100, Math.max(1, selectedRaceLevel || state.currentLevel));
    selectedRaceLevel = lvlNum;
    const lvl = global.BS_LEVELS[lvlNum - 1];
    const stats = getCurrentCarStats();

    $('hub-profile-id').textContent = state.profileId || 'RACER';
    $('hub-rank-stars').textContent = rankName + ' • ⭐ ' + stars + '/10';
    $('hub-balance').textContent = global.BS_formatMoney(state.balance);
    $('hub-level-tag').textContent = 'STAGE ' + lvl.level + ' / 100 • ' + lvl.palette.name.toUpperCase();
    $('hub-level-name').textContent = lvl.name;
    $('hub-level-reward').textContent = 'Prize: ' + global.BS_formatMoney(global.BS_getLevelWinReward(lvl.level));
    $('hub-level-req').textContent = 'Req Mod Tier: ' + lvl.requiredModTier + ' (Yours: ' + stats.modTier + ')';

    let threat = 'Street Circuit';
    if (lvl.hasHelicopter) threat = '🚁 Police Heli + ' + lvl.policeClass.name;
    else if (lvl.hasPolice) threat = '🚨 Police: ' + lvl.policeClass.name;
    $('hub-level-threat').textContent = threat;

    const warn = $('hub-mod-warning');
    if (stats.modTier < lvl.requiredModTier) {
      warn.textContent = '⚠️ Car Mod Tier (' + stats.modTier + ') is below Stage ' + lvl.level + ' requirement (' + lvl.requiredModTier + '). Road weapons will NOT attach until you upgrade in 3D Garage.';
      warn.classList.remove('hidden');
    } else {
      warn.classList.add('hidden');
    }

    $('hub-store-badge').textContent = state.completedLevels >= 10 ? 'UNLOCKED' : 'Unlock Lv.10';
    updateSoundUI();
  }

  // --- 100 LEVELS ---
  function renderLevels() {
    const { stars } = getRankAndStars();
    $('levels-stars-count').textContent = '⭐ ' + stars + '/10';
    const grid = $('levels-grid');
    grid.innerHTML = '';
    const maxUnlocked = Math.min(100, state.completedLevels + 1);

    global.BS_LEVELS.forEach(lvl => {
      const unlocked = lvl.level <= maxUnlocked;
      const card = document.createElement('div');
      card.className = 'level-card' + (unlocked ? '' : ' locked') + (lvl.level === selectedRaceLevel ? ' current' : '');
      const icons = (lvl.hasHelicopter ? '🚁 ' : '') + (lvl.hasPolice ? '🚨 ' : '') + (lvl.starMilestone ? '⭐' : '');
      card.innerHTML =
        '<div class="row-between"><strong>Stage ' + lvl.level + '</strong><span>' + icons + '</span></div>' +
        '<div style="font-size:12px;font-weight:700;color:#f8fafc;">' + lvl.name + '</div>' +
        '<div class="muted" style="font-size:11px;">' + lvl.palette.name + ' • ' + global.BS_formatMoney(global.BS_getLevelWinReward(lvl.level)) + '</div>' +
        '<div class="muted" style="font-size:10px;">Req Mod Tier: ' + lvl.requiredModTier + ' • ' + lvl.newWeaponUnlock + '</div>';
      if (unlocked) {
        card.onclick = () => { selectedRaceLevel = lvl.level; showScreen('hub'); };
      }
      grid.appendChild(card);
    });
  }

  // --- LIVE 3D GARAGE ---
  function renderGarage() {
    $('garage-balance').textContent = global.BS_formatMoney(state.balance);
    const model = global.BS_CAR_MODELS.find(c => c.id === state.selectedCarId) || global.BS_CAR_MODELS[0];
    const upg = getCarUpgrades(model.id);
    const stats = global.BS_computeCarStats(model.id, upg);

    $('garage-car-name').textContent = model.name;
    $('garage-car-class').textContent = model.classLabel;
    $('garage-mod-tier').textContent = stats.modTier;

    ['torque', 'topSpeed', 'avgSpeed', 'booster'].forEach(k => {
      $('bar-' + k).style.width = stats[k] + '%';
      $('val-' + k).textContent = stats[k] + '%';
    });

    // Update Live 3D Showroom Turntable
    if (global.BS_GarageShowroom3D) {
      if (!garage3d) garage3d = new global.BS_GarageShowroom3D($('garage-3d-canvas'));
      garage3d.setCar(model, state.carColor, upg);
    }

    const colorsEl = $('garage-colors');
    colorsEl.innerHTML = '';
    global.BS_CAR_COLORS.forEach(c => {
      const dot = document.createElement('button');
      dot.className = 'color-dot' + (state.carColor === c.hex ? ' selected' : '');
      dot.style.background = c.hex;
      dot.title = c.name;
      dot.onclick = () => { state.carColor = c.hex; saveState(); renderGarage(); };
      colorsEl.appendChild(dot);
    });

    const upgEl = $('garage-upgrades');
    upgEl.innerHTML = '';
    global.BS_UPGRADE_PARTS.forEach(part => {
      const curLv = upg[part.id] || 0;
      const cost = global.BS_getUpgradeCost(part.id, curLv, model.baseTier);
      const isMax = curLv >= 25;
      const card = document.createElement('div');
      card.className = 'item-card';
      card.innerHTML =
        '<div><strong>' + part.icon + ' ' + part.name + ' (Lv.' + curLv + '/25)</strong>' +
        '<div class="muted" style="font-size:11px;">' + part.desc + '</div></div>';
      const btn = document.createElement('button');
      btn.textContent = isMax ? 'MAXED' : 'Upgrade ' + global.BS_formatMoney(cost);
      btn.disabled = isMax || state.balance < cost;
      if (btn.disabled) btn.style.opacity = '0.42';
      btn.onclick = () => {
        if (state.balance >= cost && curLv < 25) {
          state.balance -= cost;
          upg[part.id] = curLv + 1;
          saveState();
          global.BS_Sound.playPickup();
          renderGarage();
        }
      };
      card.appendChild(btn);
      upgEl.appendChild(card);
    });

    const carsEl = $('garage-cars-list');
    carsEl.innerHTML = '';
    global.BS_CAR_MODELS.forEach(car => {
      const owned = state.ownedCars.includes(car.id);
      const selected = state.selectedCarId === car.id;
      const card = document.createElement('div');
      card.className = 'item-card';
      card.innerHTML =
        '<div><strong>' + car.name + '</strong> <span class="badge">' + car.classLabel + '</span>' +
        '<div class="muted" style="font-size:11px;">Base Tier: ' + car.baseTier + ' • Max T:' + car.caps.torque + ' S:' + car.caps.topSpeed + ' A:' + car.caps.avgSpeed + ' B:' + car.caps.booster + '</div></div>';
      const btn = document.createElement('button');
      if (selected) {
        btn.textContent = 'EQUIPPED';
        btn.style.background = '#16a34a';
      } else if (owned) {
        btn.textContent = 'SELECT';
        btn.onclick = () => { state.selectedCarId = car.id; state.carColor = car.defaultColor; saveState(); renderGarage(); };
      } else {
        btn.textContent = 'BUY ' + global.BS_formatMoney(car.price);
        btn.disabled = state.balance < car.price;
        if (btn.disabled) btn.style.opacity = '0.42';
        btn.onclick = () => {
          if (state.balance >= car.price) {
            state.balance -= car.price;
            state.ownedCars.push(car.id);
            state.selectedCarId = car.id;
            state.carColor = car.defaultColor;
            saveState();
            global.BS_Sound.playVictory();
            renderGarage();
          }
        };
      }
      card.appendChild(btn);
      carsEl.appendChild(card);
    });
  }

  // --- 55 WEAPONS ---
  function renderWeapons() {
    const list = $('weapons-list');
    list.innerHTML = '';
    const maxUnlocked = Math.max(7, state.completedLevels + 1);
    global.BS_WEAPONS.forEach(w => {
      const card = document.createElement('div');
      card.className = 'weapon-card';
      const status = w.unlockLevel <= maxUnlocked ? '✅ Unlocked' : '🔒 Stage ' + w.unlockLevel;
      card.innerHTML =
        '<div class="row-between"><span style="font-size:20px;">' + w.icon + '</span><span style="font-size:10px;color:#f4a261;">' + status + '</span></div>' +
        '<strong style="color:#f8fafc;">' + w.name + '</strong>' +
        '<div class="muted" style="font-size:11px;">' + w.description + '</div>';
      list.appendChild(card);
    });
  }

  // --- 10-PLAYER MULTIPLAYER ---
  function renderMultiplayer() {
    const roster = global.BS_Multiplayer.getFilledRoster(10);
    const el = $('mp-roster');
    el.innerHTML = '';
    roster.forEach((p, idx) => {
      const slot = document.createElement('div');
      slot.className = 'roster-slot';
      slot.innerHTML =
        '<span style="width:10px;height:10px;border-radius:50%;background:' + p.carColor + ';display:inline-block;"></span>' +
        '<span>#' + (idx + 1) + ' ' + p.name + (p.isHuman ? ' (Live)' : ' (AI)') + '</span>';
      el.appendChild(slot);
    });
    $('mp-status').textContent = global.BS_Multiplayer.connected ? 'Online WS' : 'Instant 10P';
    if (global.BS_Multiplayer.roomCode) {
      $('mp-room-banner').textContent = 'ROOM CODE: ' + global.BS_Multiplayer.roomCode + ' • Share with up to 9 friends!';
      $('mp-room-banner').classList.remove('hidden');
    }
  }

  // --- FRIENDS & REFERRALS ---
  function renderFriends() {
    const link = 'https://www.blackswanofficial.xyz/?ref=' + encodeURIComponent(state.profileId || 'BSWAN');
    $('ref-link-box').textContent = link;
    const list = $('friends-list');
    list.innerHTML = '';
    if (!state.friends.length) {
      list.innerHTML = '<div class="muted">No friends added yet. Add a friend by their Profile ID above.</div>';
    } else {
      state.friends.forEach(fid => {
        const row = document.createElement('div');
        row.className = 'item-card';
        row.innerHTML = '<span>👤 <strong>' + fid + '</strong></span><span class="badge">Friend</span>';
        list.appendChild(row);
      });
    }
  }

  // --- WEB3 CRYPTO STORE ---
  function renderStore() {
    $('store-balance').textContent = global.BS_formatMoney(state.balance);
    const unlocked = state.completedLevels >= 10;
    $('store-locked-panel').classList.toggle('hidden', unlocked);
    $('store-unlocked-panel').classList.toggle('hidden', !unlocked);
    $('store-progress-txt').textContent = state.completedLevels + ' / 10';
    updateChainAddress();
    updateUsdPreview();
  }

  function updateChainAddress() {
    const cid = $('sel-chain').value;
    const chain = global.BS_CHAINS[cid];
    if (chain) $('store-deposit-addr').textContent = chain.address;
  }

  function updateUsdPreview() {
    const usd = Number($('inp-usd-amount').value || 0);
    const vd = global.BS_usdToVirtual(usd);
    $('store-virtual-preview').textContent = vd.toLocaleString() + ' Virtual Dollars';
  }

  // --- PROFILE & SETTINGS ---
  function renderProfile() {
    const { stars, rankName } = getRankAndStars();
    $('prof-gmail').textContent = state.gmail || 'Not signed in';
    $('prof-rank').textContent = 'Rank: ' + rankName + ' • ⭐ ' + stars + ' / 10 Stars (' + state.completedLevels + '/100 Stages)';
    $('inp-edit-id').value = state.profileId;
    updateSoundUI();

    const champPanel = $('champion-reward-panel');
    if (stars >= 10) {
      champPanel.classList.remove('hidden');
      $('champion-code').textContent = 'BSWAN-10STAR-' + (state.profileId || 'CHAMP').toUpperCase();
    } else {
      champPanel.classList.add('hidden');
    }
  }

  // --- START 3D RACE ---
  function launchRace(levelNum, customRoster) {
    selectedRaceLevel = Math.min(100, Math.max(1, levelNum));
    const lvl = global.BS_LEVELS[selectedRaceLevel - 1];
    const model = global.BS_CAR_MODELS.find(c => c.id === state.selectedCarId) || global.BS_CAR_MODELS[0];
    const stats = getCurrentCarStats();
    activeRoster = customRoster || global.BS_Multiplayer.getFilledRoster(10);

    $('modal-pause').classList.add('hidden');
    $('hud-track-name').textContent = 'Stage ' + lvl.level + ' • ' + lvl.name;
    showScreen('race');

    if (!engine) {
      engine = new global.BS_RacingEngine($('race-canvas'), {
        onHud: handleHud,
        onFinish: handleRaceFinish
      });
    }
    engine.startRace({
      levelObj: lvl,
      carModel: model,
      carColor: state.carColor,
      carStats: stats,
      roster: activeRoster,
      profileId: state.profileId,
      displayName: state.displayName
    });
  }

  function formatTime(sec) {
    const s = Math.max(0, Math.floor(sec));
    const m = Math.floor(s / 60);
    const r = s % 60;
    return (m < 10 ? '0' : '') + m + ':' + (r < 10 ? '0' : '') + r;
  }

  function ordinal(n) {
    if (n === 1) return '1st';
    if (n === 2) return '2nd';
    if (n === 3) return '3rd';
    return n + 'th';
  }

  function handleHud(h) {
    $('hud-pos').textContent = ordinal(h.position);
    $('hud-speed').textContent = h.speedKmh + ' KM/H';
    $('hud-progress-fill').style.width = Math.round(h.progress * 100) + '%';
    $('hud-timer').textContent = formatTime(h.elapsed);
    $('hud-hp').textContent = 'HULL ' + h.hp + '%';
    $('hud-boost-fill').style.width = Math.round(h.boostRatio * 100) + '%';

    const cd = $('hud-countdown');
    if (h.countdown > 0) {
      cd.classList.remove('hidden');
      cd.textContent = h.countdown > 0.6 ? String(Math.ceil(h.countdown - 0.5)) : 'GO!';
    } else {
      cd.classList.add('hidden');
    }

    // 3D-Projected Tactical Aiming Crosshair
    const ret = $('hud-reticle');
    if (h.showReticle) {
      ret.classList.remove('hidden');
      ret.style.left = Math.round((h.aimX || 0.5) * 100) + '%';
      ret.style.top = Math.round((h.aimY || 0.42) * 100) + '%';
      ret.classList.toggle('locked', !!h.lockedTarget);
      $('reticle-label').textContent = h.lockedTarget ? 'TARGET LOCKED' : 'AIM';
    } else {
      ret.classList.add('hidden');
    }

    const wp = $('hud-weapon-pill');
    if (h.weapon) {
      wp.classList.remove('hidden');
      $('hud-weapon-icon').textContent = h.weapon.icon;
      $('hud-weapon-name').textContent = h.weapon.name;
      $('hud-weapon-sec').textContent = Math.ceil(h.weaponTimer) + 's';
      $('hud-weapon-fill').style.width = Math.round((h.weaponTimer / (h.weapon.duration || 20)) * 100) + '%';
      $('btn-action').classList.toggle('locked', h.lockedTarget);
    } else {
      wp.classList.add('hidden');
      $('btn-action').classList.remove('locked');
    }

    const ban = $('hud-banner');
    if (h.bannerMsg) {
      ban.textContent = h.bannerMsg;
      ban.style.borderColor = h.bannerColor;
      ban.style.color = '#f8fafc';
      ban.classList.remove('hidden');
    } else {
      ban.classList.add('hidden');
    }
  }

  function handleRaceFinish(res) {
    const lvl = res.level;
    const fullReward = global.BS_getLevelWinReward(lvl.level);
    let earned = 0;
    let passed = false;

    if (!res.busted && res.position === 1) {
      earned = fullReward;
      passed = true;
    } else if (!res.busted && res.position <= 3) {
      earned = Math.round(fullReward * 0.45);
      passed = true;
    } else if (!res.busted) {
      earned = Math.round(fullReward * 0.15);
    }

    state.balance += earned;
    let starEarnedMsg = '';
    if (passed && lvl.level > state.completedLevels) {
      const oldStars = Math.floor(state.completedLevels / 10);
      state.completedLevels = lvl.level;
      state.currentLevel = Math.min(100, state.completedLevels + 1);
      const newStars = Math.floor(state.completedLevels / 10);
      if (newStars > oldStars) {
        starEarnedMsg = ' ⭐ RANK UP! Earned Star #' + newStars + ' (' + global.BS_RANKS[Math.min(9, newStars)] + ')!';
      }
    }
    saveState();

    showScreen('result');
    $('res-title').textContent = res.busted ? '🚨 BUSTED / WRECKED' : (res.position === 1 ? '🏆 1ST PLACE VICTORY' : '🏁 FINISHED ' + ordinal(res.position));
    $('res-subtitle').textContent = 'Time: ' + formatTime(res.elapsed) + ' • Takedowns: ' + res.koCount + ' • Earned: ' + global.BS_formatMoney(earned) + starEarnedMsg;

    global.BS_RacingEngine.renderWinnerPhoto($('winner-photo-canvas'), {
      carColor: state.carColor,
      position: res.position,
      playerName: state.displayName || state.profileId,
      levelNum: lvl.level,
      levelName: lvl.name
    });

    const nextNum = Math.min(100, passed ? lvl.level + 1 : lvl.level);
    selectedRaceLevel = nextNum;
    const nextLvl = global.BS_LEVELS[nextNum - 1];
    const stats = getCurrentCarStats();
    let prepHtml =
      '<strong>Next Circuit:</strong> Stage ' + nextLvl.level + ' — ' + nextLvl.name + ' (' + nextLvl.palette.name + ')<br/>' +
      '<strong>Weapon Unlock:</strong> ' + nextLvl.newWeaponUnlock + '<br/>' +
      '<strong>Required Car Mod Tier:</strong> ' + nextLvl.requiredModTier + ' (Your Tier: ' + stats.modTier + ')' +
      (stats.modTier < nextLvl.requiredModTier ? ' <span style="color:#f4a261;">— Upgrade in 3D Garage before racing!</span>' : ' <span style="color:#22c55e;">— Ready!</span>') + '<br/>' +
      '<strong>Pursuit Threat:</strong> ' + (nextLvl.hasHelicopter ? '🚁 Police Helicopter Bombs + ' + nextLvl.policeClass.name : (nextLvl.hasPolice ? '🚨 Police Chase (' + nextLvl.policeClass.name + ')' : 'Street Rivals'));
    if (state.completedLevels >= 100) {
      prepHtml += '<br/><strong style="color:#f4a261;">🏆 ALL 100 STAGES COMPLETE! Visit Profile to claim your 10-Star Congratulations Email Reward!</strong>';
    }
    $('res-prep-details').innerHTML = prepHtml;
  }

  // --- EVENT BINDINGS ---
  function bindEvents() {
    $('btn-splash-enter').onclick = () => {
      global.BS_Sound.init();
      showScreen(state.signedUp ? 'hub' : 'signup');
    };

    try {
      const params = new URLSearchParams(window.location.search);
      const ref = params.get('ref');
      if (ref && $('inp-ref-code')) $('inp-ref-code').value = ref;
    } catch (_) {}

    $('btn-signup-submit').onclick = () => {
      const gmail = $('inp-gmail').value.trim();
      const name = $('inp-name').value.trim() || 'BlackswanDriver';
      const pid = ($('inp-profile-id').value.trim() || ('BSWAN_' + Math.floor(1000 + Math.random() * 9000))).replace(/[^a-zA-Z0-9_-]/g, '');
      const ref = $('inp-ref-code').value.trim();

      if (!gmail || !gmail.includes('@') || !gmail.toLowerCase().endsWith('gmail.com')) {
        $('signup-err').textContent = 'Please enter a valid @gmail.com address.';
        return;
      }
      state.signedUp = true;
      state.gmail = gmail;
      state.displayName = name;
      state.profileId = pid;
      state.balance = 20000 + (ref ? 2000 : 0);
      if (ref && !state.friends.includes(ref)) state.friends.push(ref);
      saveState();
      global.BS_Sound.playVictory();
      showScreen('hub');
    };

    document.querySelectorAll('[data-nav]').forEach(btn => {
      btn.onclick = () => showScreen(btn.getAttribute('data-nav'));
    });
    document.querySelectorAll('[data-back]').forEach(btn => {
      btn.onclick = () => showScreen(btn.getAttribute('data-back'));
    });
    $('btn-open-profile').onclick = () => showScreen('profile');
    $('btn-race-now').onclick = () => launchRace(selectedRaceLevel);

    const toggleSound = () => {
      state.soundEnabled = !state.soundEnabled;
      saveState();
      updateSoundUI();
    };
    $('btn-hub-sound').onclick = toggleSound;
    $('btn-toggle-sound').onclick = toggleSound;
    $('btn-pause-sound').onclick = toggleSound;

    $('btn-save-id').onclick = () => {
      const newId = $('inp-edit-id').value.trim().replace(/[^a-zA-Z0-9_-]/g, '');
      if (newId.length < 3) {
        $('prof-id-msg').textContent = 'Profile ID must be at least 3 characters.';
        return;
      }
      state.profileId = newId;
      saveState();
      $('prof-id-msg').textContent = '✅ Unique Profile ID updated to ' + newId;
    };

    $('btn-claim-email').onclick = () => {
      const code = $('champion-code').textContent;
      const subject = encodeURIComponent('Blackswan Car Racing - 10-Star Grand Champion Reward Claim');
      const body = encodeURIComponent(
        'Congratulations!\n\nRacer Gmail: ' + state.gmail +
        '\nProfile ID: ' + state.profileId +
        '\nCompleted: 100 / 100 Stages (10 Stars)\nReward Claim Code: ' + code +
        '\n\nSponsored & Developed by Blackswan Team (www.blackswanofficial.xyz)'
      );
      const url = 'mailto:' + encodeURIComponent(state.gmail) + '?subject=' + subject + '&body=' + body;
      if (window.AndroidBridge && window.AndroidBridge.openExternalUrl) window.AndroidBridge.openExternalUrl(url);
      else window.open(url, '_blank');
    };

    $('btn-copy-ref').onclick = () => {
      const txt = $('ref-link-box').textContent;
      if (navigator.clipboard) navigator.clipboard.writeText(txt).catch(() => {});
      alert('Referral link copied! Share it to earn $2,000 per new player.');
    };
    $('btn-share-ref').onclick = () => {
      const txt = 'Join me in Blackswan Car Racing 3D (100 stages, 55 weapons, 10P multiplayer)! Use my link for a $2,000 bonus: ' + $('ref-link-box').textContent;
      if (window.AndroidBridge && window.AndroidBridge.shareText) {
        window.AndroidBridge.shareText('Blackswan Car Racing Invite', txt);
      } else if (navigator.share) {
        navigator.share({ title: 'Blackswan Car Racing 3D', text: txt }).catch(() => {});
      } else {
        alert(txt);
      }
    };
    $('btn-add-friend').onclick = () => {
      const fid = $('inp-friend-id').value.trim();
      if (fid && !state.friends.includes(fid)) {
        state.friends.push(fid);
        $('inp-friend-id').value = '';
        saveState();
        renderFriends();
      }
    };

    global.BS_Multiplayer.onUpdate = () => { if (activeScreen === 'multiplayer') renderMultiplayer(); };
    $('btn-mp-create').onclick = () => {
      global.BS_Multiplayer.setServerUrl($('inp-mp-url').value);
      global.BS_Multiplayer.createLocalLobby(state, selectedRaceLevel);
      renderMultiplayer();
    };
    $('btn-mp-join').onclick = () => {
      global.BS_Multiplayer.setServerUrl($('inp-mp-url').value);
      global.BS_Multiplayer.joinLobby($('inp-mp-code').value, state, selectedRaceLevel);
      renderMultiplayer();
    };
    $('btn-mp-start').onclick = () => {
      launchRace(selectedRaceLevel, global.BS_Multiplayer.getFilledRoster(10));
    };

    document.querySelectorAll('[data-wallet]').forEach(btn => {
      btn.onclick = async () => {
        const res = await global.BS_Web3Store.connectWallet(btn.getAttribute('data-wallet'));
        $('wallet-status').textContent = res.ok
          ? '✅ Connected: ' + res.wallet.providerName + ' (' + res.wallet.address + ')'
          : '⚠️ ' + res.error;
      };
    });
    $('sel-chain').onchange = updateChainAddress;
    $('inp-usd-amount').oninput = updateUsdPreview;
    $('btn-copy-addr').onclick = () => {
      const addr = $('store-deposit-addr').textContent;
      if (navigator.clipboard) navigator.clipboard.writeText(addr).catch(() => {});
      $('store-msg').textContent = '📋 Deposit address copied: ' + addr;
    };
    $('btn-verify-tx').onclick = async () => {
      $('store-msg').textContent = '⏳ Verifying transaction on-chain...';
      const chainId = $('sel-chain').value;
      const usd = $('inp-usd-amount').value;
      const hash = $('inp-tx-hash').value;
      const res = await global.BS_Web3Store.verifyOnChainTx(chainId, hash, usd, state.claimedTx);
      if (res.ok) {
        state.claimedTx.push(res.normKey);
        state.balance += res.virtualCredit;
        saveState();
        $('inp-tx-hash').value = '';
        $('store-balance').textContent = global.BS_formatMoney(state.balance);
        $('store-msg').textContent = '✅ Verified on ' + res.chainName + '! +' + res.virtualCredit.toLocaleString() + ' Virtual Dollars credited!';
        global.BS_Sound.playVictory();
      } else {
        $('store-msg').textContent = '❌ ' + res.error;
      }
    };

    const bindHold = (el, onDown, onUp) => {
      el.addEventListener('pointerdown', (e) => { e.preventDefault(); onDown(); });
      el.addEventListener('pointerup', (e) => { e.preventDefault(); onUp(); });
      el.addEventListener('pointerleave', onUp);
      el.addEventListener('pointercancel', onUp);
    };
    bindHold($('btn-steer-left'), () => { if (engine) engine.touchSteer = -1; }, () => { if (engine && engine.touchSteer < 0) engine.touchSteer = 0; });
    bindHold($('btn-steer-right'), () => { if (engine) engine.touchSteer = 1; }, () => { if (engine && engine.touchSteer > 0) engine.touchSteer = 0; });
    bindHold($('btn-boost'), () => { if (engine) engine.keys.boost = true; }, () => { if (engine) engine.keys.boost = false; });
    $('btn-action').addEventListener('pointerdown', (e) => {
      e.preventDefault();
      if (engine) engine.triggerAction();
    });

    window.addEventListener('keydown', (e) => {
      if (!engine || activeScreen !== 'race') return;
      if (e.key === 'ArrowLeft' || e.key === 'a') engine.keys.left = true;
      if (e.key === 'ArrowRight' || e.key === 'd') engine.keys.right = true;
      if (e.key === 'Shift' || e.key === 'ArrowUp') engine.keys.boost = true;
      if (e.key === ' ' || e.key === 'Enter') engine.triggerAction();
    });
    window.addEventListener('keyup', (e) => {
      if (!engine) return;
      if (e.key === 'ArrowLeft' || e.key === 'a') engine.keys.left = false;
      if (e.key === 'ArrowRight' || e.key === 'd') engine.keys.right = false;
      if (e.key === 'Shift' || e.key === 'ArrowUp') engine.keys.boost = false;
    });
    window.addEventListener('resize', () => {
      if (engine && activeScreen === 'race') engine.resize();
      if (garage3d && activeScreen === 'garage') garage3d.resize();
    });

    $('btn-pause').onclick = () => {
      if (engine) engine.setPaused(true);
      $('modal-pause').classList.remove('hidden');
    };
    $('btn-resume').onclick = () => {
      $('modal-pause').classList.add('hidden');
      if (engine) engine.setPaused(false);
    };
    $('btn-quit-race').onclick = () => {
      $('modal-pause').classList.add('hidden');
      if (engine) engine.stop();
      showScreen('hub');
    };
    $('btn-res-garage').onclick = () => showScreen('garage');
    $('btn-res-next').onclick = () => launchRace(selectedRaceLevel);
    $('btn-res-hub').onclick = () => showScreen('hub');

    global.onAndroidPause = () => {
      if (activeScreen === 'race' && engine && !engine.paused && !engine.finished) {
        engine.setPaused(true);
        $('modal-pause').classList.remove('hidden');
      }
    };
    global.onAndroidBack = () => {
      if (activeScreen === 'race') {
        if (engine && !engine.paused) {
          engine.setPaused(true);
          $('modal-pause').classList.remove('hidden');
          return true;
        }
        return true;
      }
      if (activeScreen !== 'hub' && activeScreen !== 'splash' && activeScreen !== 'signup') {
        showScreen('hub');
        return true;
      }
      return false;
    };
  }

  document.addEventListener('DOMContentLoaded', () => {
    bindEvents();
    updateSoundUI();
  });
})(window);
