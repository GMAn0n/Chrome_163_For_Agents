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
