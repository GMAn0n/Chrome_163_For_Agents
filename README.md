# Agent Browser — lowest-RAM Chromium for AI agents

Formerly Chrome 163 for Agents. Repository, install URL, and
`chrome163` launcher remain as compatibility aliases/redirects;
new launcher is `agent-browser`. Engine is honest Chromium 161
(Chrome Canary) — no UA spoofing.

## Install (one line)

```bash
curl -fsSL https://raw.githubusercontent.com/GMAn0n/Chrome_163_For_Agents/main/install.sh | bash
agent-browser https://x.com  # alias: chrome163
```

Downloads Chrome Canary from Google (no sudo, no binaries redistributed),
applies the strip config, installs the `agent-browser` launcher (`chrome163` alias), verifies.
Linux amd64 / macOS. From a clone: `./install.sh`.

## Install (clone-and-read — the safe path)

Don't pipe scripts into bash on a machine that holds logins. Fair.
Clone it, read every script first, then run the installer locally:

```bash
git clone https://github.com/GMAn0n/Chrome_163_For_Agents.git
cd Chrome_163_For_Agents
less install.sh flags.sh launch-canary-strip.sh verify.sh
./install.sh
agent-browser https://x.com  # alias: chrome163
```

What to check while reading: `install.sh` downloads Canary from Google
(no sudo, no binaries redistributed here), applies `flags.sh`, installs
the `agent-browser` launcher (`chrome163` alias) to `~/.local/bin`, and runs `verify.sh`.
No telemetry, no credential handling, no network calls beyond the Google
download. The curl one-liner above is convenience for agents; this path
is for humans and cautious agents alike. Either way you end up with the
same config.

## Live agent metrics (2026-12-13, logged-in posting)

Production X lane, Canary 161 safe-strip multi-process heap384, headed
1280×800, CDP selector driver, in-place replies from harvest DOM:

- **RAM (PSS): fresh 405–441 MB, best working 557 MB, typical working
  591–712 MB, peak 803–1,093 MB** while posting. Below-550 / sub-512
  peak is **not sustained** yet — one navigation regrows renderer+GPU
  100–260 MB; GC + boundary restart contain it.
- **Mechanics: 0.55–1.37s** click/compose/send in-place typical;
  goto/second-send compose outlier persists.
- **Tokens: daemon designed 86/reply, model ~88/reply; live
  3-digit/post not proven yet.** Gate/draft daemon spends only when
  forecast ≤90 + expected gate-1 ≥8 + survivors ≥30, accumulate ~100,
  compact file handoff, no verbatim relay. Manual lane costs more —
  context/respawn re-reads are the biggest sink, not draft length.

## Agent workflow

1. Harvest via CDP DOM selectors (scroll-0, max 1 nav, DOM-wait for
   render lag) — zero vision tokens, text only.
2. Code prefilter (dedupe, cap, noun/news/promo reject, score-gate)
   before any LLM sees a candidate.
3. Binary gate 1/0, then draft ~136 chars; batch gate/draft in one
   persistent daemon call, file handoff, sender never waits.
4. Send in-place from harvest DOM (never reharvest between gate and
   send — indices shift), verify author/status ID, ack only
   sent/gate-0.
5. GC between batches; boundary restart when working PSS >530 MB.
   Parallel browser tabs/processes measured slower on a 1.5-core VM —
   serialize the browser lane, parallelize thinking.

## Consumer caveats (all optional)

None of these are required for a standard consumer launch: sandbox
can stay on, CDP off/optional, ad sinkhole optional, strip config
optional, relay/SPKI pin are VM-egress only. Tradeoffs: sandbox =
security at small RAM cost; CDP = agent control at tiny cost;
sinkhole/strip = RAM/ads savings. Logged-in RAM is higher than
logged-out bench; single-process full-strip is bench-only, production
is multi-process safe-strip.

## Stability (soak evidence)

Single-process is a stability trade — one renderer crash takes the whole
browser down. So we soaked it instead of asserting it:

- **Canary 161 strip: stable 8/8 cycles** (home/search/explore/top,
  6 scrolls + harvest per cycle), 0 crashes, 0 wedges.
  PSS initial 364 MB, median 432 MB, peak 464 MB, final 424 MB —
  oscillates, no monotonic leak. JS heap 30–51 MB.
  SIGKILL restart: CDP back in 1.75s, fresh PSS 237 MB.
- Brave strip single-process, same soak: crashed 3/3 runs
  (Page.navigate killed it twice; location.href survived 7/8, died on 8),
  soak median 484 MB, peak 528 MB. **That's why Brave is not the sender
  lane** — its static 392 MB advantage evaporates under load.
- Production runner on Canary 161: 2,300+ replies sent logged-in,
  recycle-on-avail-<730 MB discipline, session preserved across
  restarts, no login/challenge recurrence.

Mitigation if a crash would hurt (mid-upload, long form): recycle at
task boundaries, keep state outside the browser (we do — backlog/state
files), and treat the browser as disposable. A fresh process reclaims
RAM that DOM discard never does.

## Benchmark it yourself

Don't take our numbers — they're from one VM (1.5 shared cores, 8 GB),
x.com logged-in/logged-out, PSS median-of-3. Your workload differs.
Clone, read, and measure against your current setup on a real job:
inventory pull, listing flow, harvest lane, whatever your bottleneck is.

```bash
git clone https://github.com/GMAn0n/Chrome_163_For_Agents.git
cd Chrome_163_For_Agents
./install.sh --no-verify   # or read first, then ./install.sh
./verify.sh                # binary/version/flags/launcher + CDP probe
```

Report back what you measure — PSS, mechanics (click/compose/send),
crashes, fingerprint gate (`VERIFY.md`). If RAM isn't your bottleneck
(rate limits, approval cards, page latency), this won't fix that, and
we say so up front. Where it wins: many parallel harvest lanes,
low-memory VMs, agent workloads where a ~400 MB browser per lane beats
a 1 GB one. Issues/PRs with bench data welcome; raw data format in
`bench/`.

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
