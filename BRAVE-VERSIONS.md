# Brave version check 2026-12-12 23:41 EST
- Stable: 1.101.63 Chromium 159.0.8154.59 (Dec 9) — was our build
- Beta: 1.102.65 Chromium 159 — no gain
- Nightly: 1.103.34 Chromium 160.0.8195.35 (GitHub); apt deb 1.103.31 Chromium 160 downloaded+extracted ~/workspace/browsers/brave-nightly-dl/
- No Brave 161/162 exists. Schedule: Beta161 Dec16, Stable160 Jan5, Stable161 Jan19, Stable162 Feb2 2027.
- Feature gap vs Chrome161: Brave160 has Chrome160 platform (canvas tone mapping/TextMetrics, Prompt API/AI settings disabled in strip, CSS corner, WebTransport stats); missing 161-only color-mix variadic, timeline names, js-profiling workers. Nothing x.com needs.
- Bench Nightly160 strip single: 1280x800 median 401.5MB (159:391.8), 80x60 median 361.0MB. Fingerprint UA Chrome/160 webdriver false plugins7 secure TZ NY heap25/133.
- Launcher default updated to Nightly160. Falkon: 492 floor, 80x60 untried -50..-90, Mac rebuild path 330-390.
