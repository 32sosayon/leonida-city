/* People (JS/three.js): equivalente de scripts/people.gd de leonida-city.
   Personajes PROCEDURALES (sin assets de GTA/Rockstar/Mojang): piel con textura (ruido + poros + pecas + bump),
   ojos, cejas, nariz, boca, orejas, pelo de MECHONES (cintas con gradiente raiz->punta), barba, ropa con tela,
   6 peinados y CRECIMIENTO del pelo por etapas. Requiere THREE global (r100+). Mira hacia -Z.
   API: People.build(root, spec) -> parts | People.randomSpec(rng) | People.setHairLen(parts, 0..1) | People.animate(parts, t, amp) */
(function (root, factory) { root.People = factory(root.THREE); })(typeof self !== 'undefined' ? self : this, function (THREE) {
  const SKINS = ['#f3d2b8', '#e0ac84', '#c68863', '#a5694a', '#7a4a33', '#523222'];
  const HAIRS = ['#17120f', '#3b2416', '#6b4423', '#a8742f', '#d8b66a', '#b8321f', '#6e6e78', '#2c4a9a'];
  const SHIRTS = ['#56cbbf', '#ff58b6', '#ffd23a', '#f0f0f0', '#9a7bff', '#ff7a5a', '#43d69a', '#2c2f44'];
  const PANTS = ['#26293d', '#3a4a6b', '#6b4f3a', '#2b2b2b', '#4d3a6b', '#7a7f8c'];
  const STYLES = ['corto', 'largo', 'mono', 'cresta', 'rapado', 'rizado'];
  const STAGES = 8;
  const TAU = Math.PI * 2;

  function rng32(seed) { let a = (seed >>> 0) || 1; return function () { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
  const dark = (c, a) => new THREE.Color(c.r * (1 - a), c.g * (1 - a), c.b * (1 - a));
  const light = (c, a) => new THREE.Color(c.r + (1 - c.r) * a, c.g + (1 - c.g) * a, c.b + (1 - c.b) * a);
  const tex = (cv, rep) => { const t = new THREE.CanvasTexture(cv); t.wrapS = t.wrapT = THREE.RepeatWrapping; if (rep) t.repeat.set(rep, rep); if (THREE.SRGBColorSpace) t.colorSpace = THREE.SRGBColorSpace; else if (THREE.sRGBEncoding) t.encoding = THREE.sRGBEncoding; return t; };

  function randomSpec(r) {
    const R = r || Math.random, pick = a => a[Math.floor(R() * a.length)];
    return { skin: pick(SKINS), hair_col: pick(HAIRS), style: pick(STYLES), hair_len: 0.2 + R() * 0.8, shirt: pick(SHIRTS), pants: pick(PANTS), beard: R() < 0.3, seed: Math.floor(R() * 2147483647) };
  }

  /* ---------- texturas procedurales (canvas) ---------- */
  const skinCache = {}; let fabricBump = null, hairTex = null;
  function skinTextures(hex) {
    if (skinCache[hex]) return skinCache[hex];
    const S = 128, c = new THREE.Color(hex), r = rng32(hex.charCodeAt(1) * 977 + hex.charCodeAt(3) * 31);
    const a = document.createElement('canvas'), b = document.createElement('canvas'); a.width = a.height = b.width = b.height = S;
    const x = a.getContext('2d'), y = b.getContext('2d'), id = x.createImageData(S, S), bd = y.createImageData(S, S);
    const lo = dark(c, .12), hi = light(c, .1), blush = new THREE.Color('#ff9a8a');
    // ruido de valor suave (dos octavas) para variacion de tono
    const g = []; for (let i = 0; i < 17 * 17; i++) g.push(r());
    const vn = (px, py, f) => { const fx = px / S * f, fy = py / S * f, ix = Math.floor(fx) % 16, iy = Math.floor(fy) % 16, tx = fx - Math.floor(fx), ty = fy - Math.floor(fy), u = tx * tx * (3 - 2 * tx), v = ty * ty * (3 - 2 * ty), G = (i, j) => g[(j % 16) * 17 + (i % 16)]; return (G(ix, iy) * (1 - u) + G(ix + 1, iy) * u) * (1 - v) + (G(ix, iy + 1) * (1 - u) + G(ix + 1, iy + 1) * u) * v; };
    const pores = []; for (let i = 0; i < 520; i++) pores.push([r() * S, r() * S, .8 + r() * .9]);
    const pr = new Float32Array(S * S);
    for (const [px, py, rad] of pores) for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const d = Math.hypot(dx, dy); if (d <= rad) pr[((Math.floor(py) + dy + S) % S) * S + (Math.floor(px) + dx + S) % S] += (1 - d / rad); }
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) {
      const n = vn(i, j, 4) * .6 + vn(i, j, 11) * .3 + vn(i, j, 23) * .1, p = pr[j * S + i], k = (j * S + i) * 4;
      const col = lo.clone().lerp(hi, n).lerp(blush, .08 * n); const pore = Math.min(1, p) * .22;
      id.data[k] = col.r * 255 * (1 - pore); id.data[k + 1] = col.g * 255 * (1 - pore); id.data[k + 2] = col.b * 255 * (1 - pore); id.data[k + 3] = 255;
      const bv = 255 * (.55 + n * .25 - Math.min(1, p) * .45); bd.data[k] = bd.data[k + 1] = bd.data[k + 2] = bv; bd.data[k + 3] = 255;
    }
    x.putImageData(id, 0, 0); y.putImageData(bd, 0, 0);
    x.fillStyle = 'rgba(120,60,40,.35)'; for (let i = 0; i < 40; i++) { x.beginPath(); x.arc(r() * S, r() * S, .7 + r() * .8, 0, TAU); x.fill(); } // pecas
    const m = new THREE.MeshStandardMaterial({ map: tex(a, 1), bumpMap: tex(b, 1), bumpScale: 0.12, roughness: .62, metalness: 0 });
    if (m.bumpMap && THREE.NoColorSpace) m.bumpMap.colorSpace = THREE.NoColorSpace;
    return skinCache[hex] = m;
  }
  function clothMaterial(hex) {
    if (!fabricBump) {
      const S = 64, cv = document.createElement('canvas'); cv.width = cv.height = S; const g = cv.getContext('2d'), r = rng32(5);
      for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) { const w = ((i + j) % 4 < 2 ? 150 : 110) + r() * 40; g.fillStyle = `rgb(${w},${w},${w})`; g.fillRect(i, j, 1, 1); }
      fabricBump = tex(cv, 3);
    }
    return new THREE.MeshStandardMaterial({ color: new THREE.Color(hex), roughness: .88, bumpMap: fabricBump, bumpScale: 0.08 });
  }
  const flat = (c, rough) => new THREE.MeshStandardMaterial({ color: new THREE.Color(c), roughness: rough == null ? .5 : rough });
  function hairMaterial() {
    if (!hairTex) {
      const S = 64, cv = document.createElement('canvas'); cv.width = cv.height = S; const g = cv.getContext('2d'), r = rng32(11);
      for (let i = 0; i < S; i++) { const v = 170 + r() * 85; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(i, 0, 1, S); }
      hairTex = tex(cv, 1);
    }
    return new THREE.MeshStandardMaterial({ vertexColors: true, map: hairTex, roughness: .35, metalness: .1, side: THREE.DoubleSide });
  }

  const box = (p, pos, sz, mat) => { const m = new THREE.Mesh(new THREE.BoxGeometry(sz[0], sz[1], sz[2]), mat); m.position.set(pos[0], pos[1], pos[2]); p.add(m); return m; };
  const ball = (p, pos, rad, mat, sq) => { const m = new THREE.Mesh(new THREE.SphereGeometry(rad, 16, 10), mat); m.position.set(pos[0], pos[1], pos[2]); if (sq) m.scale.set(sq[0], sq[1], sq[2]); p.add(m); return m; };

  function build(rootNode, spec) {
    while (rootNode.children.length) rootNode.remove(rootNode.children[0]);
    const skin = skinTextures(spec.skin), shirt = clothMaterial(spec.shirt), pants = clothMaterial(spec.pants);
    const parts = { spec };
    box(rootNode, [0, .22, 0], [.58, .66, .3], shirt);
    box(rootNode, [0, .55, 0], [.62, .1, .34], clothMaterial('#' + dark(new THREE.Color(spec.shirt), .25).getHexString()));
    box(rootNode, [0, -.12, 0], [.6, .08, .32], flat('#2b2d3a', .4));
    box(rootNode, [0, .62, 0], [.12, .12, .12], skin);
    for (const sk of [-1, 1]) {
      const leg = new THREE.Group(); leg.position.set(sk * .15, -.05, 0); rootNode.add(leg);
      box(leg, [0, -.38, 0], [.25, .72, .27], pants); box(leg, [0, -.77, -.04], [.27, .12, .38], flat('#f0f0f0', .6));
      const arm = new THREE.Group(); arm.position.set(sk * .4, .5, 0); rootNode.add(arm);
      box(arm, [0, -.2, 0], [.18, .4, .2], shirt); box(arm, [0, -.5, 0], [.14, .24, .16], skin); ball(arm, [0, -.64, 0], .085, skin);
      if (sk < 0) { parts.leg_l = leg; parts.arm_l = arm; } else { parts.leg_r = leg; parts.arm_r = arm; }
    }
    const head = new THREE.Group(); head.position.set(0, .8, 0); rootNode.add(head);
    ball(head, [0, 0, 0], .22, skin, [.95, 1.08, 1]); ball(head, [0, -.12, -.12], .1, skin, [1.2, .9, .9]); ball(head, [0, -.02, -.215], .04, skin);
    const hc = new THREE.Color(spec.hair_col);
    for (const sx of [-1, 1]) {
      ball(head, [sx * .085, .03, -.185], .036, flat('#fbfbfb', .2), [1, .8, .5]);
      ball(head, [sx * .085, .03, -.205], .02, flat('#2a1a12', .15), [1, 1, .4]);
      box(head, [sx * .085, .085, -.19], [.09, .016, .02], flat('#' + dark(hc, .15).getHexString(), .9));
      ball(head, [sx * .215, -.01, 0], .045, skin, [.4, 1, .7]);
    }
    box(head, [0, -.09, -.2], [.09, .016, .02], flat('#' + dark(new THREE.Color(spec.skin), .35).getHexString(), .5));
    parts.head = head; parts.hair = new THREE.Group(); head.add(parts.hair); parts.stage = -1;
    setHairLen(parts, spec.hair_len);
    return parts;
  }

  function setHairLen(parts, len01) {
    const stage = Math.max(0, Math.min(STAGES, Math.round(len01 * STAGES)));
    if (stage === parts.stage) return;
    parts.stage = stage; parts.spec.hair_len = len01;
    const hair = parts.hair; while (hair.children.length) hair.remove(hair.children[0]);   // las geometrias son compartidas (cache): no se liberan
    const sp = parts.spec, key = sp.style + '|' + sp.hair_col + '|' + stage + '|' + (sp.beard ? 1 : 0) + '|' + ((sp.seed | 0) & 7) + '|' + People.density;
    const geo = hairCache[key] || (hairCache[key] = hairGeometry(Object.assign({}, sp, { seed: (sp.seed | 0) & 7 }), stage / STAGES));
    const mesh = new THREE.Mesh(geo, hairMat || (hairMat = hairMaterial())); mesh.castShadow = false; hair.add(mesh);
  }
  const hairCache = {}; let hairMat = null;
  /* Solo pelo: devuelve un Group listo para colgar de la cabeza de cualquier modelo (centro de la cabeza = origen). */
  function makeHair(spec, len01) { const parts = { spec: Object.assign({ beard: false, seed: 1, style: 'corto' }, spec), hair: new THREE.Group(), stage: -1 }; setHairLen(parts, len01 == null ? parts.spec.hair_len || .5 : len01); parts.hair.userData.parts = parts; return parts.hair; }

  function hairGeometry(spec, g) {
    const style = spec.style, col = new THREE.Color(spec.hair_col), r = rng32(spec.seed | 0), pos = [], colr = [];
    let strands = Math.round(650 * People.density), maxLen = .55, grav = .9, curl = 0;
    switch (style) { case 'corto': maxLen = .16; grav = .4; break; case 'largo': maxLen = .62; grav = 1; break; case 'mono': maxLen = .45; grav = .3; break;
      case 'cresta': maxLen = .22; grav = 0; break; case 'rapado': maxLen = .05; grav = 0; break; case 'rizado': maxLen = .2; grav = .35; curl = .05; break; }
    const length = .012 + g * (maxLen - .012); if (length < .02) strands = 160;
    const V = THREE.Vector3, push = (v, c) => { pos.push(v.x, v.y, v.z); colr.push(c.r, c.g, c.b); };
    for (let i = 0; i < strands; i++) {
      let theta = Math.acos(.05 + r() * .95), phi = r() * TAU;
      if (style === 'cresta') { phi = r() < .5 ? Math.PI * .5 : Math.PI * 1.5; theta = .05 + r() * 1.05; }
      let d = new V(Math.sin(theta) * Math.cos(phi), Math.cos(theta), Math.sin(theta) * Math.sin(phi));
      if (d.y < .12 && length < .3) continue;
      if (d.z < -.55 && d.y < .55 && style !== 'largo') continue;
      const rootP = new V(d.x * .95, d.y * 1.08, d.z).multiplyScalar(.215);
      let lenI = length * (.75 + r() * .4);
      if (style === 'mono' && d.y < .75) lenI *= .35;
      if (style === 'cresta') { lenI = length * (Math.abs(d.x) < .3 ? 1.6 : .7); d = new V(d.x * .2, 1, d.z * .3).normalize(); }
      let side = new V().crossVectors(d, new V(0, 1, 0)); if (side.length() < .05) side = new V(1, 0, 0); side.normalize();
      const segs = 4, w0 = length > .04 ? .03 : .02, tone = .82 + r() * .3; let p = rootP.clone();
      for (let s = 0; s < segs; s++) {
        const t0 = s / segs, t1 = (s + 1) / segs, gr = grav * t1;
        const dir = d.clone().multiplyScalar(1 - gr).add(new V(0, -gr, 0)).add(side.clone().multiplyScalar(Math.sin(t1 * 6 + i) * curl * 6)).normalize();
        const nx = p.clone().add(dir.clone().multiplyScalar(lenI / segs)), wa = w0 * (1 - t0 * .8), wb = w0 * (1 - t1 * .8);
        const ca = dark(col, .3 * (1 - t0)).multiplyScalar(tone), cb = light(col, .12 * t1).multiplyScalar(tone);
        const a1 = p.clone().addScaledVector(side, -wa), a2 = p.clone().addScaledVector(side, wa), b1 = nx.clone().addScaledVector(side, -wb), b2 = nx.clone().addScaledVector(side, wb);
        push(a1, ca); push(a2, ca); push(b2, cb); push(a1, ca); push(b2, cb); push(b1, cb); p = nx;
      }
    }
    if (spec.beard) {
      const bl = .01 + g * .05;
      for (let i = 0; i < 70; i++) {
        const ang = -1.1 + r() * 2.2, rp = new V(Math.sin(ang) * .16, -.17 + (r() * .09 - .04), -Math.cos(ang) * .17), out = new V(rp.x, 0, rp.z).normalize(), sd = new V().crossVectors(out, new V(0, 1, 0)).normalize();
        const tip = rp.clone().add(out.clone().multiplyScalar(.4).add(new V(0, -1, 0)).normalize().multiplyScalar(bl)), cc = dark(col, .1);
        for (const v of [rp.clone().addScaledVector(sd, -.01), rp.clone().addScaledVector(sd, .01), tip, rp.clone().addScaledVector(sd, -.01), tip, tip.clone().addScaledVector(sd, -.004)]) push(v, cc);
      }
    }
    const geo = new THREE.BufferGeometry();
    const attrP = new THREE.Float32BufferAttribute(pos, 3), attrC = new THREE.Float32BufferAttribute(colr, 3);
    if (geo.setAttribute) { geo.setAttribute('position', attrP); geo.setAttribute('color', attrC); } else { geo.addAttribute('position', attrP); geo.addAttribute('color', attrC); }
    geo.computeVertexNormals(); return geo;
  }

  function animate(parts, t, amp) {
    if (!parts.leg_l) return; const sw = Math.sin(t * 3.2) * amp;
    parts.leg_l.rotation.x = sw; parts.leg_r.rotation.x = -sw; parts.arm_l.rotation.x = -sw; parts.arm_r.rotation.x = sw;
  }
  const People = { density: 1, skinMaterial: skinTextures, clothMaterial, makeHair, SKINS, HAIRS, SHIRTS, PANTS, STYLES, STAGES, randomSpec, build, setHairLen, animate, rng32 };
  return People;
});
