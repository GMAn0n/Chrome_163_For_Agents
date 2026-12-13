# Custom minimal shell on Chromium 161 — design (2026-12-12)

Goal (Sam): cut Falkon and Brave entirely, build our own shell, save the ~50 MB
shell tax, beat Brave strip 392 MB. Qt only if it earns its keep.
Measured standings (x.com logged-out, 15s settle, PSS median-of-3, 1280×800):
Brave 159 strip-single **392** < Canary 161 strip-single **406** <
Chrome 159 strip **475** < Falkon 140/Qt6.11 **492**.

## What SwiftShader is (Sam asked)
Software GPU: renders WebGL/canvas/compositing on CPU when no real GPU exists
(our VM). ANGLE translates WebGL→Vulkan/GL calls into SwiftShader. It matters
because WebGL renderer = null is a bot tell; SwiftShader gives a non-null
ANGLE renderer string at ~0 measured PSS delta on Falkon, and Chrome/Canary
already ship it. llvmpipe is Mesa's equivalent (Falkon/Qt path, 143 MB lib
on disk). Keeping SwiftShader, dropping llvmpipe, is part of the Qt exit.

## Options

### A. CEF (Chromium Embedded Framework) 161 — RECOMMENDED
- What: libcef + tiny host app (C++ ~500 LOC: window, CDP/DevTools hook,
  cookie persistence, proxy config). We own shell: no tabs UI, no history,
  no extensions, no sync, no translate, no PDF viewer unless enabled.
- Engine: real Chromium 161 (CEF tracks Chrome stable/beta; 161 = beta
  channel build, pin exact CEF binary distribution, never auto-update).
- RAM estimate: Canary strip-single 406 includes Chrome shell (tabstrip,
  omnibox, profile services, component updater remnants). CEF minimal host
  removes most shell services. Published CEF minimal apps idle ~180–280 MB
  PSS empty page; x.com login wall adds renderer+GPU ~120–180 MB.
  **Estimate: 330–390 MB median, target ≤370** — beats Brave 392 if
  single-process (`--single-process` supported in CEF, same crash caveat)
  + strip recipe from lowest-ram-config.md applies verbatim.
- Fingerprint: native UA must be set to match engine (CEF default UA
  includes no Chrome token mismatch if configured: set
  `user_agent` = Chrome/161 Linux string, UA-CH via
  `CefRequestContext` + accept-language en-US,en). webdriver false (no
  automation flags), plugins: CEF has no PDF plugin by default — 0 plugins
  vs Chrome 5 PDF viewers is a tell; mitigate by enabling CEF PDF viewer
  or accept risk on harvest lane, keep Canary/Brave for sender until proven.
  WebGL SwiftShader non-null via `--use-gl=angle --use-angle=swiftshader`.
  Secure padlock: our shell draws address bar; must show real cert state
  from CefLoadHandler/SSL status, never fake it.
- Build: Mac M3 Max — download CEF 161 binary dist (arm64), CMake host app,
  ~10 min build. VM — CEF linux64 dist, same CMake, runs under Xvfb headed.
  No Chromium source compile needed. This is the one-paste path.
- Risks: CEF single-process unsupported-ish (works, crash = whole app;
  recycle cadence handles), PDF plugin tell, UA-CH completeness,
  Widevine absent (irrelevant x.com), CEF version lag behind Canary by days.

### B. Chromium content_shell 161
- What: Chromium's own minimal test shell from source tree.
- RAM: leanest possible, est. **300–360 MB** — no shell services at all.
- Fingerprint: worst. UA/content_shell tells, no plugins, no PDF, sparse
  feature set, missing APIs sites probe. Harvest-only at best.
- Build: full Chromium source checkout (~100 GB, hours even on M3 Max,
  impossible on 8 GB VM beside runner). Not one-paste. Reject for now;
  revisit only if CEF RAM misses and Mac becomes build farm.

### C. Electron 161-ish
- Node runtime + shell: +60–100 MB over CEF, version lags Chromium.
  Reject — pays shell tax we are trying to delete.

### D. Qt 6.20 / Falkon 160 (current package)
- Engine capped Chromium 152 dev. Floor 492 measured; shell surgery
  stacked estimate 400–440. Even perfect execution likely loses to
  Brave 392 and CEF estimate, on an older engine. Keep as own-stack /
  open-source story, not RAM champion. Mac rebuild still worthwhile
  for the Falkon 160 product, not for the runner lane.

### E. Brave strip (incumbent champion)
- 392 measured, fingerprint clean, zero build. Costs: Brave shell/features
  we don't control, engine 159, upstream decisions. Fallback lane.

## RAM budget — where 50 MB shell saving comes from
Chrome/Canary shell services (profile, sync stubs, component update,
extensions host, tab/omnibox UI, PDF, translate, media router) ≈ 40–70 MB
PSS even stripped. CEF host app ≈ 5–15 MB. Net saving vs Canary strip:
**~35–60 MB → 406 → ~350–375**. Vs Brave: shell leaner but Brave already
stripped its fork; net **~10–40 MB → ~355–385**. Sub-400 with margin,
162 sub-400 comfortably when CEF 162 dist lands.

## Fingerprint gate (must pass before any send)
Padlock screenshot real cert state, webdriver false, UA/UA-CH 161 matching
engine, langs [en-US,en], TZ America/New_York, screen 1280×800, WebGL
ANGLE SwiftShader non-null, images on, secureContext true, plugins
documented (PDF viewer on or explicit risk acceptance), canvas/TextMetrics
161 behavior present (real engine — free win vs Qt 152).

## Build plan
1. Mac: `build-cef161.sh` — fetch CEF 161 arm64 dist, CMake minimal host
   (window, address bar w/ cert state, CDP port 9234, proxy=relay,
   persistent cookie dir, strip flags baked in), launch x.com, VERIFY.md gate.
2. VM: same source, CEF linux64 dist, Xvfb headed, nice-19 bench
   standardized median-of-3 vs Brave 392 / Canary 406. Runner untouched
   (separate CDP port/profile) until gate + RAM both pass.
3. If ≤385 median + fingerprint pass: promote to harvest lane, soak,
   then sender trial at chunk boundary with Canary rollback.
4. Package as Falkon 161 shell (GPL/CEF BSD licensing noted) only on
   Sam's word.

## Verdict
CEF 161 custom shell is the only path that plausibly beats Brave 392
without a Chromium source build, on the newest engine, saving the
~50 MB shell tax. Qt/Falkon remains product story; Brave remains
fallback; Canary remains sender until CEF proves out.
