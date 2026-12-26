
const http = require("http"), fs = require("fs"), path = require("path"), { spawn } = require("child_process");
const BASE = "/workspace/blackswan-racing-game";
const root = BASE + "/app/src/main/assets/www";
const mime = { ".html":"text/html",".js":"application/javascript",".css":"text/css",".glb":"model/gltf-binary",".hdr":"application/octet-stream",".wasm":"application/wasm",".jpg":"image/jpeg",".png":"image/png",".wav":"audio/wav" };
const server = http.createServer((req, res) => {
  const u = (req.url || "/").split("?")[0];
  const p = path.join(root, u === "/" ? "index.html" : u);
  if (!fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { "Content-Type": mime[path.extname(p).toLowerCase()] || "application/octet-stream" });
  fs.createReadStream(p).pipe(res);
});
server.listen(0, "127.0.0.1", async () => {
  const port = server.address().port, dbgPort = 19462;
  const chrome = spawn("/usr/bin/google-chrome", ["--headless=new","--no-sandbox","--enable-webgl","--ignore-gpu-blocklist","--use-gl=angle","--use-angle=swiftshader","--window-size=960,540","--remote-debugging-port="+dbgPort,"about:blank"], { stdio:"ignore" });
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  let wsUrl = null;
  for (let i=0;i<30;i++){ await sleep(300); try{ const l = await (await fetch("http://127.0.0.1:"+dbgPort+"/json")).json(); const pg = l.find(t=>t.type==="page"); if(pg){ wsUrl=pg.webSocketDebuggerUrl; break; } }catch(_){} }
  const ws = new WebSocket(wsUrl); await new Promise(r => ws.addEventListener("open", r));
  let id=1; const pending = new Map();
  ws.addEventListener("message", ev => { const m = JSON.parse(ev.data); if(m.id && pending.has(m.id)){ pending.get(m.id)(m.result); pending.delete(m.id); } });
  const send = (method, params={}) => new Promise(res => { const cid=id++; pending.set(cid, res); ws.send(JSON.stringify({id:cid,method,params})); });
  const ev = async (expression) => { const r = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true }); return r && r.result ? r.result.value : (r && r.exceptionDetails ? JSON.stringify(r.exceptionDetails) : undefined); };
  await send("Runtime.enable"); await send("Page.enable");
  await send("Page.addScriptToEvaluateOnNewDocument", { source: "document.addEventListener('DOMContentLoaded', () => { const C = window.BS_RacingEngine; if (C) { window.BS_RacingEngine = function(c, cb) { const inst = new C(c, cb); window.__engine = inst; return inst; }; window.BS_RacingEngine.prototype = C.prototype; } });" });
  await send("Page.navigate", { url: "http://127.0.0.1:" + port + "/index.html" });
  await sleep(3000);
  await ev("(()=>{ const s=document.getElementById('btn-splash-enter'); if(s)s.click(); setTimeout(()=>{ const g=document.getElementById('btn-guest'); if(g)g.click(); },150); })()");
  await sleep(1200);
  await ev("(()=>{ const b=Array.from(document.querySelectorAll('button')).find(x=>x.textContent.includes('START 3D RACE')); if(b)b.click(); })()");
  await sleep(3000);
  const info = await ev(`JSON.stringify((()=>{
    const e = window.__engine; if(!e) return 'no engine';
    const out = [];
    e.scene.traverse(o => {
      if (!o.isMesh) return;
      const b = new THREE.Box3().setFromObject(o);
      const sz = b.getSize(new THREE.Vector3());
      if (sz.z > 30 && sz.x > 8) {
        const m = o.material;
        out.push({geo:o.geometry.type, uuid:o.uuid.slice(0,4), name:o.name, vis:o.visible, parentVis:o.parent?o.parent.visible:null, pos:o.position.toArray().map(v=>+v.toFixed(1)), size:sz.toArray().map(v=>+v.toFixed(1)), color: m && m.color ? '#'+m.color.getHexString() : null, type: m && m.type, map: !!(m&&m.map), side: m&&m.side});
      }
    });
    return {groundVis: e.groundMesh && e.groundMesh.visible, fog: e.scene.fog && e.scene.fog.color.getHexString(), bg: e.scene.background && e.scene.background.isTexture, cam: e.camera.position.toArray().map(v=>+v.toFixed(2)), out};
  })())`);
  console.log(info);
  
  const hits = await ev(`JSON.stringify((()=>{
    const e = window.__engine;
    const rc = new THREE.Raycaster();
    const res = [];
    const pts = [[10,280],[40,280],[80,260],[120,250],[20,220],[200,200],[500,180]];
    const canvas = e.renderer.domElement;
    for (const [x,y] of pts) {
      const ndc = new THREE.Vector2((x/960)*2-1, -(y/453)*2+1);
      rc.setFromCamera(ndc, e.camera);
      const hs = rc.intersectObjects(e.scene.children, true).filter(h => h.object.visible).slice(0,3);
      res.push([x,y, hs.map(h => ({geo:h.object.geometry.type, color:h.object.material.color&&('#'+h.object.material.color.getHexString()), dist:+h.distance.toFixed(1), p:h.point.toArray().map(v=>+v.toFixed(1)), parent: h.object.parent && h.object.parent.type}))]);
    }
    return res;
  })())`);
  console.log(hits);

  ws.close(); chrome.kill(); server.close(); process.exit(0);
});
