
const http = require("http"), fs = require("fs"), path = require("path"), { spawn } = require("child_process");
const BASE = "/workspace/blackswan-racing-game";
const root = BASE + "/app/src/main/assets/www";
const mime = { ".html":"text/html",".js":"application/javascript",".css":"text/css",".glb":"model/gltf-binary",".hdr":"application/octet-stream",".wasm":"application/wasm",".jpg":"image/jpeg",".png":"image/png",".wav":"audio/wav" };
const server = http.createServer((req, res) => {
  const u = (req.url || "/").split("?")[0];
  if (u === "/favicon.ico") { res.writeHead(204); res.end(); return; }
  const p = path.join(root, u === "/" ? "index.html" : u);
  if (!fs.existsSync(p) || fs.statSync(p).isDirectory()) { console.log("404", u); res.writeHead(404); res.end(); return; }
  res.writeHead(200, { "Content-Type": mime[path.extname(p).toLowerCase()] || "application/octet-stream" });
  fs.createReadStream(p).pipe(res);
});
server.listen(0, "127.0.0.1", async () => {
  const port = server.address().port, dbgPort = 19461;
  const chrome = spawn("/usr/bin/google-chrome", ["--headless=new","--no-sandbox","--disable-gpu-sandbox","--enable-webgl","--ignore-gpu-blocklist","--use-gl=angle","--use-angle=swiftshader","--window-size=960,540","--remote-debugging-port="+dbgPort,"about:blank"], { stdio:"ignore" });
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  let wsUrl = null;
  for (let i=0;i<30;i++){ await sleep(300); try{ const l = await (await fetch("http://127.0.0.1:"+dbgPort+"/json")).json(); const pg = l.find(t=>t.type==="page"); if(pg){ wsUrl=pg.webSocketDebuggerUrl; break; } }catch(_){} }
  const ws = new WebSocket(wsUrl); await new Promise(r => ws.addEventListener("open", r));
  let id=1; const pending = new Map(); const errors = [];
  ws.addEventListener("message", ev => { const m = JSON.parse(ev.data); if(m.id && pending.has(m.id)){ pending.get(m.id)(m.result); pending.delete(m.id); }
    if(m.method === "Runtime.exceptionThrown") errors.push("EXC: " + (m.params.exceptionDetails.exception && m.params.exceptionDetails.exception.description || m.params.exceptionDetails.text));
    if(m.method === "Log.entryAdded" && m.params.entry.level === "error") errors.push("LOG: " + m.params.entry.text + " " + (m.params.entry.url||"")); });
  const send = (method, params={}) => new Promise(res => { const cid=id++; pending.set(cid, res); ws.send(JSON.stringify({id:cid,method,params})); });
  const ev = async (expression) => { const r = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true }); return r && r.result ? r.result.value : undefined; };
  await send("Runtime.enable"); await send("Log.enable"); await send("Page.enable");
  await send("Page.addScriptToEvaluateOnNewDocument", { source: "window.__cap = {}; const _RE = null; document.addEventListener('DOMContentLoaded', () => { const C = window.BS_RacingEngine; if (C) { window.BS_RacingEngine = function(c, cb) { const inst = new C(c, cb); window.__engine = inst; return inst; }; window.BS_RacingEngine.prototype = C.prototype; } const G = window.BS_GarageShowroom3D; if (G) { window.BS_GarageShowroom3D = function(c) { const inst = new G(c); window.__garage = inst; return inst; }; window.BS_GarageShowroom3D.prototype = G.prototype; } });" });
  await send("Page.navigate", { url: "http://127.0.0.1:" + port + "/index.html" });
  await sleep(3000);
  const shot = async (name) => fs.writeFileSync(BASE + "/output/" + name, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
  await shot("preview-v6-splash.png");
  await ev("(()=>{ const s=document.getElementById('btn-splash-enter'); if(s)s.click(); setTimeout(()=>{ const g=document.getElementById('btn-guest'); if(g)g.click(); },150); })()");
  await sleep(1200);
  await ev("(()=>{ const b=Array.from(document.querySelectorAll('button')).find(x=>x.textContent.includes('3D Garage')); if(b)b.click(); })()");
  await sleep(1500);
  console.log("color", "skip paint so preview has no spray smoke");
  await sleep(2500);
  console.log("garage", await ev("JSON.stringify((()=>{ const c=window.__garage && window.__garage.carMesh; if(!c) return null; const out=[]; c.traverse(o=>{ if(o.isMesh){ const b=new THREE.Box3().setFromObject(o); const sz=b.getSize(new THREE.Vector3()); if(sz.length()>3) out.push([o.name, o.parent&&o.parent.name, sz.toArray().map(v=>+v.toFixed(1))]); } }); return out.slice(0,15); })())"));
  await shot("preview-v6-garage.png");
  await ev("(()=>{ const bk=document.querySelector('#screen-garage button'); if(bk)bk.click(); setTimeout(()=>{ const b=Array.from(document.querySelectorAll('button')).find(x=>x.textContent.includes('START 3D RACE')); if(b)b.click(); },200); })()");
  await sleep(2600);
  console.log("race", await ev("JSON.stringify((()=>{const e=window.__engine; if(!e) return null; return {lvl:e.level.level, coastal: !!e.coastal, crowd: e.crowdStands.length, jets: !!(e.player.mesh.userData.jetPlumes), cd: e.countdown};})())"));
  await shot("preview-v6-race.png");
  // action: boost + rocket
  await sleep(2500);
  await ev("(()=>{ const e=window.__engine; if(!e) return; e.player.weapon = window.BS_WEAPONS[0]; e.player.isBoosting = true; e.player.speed = e.player.baseSpeed * 1.3; e.triggerAction(); })()");
  await sleep(450);
  await ev("(()=>{ const e=window.__engine; if(!e) return; e.player.isBoosting = true; })()");
  await sleep(250);
  await shot("preview-v6-action.png");
  console.log("ERRORS", errors.length, JSON.stringify(errors.slice(0, 10)));
  ws.close(); chrome.kill(); server.close(); process.exit(0);
});
