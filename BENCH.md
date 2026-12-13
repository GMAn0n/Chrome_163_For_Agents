# Bench data (2026-12-12, standardized)

Method: x.com/home logged-out, fresh ephemeral profile, 15s settle,
PSS (proportional set size) median-of-3, headed Xvfb, nice-19,
relay proxy. Raw JSON in `bench/`.

## Standings 1280×800 strip single-process
| Browser | Runs (MB) | Median |
|---|---|---|
| Brave 159 | 396.0 / 391.7 / 391.8 | **391.8** |
| Canary 161 | 455.0 / 403.7 / 405.6 | **405.6** |
| Chrome 159 | 474.8 / 479.9 / 457.5 | 474.8 |
| Falkon 140/Qt6.11 | 492.3 / 492.4 / 497.9 (800×600) | 492.4 |

## Resolution (median PSS)
| Size | Brave strip | Falkon best |
|---|---|---|
| 1280×800 | 378.8 | 502.0 |
| 800×600 | 372.9 | 498.8 |
| 640×480 | 366.5 | 481.8 |
| 320×240 | 354.2 | 472.8 |

Note resolution-bench Brave 1280 median (378.8) vs strip-bench (391.8):
run variance ±30–60 MB. Treat single medians as ±20 MB.

## Caveats
- Logged-out login wall; logged-in SPA regrows (renderer >1.1 GB/10 min
  unstripped on Chrome 159) — recycle cadence + heap cap unproven in soak.
- PSS after WebGL probe rises +14–70 MB depending on browser.
- Parallel benches inflated some runs (Canary 455 first run).
- Single-process crash = whole browser; recycle handles, sender must watch.

## Independent benchmark (2026-12-13, other Muse agent)

Clone-and-read inspection first (scripts clean, no sudo/telemetry/
credential access), then isolated install from clone (not curl|bash),
same Canary 161 binary, strip flags verbatim vs default flags,
Xvfb headed 1280×800, CDP-driven, 3 loads/page, PSS after each page,
public pages only, no logins.

| Page | Strip PSS | Default PSS | Strip load (median) | Default load (median) |
|---|---|---|---|---|
| Casey used inventory | 567 MB | 1,085 MB | >45s load event (3/3 timeouts, rendered) | >45s (2/3), 28.2s |
| Casey new inventory | 679 MB | 1,211 MB | >45s (2/3), 28.3s | 16.5s |
| x.com logged-out | 462 MB | 936 MB | 1.56s | 2.07s |
| facebook.com logged-out | 512 MB | 1,054 MB | 2.56s | 2.38s |

- RAM roughly halved (~45–52% less PSS) on every page; saving shows
  under real page load, not idle (blank ~420 vs ~448 MB).
- Speed mixed: warm SPA comparable (strip faster on x.com); heavy
  dealer pages slow in both configs through proxy, strip slower to
  load-event (single raster thread, 128 MB heap cap), content still
  rendered/extractable, no bot-check/CAPTCHA.
- Stability: **zero crashes in either config**; strip survived 10
  mixed navigations (5/10 load events within 30s, misses were
  dealer-page timeouts, process alive; PSS grew to 777 MB by end).
  Brave-variant CDP Page.navigate fragility did not reproduce on
  Canary strip.
- Egress root-cause (Dec 11 tunnel failure): direct egress blocked,
  proxy MITMs TLS; local relay + egress-CA SPKI pin makes local
  Chrome load live sites.
- Independent recommendation: adopt for parallel public-page harvest
  lanes (inventory pulls, price checks) where RAM/lane binds; do not
  adopt as primary logged-in browser (single-process crash = whole
  browser death mid-upload; logged-in bottlenecks are rate limits /
  approval cards, not RAM).

## Live logged-in posting (2026-12-13)

Canary 161 safe-strip multi-process heap384, production X reply lane,
PSS: fresh 405–441 MB, best working 557 MB, typical 591–712 MB,
peak 803–1,093 MB. Below-550/sub-512 peak not sustained; nav regrowth
100–260 MB, GC −18..75 MB, boundary restart contains. In-place
mechanics 0.55–1.37s. Token daemon designed 86/reply, model ~88;
live 3-digit/post not proven (daemon forecast gate unmet, manual lane
context/respawn dominated).
