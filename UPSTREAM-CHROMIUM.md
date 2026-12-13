# Chromium upstream contribution — proposal (NOT submitted)

Status: prepared 2026-12-13. **No submission without Sam's exact approval.**
This is a findings + patch-proposal document, not a CL.

## What we measured

Agent workloads (CDP selector harvest, in-place reply, process recycle)
on x.com, Linux VM, headed Xvfb, PSS median-of-3, 15s settle:

- Canary 161 strip single-process: **405.6 MB static, 432 MB soak median,
  stable 8/8, reply mechanics 1.1–1.6s** — champion.
- Brave 159 strip: 391.8 logged-out, 503→650–712 logged-in, slower.
- Chrome 159 strip: 474.8. CEF 158 shell: 449.7. Falkon 140: 492.4.
- JS heap at login wall 22–40 MB; **shell/GPU/process count is the cost**.
- `--single-process --no-zygote`: Brave −70 MB, Canary −18, Chrome ~0.
- DOM discard does not reclaim RAM; fresh process does.
- 256 MB sustained logged-in SPA: impossible with current engines.

Full data: README.md, BENCH.md, OPTIMIZATIONS.md, bench/*.json.

## Patch proposals (ranked, upstream-plausible)

1. **Documentation**: official low-memory/agent configuration guide —
   single-process, renderer-limit, raster threads, heap cap, cache budget,
   feature disables, recycle cadence, with measured deltas. Zero code risk,
   immediate value. Most likely accepted.
2. **Flag audit**: `--disable-features` second occurrence silently overrides
   first (found in Falkon configs) — warn or merge. Small, testable.
3. **Memory**: renderer regrowth >1.1 GB/10 min on SPA unstripped;
   heap-cap + GC interaction data for Memory Saver tuning.
4. **Single-process stability**: load-dependent teardown peak kills whole
   browser (Brave 3/3 soak crashes); crash-recovery/session-restore data.

Not proposed: UA spoofing, fingerprint evasion, feature ports by config —
engine code only, honest UA always.

## Gerrit process (researched 2026-12-13)

Source: chromium.googlesource.com docs/contributing.md

1. Google/Gerrit account required.
2. Contributor License Agreement: Individual CLA online, or Corporate CLA
   listing authorized contributors explicitly.
3. Add name/contact to AUTHORS file in first patch (not standalone).
4. Gerrit credentials: chromium-review.googlesource.com/new-password
   (also chromium.googlesource.com/new-password per newer docs).
5. depot_tools + `git cl upload` from a Chromium checkout
   (~100 GB, hours build — Mac M3 Max 64GB/2TB is the build machine).
6. Branch off origin/main, reasonable patch size, commit checklist,
   reviewers + bug reference, `Test:` tag in description.
7. External reviewer checklist: AUTHORS entry reviewed by Googler,
   CLA verified at go/cla.

## Blockers / decisions for Sam

- CLA: individual (Sam Clark) vs corporate (Muse Enterprise Solutions)?
- Account email for Gerrit/AUTHORS.
- Checkout/build on MacBook (one-paste script route; terminal excluded
  for Muse, Sam pastes).
- Exact approval before any `git cl upload`.

Nothing submitted. Nothing uploaded.
