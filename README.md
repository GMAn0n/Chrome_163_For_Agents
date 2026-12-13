# Chrome_163_For_Agents — lowest-RAM Chromium for AI agents

## Install (one line)

```bash
curl -fsSL https://raw.githubusercontent.com/GMAn0n/Chrome_163_For_Agents/main/install.sh | bash
chrome163 https://x.com
```

Downloads Chrome Canary from Google (no sudo, no binaries redistributed),
applies the strip config, installs the `chrome163` launcher, verifies.
Linux amd64 / macOS. From a clone: `./install.sh`.

A measured configuration (not a fork) for running a real, fingerprint-clean
Chromium at the lowest RAM we could achieve. Built for agent workloads:
harvest text via CDP selectors, reply in place, recycle the process instead
of letting the SPA heap grow.

**162 is our release version.** The engine inside is honest in the UA —
currently Chrome Canary 161, the newest Chromium that exists. We ship the
config, we don't fake the engine version: every new web API is a version
probe, and a spoofed UA fails it.

## Verdict (measured 2026-12-12/13)

**Champion: Canary 161 strip — 405.6 MB static, 432 MB soak median,
stable 8/8, mechanics 1.1–1.6s.** Latest engine, fastest, lowest
logged-in RAM. This is the lane that runs production.

| Lane | Engine | Logged-out strip | Logged-in / soak | Verdict |
|---|---|---|---|---|
| **Canary strip single-process** | Chromium 161 | **405.6 MB** | 432 MB soak median, stable 8/8 | **Champion — latest, fastest, lowest working RAM** |
| Brave strip single-process | Chromium 159 | 391.8 MB (fresh 255–271) | 503 fresh → 650–712 working, mechanics 2.5–9.0s, crashes under load | Logged-out bench winner only; not a sender |
| Brave Nightly strip | Chromium 160 | 401.5 MB | same logged-in wall | Newest Brave that exists; no 161/162 Brave |
| Chrome strip | Chromium 159 | 474.8 MB | — | Single-process doesn't help Chrome |
| CEF minimal shell (built) | Chromium 158 | 449.7 MB | — | CEF 161 doesn't exist; shell saving didn't materialize |
| Falkon (QtWebEngine) | Chromium 140 | 492.4 MB | — | Shell+llvmpipe floor; engine 21 majors behind |

Method: x.com, fresh profile, 15s settle, PSS median-of-3, 1280×800,
Linux VM, headed Xvfb. Raw data in `bench/`, details in `BENCH.md`,
`BRAVE-VERSIONS.md`, `cef/BUILD-VM-REPORT.md`.

Honest limits:

- **256 MB sustained on logged-in Twitter is impossible** with current
  engines. Fresh/recycle-every-nav gets near; the X SPA DOM/heap growth
  is the culprit on every engine. 80×60 window: Brave 278 MB logged-out,
  but inner viewport 0×0 is a fingerprint tell.
- Parallel harvest+sender browsers measured **slower** on a 1.5-core VM
  (CPU contention, +25–30% gaps). One browser, serial, in-place sends win.
- Features can't be ported by config — 160/161 APIs are engine code.
  Newest base or nothing.

## Quick start

```bash
# Champion (Chrome Canary binary required)
CANARY_BIN=/path/to/chrome-canary ./launch-canary-strip.sh https://x.com

# Logged-out harvest lane (Brave binary required)
BRAVE_BIN=/path/to/brave ./launch-brave-strip.sh https://x.com
```

Optional env: `AI_BROWSER_CDP` (default 9235), `AI_BROWSER_PROXY`
(e.g. `http://127.0.0.1:18080` relay with ad-domain sinkhole — preferred,
0 browser RAM, no banner), `AI_BROWSER_SINKHOLE=1` (host-resolver sinkhole;
works but shows an unsupported-flag banner), `AI_BROWSER_PROFILE`
(default: fresh ephemeral temp profile), `AI_BROWSER_SIZE` (default 1280,800).

`launch-brave-stable278.sh` is the watchdog/recycle supervisor variant
(recycle every N navs or PSS cap, login survives recycles).

## The recipe (why it works)

JS heap at the login wall is only 22–40 MB. The cost is **shell + GPU +
process count** — the shell tax. So: `--single-process --no-zygote` is the
biggest lever (−70 MB Brave, −18 MB Canary, ~0 Chrome), then
renderer-limit 1, process-per-site, raster threads 1, no threaded
compositing/animation, heap128 + GC flags, 1 MB cache (per-site measured
optimum for x.com), Memory Saver on, AI/translate/prerender/media-router
off, component-update/sync/extensions off, `MALLOC_ARENA_MAX=1`, ephemeral
profile + process recycle cadence (DOM discard does not reclaim RAM; a
fresh process does).

Fingerprint essentials are kept, not stripped: headed (not headless),
`navigator.webdriver` false, native UA matching the engine, WebGL
ANGLE/SwiftShader non-null, images on, PDF plugins present, languages,
timezone, secure padlock with real cert state. **Never** blanket
`--ignore-certificate-errors`, never spoof a UA version the engine isn't.

Full flag list: `flags.sh`. What was tried, what failed:
`OPTIMIZATIONS.md`. Gate before any send: `VERIFY.md`.

## Roadmap

1. Canary 162 with this recipe when the engine rolls — pin, bench,
   fingerprint-gate, then ship. Sub-400 with margin expected.
2. Falkon/QtWebEngine feature-strip rebuild (Mac) — est. 330–390 MB,
   engine capped at Chromium 152 dev; product story, not RAM champion.
3. 256 MB needs content_shell/custom Chromium build — fingerprint-poor,
   not recommended until small-screen/agent population normalizes it.

## Licensing note

This package is configuration + scripts + measurements. Brave, Chrome,
Chromium, CEF, Qt and Falkon remain under their own licenses; no binaries
are redistributed here. Falkon/Chromium credited where legally required.
