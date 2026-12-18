/*
 * KVN ambient background — lightweight replacement for three.js + Vanta birds.
 * Soft silk "aurora" glows (CSS, GPU-composited) + a canvas of drifting golden
 * light motes and a few slowly falling petals. ~4 KB, no dependencies.
 * Pauses when the tab is hidden and honours prefers-reduced-motion.
 */
(() => {
  if (window.KVN_BG) return;
  window.KVN_BG = true;

  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  const css = `
  .kvn-bg{position:fixed;inset:0;z-index:0;pointer-events:none;overflow:hidden;contain:strict}
  .kvn-bg .aura{position:absolute;border-radius:50%;filter:blur(70px);opacity:.55;will-change:transform}
  .kvn-bg .a1{width:62vmax;height:62vmax;left:-18vmax;top:-22vmax;background:radial-gradient(circle,rgba(232,165,46,.42),rgba(232,165,46,0) 68%);animation:kvnA1 38s ease-in-out infinite alternate}
  .kvn-bg .a2{width:58vmax;height:58vmax;right:-20vmax;top:18vh;background:radial-gradient(circle,rgba(176,46,96,.26),rgba(176,46,96,0) 66%);animation:kvnA2 46s ease-in-out infinite alternate}
  .kvn-bg .a3{width:50vmax;height:50vmax;left:18vw;bottom:-26vmax;background:radial-gradient(circle,rgba(240,214,137,.45),rgba(240,214,137,0) 66%);animation:kvnA3 52s ease-in-out infinite alternate}
  .kvn-bg canvas{position:absolute;inset:0;width:100%;height:100%;display:block}
  .kvn-bg .grain{position:absolute;inset:0;opacity:.045;background-image:radial-gradient(#c48317 .55px,transparent .55px);background-size:9px 9px}
  @keyframes kvnA1{to{transform:translate3d(14vw,10vh,0) scale(1.12)}}
  @keyframes kvnA2{to{transform:translate3d(-12vw,-8vh,0) scale(.9)}}
  @keyframes kvnA3{to{transform:translate3d(10vw,-12vh,0) scale(1.15)}}
  @media (prefers-reduced-motion: reduce){.kvn-bg .aura{animation:none}}
  `;
  const style = document.createElement('style');
  style.textContent = css;
  document.head.appendChild(style);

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
    run(host.querySelector('canvas'));
  }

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

  function run(canvas) {
    const ctx = canvas.getContext('2d', { alpha: true });
    const SPR = {
      gold: mote('240,190,80'),
      warm: mote('255,226,160'),
      rose: mote('214,96,140'),
      p1: petal('rgba(232,165,46,.95)', 'rgba(196,131,23,.85)'),
      p2: petal('rgba(214,110,150,.9)', 'rgba(140,32,80,.85)'),
      p3: petal('rgba(255,236,190,.95)', 'rgba(232,190,110,.85)')
    };
    let W = 0, H = 0, dpr = 1, motes = [], petals = [], raf = 0, last = 0, px = 0, py = 0, tx = 0, ty = 0, sNow = window.scrollY, sPrev = sNow;

    const rnd = (a, b) => a + Math.random() * (b - a);

    function resize() {
      dpr = Math.min(window.devicePixelRatio || 1, 1.75);
      W = window.innerWidth; H = window.innerHeight;
      canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const area = W * H;
      const nM = Math.round(Math.min(70, Math.max(22, area / 26000)));
      const nP = W < 700 ? 5 : 9;
      while (motes.length < nM) motes.push(newMote(true));
      motes.length = nM;
      while (petals.length < nP) petals.push(newPetal(true));
      petals.length = nP;
    }
    function newMote(anywhere) {
      const t = Math.random();
      return {
        x: rnd(0, W), y: anywhere ? rnd(0, H) : H + 20,
        z: rnd(.35, 1),                       // depth → size, speed, parallax
        s: rnd(6, 22),
        vy: rnd(-.12, -.42), vx: rnd(-.08, .08),
        ph: rnd(0, Math.PI * 2), tw: rnd(.6, 1.6),
        spr: t < .6 ? SPR.gold : t < .88 ? SPR.warm : SPR.rose
      };
    }
    function newPetal(anywhere) {
      const t = Math.random();
      return {
        x: rnd(0, W), y: anywhere ? rnd(-H, H) : rnd(-80, -30),
        z: rnd(.5, 1), s: rnd(12, 22),
        vy: rnd(.22, .5), sway: rnd(18, 46), ph: rnd(0, Math.PI * 2), fr: rnd(.25, .6),
        rot: rnd(0, Math.PI * 2), vr: rnd(-.012, .012), flip: rnd(0, Math.PI * 2),
        spr: t < .45 ? SPR.p1 : t < .75 ? SPR.p3 : SPR.p2
      };
    }

    function frame(now) {
      raf = requestAnimationFrame(frame);
      const dt = Math.min(48, now - (last || now)) / 16.67;
      last = now;
      px += (tx - px) * .04; py += (ty - py) * .04;
      const sd = Math.max(-60, Math.min(60, sNow - sPrev)); sPrev = sNow; // gentle scroll parallax
      ctx.clearRect(0, 0, W, H);
      const time = now / 1000;

      ctx.globalCompositeOperation = 'lighter';
      for (const m of motes) {
        m.x += m.vx * dt * m.z; m.y += m.vy * dt * m.z - sd * .18 * m.z;
        if (m.y > H + 30) m.y = -20;
        if (m.y < -30 || m.x < -40 || m.x > W + 40) Object.assign(m, newMote(false));
        const tw = .45 + .55 * Math.sin(time * m.tw + m.ph);
        const size = m.s * m.z;
        ctx.globalAlpha = .18 + .5 * tw * m.z;
        ctx.drawImage(m.spr, m.x + px * m.z * 18 - size / 2, m.y + py * m.z * 12 - size / 2, size, size);
      }
      ctx.globalCompositeOperation = 'source-over';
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

    function start() { if (!raf) { last = 0; raf = requestAnimationFrame(frame); } }
    function stop() { cancelAnimationFrame(raf); raf = 0; }

    let rt;
    window.addEventListener('resize', () => { clearTimeout(rt); rt = setTimeout(resize, 120); }, { passive: true });
    window.addEventListener('pointermove', (e) => { tx = e.clientX / W - .5; ty = e.clientY / H - .5; }, { passive: true });
    window.addEventListener('scroll', () => { sNow = window.scrollY; }, { passive: true });
    document.addEventListener('visibilitychange', () => document.hidden ? stop() : start());
    resize();
    start();
  }

  if (document.body) mount();
  else document.addEventListener('DOMContentLoaded', mount, { once: true });
})();
