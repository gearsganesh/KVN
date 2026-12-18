/*
 * KVN ambient background: a lightweight replacement for three.js + Vanta birds.
 *
 *  Page background (fixed, behind everything):
 *    soft silk "aurora" glows (CSS, GPU-composited) + one canvas with a small
 *    flock of gold & wine birds, drifting golden light motes and a few petals.
 *  Hero sky (optional): any element with class "kvn-birds" gets its own canvas
 *    with a larger, glowing gold flock flying over the hero photo.
 *
 * Birds are classic boids (separation / alignment / cohesion, tuned like the
 * old Vanta settings) with flapping wings, and they shy away from the pointer.
 * ~8 KB, no dependencies. Pauses when the tab is hidden or the layer is off
 * screen, and honours prefers-reduced-motion. Add data-calm to the <script>
 * tag for a quieter version (no birds, fewer motes), used by the manager app.
 */
(() => {
  if (window.KVN_BG) return;
  window.KVN_BG = true;

  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const calm = !!(document.currentScript && document.currentScript.hasAttribute('data-calm'));

  const css = `
  .kvn-bg{position:fixed;inset:0;z-index:0;pointer-events:none;overflow:hidden;contain:strict}
  .kvn-bg .aura{position:absolute;border-radius:50%;filter:blur(70px);opacity:.55;will-change:transform}
  .kvn-bg .a1{width:62vmax;height:62vmax;left:-18vmax;top:-22vmax;background:radial-gradient(circle,rgba(232,165,46,.42),rgba(232,165,46,0) 68%);animation:kvnA1 38s ease-in-out infinite alternate}
  .kvn-bg .a2{width:58vmax;height:58vmax;right:-20vmax;top:18vh;background:radial-gradient(circle,rgba(176,46,96,.26),rgba(176,46,96,0) 66%);animation:kvnA2 46s ease-in-out infinite alternate}
  .kvn-bg .a3{width:50vmax;height:50vmax;left:18vw;bottom:-26vmax;background:radial-gradient(circle,rgba(240,214,137,.45),rgba(240,214,137,0) 66%);animation:kvnA3 52s ease-in-out infinite alternate}
  .kvn-bg canvas,.kvn-birds canvas{position:absolute;inset:0;width:100%;height:100%;display:block}
  .kvn-bg .grain{position:absolute;inset:0;opacity:.045;background-image:radial-gradient(#c48317 .55px,transparent .55px);background-size:9px 9px}
  .kvn-birds{position:absolute;inset:0;pointer-events:none;overflow:hidden}
  @keyframes kvnA1{to{transform:translate3d(14vw,10vh,0) scale(1.12)}}
  @keyframes kvnA2{to{transform:translate3d(-12vw,-8vh,0) scale(.9)}}
  @keyframes kvnA3{to{transform:translate3d(10vw,-12vh,0) scale(1.15)}}
  @media (prefers-reduced-motion: reduce){.kvn-bg .aura{animation:none}}
  `;
  const style = document.createElement('style');
  style.textContent = css;
  document.head.appendChild(style);

  const rnd = (a, b) => a + Math.random() * (b - a);
  const pointer = { x: -9999, y: -9999, nx: 0, ny: 0 };
  window.addEventListener('pointermove', (e) => {
    pointer.x = e.clientX; pointer.y = e.clientY;
    pointer.nx = e.clientX / window.innerWidth - .5; pointer.ny = e.clientY / window.innerHeight - .5;
  }, { passive: true });

  // Pre-rendered sprites keep per-frame work to a handful of drawImage calls.
  function sprite(size, paint) {
    const c = document.createElement('canvas');
    c.width = c.height = size;
    paint(c.getContext('2d'), size);
    return c;
  }
  const mote = (rgb) => sprite(64, (g, s) => {
    const r = g.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2);
    r.addColorStop(0, `rgba(${rgb},1)`);
    r.addColorStop(.18, `rgba(${rgb},.85)`);
    r.addColorStop(.45, `rgba(${rgb},.22)`);
    r.addColorStop(1, `rgba(${rgb},0)`);
    g.fillStyle = r; g.fillRect(0, 0, s, s);
  });
  const petal = (a, b) => sprite(64, (g, s) => {
    g.translate(s / 2, s / 2);
    const lg = g.createLinearGradient(0, -s * .4, 0, s * .4);
    lg.addColorStop(0, a); lg.addColorStop(1, b);
    g.fillStyle = lg;
    g.beginPath();
    g.moveTo(0, -s * .42);
    g.bezierCurveTo(s * .34, -s * .25, s * .3, s * .22, 0, s * .42);
    g.bezierCurveTo(-s * .3, s * .22, -s * .34, -s * .25, 0, -s * .42);
    g.fill();
    g.globalAlpha = .35; g.strokeStyle = 'rgba(255,255,255,.8)'; g.lineWidth = 1.2;
    g.beginPath(); g.moveTo(0, -s * .34); g.quadraticCurveTo(s * .04, 0, 0, s * .34); g.stroke();
  });
  let SPR = null;
  const sprites = () => SPR || (SPR = {
    gold: mote('240,190,80'), warm: mote('255,226,160'), rose: mote('214,96,140'),
    p1: petal('rgba(232,165,46,.95)', 'rgba(196,131,23,.85)'),
    p2: petal('rgba(214,110,150,.9)', 'rgba(140,32,80,.85)'),
    p3: petal('rgba(255,236,190,.95)', 'rgba(232,190,110,.85)')
  });

  /*
   * One animated layer. opts:
   *   fixed: true if the canvas covers the viewport (page background)
   *   birds(W), motes(W,H), petals(W): how many of each
   *   colors: [gold, wine], wineShare, glow: soft halo behind birds (for dark photos)
   *   size: [min,max] bird size in px, sky: how far down (0..1) birds may roam
   */
  function layer(host, canvas, opts) {
    const ctx = canvas.getContext('2d', { alpha: true });
    const S = sprites();
    let W = 0, H = 0, dpr = 1, birds = [], motes = [], petals = [], raf = 0, last = 0, px = 0, py = 0;
    let sNow = window.scrollY, sPrev = sNow, visible = true, ox = 0, oy = 0;

    function resize() {
      dpr = Math.min(window.devicePixelRatio || 1, 1.75);
      const r = host.getBoundingClientRect();
      W = Math.max(1, Math.round(opts.fixed ? window.innerWidth : r.width));
      H = Math.max(1, Math.round(opts.fixed ? window.innerHeight : r.height));
      canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const fill = (arr, n, make) => { while (arr.length < n) arr.push(make(true)); arr.length = n; };
      fill(birds, opts.birds(W), newBird);
      fill(motes, opts.motes(W, H), newMote);
      fill(petals, opts.petals(W), newPetal);
    }
    function newMote(anywhere) {
      const t = Math.random();
      return {
        x: rnd(0, W), y: anywhere ? rnd(0, H) : H + 20, z: rnd(.35, 1), s: rnd(6, 22),
        vy: rnd(-.12, -.42), vx: rnd(-.08, .08), ph: rnd(0, Math.PI * 2), tw: rnd(.6, 1.6),
        spr: t < .6 ? S.gold : t < .88 ? S.warm : S.rose
      };
    }
    function newPetal(anywhere) {
      const t = Math.random();
      return {
        x: rnd(0, W), y: anywhere ? rnd(-H, H) : rnd(-80, -30), z: rnd(.5, 1), s: rnd(12, 22),
        vy: rnd(.22, .5), sway: rnd(18, 46), ph: rnd(0, Math.PI * 2), fr: rnd(.25, .6),
        rot: rnd(0, Math.PI * 2), vr: rnd(-.012, .012), flip: rnd(0, Math.PI * 2),
        spr: t < .45 ? S.p1 : t < .75 ? S.p3 : S.p2
      };
    }
    function newBird() {
      const a = rnd(-.5, .5) + (Math.random() < .5 ? 0 : Math.PI), sp = rnd(1.4, 2), z = rnd(.6, 1);
      return {
        x: rnd(W * .1, W * .9), y: rnd(H * .08, H * opts.sky),
        vx: Math.cos(a) * sp, vy: Math.sin(a) * sp * .4, z,
        s: rnd(opts.size[0], opts.size[1]) * z, flap: rnd(0, Math.PI * 2), fs: rnd(.15, .21),
        wine: Math.random() < opts.wineShare
      };
    }

    function flock(dt, time) {
      const n = birds.length;
      // A slowly wandering "lead" point keeps the flock drifting across the sky.
      const gx = W * (.5 + .36 * Math.sin(time * .05 + opts.seed));
      const gy = H * (opts.sky * .55 + .14 * Math.sin(time * .08 + 1.3 + opts.seed));
      const mx = pointer.x - ox, my = pointer.y - oy;
      for (let i = 0; i < n; i++) {
        const b = birds[i];
        let sx = 0, sy = 0, ax = 0, ay = 0, cx = 0, cy = 0, cnt = 0;
        for (let j = 0; j < n; j++) {
          if (i === j) continue;
          const o = birds[j], dx = o.x - b.x, dy = o.y - b.y, d2 = dx * dx + dy * dy;
          if (d2 < 160 * 160) {
            cnt++; ax += o.vx; ay += o.vy; cx += o.x; cy += o.y;
            if (d2 < 42 * 42) { const d = Math.sqrt(d2) || 1; sx -= dx / d; sy -= dy / d; }
          }
        }
        let fx = sx * .07, fy = sy * .07;
        if (cnt) {
          fx += (ax / cnt - b.vx) * .028 + (cx / cnt - b.x) * .0005;
          fy += (ay / cnt - b.vy) * .028 + (cy / cnt - b.y) * .0005;
        }
        fx += (gx - b.x) * .00014; fy += (gy - b.y) * .00014;
        const m = 60;
        if (b.x < m) fx += .05;
        if (b.x > W - m) fx -= .05;
        if (b.y < m * .6) fy += .05;
        if (b.y > H * (opts.sky + .12)) fy -= .06;
        const pdx = b.x - mx, pdy = b.y - my, pd2 = pdx * pdx + pdy * pdy;
        if (pd2 < 130 * 130) { const d = Math.sqrt(pd2) || 1; fx += pdx / d * .24; fy += pdy / d * .24; }
        b.vx += fx * dt; b.vy += fy * dt;
        const sp = Math.hypot(b.vx, b.vy), max = 2.7, min = 1.1;
        if (sp > max) { b.vx *= max / sp; b.vy *= max / sp; } else if (sp < min) { b.vx *= min / sp; b.vy *= min / sp; }
        b.x += b.vx * dt * b.z; b.y += b.vy * dt * b.z;
        b.flap += (b.fs + Math.max(0, -b.vy) * .05) * dt;   // flap harder when climbing, glide when diving
      }
    }
    function drawBird(b, dx, dy) {
      const s = b.s, ang = Math.atan2(b.vy, b.vx);
      const f = Math.sin(b.flap);
      const span = s * (.48 + .52 * Math.abs(f));   // apparent wing length (seen from below)
      const sweep = s * (.16 - .24 * f);            // wings sweep back on the down-stroke
      ctx.save();
      ctx.translate(b.x + dx, b.y + dy);
      ctx.rotate(ang);
      if (opts.glow) { ctx.globalAlpha = .5 * b.z; ctx.drawImage(S.warm, -s * .9, -s * .9, s * 1.8, s * 1.8); }
      ctx.globalAlpha = opts.alpha[0] + opts.alpha[1] * b.z;
      ctx.fillStyle = b.wine ? opts.colors[1] : opts.colors[0];
      ctx.beginPath();
      ctx.ellipse(0, 0, s * .36, s * .085, 0, 0, Math.PI * 2);
      ctx.moveTo(-s * .3, 0); ctx.lineTo(-s * .54, -s * .11); ctx.lineTo(-s * .47, 0); ctx.lineTo(-s * .54, s * .11); ctx.closePath();
      for (const side of [-1, 1]) {
        ctx.moveTo(s * .16, 0);
        ctx.quadraticCurveTo(s * .1, side * span * .6, -sweep, side * span);
        ctx.quadraticCurveTo(-s * .1, side * span * .42, -s * .22, 0);
      }
      ctx.fill();
      ctx.restore();
    }

    function frame(now) {
      raf = requestAnimationFrame(frame);
      const dt = Math.min(48, now - (last || now)) / 16.67;
      last = now;
      px += (pointer.nx - px) * .04; py += (pointer.ny - py) * .04;
      const sd = opts.fixed ? Math.max(-60, Math.min(60, sNow - sPrev)) : 0; sPrev = sNow;
      if (!opts.fixed) { const r = host.getBoundingClientRect(); ox = r.left; oy = r.top; }
      ctx.clearRect(0, 0, W, H);
      const time = now / 1000;

      if (motes.length) {
        ctx.globalCompositeOperation = 'lighter';
        for (const m of motes) {
          m.x += m.vx * dt * m.z; m.y += m.vy * dt * m.z - sd * .18 * m.z;
          if (m.y > H + 30) m.y = -20;
          if (m.y < -30 || m.x < -40 || m.x > W + 40) Object.assign(m, newMote(false));
          const tw = .45 + .55 * Math.sin(time * m.tw + m.ph), size = m.s * m.z;
          ctx.globalAlpha = .18 + .5 * tw * m.z;
          ctx.drawImage(m.spr, m.x + px * m.z * 18 - size / 2, m.y + py * m.z * 12 - size / 2, size, size);
        }
        ctx.globalCompositeOperation = 'source-over';
      }
      if (birds.length) {
        flock(dt, time);
        for (const b of birds) { b.y -= sd * .1 * b.z; drawBird(b, px * b.z * 10, py * b.z * 8); }
      }
      for (const p of petals) {
        p.y += p.vy * dt * p.z - sd * .12 * p.z; p.rot += p.vr * dt; p.flip += .02 * dt;
        const x = p.x + Math.sin(time * p.fr + p.ph) * p.sway + px * p.z * 24;
        if (p.y > H + 60) Object.assign(p, newPetal(false));
        if (p.y < -120) p.y = H + 40;
        const sc = p.s * p.z;
        ctx.save();
        ctx.globalAlpha = .5 * p.z;
        ctx.translate(x, p.y + py * p.z * 14);
        ctx.rotate(p.rot + Math.sin(time * .8 + p.ph) * .5);
        ctx.scale(Math.max(.25, Math.abs(Math.cos(p.flip))), 1);
        ctx.drawImage(p.spr, -sc / 2, -sc / 2, sc, sc);
        ctx.restore();
      }
      ctx.globalAlpha = 1;
    }

    const start = () => { if (!raf && visible && !document.hidden) { last = 0; raf = requestAnimationFrame(frame); } };
    const stop = () => { cancelAnimationFrame(raf); raf = 0; };
    let rt;
    window.addEventListener('resize', () => { clearTimeout(rt); rt = setTimeout(resize, 120); }, { passive: true });
    if (opts.fixed) window.addEventListener('scroll', () => { sNow = window.scrollY; }, { passive: true });
    document.addEventListener('visibilitychange', () => document.hidden ? stop() : start());
    if (!opts.fixed && 'IntersectionObserver' in window) {
      new IntersectionObserver(([e]) => { visible = e.isIntersecting; visible ? start() : stop(); }).observe(host);
    }
    resize();
    start();
  }

  function mount() {
    let host = document.getElementById('kvn-bg');
    if (!host) {
      host = document.createElement('div');
      host.id = 'kvn-bg';
      document.body.insertBefore(host, document.body.firstChild);
    }
    host.className = 'kvn-bg';
    host.setAttribute('aria-hidden', 'true');
    host.innerHTML = '<div class="aura a1"></div><div class="aura a2"></div><div class="aura a3"></div><canvas></canvas><div class="grain"></div>';
    if (reduce) return;
    const small = () => window.innerWidth < 700;
    layer(host, host.querySelector('canvas'), {
      fixed: true, seed: 0, sky: .62, size: [20, 30], wineShare: .35, alpha: [.32, .4],
      colors: ['#c98a1c', '#7a1c42'], glow: false,
      birds: () => calm ? 0 : small() ? 6 : 11,
      motes: (W, H) => Math.round(Math.min(calm ? 30 : 60, Math.max(calm ? 14 : 20, W * H / (calm ? 50000 : 30000)))),
      petals: () => calm ? 3 : small() ? 4 : 7
    });
    if (calm) return;
    document.querySelectorAll('.kvn-birds').forEach((el, i) => {
      el.setAttribute('aria-hidden', 'true');
      const c = document.createElement('canvas');
      el.appendChild(c);
      layer(el, c, {
        fixed: false, seed: 2 + i, sky: .45, size: small() ? [18, 28] : [26, 40], wineShare: 0, alpha: [.55, .4],
        colors: ['#ffe2a1', '#ffe2a1'], glow: true,
        birds: () => small() ? 9 : 16, motes: () => 0, petals: () => 0
      });
    });
  }

  if (document.body) mount();
  else document.addEventListener('DOMContentLoaded', mount, { once: true });
})();
