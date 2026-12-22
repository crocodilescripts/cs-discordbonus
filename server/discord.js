const RES = GetCurrentResourceName();
const log = (...a) => console.log('^5[' + RES + ']^7', ...a);
const warn = (...a) => console.log('^3[' + RES + ']^7', ...a);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const TOKEN = GetConvar('cs_discordbonus_token', GetConvar('cs_discord_token', ''));
const GUILD = GetConvar('cs_discordbonus_guild', GetConvar('cs_discord_guild', ''));

let TAG = '';
let STATUSES = [];
let stopped = false, gatewayFailed = false;

const INTENTS = (1 << 0) | (1 << 1) | (1 << 8);
let attempts = 0;
let ws = null, hbTimer = null, retryTimer = null, seq = null, sessionId = null, resumeUrl = null, acked = true, ready = false;
const waiting = new Map();

const send = (op, d) => { if (ws && ws.readyState === 1) ws.send(JSON.stringify({ op, d })); };
const discordIdOf = (src) => { const id = GetPlayerIdentifierByType(String(src), 'discord'); const raw = id ? id.slice(8) : null; return raw && /^\d{17,20}$/.test(raw) ? raw : null; };

async function hasTag(discordId, tries = 2) {
  try {
    const r = await fetch('https://discord.com/api/v10/users/' + discordId, { headers: { Authorization: 'Bot ' + TOKEN } });
    if (r.status === 429 && tries > 0) {
      const j = await r.json().catch(() => ({}));
      await sleep(Math.min(10000, ((j.retry_after || 1) * 1000) | 0));
      return hasTag(discordId, tries - 1);
    }
    if (!r.ok) return false;
    const pg = (await r.json()).primary_guild;
    return !!(pg && pg.identity_enabled !== false && String(pg.identity_guild_id || '') === GUILD && String(pg.tag || '').toUpperCase() === TAG);
  } catch (e) {
    return false;
  }
}

function customStatus(p) {
  if (!p || p.status === 'offline') return '';
  const a = (p.activities || []).find((x) => x.type === 4);
  return a ? String(a.state || '').toLowerCase() : '';
}

function presencesOf(ids) {
  if (!ready || !ids.length) return Promise.resolve(new Map());
  return new Promise((resolve) => {
    const nonce = (Date.now() % 1e9).toString(36) + Math.random().toString(36).slice(2, 6);
    const job = { found: new Map() };
    job.done = () => { if (waiting.delete(nonce)) resolve(job.found); };
    waiting.set(nonce, job);
    send(8, { guild_id: GUILD, user_ids: ids, presences: true, nonce });
    setTimeout(job.done, 5000);
  });
}

function drop() {
  clearInterval(hbTimer);
  clearTimeout(retryTimer);
  ready = false;
  for (const job of waiting.values()) job.done();
}

function connect(resume) {
  if (stopped) return;
  ws = new WebSocket((resume && resumeUrl ? resumeUrl : 'wss://gateway.discord.gg') + '/?v=10&encoding=json');

  ws.onmessage = (ev) => {
    const raw = typeof ev.data === 'string' ? ev.data : '';
    if (raw.includes('"t":"PRESENCE_UPDATE"')) {
      const s = /"s":(\d+)/.exec(raw);
      if (s) seq = +s[1];
      return;
    }
    let m;
    try { m = JSON.parse(raw); } catch (e) { return; }
    if (m.s) seq = m.s;
    switch (m.op) {
      case 10:
        clearInterval(hbTimer);
        acked = true;
        hbTimer = setInterval(() => {
          if (!acked) { try { ws.close(4000); } catch (e) {} return; }
          acked = false;
          send(1, seq);
        }, m.d.heartbeat_interval);
        if (resume && sessionId) send(6, { token: TOKEN, session_id: sessionId, seq });
        else send(2, { token: TOKEN, intents: INTENTS, properties: { os: 'linux', browser: RES, device: RES } });
        break;
      case 11: acked = true; break;
      case 1: send(1, seq); break;
      case 7: try { ws.close(4000); } catch (e) {} break;
      case 9:
        if (!m.d) sessionId = null;
        setTimeout(() => { try { ws.close(4000); } catch (e) {} }, 2000);
        break;
      case 0:
        if (m.t === 'READY') { sessionId = m.d.session_id; resumeUrl = m.d.resume_gateway_url; ready = true; attempts = 0; log('connected as ' + m.d.user.username); }
        else if (m.t === 'RESUMED') { ready = true; attempts = 0; }
        else if (m.t === 'GUILD_MEMBERS_CHUNK') {
          const job = waiting.get(m.d.nonce);
          if (!job) break;
          (m.d.presences || []).forEach((p) => job.found.set(p.user.id, customStatus(p)));
          if (m.d.chunk_index + 1 >= m.d.chunk_count) job.done();
        }
        break;
    }
  };

  ws.onclose = (ev) => {
    drop();
    if (stopped) return;
    if ([4004, 4010, 4011, 4012, 4013, 4014].includes(ev.code)) gatewayFailed = true;
    if (ev.code === 4004) return warn('Discord refused the bot token. Put a valid one in server.cfg and restart the server the resource.');
    if (ev.code === 4014) return warn('Enable "Presence Intent" and "Server Members Intent" for the bot in the Discord Developer Portal, then restart the resource.');
    if (ev.code === 4010 || ev.code === 4011 || ev.code === 4012 || ev.code === 4013) return warn('Gateway error ' + ev.code);
    const canResume = !!sessionId && ev.code !== 4007 && ev.code !== 4009;
    if (!canResume) { sessionId = null; seq = null; }
    attempts++;
    const delay = Math.min(300000, 5000 * 2 ** Math.min(attempts - 1, 6)) + Math.floor(Math.random() * 2000);
    retryTimer = setTimeout(() => connect(canResume), delay);
  };
  ws.onerror = () => {};
}

exports('setup', (tagText, statusTexts) => {
  if (GetInvokingResource() && GetInvokingResource() !== RES) return false;
  TAG = String(tagText || '').toUpperCase();
  STATUSES = Object.values(statusTexts || {}).map((s) => String(s).toLowerCase().trim()).filter((s) => s.length > 0);
  if (!TOKEN || !GUILD) { warn('Set cs_discord_token and cs_discord_guild in server.cfg: the bonus is disabled.'); return false; }
  if (!TAG && !STATUSES.length) return warn('Both bonuses are off in config.lua.') || false;
  if (STATUSES.length) {
    if (typeof WebSocket !== 'function') warn('WebSocket not available (needs node_version 22): the status bonus is disabled.');
    else if (!ws) connect(false);
  }
  return true;
});

let busy = false;
exports('check', (sources) => {
  if (GetInvokingResource() && GetInvokingResource() !== RES) return false;
  if (busy || (!TAG && !STATUSES.length) || !TOKEN || !GUILD) return false;
  if (STATUSES.length && ws && !ready && !gatewayFailed) return false;
  busy = true;
  const list = [];
  (async () => {
    const seen = new Set();
    for (const src of Object.values(sources || {})) {
      const id = discordIdOf(src);
      if (id && seen.has(id)) { list.push({ src, discord: null }); continue; }
      if (id) seen.add(id);
      list.push({ src, discord: id });
    }
    const ids = list.filter((x) => x.discord).map((x) => x.discord);
    const statuses = new Map();
    if (STATUSES.length) {
      for (let i = 0; i < ids.length; i += 100) (await presencesOf(ids.slice(i, i + 100))).forEach((v, k) => statuses.set(k, v));
    }
    const out = [];
    for (const x of list) {
      if (!x.discord) { out.push({ src: x.src, tag: false, status: false }); continue; }
      const text = statuses.get(x.discord) || '';
      const tag = TAG ? await hasTag(x.discord) : false;
      out.push({ src: x.src, tag, status: STATUSES.some((s) => text.includes(s)) });
      if (TAG) await sleep(120);
    }
    busy = false;
    emit('cs-discordbonus:checked', out);
  })().catch(() => { busy = false; emit('cs-discordbonus:checked', list.map((x) => ({ src: x.src, failed: true }))); });
  return true;
});

on('onResourceStop', (name) => {
  if (name !== RES) return;
  stopped = true;
  drop();
  try { if (ws) ws.close(1000); } catch (e) {}
});
