// Blackswan Car Racing - 10-Player Online Multiplayer WebSocket Server
'use strict';

const WebSocket = require('ws');
const PORT = Number(process.env.PORT || 8080);
const MAX_PLAYERS_PER_ROOM = 10;

const rooms = new Map(); // roomCode -> { level, clients: Map<ws, player> }
const wss = new WebSocket.Server({ port: PORT });

function broadcastRoom(roomCode, payload, excludeWs) {
  const room = rooms.get(roomCode);
  if (!room) return;
  const data = JSON.stringify(payload);
  for (const client of room.clients.keys()) {
    if (client !== excludeWs && client.readyState === WebSocket.OPEN) {
      client.send(data);
    }
  }
}

function broadcastRoomState(roomCode) {
  const room = rooms.get(roomCode);
  if (!room) return;
  const players = Array.from(room.clients.values());
  broadcastRoom(roomCode, { type: 'room_state', roomCode, level: room.level, players });
}

wss.on('connection', (ws) => {
  let joinedRoom = null;

  ws.on('message', (raw) => {
    let msg;
    try { msg = JSON.parse(raw.toString()); } catch (_) { return; }

    if (msg.type === 'create_room' || msg.type === 'join_room') {
      const code = String(msg.roomCode || '').trim().toUpperCase() || ('BS-' + Math.random().toString(36).slice(2, 6).toUpperCase());
      if (!rooms.has(code)) {
        rooms.set(code, { level: Number(msg.level) || 1, clients: new Map() });
      }
      const room = rooms.get(code);
      if (room.clients.size >= MAX_PLAYERS_PER_ROOM) {
        ws.send(JSON.stringify({ type: 'error', message: 'Room is full (max 10 players).' }));
        return;
      }
      joinedRoom = code;
      room.clients.set(ws, {
        id: String(msg.player?.id || ('P_' + Math.floor(Math.random() * 9999))),
        name: String(msg.player?.name || 'Racer'),
        carColor: String(msg.player?.carColor || '#00f5ff'),
        ready: true
      });
      broadcastRoomState(code);
    } else if (msg.type === 'start_race' && joinedRoom) {
      const room = rooms.get(joinedRoom);
      if (room) broadcastRoom(joinedRoom, { type: 'race_start', level: room.level });
    } else if (msg.type === 'pos_update' && joinedRoom) {
      broadcastRoom(joinedRoom, msg, ws);
    }
  });

  ws.on('close', () => {
    if (joinedRoom && rooms.has(joinedRoom)) {
      const room = rooms.get(joinedRoom);
      room.clients.delete(ws);
      if (room.clients.size === 0) rooms.delete(joinedRoom);
      else broadcastRoomState(joinedRoom);
    }
  });
});

console.log(`[Blackswan Multiplayer] WebSocket server listening on ws://0.0.0.0:${PORT} (max ${MAX_PLAYERS_PER_ROOM} players/room)`);
