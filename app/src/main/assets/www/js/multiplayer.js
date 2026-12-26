// Blackswan Car Racing - 10-Player Online Multiplayer Client (WebSocket + AI Bot Backfill)
(function (global) {
  'use strict';

  class MultiplayerClient {
    constructor() {
      this.ws = null;
      this.connected = false;
      this.roomCode = null;
      this.players = []; // up to 10 slots
      this.serverUrl = 'wss://blackswan-racing-mp.example.com';
      this.onUpdate = null;
      this.onStartRace = null;
      this.onRemoteState = null;
    }

    setServerUrl(url) {
      if (url && url.trim()) this.serverUrl = url.trim();
    }

    createLocalLobby(playerProfile, levelNum) {
      this.roomCode = 'BS-' + Math.random().toString(36).substring(2, 6).toUpperCase();
      this.players = [
        {
          id: playerProfile.profileId,
          name: playerProfile.displayName || playerProfile.profileId,
          carColor: playerProfile.carColor,
          isHuman: true,
          isSelf: true,
          ready: true
        }
      ];
      this.tryConnectWebSocket(playerProfile, levelNum, 'create');
      this.emitUpdate();
      return this.roomCode;
    }

    joinLobby(roomCode, playerProfile, levelNum) {
      this.roomCode = String(roomCode || '').trim().toUpperCase() || ('BS-' + Math.floor(1000 + Math.random() * 9000));
      this.players = [
        {
          id: playerProfile.profileId,
          name: playerProfile.displayName || playerProfile.profileId,
          carColor: playerProfile.carColor,
          isHuman: true,
          isSelf: true,
          ready: true
        }
      ];
      this.tryConnectWebSocket(playerProfile, levelNum, 'join');
      this.emitUpdate();
      return this.roomCode;
    }

    tryConnectWebSocket(playerProfile, levelNum, action) {
      this.disconnect();
      if (!this.serverUrl || this.serverUrl.includes('example.com')) {
        // Offline / instant bot-backfill ready mode unless user configures their hosted WS server URL
        this.connected = false;
        this.emitUpdate();
        return;
      }
      try {
        const ws = new WebSocket(this.serverUrl);
        this.ws = ws;
        ws.onopen = () => {
          this.connected = true;
          ws.send(JSON.stringify({
            type: action === 'create' ? 'create_room' : 'join_room',
            roomCode: this.roomCode,
            level: levelNum,
            player: {
              id: playerProfile.profileId,
              name: playerProfile.displayName || playerProfile.profileId,
              carColor: playerProfile.carColor
            }
          }));
          this.emitUpdate();
        };
        ws.onmessage = (ev) => {
          try {
            const msg = JSON.parse(ev.data);
            if (msg.type === 'room_state') {
              this.roomCode = msg.roomCode;
              this.players = (msg.players || []).map(p => Object.assign({}, p, { isSelf: p.id === playerProfile.profileId, isHuman: true }));
              this.emitUpdate();
            } else if (msg.type === 'race_start' && this.onStartRace) {
              this.onStartRace(msg.level || levelNum);
            } else if (msg.type === 'pos_update' && this.onRemoteState) {
              this.onRemoteState(msg);
            }
          } catch (_) {}
        };
        ws.onerror = () => { this.connected = false; this.emitUpdate(); };
        ws.onclose = () => { this.connected = false; this.emitUpdate(); };
      } catch (_) {
        this.connected = false;
      }
    }

    sendPosition(profileId, dist, laneX, speed) {
      if (this.ws && this.connected && this.ws.readyState === 1) {
        try {
          this.ws.send(JSON.stringify({
            type: 'pos_update',
            roomCode: this.roomCode,
            id: profileId,
            dist,
            laneX,
            speed
          }));
        } catch (_) {}
      }
    }

    getFilledRoster(maxSlots) {
      const cap = maxSlots || 10;
      const botNames = [
        'NeonViper_PK', 'DubaiDrift99', 'TokyoApex', 'CyberGhost_X', 'TurboKhan',
        'MiamiBlitz', 'SeoulNitro', 'AlpsRacer', 'QuantumZ', 'BlackswanPro'
      ];
      const botColors = ['#ff007f', '#facc15', '#ef4444', '#a855f7', '#22c55e', '#f97316', '#38bdf8', '#ec4899', '#14b8a6', '#e2e8f0'];
      const list = this.players.slice(0, cap);
      let bIdx = 0;
      while (list.length < cap) {
        list.push({
          id: 'AI_' + (bIdx + 1),
          name: botNames[bIdx % botNames.length],
          carColor: botColors[bIdx % botColors.length],
          isHuman: false,
          isSelf: false,
          ready: true
        });
        bIdx++;
      }
      return list;
    }

    emitUpdate() {
      if (this.onUpdate) this.onUpdate({ connected: this.connected, roomCode: this.roomCode, players: this.players });
    }

    disconnect() {
      if (this.ws) {
        try { this.ws.close(); } catch (_) {}
        this.ws = null;
      }
      this.connected = false;
    }
  }

  global.BS_Multiplayer = new MultiplayerClient();
})(window);
