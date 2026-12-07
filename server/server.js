// Overmatch relay: matchmaking + message forwarding for online TDM and Zone Control.
// The host (first player in a lobby) runs the real match; this only passes messages.
// Protocol (JSON text unless noted):
//   client -> relay  {t:"join", mode:"tdm"|"zone", name, tank, code?}  first message
//                    no code = quick match (any open public lobby of that mode);
//                    code:"new" = make a private room; code:"ABCD" = join that room
//   relay -> client  {t:"welcome", id, host, team, mode, bots, code, roster:[[id,name,team,tank]]}
//   relay -> all     {t:"joined", id, name, team, tank} / {t:"left", id} / {t:"lobby", bots, roster}
//   host  -> relay   {t:"bots", on:bool}   toggle filling empty slots with bots (lobby only)
//   host  -> relay   {t:"start"}           start (needs 2+ humans)
//   relay -> all     {t:"go", bots, roster}
//   relay -> all     {t:"end", why}
//   client-> relay   {t:"tank", tank}      change tank in the lobby
//   After "go": host traffic is forwarded untouched to every client; client traffic is wrapped
//   as {t:"c", from:id, d:"<original text>"} and sent to the host only.
const http = require("http");
const { WebSocketServer } = require("ws");

const PORT = process.env.PORT || 8080;
const MAX_HUMANS = 10; // 5v5
const MODES = ["tdm", "zone"];

let nextPeer = 1;
let nextLobby = 1;
const lobbies = new Map();

function send(ws, obj) {
  if (ws && ws.readyState === 1) ws.send(typeof obj === "string" ? obj : JSON.stringify(obj));
}
function roster(lb) {
  return [...lb.players.values()].map((p) => [p.id, p.name, p.team, p.tank]);
}
function broadcast(lb, obj, except) {
  const s = JSON.stringify(obj);
  for (const p of lb.players.values()) if (p.id !== except) send(p.ws, s);
}
function rebalance(lb) {
  // Alternate by join order so teams stay as even as possible (2 players = 1v1).
  let i = 0;
  for (const p of lb.players.values()) p.team = i++ % 2;
}
function newLobby(mode, code) {
  const lb = { id: nextLobby++, mode, host: 0, bots: true, players: new Map(), started: false, closed: false, code };
  lobbies.set(lb.id, lb);
  return lb;
}
function openLobby(mode) {
  for (const lb of lobbies.values())
    if (lb.mode === mode && !lb.code && !lb.started && !lb.closed && lb.players.size < MAX_HUMANS) return lb;
  return newLobby(mode, "");
}
// Room codes: 4 letters, no look-alikes (no I, O, 0, 1).
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ";
function freshCode() {
  for (;;) {
    let c = "";
    for (let i = 0; i < 4; i++) c += CODE_CHARS[Math.floor(Math.random() * CODE_CHARS.length)];
    if (![...lobbies.values()].some((lb) => lb.code === c)) return c;
  }
}
function roomLobby(code) {
  for (const lb of lobbies.values()) if (lb.code === code && !lb.closed) return lb;
  return null;
}
function closeLobby(lb, why) {
  if (lb.closed) return;
  lb.closed = true;
  for (const p of lb.players.values()) { send(p.ws, { t: "end", why }); p.lobby = null; }
  lobbies.delete(lb.id);
}

const server = http.createServer((req, res) => {
  res.writeHead(200, { "Content-Type": "text/plain", "Access-Control-Allow-Origin": "*" });
  let open = 0;
  for (const lb of lobbies.values()) if (!lb.started) open += lb.players.size;
  res.end(req.url === "/status" ? JSON.stringify({ lobbies: lobbies.size, waiting: open }) : "ok");
});
const wss = new WebSocketServer({ server, maxPayload: 256 * 1024 });

wss.on("connection", (ws) => {
  const me = { id: nextPeer++, ws, name: "Player", team: 0, tank: 0, lobby: null };
  ws.isAlive = true;
  ws.on("pong", () => (ws.isAlive = true));
  ws.on("message", (data, isBinary) => {
    if (!me.lobby) {
      let m;
      try { m = JSON.parse(data.toString()); } catch { return; }
      if (m.t !== "join" || !MODES.includes(m.mode)) return send(ws, { t: "err", why: "bad join" });
      let lb;
      const code = String(m.code || "").toUpperCase().slice(0, 8);
      if (code === "NEW") lb = newLobby(m.mode, freshCode());
      else if (code) {
        lb = roomLobby(code);
        if (!lb) return send(ws, { t: "err", why: "No room called " + code, fatal: true });
        if (lb.started) return send(ws, { t: "err", why: "That room's match has already started", fatal: true });
        if (lb.players.size >= MAX_HUMANS) return send(ws, { t: "err", why: "That room is full", fatal: true });
      } else lb = openLobby(m.mode);
      me.name = String(m.name || "Player").slice(0, 16);
      me.tank = Number(m.tank) | 0;
      me.lobby = lb;
      if (!lb.host) lb.host = me.id;
      lb.players.set(me.id, me);
      rebalance(lb);
      send(ws, { t: "welcome", id: me.id, host: lb.host, team: me.team, mode: lb.mode, bots: lb.bots, code: lb.code, roster: roster(lb) });
      broadcast(lb, { t: "lobby", host: lb.host, bots: lb.bots, roster: roster(lb) }, me.id);
      return;
    }
    const lb = me.lobby;
    if (!lb.started) {
      let m;
      try { m = JSON.parse(data.toString()); } catch { return; }
      if (m.t === "tank") { me.tank = Number(m.tank) | 0; }
      else if (me.id === lb.host && m.t === "bots") { lb.bots = !!m.on; }
      else if (me.id === lb.host && m.t === "start") {
        if (lb.players.size < 2) return send(ws, { t: "err", why: "Need at least 2 players" });
        lb.started = true;
        return broadcast(lb, { t: "go", bots: lb.bots, roster: roster(lb) });
      } else return;
      return broadcast(lb, { t: "lobby", host: lb.host, bots: lb.bots, roster: roster(lb) });
    }
    if (me.id === lb.host) {
      for (const p of lb.players.values())
        if (p.id !== me.id && p.ws.readyState === 1) p.ws.send(data, { binary: isBinary });
    } else {
      const h = lb.players.get(lb.host);
      if (h) send(h.ws, { t: "c", from: me.id, d: data.toString() });
    }
  });
  ws.on("close", () => {
    const lb = me.lobby;
    if (!lb) return;
    lb.players.delete(me.id);
    me.lobby = null;
    if (me.id === lb.host) return closeLobby(lb, "Host left the match");
    if (lb.players.size === 0) return closeLobby(lb, "empty");
    if (!lb.started) { rebalance(lb); broadcast(lb, { t: "lobby", host: lb.host, bots: lb.bots, roster: roster(lb) }); }
    else broadcast(lb, { t: "left", id: me.id });
  });
});
// Keep idle sockets alive through Render's proxy.
setInterval(() => {
  for (const ws of wss.clients) { if (!ws.isAlive) { ws.terminate(); continue; } ws.isAlive = false; ws.ping(); }
}, 25000);

server.listen(PORT, () => console.log("overmatch relay listening on " + PORT));
