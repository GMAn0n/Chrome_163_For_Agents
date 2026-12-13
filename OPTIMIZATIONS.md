# RAM optimization hunt — tried, failed, next (2026-12-12)

Method: x.com/home logged-out, fresh profile, 15s settle, PSS median-of-3,
headed Xvfb. Variance ±30–60 MB between runs is real; only median deltas
>~20 MB are trusted. JS heap used at login wall: 22–40 MB — **shell/GPU/
process count is the cost, not JS.**

## Proven levers (in the recipe)
| Lever | Measured effect |
|---|---|
| `--single-process --no-zygote` | Brave −70 MB, Canary −18 MB, Chrome 159 ~0 |
| Strip set (features/services off, raster 1, no threaded compositing) | Brave 503→462 multi-process |
| Heap 128 + GC flags | ~0 at login wall; caps SPA regrowth logged-in (untested soak) |
| Cache 1 MB (per-site measured) | x.com optimum; 10 MB = +20 MB PSS, faster load; 0 MB slower |
| Ad sinkhole at relay/proxy | 0 browser RAM; host-resolver variant banners |
| Ephemeral profile + process recycle | DOM discard does NOT reclaim; fresh process does |
| Resolution 1280×800→320×240 | −25 MB Brave, −29 MB Falkon; fingerprint cost |

## Tried and rejected (measured)
- Images off: 0 saving, context/fingerprint loss.
- GPU off / software rasterizer: −40–60 MB but WebGL null = bot tell.
- Low-end-device mode: worse (Brave 392→419).
- Memory reclaimer / GC pressure flags: no gain / worse.
- DOM discard to about:blank: PSS rose (allocator/BFCache retention).
- Falkon adblock off, extensions off: ~0 delta.
- Parallel browser lanes on 1.5-core/8 GB VM: slower overall (CPU contention).

## Untried levers, ranked (estimate / risk — NOT measured)
1. **CEF minimal shell** — est. −35–60 MB vs Canary (→330–390). Risk: PDF
   plugin absence (0 vs 5), UA-CH completeness. See `cef/DESIGN.md`.
2. **Relay-level everything**: sinkhole + image/font subsetting at proxy —
   est. −0–20 MB browser, load-time win. Risk: fingerprint if assets differ.
3. **`--in-process-gpu` / GPU process merge** (multi-process lanes):
   est. −10–30 MB. Risk: crash coupling, WebGL string change — gate it.
4. **V8 `--lite-mode` / `--wasm` off** where site allows: est. −5–15 MB.
   Risk: API/feature probes detect absence; x.com may need WASM paths.
5. **Fontconfig minimal / single font family**: est. −3–10 MB.
   Risk: font-enumeration fingerprint.
6. **mimalloc/jemalloc preload vs glibc arenas**: est. −0–20 MB, variance
   reduction. Risk: allocator behavior under single-process crash.
7. **zram/swap tuning (host level)**: doesn't cut PSS, cuts OOM/wedge rate.
8. **content_shell / custom Chromium build**: est. 300–360 MB.
   Risk: fingerprint-poor, 100 GB checkout, hours build. 256 MB path only.
9. **QtWebEngine feature-strip rebuild** (Falkon lane): est. 492→400–440
   stacked. Older engine (152 dev) — product story, not RAM champion.

## Hard floors / honesty
- 128 MB with real rendering + fingerprint: impossible. Renderer alone >200.
- 256 MB: only via content_shell/custom build, fingerprint-poor today.
- Sub-400: achieved (Brave 392). 162 sub-400: plausible with recipe.
- Any browser failing fingerprint essentials is not used, regardless of RAM.
