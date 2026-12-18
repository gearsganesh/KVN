# System carousel

The home screen: one system at a time on a centred glow, with a page indicator and the NOVA tag below.

- Carousel: horizontal, full screen, `maxLogoCount` 1, `logoSize` 0.9 × 0.425. With no logo image the name shows as `carousel-logo` (72px uppercase, `ink`).
- System info ("142 games available"): `system-name` size in `cyan`.
- Page indicator: baked into `systembg.png`, a 400px `track-light` line at y 599 with a centred 120px `cyan` segment, 3px thick.
- NOVA tag: centred at y 0.905, 26px, `steel`.
- The consumer supplies per-system logo images; none ship yet.
