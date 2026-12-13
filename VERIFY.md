# Fingerprint + function gate — must pass before any send

1. Address-bar screenshot: secure padlock/tune icon, real domain,
   no red "Not secure", no cert interstitial. Only acceptable banner:
   `--no-sandbox` (VM) — host-resolver sinkhole banner means move
   sinkhole to relay.
2. JS probe: `navigator.webdriver === false`; UA native and matching
   engine major; UA-CH brands consistent; languages [en-US, en] (Brave
   may report [en-US] — document); timezone correct; screen = window
   size class; `isSecureContext === true`.
3. WebGL: renderer non-null ANGLE/SwiftShader string.
4. Plugins: PDF viewers present (Chrome/Canary 5, Brave 7). CEF 0-plugin
   risk must be mitigated or explicitly accepted for harvest-only.
5. Images on, page renders, selectors present (e.g. x.com
   `[data-testid="tweetText"]`, reply/compose/send), compose opens/closes
   unsent cleanly.
6. RAM: standardized median-of-3 PSS recorded in BENCH.md format.
7. Soak: repeated harvest cycles, crash/wedge rate, RAM growth,
   restart recovery with session preserved.

Fail any of 1–5: do not send from that lane. Roll back to proven lane.
