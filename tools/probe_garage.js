
const http = require("http"), fs = require("fs"), path = require("path"), { spawn } = require("child_process");
const root = "/workspace/blackswan-racing-game/app/src/main/assets/www";
const mime = { ".html":"text/html",".js":"application/javascript",".css":"text/css",".glb":"model/gltf-binary",".hdr":"application/octet-stream",".wasm":"application/wasm",".jpg":"image/jpeg",".png":"image/png",".wav":"audio/wav" };
const server = http.createServer((req, res) => {
  const u = (req.url || "/").split("?")[0];
  const p = path.join(root, u === "/" ? "index.html" : u);
  if (!fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { "Content-Type": mime[path.extname(p).toLowerCase()] || "application/octet-stream" });
  fs.createReadStream(p).pipe(res);
});
server.listen(0, "127.0.0.1", async () => {
  const port = server.address().port, dbgPort = 19464;
  const chrome = spawn("/usr/bin/google-chrome", ["--headless=new","--no-sandbox","--enable-webgl","--ignore-gpu-blocklist","--use-gl=angle","--use-angle=swiftshader","--window-size=960,540","--remote-debugging-port="+dbgPort,"about:blank"], { stdio:"ignore" });
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  let wsUrl = null;
  for (let i=0;i<30;i++){ await sleep(300); try{ const l = await (await fetch("http://127.0.0.1:"+dbgPort+"/json")).json(); const pg = l.find(t=>t.type==="page"); if(pg){ wsUrl=pg.webSocketDebuggerUrl; break; } }catch(_){} }
  const ws = new WebSocket(wsUrl); await new Promise(r => ws.addEventListener("open", r));
  let id=1; const pending = new Map();
  ws.addEventListener("message", ev => { const m = JSON.parse(ev.data); if(m.id && pending.has(m.id)){ pending.get(m.id)(m.result); pending.delete(m.id); } });
  const send = (method, params={}) => new Promise(res => { const cid=id++; pending.set(cid, res); ws.send(JSON.stringify({id:cid,method,params})); });
  const ev = async (expression) => { const r = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true }); return r && r.result ? r.result.value : JSON.stringify(r); };
  await send("Runtime.enable"); await send("Page.enable");
  await send("Page.addScriptToEvaluateOnNewDocument", { source: "document.addEventListener('DOMContentLoaded', () => { const G = window.BS_GarageShowroom3D; if (G) { window.BS_GarageShowroom3D = function(c) { const inst = new G(c); window.__garage = inst; return inst; }; window.BS_GarageShowroom3D.prototype = G.prototype; } });" });
  await send("Page.navigate", { url: "http://127.0.0.1:" + port + "/index.html" });
  await sleep(3000);
  await ev("(()=>{ const s=document.getElementById('btn-splash-enter'); if(s)s.click(); setTimeout(()=>{ const g=document.getElementById('btn-guest'); if(g)g.click(); },150); })()");
  await sleep(1000);
  await ev("(()=>{ const b=Array.from(document.querySelectorAll('button')).find(x=>x.textContent.includes('3D Garage')); if(b)b.click(); })()");
  await sleep(2500);
  const info = await ev(`JSON.stringify((()=>{
    const g = window.__garage; if(!g) return 'no garage';
    const canvas = g.renderer.domElement;
    const rect = canvas.getBoundingClientRect();
    const rc = new THREE.Raycaster();
    const pts = [];
    // screenshot is 960x540? use canvas css
    return {rect:[rect.left, rect.top, rect.width, rect.height], canvas:[canvas.width, canvas.height], fog: g.scene.fog && g.scene.fog.density};
  })())`);
  console.log(info);
  // capture and also raycast using normalized coords estimated later
  const shot = Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64");
  fs.writeFileSync("/tmp/garage_probe.png", shot);
  ws.close(); chrome.kill(); server.close(); process.exit(0);
});
