// Mitspielen nur mit Raumcode, ohne Anmeldung. Die Brillen verbinden sich direkt miteinander (WebRTC, PeerJS).
// Jeder Raum hat einen "Anker": Er kennt alle Spieler und stellt Neue vor. Fällt er aus, übernimmt ein anderer.
(() => {
  const PRE = 'mghvr1-', MAX = 10, STUMM = 8000, jetzt = () => performance.now();
  const lies = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch (e) { return d; } }, merk = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} };
  const zufall = n => [...crypto.getRandomValues(new Uint8Array(n))].map(x => (x % 36).toString(36)).join('');
  let ich = lies('mgh-id', null); if (typeof ich !== 'string' || !/^u_[a-z0-9]{16}$/.test(ich)) merk('mgh-id', ich = 'u_' + zufall(16));
  let chef = lies('mgh-chef', false) === true, admin = lies('mgh-admin', false) === true, staff = new Map(lies('mgh-staff', [])); const staffHoerer = [], lobbyHoerer = [];
  const staffNeu = () => { const l = chef ? [...staff] : admin ? [[ich, 'ICH']] : []; staffHoerer.forEach(f => f({docs: l.map(([id, n]) => ({id, data: () => ({n})}))})); };
  // Banns: Jeder Bann trägt die Unterschrift des Chefs. Die Brillen geben ihn weiter und prüfen ihn, fälschen geht nicht
  const B_AUF = 'BDi7UCNLENxfKbILa68dwDlc0JTyaI03Uc7C4llgpEWMQaBoG5g7pQTZBNodEfhIp6X4q2NQWkma52K5YGp3QUM=', B_SALZ = 'd9aa88fa0e1cbf40b150d79f', B_IV = 'dZwNNPZcBenj4QsN', B_ZU = 'ldyKzQo/UzF0uI3+cFGrkesjn5dwmv7FV3VpVtNA9UJh+m2euW0PtR8R+pj2/5IK+gTfxZUAs6FSLEoJ1oSnpwTAaIfnA6sZ2irtYxwNZT9WN4qgc5n0K56kqAYOUISlwUAnF1hjkZ9BduNoSL0W5NpERASLyD+AmFcicLlfGmM/ZR6vlt+0v+jfbs4sv8Zqdkl+GpJ5F1+meQ==', bin = t => Uint8Array.from(atob(t), x => x.charCodeAt(0)), b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))), EC = {name: 'ECDSA', namedCurve: 'P-256'}, SIG = {name: 'ECDSA', hash: 'SHA-256'};
  const banns = new Map(lies('mgh-bann', [])), bannHoerer = [], bannText = (i, b, z) => new TextEncoder().encode('mghbann|' + i + '|' + b + '|' + z), bannAuf = crypto.subtle.importKey('raw', bin(B_AUF), EC, false, ['verify']); let bannKey = lies('mgh-key', null);
  const gebannt = id => { const b = banns.get(id); return b && b.b > Date.now() && !(id === ich && chef) ? b.b : 0; };
  const bannMerken = () => { const alt = Date.now() - 4e10; const l = [...banns].filter(([, x]) => x.b > Date.now() || x.z > alt).sort((p, q) => q[1].z - p[1].z).slice(0, 40); banns.clear(); l.forEach(([k, v]) => banns.set(k, v)); merk('mgh-bann', l); };
  const bannPaket = () => [...banns].map(([i, x]) => [i, x.b, x.z, x.s]);
  async function bannLesen(l) {
    if (!Array.isArray(l)) return; let neu = false;
    for (const x of l.slice(0, 40)) { if (!Array.isArray(x)) continue; const [i, b, z, s] = x; if (typeof i !== 'string' || !/^u_[a-z0-9]{16}$/.test(i) || !Number.isSafeInteger(b) || !Number.isSafeInteger(z) || typeof s !== 'string' || s.length > 120 || !(z > (banns.get(i)?.z ?? 0))) continue;
      try { if (!await crypto.subtle.verify(SIG, await bannAuf, bin(s), bannText(i, b, z))) continue; } catch (e) { continue; } if (z > (banns.get(i)?.z ?? 0)) { banns.set(i, {b, z, s, n: banns.get(i)?.n}); neu = true; } }
    if (neu) { bannMerken(); [...bannHoerer].forEach(f => f()); }
  }
  async function bannen(id, n, b) { if (!chef || !bannKey) return false; const z = Math.max(Date.now(), (banns.get(id)?.z ?? 0) + 1), k = await crypto.subtle.importKey('pkcs8', bin(bannKey), EC, false, ['sign']), s = b64(await crypto.subtle.sign(SIG, k, bannText(id, b, z))); banns.set(id, {b, z, s, n}); bannMerken(); if (b && staff.delete(id)) { merk('mgh-staff', [...staff]); staffNeu(); } [...bannHoerer].forEach(f => f()); return true; }
  const opt = () => ({debug: 0, ...(window.mghPeer || {})});
  const neuerPeer = id => new Promise((ja, nein) => { const p = id ? new Peer(id, opt()) : new Peer(opt()); const t = setTimeout(() => { p.destroy(); nein({code: 'zeit'}); }, 9000); const weg = e => { clearTimeout(t); p.destroy(); nein({code: e.type}); }; p.once('open', () => { clearTimeout(t); p.off('error', weg); p.on('error', () => {}); ja(p); }); p.on('error', weg); });

  async function raum(name) {
    const mein = await neuerPeer(), anker = PRE + name, leute = new Map(), hoerer = [], fehlt = []; let bnZeit = 0, zu = false, ankerPeer = null, ankerConn = null, daten = {}, nr = 0, sucht = false; const ankerGaeste = new Set();
    const liste = () => [{peer: mein.id, by: ich, kind: 'viewer', isMe: true, sameTab: true, presence: daten}, ...[...leute].filter(([, l]) => l.by && l.d && !gebannt(l.by) && jetzt() - l.t < STUMM).map(([id, l]) => ({peer: id, by: l.by, kind: 'viewer', isMe: false, sameTab: false, presence: l.d}))];
    const melde = () => { if (zu) return; const peers = liste(); hoerer.forEach(f => f({peers})); lobbyHoerer.forEach(f => f({peers})); };
    const paket = () => ({by: ich, i: ++nr, d: daten, ...(chef ? {ad: [...staff.keys()].slice(0, 50)} : {})});
    function dazu(c) {
      if (!c) return; if (zu || leute.size >= MAX + 2) return c.close(); const alt = leute.get(c.peer); if (alt && alt.c !== c && alt.c.open) return c.close(); const l = {c, by: null, d: null, i: 0, t: jetzt()}; leute.set(c.peer, l);
      c.on('open', () => c.send({...paket(), bn: bannPaket()})); c.on('data', m => { if (!m || typeof m !== 'object' || typeof m.by !== 'string' || !/^u_[a-z0-9]{16}$/.test(m.by) || !(m.i > l.i) || !m.d || typeof m.d !== 'object') return; l.i = m.i; l.by = m.by; l.d = m.d; l.t = jetzt(); if (m.bn) bannLesen(m.bn); if (gebannt(l.by)) return melde(); if (Array.isArray(m.ad) && !chef) { const a = m.ad.includes(ich); if (a !== admin) { merk('mgh-admin', admin = a); staffNeu(); } } melde(); });
      const weg = () => { if (leute.get(c.peer) === l) { leute.delete(c.peer); melde(); } }; c.on('close', weg); c.on('error', weg);
    }
    const verbinde = ids => { for (const id of ids) if (typeof id === 'string' && id !== mein.id && !leute.has(id)) dazu(mein.connect(id, {serialization: 'json', reliable: false})); };
    const fehler = new Map(); mein.on('error', e => { const m = /peer (\S+)$/.exec(e.message || ''); if (e.type === 'peer-unavailable' && m) { fehler.get(m[1])?.(); leute.delete(m[1]); } });
    mein.on('connection', dazu); mein.on('disconnected', () => { if (!zu) setTimeout(() => { if (!zu && mein.disconnected && !mein.destroyed) mein.reconnect(); }, 2000); });
    // Beim Anker anklopfen: 'da', 'voll' oder 'keiner'
    const klopfe = () => new Promise(ok => { const c = mein.connect(anker, {serialization: 'json', reliable: true}); if (!c) return ok('stumm'); let fertig = false; const ende = x => { if (fertig) return; fertig = true; clearTimeout(t); fehler.delete(anker); if (x !== 'da') c.close(); ok(x); }, t = setTimeout(() => ende('stumm'), 9000); fehler.set(anker, () => ende('keiner'));
      c.on('data', async m => { c.zuletzt = jetzt(); if (m?.bn) await bannLesen(m.bn); if (gebannt(ich)) return ende('bann'); if (m?.voll) return ende('voll'); if (Array.isArray(m?.leute)) { ankerConn = c; verbinde(m.leute.slice(0, MAX + 2)); ende('da'); } }); c.on('close', () => { if (ankerConn === c) ankerConn = null; ende('stumm'); }); c.on('error', () => ende('stumm')); });
    const uebernimm = async () => { const p = await neuerPeer(anker).catch(() => null); if (!p) return false; if (zu) { p.destroy(); return false; } ankerPeer = p;
      p.on('connection', c => c.on('open', () => { if (ankerGaeste.size + 1 >= MAX && !leute.has(c.peer)) { c.send({voll: 1, bn: bannPaket()}); return setTimeout(() => c.close(), 500); } ankerGaeste.add(c); c.on('close', () => ankerGaeste.delete(c)); c.send({bn: bannPaket(), leute: [mein.id, ...[...leute].filter(([, l]) => jetzt() - l.t < STUMM && !gebannt(l.by)).map(([id]) => id)]}); }));
      p.on('disconnected', () => { if (!zu && !p.destroyed) setTimeout(() => { if (!zu && p.disconnected && !p.destroyed) p.reconnect(); }, 2000); }); p.on('error', e => { if (e.type === 'unavailable-id' || e.type === 'network' && p.destroyed) { p.destroy(); if (ankerPeer === p) ankerPeer = null; } }); return true; };
    const suche = async () => { if (sucht || zu) return 'da'; sucht = true; try { const x = await klopfe(); return x === 'keiner' ? gebannt(ich) ? 'bann' : await uebernimm() ? 'da' : 'stumm' : x; } finally { sucht = false; } };
    // Neuer Bann: Trifft er mich, fliege ich raus. Sonst sofort allen weitersagen
    const bannNeu = () => { if (dabei && gebannt(ich)) { const f = [...fehlt]; raus(); return f.forEach(x => x({code: 'gebannt', bis: gebannt(ich)})); } bnZeit = 0; melde(); }; bannHoerer.push(bannNeu);
    const raus = () => { if (zu) return; zu = true; clearInterval(takt); hoerer.length = 0; bannHoerer.splice(bannHoerer.indexOf(bannNeu), 1); ankerPeer?.destroy(); mein.destroy(); leute.clear(); };
    const takt = setInterval(() => { for (const [id, l] of [...leute]) if (jetzt() - l.t > 30000) { l.c.close(); leute.delete(id); } melde(); if (ankerPeer) { const m = {leute: [mein.id, ...leute.keys()]}; ankerGaeste.forEach(c => c.open && c.send(m)); } else if (dabei && (!ankerConn || !ankerConn.open || jetzt() - (ankerConn.zuletzt || 0) > STUMM)) { ankerConn = null; suche(); } }, 1500 + Math.random() * 1000);
    let dabei = false, x; for (let i = 0; i < 3 && !zu; i++) { x = await suche(); if (x === 'da' || x === 'voll' || x === 'bann') break; await new Promise(r => setTimeout(r, 400 + Math.random() * 900)); }
    if (x !== 'da') { raus(); throw x === 'bann' ? {code: 'gebannt', bis: gebannt(ich)} : {code: x === 'voll' ? 'voll' : 'zeit'}; } dabei = true;
    addEventListener('pagehide', raus);
    return {name, presence: async d => { Object.assign(daten, d); const p = paket(), bn = banns.size && jetzt() > bnZeit; if (bn) { bnZeit = jetzt() + 2000; p.bn = bannPaket(); } for (const l of leute.values()) if (l.c.open && (bn || !gebannt(l.by)) && (l.c.dataChannel?.bufferedAmount || 0) < 20000) l.c.send(p); }, onPeers: (f, g) => { hoerer.push(f); if (g) fehlt.push(g); setTimeout(melde, 0); }, leave: async () => raus()};
  }
  const lobby = {onPeers: f => lobbyHoerer.push(f), join: async name => { if (name !== 'oeffentlich') return raum(name); for (let i = 1; ; i++) try { return await raum(name + '-' + i); } catch (e) { if (e?.code !== 'voll' || i > 7) throw e; } }};
  const db = {collection: () => ({onSnapshot: f => { staffHoerer.push(f); staffNeu(); }}), doc: p => { const id = p.split('/')[1], fertig = () => { merk('mgh-staff', [...staff]); staffNeu(); }; return {set: async d => { if (!chef) throw 0; staff.set(id, d.n); fertig(); }, delete: async () => { if (!chef) throw 0; staff.delete(id); fertig(); }}; }};
  window.claude = {use: async n => n === 'room' ? (window.Peer ? lobby : null) : n === 'user' ? {isOwner: async () => chef, id: async () => ich} : n === 'db' ? db : null};
  // Chef-Code: Im Spiel steht nur der Fingerabdruck, nie der Code selbst
  const SALZ = '4cb65d23a71b973a8f07b8ef', PRUEF = '83e63259e195bb2a6865b3a5f94e0949b0bd2d181212f1329d1170b0d18c5298';
  window.mghWeb = {bann: {setzen: bannen, bereit: () => chef && !!bannKey, liste: () => [...banns].filter(([, x]) => x.b > Date.now()).map(([id, x]) => ({id, n: x.n || 'SPIELER', bis: x.b}))}, chef: async code => { if (code.length !== 8) return false; const e = new TextEncoder(), k = await crypto.subtle.importKey('raw', e.encode(code), 'PBKDF2', false, ['deriveBits']), b = await crypto.subtle.deriveBits({name: 'PBKDF2', hash: 'SHA-256', salt: e.encode(SALZ), iterations: 400000}, k, 256), h = [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join(''); if (h !== PRUEF) return false; try { const a = await crypto.subtle.deriveKey({name: 'PBKDF2', hash: 'SHA-256', salt: e.encode(B_SALZ), iterations: 400000}, await crypto.subtle.importKey('raw', e.encode(code), 'PBKDF2', false, ['deriveKey']), {name: 'AES-GCM', length: 256}, false, ['decrypt']); merk('mgh-key', bannKey = b64(await crypto.subtle.decrypt({name: 'AES-GCM', iv: bin(B_IV)}, a, bin(B_ZU)))); } catch (e) {} merk('mgh-chef', chef = true); staffNeu(); return true; }};
})();
