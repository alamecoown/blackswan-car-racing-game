
const fs=require("fs");
const b = fs.readFileSync("/workspace/blackswan-racing-game/app/src/main/assets/www/models/ferrari.glb");
const len = b.readUInt32LE(12);
const j = JSON.parse(b.slice(20, 20+len).toString());
console.log(JSON.stringify(j.nodes.filter(n=>n.scale||n.rotation||n.matrix).slice(0,8)));
console.log("scene roots", JSON.stringify(j.scenes), "root", JSON.stringify(j.nodes[j.scenes[0].nodes[0]]));
