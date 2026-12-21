/* Shared timeline helpers for the 9s photo-ad openfilm scenes.
   Every picture is a pure function of t (see the openfilm page rule). */
(function () {
  const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
  const lerp = (a, b, p) => a + (b - a) * p;
  const seg = (t, a, b) => clamp((t - a) / (b - a));
  const easeOut = (p) => 1 - Math.pow(1 - p, 3);
  const easeIn = (p) => p * p * p;
  const easeInOut = (p) => (p < 0.5 ? 4 * p * p * p : 1 - Math.pow(-2 * p + 2, 3) / 2);
  const easeOutQuint = (p) => 1 - Math.pow(1 - p, 5);
  const back = (p, s = 1.70158) => 1 + (s + 1) * Math.pow(p - 1, 3) + s * Math.pow(p - 1, 2);

  /* Hard slam-in (hook, chips, badges). at may be negative so frame 0 is already filled. */
  function slam(el, t, at, o) {
    o = o || {};
    const dur = o.dur || 0.2, from = o.from || 1.26, dy = o.dy || 30, dx = o.dx || 0;
    const p = seg(t, at, at + dur), e = easeOutQuint(p);
    el.style.opacity = String(clamp(seg(t, at, at + 0.05) * 1.6));
    el.style.transform = `translate(${(1 - e) * dx}px, ${(1 - e) * dy}px) scale(${lerp(from, 1, e)})`;
  }

  /* Calm fade + rise (small lines). */
  function fadeUp(el, t, at, o) {
    o = o || {};
    const dur = o.dur || 0.45, dy = o.dy || 28, dx = o.dx || 0, sc = o.sc || 1;
    const e = easeOut(seg(t, at, at + dur));
    el.style.opacity = String(e);
    el.style.transform = `translate(${(1 - e) * dx}px, ${(1 - e) * dy}px) scale(${lerp(sc, 1, e)})`;
  }

  /* Back-out pop (cards, logo row, button, chips). */
  function pop(el, t, at, o) {
    o = o || {};
    const dur = o.dur || 0.34, from = o.from || 0.55, s = o.s || 2.2;
    const p = seg(t, at, at + dur);
    el.style.opacity = String(clamp(seg(t, at, at + 0.08) * 1.5));
    el.style.transform = `scale(${lerp(from, 1, back(p, s))})`;
  }

  function ready(extra) {
    const imgs = Array.from(document.images).map((i) => (i.decode ? i.decode().catch(() => {}) : Promise.resolve()));
    return Promise.all([document.fonts.ready].concat(imgs, extra || []));
  }

  window.ad = { clamp, lerp, seg, easeOut, easeIn, easeInOut, easeOutQuint, back, slam, fadeUp, pop, ready };
})();
