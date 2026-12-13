# CEF minimal shell — VM build + bench (2026-12-13 ~00:05–00:16 EST)

## Headline: CEF 161 does not exist
Official CEF binary index (cef-builds.spotifycdn.com/index.json, fetched
2026-12-13) tops out at **Chromium 158** for linux64 (majors present:
…154, 156, 158; no 159/160/161/162). DESIGN.md's "CEF 161 beta dist"
assumption was wrong. Built the newest that exists instead of faking a UA:
**CEF 158.0.7+g8900448+chromium-158.0.8127.108 linux64 minimal**
(340 MB tar.bz2, sha1 verified against index). Engine is 3 majors behind
Canary 161 and 1 behind Brave stable 159 — feature-lag caveat stands.

## Built
- Host: `cef/host/main.cc` (~200 LOC, X11 native window 1280×800 +
  CefBrowserHost::CreateBrowser, no Views — Views AddChildView segfaulted,
  X11 child window is leaner anyway), `cef/host/CMakeLists.txt`,
  `cef/host/bench.py`.
- Binary: `cef/build-vm/out/cef-shell` (1.3 MB host) + libcef/resources
  symlinks. CDP 9234, Xvfb :105, relay proxy, fresh SPKI, strip recipe
  baked in (single-process/no-zygote, heap128, cache 1 MB, raster 1,
  SwiftShader ANGLE, AutomationControlled off, sinkhole feature list).
- Runner untouched: separate display/CDP/cache, nice-19 throughout;
  heartbeat advanced 2,314 → 2,340 sends during build+bench.

## Bugs found by bisect (real, reproducible)
1. `--disable-features` appended in OnBeforeCommandLineProcessing
   segfaults CEF 158 (any single feature). Same list on argv works.
   Launcher/bench passes it on argv.
2. `--disable-threaded-compositing` renders blank white page in CEF
   (DOM/CDP fine, no compositing). Removed; threaded animation off kept.

## Bench — x.com logged-out, 15 s settle, PSS tree sum, 1280×800
Single-process strip (rendering fixed): **475.9 / 449.7 / 438.6 MB,
median 449.7** (after fingerprint probe 490.9/452.8/450.4).
Earlier blank-render config: 419.4/428.4/437.0 median 428.4 — not usable.
Multi-process strip: 519.9 MB (11 procs). 80×60 single: 383.2 MB.
Variance ±20 MB run-to-run under runner load; first-ever run 378.0.

Standings (same method, prior benches): Brave 159 strip-single 392 <
Canary 161 strip-single 406 < **CEF 158 shell ~450** < Chrome 159 strip
475 < Falkon 492. **CEF shell does NOT beat Brave/Canary on this VM** —
the estimated 35–60 MB shell saving did not materialize; libcef carries
most of Chrome's shell services (signin, component, PDF, etc. in-process).

## Fingerprint (CDP probe, all runs identical)
- UA: `Mozilla/5.0 (X11; Linux x86_64) … Chrome/158.0.0.0 Safari/537.36`
  (honest engine match, no spoof)
- UA-CH brands: Not.A/Brand 24, Chromium 158 (no Google Chrome brand —
  minor tell vs Chrome's brand list)
- webdriver false, platform Linux x86_64, langs [en-US, en],
  TZ America/New_York, screen 1280×800, inner 1279×799
- plugins **5** (PDF Viewer set — CEF 158 ships PDF, no 0-plugin tell)
- secureContext true, LOAD_END 200 https://x.com/, title correct
- WebGL: `ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device (Subzero)),
  SwiftShader driver)` non-null
- JS heap used 23 MB / limit 133 MB; hwConcurrency 4, deviceMemory 8
- Screenshot `build-vm/cef-shell-xcom-strip.jpg`: X login wall renders,
  images on (QR tile image missing, minor). No address bar in shell yet —
  padlock gate N/A until shell draws one with real cert state.

## Verdict
Working custom shell, clean fingerprint, wrong RAM result and older
engine. Not a sender/harvest promotion candidate vs Brave 392 / Canary
406. Value: proven host+bench harness; re-bench when CEF 159+ dist lands
or on Mac arm64. Next levers if pursued: in-process GPU (422.6 one run,
within variance), 80×60 (383), feature-strip libcef rebuild (source
build, Mac only).
