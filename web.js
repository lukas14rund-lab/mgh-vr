// Mitspielen nur mit Raumcode, ohne Anmeldung. Die Brillen verbinden sich direkt miteinander (WebRTC, PeerJS).
// Jeder Raum hat einen "Anker": Er kennt alle Spieler und stellt Neue vor. Fällt er aus, übernimmt ein anderer.
(() => {
  const PRE = 'mghvr1-', MAX = 10, STUMM = 8000, jetzt = () => performance.now();
  const lies = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch (e) { return d; } }, merk = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} };
  const zufall = n => [...crypto.getRandomValues(new Uint8Array(n))].map(x => (x % 36).toString(36)).join('');
  let ich = lies('mgh-id', null); if (typeof ich !== 'string' || !/^u_[a-z0-9]{16}$/.test(ich)) merk('mgh-id', ich = 'u_' + zufall(16));
  let chef = lies('mgh-chef', false) === true, admin = false, staff = new Map(lies('mgh-staff', [])); const staffHoerer = [], lobbyHoerer = [];
  const staffNeu = () => { const l = chef ? [...staff] : admin ? [[ich, 'ICH']] : []; staffHoerer.forEach(f => f({docs: l.map(([id, n]) => ({id, data: () => ({n})}))})); };
  // Banns: Jeder Bann trägt die Unterschrift des Chefs. Die Brillen geben ihn weiter und prüfen ihn, fälschen geht nicht
  const B_AUF = 'BDi7UCNLENxfKbILa68dwDlc0JTyaI03Uc7C4llgpEWMQaBoG5g7pQTZBNodEfhIp6X4q2NQWkma52K5YGp3QUM=', B_SALZ = 'd9aa88fa0e1cbf40b150d79f', B_IV = 'dZwNNPZcBenj4QsN', B_ZU = '', bin = t => Uint8Array.from(atob(t), x => x.charCodeAt(0)), b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))), EC = {name: 'ECDSA', namedCurve: 'P-256'}, SIG = {name: 'ECDSA', hash: 'SHA-256'};
  const banns = new Map(lies('mgh-bann', [])), bannHoerer = [], bannText = (i, b, z) => new TextEncoder().encode('mghbann|' + i + '|' + b + '|' + z), bannAuf = crypto.subtle.importKey('raw', bin(B_AUF), EC, false, ['verify']); let bannKey = lies('mgh-key', null);
  // Rollen: Der Owner unterschreibt, wer Admin ist (id, öffentlicher Schlüssel, Zeit). Leerer Schlüssel = kein Admin mehr
  const rollen = new Map(lies('mgh-rollen', [])), schluessel = new Map(), idOk = i => typeof i === 'string' && /^u_[a-z0-9]{16}$/.test(i), rollenText = (i, p, z) => new TextEncoder().encode('mghrolle|' + i + '|' + p + '|' + z), gabenText = (i, g, l, z) => new TextEncoder().encode('mghgabe|' + i + '|' + g + '|' + l + '|' + z), rolle = id => { const x = rollen.get(id)?.p; return x === 'CHEF' ? 'OWNER' : x ? 'ADMIN' : ''; };
  let mk = lies('mgh-mk', null), adminDa = false; const mkDa = (async () => { if (mk?.p && mk?.k) return; const k = await crypto.subtle.generateKey(EC, true, ['sign', 'verify']); merk('mgh-mk', mk = {p: b64(await crypto.subtle.exportKey('raw', k.publicKey)), k: b64(await crypto.subtle.exportKey('pkcs8', k.privateKey))}); })().catch(() => { mk = null; }), unterschrift = async (k, t) => b64(await crypto.subtle.sign(SIG, await crypto.subtle.importKey('pkcs8', bin(k), EC, false, ['sign']), t));
  const rollenPaket = () => [...rollen].map(([i, x]) => [i, x.p, x.z, x.s]);
  function rollenNeu() { const l = [...rollen].sort((p, q) => (q[1].p === 'CHEF') - (p[1].p === 'CHEF') || q[1].z - p[1].z).slice(0, 16); // Owner werden nie vergessen
    rollen.clear(); l.forEach(([k, v]) => rollen.set(k, v)); merk('mgh-rollen', l); adminPruefen(); [...bannHoerer].forEach(f => f()); }
  function adminPruefen() { const a = !!mk && rollen.get(ich)?.p === mk.p; if (a !== admin) { admin = a; staffNeu(); } }
  mkDa.then(adminPruefen);
  async function rolleSetzen(id, p) { if (!chef || !bannKey) return false; const z = Math.max(Date.now(), (rollen.get(id)?.z ?? 0) + 1), s = await unterschrift(bannKey, rollenText(id, p, z)); rollen.set(id, {p, z, s}); rollenNeu(); return true; }
  const chefRolle = () => { if (chef && bannKey && rollen.get(ich)?.p !== 'CHEF') rolleSetzen(ich, 'CHEF').catch(() => {}); };
  const inArbeit = new Set(); async function ausweis(id) { const p = schluessel.get(id); if (!chef || !bannKey || !p || !staff.has(id) || rolle(id) === 'OWNER' || rollen.get(id)?.p === p || inArbeit.has(id)) return; inArbeit.add(id); try { await rolleSetzen(id, p); } catch (e) {} inArbeit.delete(id); }
  async function rollenLesen(l) {
    if (!Array.isArray(l)) return; let neu = false;
    for (const x of l.slice(0, 16)) { if (!Array.isArray(x)) continue; const [i, p, z, s] = x; if (!idOk(i) || typeof p !== 'string' || p.length > 100 || !Number.isSafeInteger(z) || typeof s !== 'string' || s.length > 120 || !(z > (rollen.get(i)?.z ?? 0))) continue;
      try { if (!await crypto.subtle.verify(SIG, await bannAuf, bin(s), rollenText(i, p, z))) continue; } catch (e) { continue; } if (z > (rollen.get(i)?.z ?? 0)) { rollen.set(i, {p, z, s}); neu = true; } }
    if (neu) rollenNeu();
  }
  // Ein Bann vom Admin gilt nur, solange der Admin noch Admin ist, und nie gegen Owner oder Admins
  const bannGilt = (id, b) => rolle(id) !== 'OWNER' && !(id === ich && chef) && (!b.a || rolle(b.a) === 'ADMIN' && b.z > rollen.get(b.a).z && !rolle(id));
  const gebannt = id => { const b = banns.get(id); return b && b.b > Date.now() && bannGilt(id, b) ? b.b : 0; };
  // Ein laufender Bann vom Owner kann von keinem Admin geändert werden
  const bannVor = (n, a) => !a || (n.a && !a.a && a.b > Date.now() ? false : !n.a && a.a && n.b > Date.now() ? true : n.z > a.z);
  const bannMerken = () => { const alt = Date.now() - 4e10; const l = [...banns].filter(([, x]) => x.b > Date.now() || x.z > alt).sort((p, q) => q[1].z - p[1].z).slice(0, 32); banns.clear(); l.forEach(([k, v]) => banns.set(k, v)); merk('mgh-bann', l); };
  const bannPaket = () => [...banns].map(([i, x]) => x.a ? [i, x.b, x.z, x.s, x.a] : [i, x.b, x.z, x.s]);
  async function bannLesen(l) {
    if (!Array.isArray(l)) return; let neu = false;
    for (const x of l.slice(0, 40)) { if (!Array.isArray(x)) continue; const [i, b, z, s, a] = x; if (!idOk(i) || a !== undefined && (rolle(a) !== 'ADMIN' || z > Date.now() + 864e5) || !Number.isSafeInteger(b) || !Number.isSafeInteger(z) || typeof s !== 'string' || s.length > 120 || !bannVor({b, z, a}, banns.get(i)) || banns.get(i)?.s === s) continue;
      try { if (!await crypto.subtle.verify(SIG, a ? await crypto.subtle.importKey('raw', bin(rollen.get(a).p), EC, false, ['verify']) : await bannAuf, bin(s), bannText(i, b, z))) continue; } catch (e) { continue; } if (bannVor({b, z, a}, banns.get(i))) { banns.set(i, {b, z, s, a, n: banns.get(i)?.n}); neu = true; } }
    if (neu) { bannMerken(); [...bannHoerer].forEach(f => f()); }
  }
  const lesen = async m => { await rollenLesen(m.ct); await bannLesen(m.bn); };
  async function bannen(id, n, b) {
    const eigen = chef && bannKey; if (!eigen && !admin || rolle(id) === 'OWNER' || !eigen && rolle(id)) return false; const alt = banns.get(id); if (!eigen && alt && !alt.a && alt.b > Date.now()) return false;
    const z = Math.max(Date.now(), (alt?.z ?? 0) + 1, eigen ? 0 : rollen.get(ich).z + 1), s = await unterschrift(eigen ? bannKey : mk.k, bannText(id, b, z)); banns.set(id, {b, z, s, n, ...(eigen ? {} : {a: ich})}); bannMerken();
    if (eigen && b && staff.delete(id)) { merk('mgh-staff', [...staff]); await rolleSetzen(id, ''); staffNeu(); } [...bannHoerer].forEach(f => f()); return true; }
  // Geschenke vom Owner: Geld und Level, unterschrieben und jedes nur einmal gültig
  let gaben = [], gabeHoerer = null, gesehen = lies('mgh-gaben', []); if (!Array.isArray(gesehen)) gesehen = [];
  async function geben(id, g, l) { if (!chef || !bannKey) return false; const z = Date.now() * 1000 + Math.floor(Math.random() * 1000), s = await unterschrift(bannKey, gabenText(id, g, l, z)); return new Promise(ok => { const x = {z, p: [id, g, l, z, s], ok}; gaben.push(x); setTimeout(() => { if (gaben.includes(x)) { gaben = gaben.filter(y => y !== x); ok(false); } }, 12000); }); }
  async function gabenLesen(l) { if (!Array.isArray(l)) return; for (const x of l.slice(0, 5)) { if (!Array.isArray(x)) continue; const [i, g, lv, z, s] = x; if (i !== ich || ![g, lv, z].every(v => Number.isSafeInteger(v)) || z < 0 || typeof s !== 'string' || s.length > 120 || gesehen.includes(z) || gesehen.length > 49 && z < Math.min(...gesehen)) continue;
    try { if (!await crypto.subtle.verify(SIG, await bannAuf, bin(s), gabenText(i, g, lv, z))) continue; } catch (e) { continue; } if (gesehen.includes(z) || !gabeHoerer) continue; gesehen = [...gesehen, z].sort((p, q) => p - q).slice(-50); merk('mgh-gaben', gesehen); gabeHoerer(g, lv); } }
  const opt = () => ({debug: 0, ...(window.mghPeer || {})});
  const neuerPeer = id => new Promise((ja, nein) => { const p = id ? new Peer(id, opt()) : new Peer(opt()); const t = setTimeout(() => { p.destroy(); nein({code: 'zeit'}); }, 9000); const weg = e => { clearTimeout(t); p.destroy(); nein({code: e.type}); }; p.once('open', () => { clearTimeout(t); p.off('error', weg); p.on('error', () => {}); ja(p); }); p.on('error', weg); });

  // Reden: Wer sein Mikrofon erlaubt, schickt seine Stimme direkt an die anderen im Raum. Nur in Räumen mit Code, nichts wird gespeichert
  let mikro = null, mikroAn = true; const stimmen = new Map(), mikroHoerer = new Set();
  const sprache = {stimmen, hat: () => !!mikro, an: () => !!mikro && mikroAn, stumm: s => { mikroAn = !s; mikro?.getAudioTracks().forEach(t => { t.enabled = mikroAn; }); }, fragen: async () => { if (mikro) return true; try { const m = await navigator.mediaDevices.getUserMedia({audio: {echoCancellation: true, noiseSuppression: true, autoGainControl: true}}); mikro = m; mikroAn = true; m.getAudioTracks()[0].onended = () => { if (mikro === m) mikro = null; }; mikroHoerer.forEach(f => f()); return true; } catch (e) { return false; } }};

  async function raum(name) {
    const mein = await neuerPeer(), anker = PRE + name, leute = new Map(), hoerer = [], fehlt = []; let bnZeit = 0, gbZeit = 0, zu = false, ankerPeer = null, ankerConn = null, daten = {}, nr = 0, sucht = false; const ankerGaeste = new Set();
    const liste = () => [{peer: mein.id, by: ich, kind: 'viewer', isMe: true, sameTab: true, presence: daten}, ...[...leute].filter(([, l]) => l.by && l.d && !gebannt(l.by) && jetzt() - l.t < STUMM).map(([id, l]) => ({peer: id, by: l.by, kind: 'viewer', isMe: false, sameTab: false, presence: l.d}))];
    const melde = () => { if (zu) return; const peers = liste(); hoerer.forEach(f => f({peers})); lobbyHoerer.forEach(f => f({peers})); };
    const paket = () => ({by: ich, i: ++nr, d: daten});
    function dazu(c) {
      // Rufen sich zwei gleichzeitig an, gibt es zwei Leitungen. Beide gehören dann zum selben Spieler
      if (!c) return; const alt = leute.get(c.peer); if (zu || (alt ? alt.alle.length > 3 : leute.size >= MAX + 2)) return c.close(); const l = alt || {c, alle: [], by: null, d: null, i: 0, t: jetzt()}; l.alle.push(c); if (!alt) leute.set(c.peer, l);
      c.on('open', () => { if (!l.c.open) l.c = c; c.send({...paket(), bn: bannPaket(), ct: rollenPaket(), pk: mk?.p}); }); c.on('data', m => { if (!m || typeof m !== 'object' || typeof m.by !== 'string' || !/^u_[a-z0-9]{16}$/.test(m.by) || !(m.i > l.i) || !m.d || typeof m.d !== 'object') return; l.i = m.i; l.by = m.by; l.d = m.d; l.t = jetzt(); if (m.bn || m.ct) lesen(m); if (typeof m.pk === 'string' && m.pk.length < 100) { schluessel.set(l.by, m.pk); ausweis(l.by); } if (m.gb) gabenLesen(m.gb); if (Array.isArray(m.ga)) for (const x of gaben.filter(x => x.p[0] === l.by && m.ga.includes(x.z))) { gaben = gaben.filter(y => y !== x); x.ok(true); } if (gebannt(l.by)) return melde(); melde(); });
      const weg = () => { l.alle = l.alle.filter(x => x !== c); if (l.alle.length) { if (l.c === c) l.c = l.alle.find(x => x.open) || l.alle[0]; return; } rufWeg(l); stimmWeg(l); if (leute.get(c.peer) === l) { leute.delete(c.peer); melde(); } }; c.on('close', weg); c.on('error', weg);
    }
    // Jeder ruft mit seinem Mikrofon die anderen an, die anderen nehmen nur an
    const reden = !name.startsWith('oeffentlich'), rufWeg = l => { const r = l.ruf; l.ruf = null; r?.close(); }, stimmWeg = l => { const r = l.hoer; l.hoer = null; if (r && stimmen.get(r.peer) === l.strom) stimmen.delete(r.peer); r?.close(); };
    const rufen = () => { if (!reden || zu) return; for (const [id, l] of leute) { const ok = l.c.open && l.by && !gebannt(l.by); if (!ok) { if (l.ruf) rufWeg(l); if (l.hoer) stimmWeg(l); continue; } if (l.mikro !== mikro) { rufWeg(l); l.mikro = mikro; l.rufZeit = 0; } if (!mikro || l.ruf || jetzt() < (l.rufZeit || 0)) continue; const r = mein.call(id, mikro); if (!r) continue; l.ruf = r; l.rufZeit = jetzt() + 6000; const aus = () => { if (l.ruf === r) l.ruf = null; }; r.on('close', aus); r.on('error', aus); r.on('iceStateChanged', x => { if (x === 'failed') { aus(); r.close(); } }); } };
    mein.on('call', r => { const l = leute.get(r.peer); if (!reden || zu || !l?.by || gebannt(l.by)) return r.close(); stimmWeg(l); l.hoer = r; r.on('stream', st => { if (l.hoer === r) { l.strom = st; stimmen.set(r.peer, st); } }); const aus = () => { if (l.hoer === r) stimmWeg(l); }; r.on('close', aus); r.on('error', aus); r.answer(); }); mikroHoerer.add(rufen);
    const verbinde = ids => { for (const id of ids) if (typeof id === 'string' && id !== mein.id && !leute.has(id)) dazu(mein.connect(id, {serialization: 'json', reliable: false})); };
    const fehler = new Map(); mein.on('error', e => { const m = /peer (\S+)$/.exec(e.message || ''); if (e.type === 'peer-unavailable' && m) { fehler.get(m[1])?.(); leute.delete(m[1]); } });
    mein.on('connection', dazu); mein.on('disconnected', () => { if (!zu) setTimeout(() => { if (!zu && mein.disconnected && !mein.destroyed) mein.reconnect(); }, 2000); });
    // Beim Anker anklopfen: 'da', 'voll' oder 'keiner'
    const klopfe = () => new Promise(ok => { const c = mein.connect(anker, {serialization: 'json', reliable: true}); if (!c) return ok('stumm'); let fertig = false; const ende = x => { if (fertig) return; fertig = true; clearTimeout(t); fehler.delete(anker); if (x !== 'da') c.close(); ok(x); }, t = setTimeout(() => ende('stumm'), 9000); fehler.set(anker, () => ende('keiner'));
      c.on('data', async m => { c.zuletzt = jetzt(); if (m?.bn || m?.ct) await lesen(m); if (gebannt(ich)) return ende('bann'); if (m?.voll) return ende('voll'); if (Array.isArray(m?.leute)) { ankerConn = c; verbinde(m.leute.slice(0, MAX + 2)); ende('da'); } }); c.on('close', () => { if (ankerConn === c) ankerConn = null; ende('stumm'); }); c.on('error', () => ende('stumm')); });
    const uebernimm = async () => { const p = await neuerPeer(anker).catch(() => null); if (!p) return false; if (zu) { p.destroy(); return false; } ankerPeer = p;
      p.on('connection', c => c.on('open', () => { if (ankerGaeste.size + 1 >= MAX && !leute.has(c.peer)) { c.send({voll: 1, bn: bannPaket(), ct: rollenPaket()}); return setTimeout(() => c.close(), 500); } ankerGaeste.add(c); c.on('close', () => ankerGaeste.delete(c)); c.send({bn: bannPaket(), ct: rollenPaket(), leute: [mein.id, ...[...leute].filter(([, l]) => jetzt() - l.t < STUMM && !gebannt(l.by)).map(([id]) => id)]}); }));
      p.on('disconnected', () => { if (!zu && !p.destroyed) setTimeout(() => { if (!zu && p.disconnected && !p.destroyed) p.reconnect(); }, 2000); }); p.on('error', e => { if (e.type === 'unavailable-id' || e.type === 'network' && p.destroyed) { p.destroy(); if (ankerPeer === p) ankerPeer = null; } }); return true; };
    const suche = async () => { if (sucht || zu) return 'da'; sucht = true; try { const x = await klopfe(); return x === 'keiner' ? gebannt(ich) ? 'bann' : await uebernimm() ? 'da' : 'stumm' : x; } finally { sucht = false; } };
    // Neuer Bann: Trifft er mich, fliege ich raus. Sonst sofort allen weitersagen
    const bannNeu = () => { if (dabei && gebannt(ich)) { const f = [...fehlt]; raus(); return f.forEach(x => x({code: 'gebannt', bis: gebannt(ich)})); } bnZeit = 0; melde(); }; bannHoerer.push(bannNeu);
    const raus = () => { if (zu) return; zu = true; clearInterval(takt); hoerer.length = 0; bannHoerer.splice(bannHoerer.indexOf(bannNeu), 1); mikroHoerer.delete(rufen); for (const l of leute.values()) { rufWeg(l); stimmWeg(l); } ankerPeer?.destroy(); mein.destroy(); leute.clear(); };
    const takt = setInterval(() => { for (const [id, l] of [...leute]) if (jetzt() - l.t > 30000) { rufWeg(l); stimmWeg(l); [...l.alle].forEach(c => c.close()); leute.delete(id); } rufen(); melde(); if (ankerPeer) { const m = {leute: [mein.id, ...leute.keys()]}; ankerGaeste.forEach(c => c.open && c.send(m)); } else if (dabei && (!ankerConn || !ankerConn.open || jetzt() - (ankerConn.zuletzt || 0) > STUMM)) { ankerConn = null; suche(); } }, 1500 + Math.random() * 1000);
    let dabei = false, x; for (let i = 0; i < 3 && !zu; i++) { x = await suche(); if (x === 'da' || x === 'voll' || x === 'bann') break; await new Promise(r => setTimeout(r, 400 + Math.random() * 900)); }
    if (x !== 'da') { raus(); throw x === 'bann' ? {code: 'gebannt', bis: gebannt(ich)} : {code: x === 'voll' ? 'voll' : 'zeit'}; } dabei = true;
    addEventListener('pagehide', raus);
    return {name, presence: async d => { Object.assign(daten, d); const p = paket(), bn = jetzt() > bnZeit; if (bn) { bnZeit = jetzt() + 2000; p.bn = bannPaket(); p.ct = rollenPaket(); p.pk = mk?.p; } if (gaben.length && jetzt() > gbZeit) { gbZeit = jetzt() + 400; p.gb = gaben.slice(0, 5).map(x => x.p); } if (gesehen.length) p.ga = gesehen.slice(-4); for (const l of leute.values()) if (l.c.open && (bn || !gebannt(l.by)) && (l.c.dataChannel?.bufferedAmount || 0) < 20000) l.c.send(p); }, onPeers: (f, g) => { hoerer.push(f); if (g) fehlt.push(g); setTimeout(melde, 0); }, leave: async () => raus()};
  }
  const lobby = {onPeers: f => lobbyHoerer.push(f), join: async name => { if (name !== 'oeffentlich') return raum(name); for (let i = 1; ; i++) try { return await raum(name + '-' + i); } catch (e) { if (e?.code !== 'voll' || i > 7) throw e; } }};
  const db = {collection: () => ({onSnapshot: f => { staffHoerer.push(f); staffNeu(); }}), doc: p => { const id = p.split('/')[1], fertig = () => { merk('mgh-staff', [...staff]); staffNeu(); }; return {set: async d => { if (!chef || !bannKey) throw 0; staff.set(id, d.n); await ausweis(id); fertig(); }, delete: async () => { if (!chef || !bannKey) throw 0; staff.delete(id); await rolleSetzen(id, ''); fertig(); }}; }};
  window.claude = {use: async n => n === 'room' ? (window.Peer ? lobby : null) : n === 'user' ? {isOwner: async () => chef, id: async () => ich} : n === 'db' ? db : null};
  // Chef-Code: zurzeit abgeschaltet (PRUEF leer), kein Code passt. Wer schon Owner ist, bleibt es. Für einen neuen Code hier den Fingerabdruck und oben B_ZU neu eintragen
  const SALZ = '4cb65d23a71b973a8f07b8ef', PRUEF = '';
  chefRolle(); window.mghWeb = {sprache, rolle, geben, gabe: f => { gabeHoerer = f; }, bann: {setzen: bannen, bereit: () => chef ? !!bannKey : admin, liste: () => [...banns].filter(([id, x]) => x.b > Date.now() && bannGilt(id, x)).map(([id, x]) => ({id, n: x.n || 'SPIELER', bis: x.b}))}, chef: async code => { if (!PRUEF || code.length !== 8) return false; const e = new TextEncoder(), k = await crypto.subtle.importKey('raw', e.encode(code), 'PBKDF2', false, ['deriveBits']), b = await crypto.subtle.deriveBits({name: 'PBKDF2', hash: 'SHA-256', salt: e.encode(SALZ), iterations: 400000}, k, 256), h = [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join(''); if (h !== PRUEF) return false; try { const a = await crypto.subtle.deriveKey({name: 'PBKDF2', hash: 'SHA-256', salt: e.encode(B_SALZ), iterations: 400000}, await crypto.subtle.importKey('raw', e.encode(code), 'PBKDF2', false, ['deriveKey']), {name: 'AES-GCM', length: 256}, false, ['decrypt']); merk('mgh-key', bannKey = b64(await crypto.subtle.decrypt({name: 'AES-GCM', iv: bin(B_IV)}, a, bin(B_ZU)))); } catch (e) {} merk('mgh-chef', chef = true); chefRolle(); staffNeu(); return true; }};
})();
