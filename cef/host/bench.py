#!/usr/bin/env python3
"""Bench cef-shell: PSS + fingerprint on x.com logged-out. Separate Xvfb/CDP/cache; runner untouched."""
import json, os, shutil, signal, subprocess, sys, time, urllib.request
sys.path.insert(0, os.path.expanduser("~/workspace/browsers/pylibs"))
import websocket  # websocket-client

ROOT = os.path.expanduser("~/workspace/ai-browser/cef")
OUT = os.path.join(ROOT, "build-vm/out")
PORT = 9234

def spki():
    ca = "/usr/local/share/ca-certificates/hatch-egress-ca.crt"
    p = subprocess.run(f"openssl x509 -in {ca} -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64",
                       shell=True, capture_output=True, text=True)
    return p.stdout.strip()

def pss_tree(pid):
    # all descendants
    kids = {}
    for d in os.listdir("/proc"):
        if d.isdigit():
            try:
                with open(f"/proc/{d}/stat") as f:
                    parts = f.read().rsplit(") ", 1)[1].split()
                kids.setdefault(int(parts[1]), []).append(int(d))
            except Exception:
                pass
    stack, seen = [pid], []
    while stack:
        p = stack.pop(); seen.append(p); stack += kids.get(p, [])
    total, rows = 0, []
    for p in seen:
        try:
            pss = 0
            with open(f"/proc/{p}/smaps_rollup") as f:
                for line in f:
                    if line.startswith("Pss:"):
                        pss = int(line.split()[1]); break
            with open(f"/proc/{p}/cmdline", "rb") as f:
                cmd = f.read().replace(b"\0", b" ").decode(errors="replace")[:110]
            total += pss; rows.append((p, round(pss/1024, 1), cmd))
        except Exception:
            pass
    return round(total/1024, 1), rows

def cdp_eval(expr):
    targets = json.load(urllib.request.urlopen(f"http://127.0.0.1:{PORT}/json", timeout=5))
    page = next(t for t in targets if t.get("type") == "page")
    ws = websocket.create_connection(page["webSocketDebuggerUrl"], timeout=10)
    ws.send(json.dumps({"id": 1, "method": "Runtime.evaluate",
                        "params": {"expression": expr, "returnByValue": True}}))
    while True:
        msg = json.loads(ws.recv())
        if msg.get("id") == 1:
            ws.close()
            r = msg["result"]["result"]
            return r.get("value", r)
    # unreachable

FP = """JSON.stringify({ua:navigator.userAgent,webdriver:navigator.webdriver,
platform:navigator.platform,langs:navigator.languages,plugins:navigator.plugins.length,
pluginNames:[...navigator.plugins].map(p=>p.name),tz:Intl.DateTimeFormat().resolvedOptions().timeZone,
screen:[screen.width,screen.height],inner:[innerWidth,innerHeight],secure:isSecureContext,
href:location.href,title:document.title,ready:document.readyState,
articles:document.querySelectorAll('article').length,
hw:navigator.hardwareConcurrency,mem:navigator.deviceMemory||null,
uaData:navigator.userAgentData?{brands:navigator.userAgentData.brands,mobile:navigator.userAgentData.mobile,platform:navigator.userAgentData.platform}:null,
webgl:(()=>{try{const c=document.createElement('canvas');const g=c.getContext('webgl')||c.getContext('experimental-webgl');
if(!g)return null;const e=g.getExtension('WEBGL_debug_renderer_info');
return e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):g.getParameter(g.RENDERER)}catch(e){return 'err:'+e}})(),
heap:performance.memory?{used:Math.round(performance.memory.usedJSHeapSize/1048576),limit:Math.round(performance.memory.jsHeapSizeLimit/1048576)}:null})"""

def run_once(single, settle=15):
    cache = f"/tmp/cef-shell-cache-{single}"
    shutil.rmtree(cache, ignore_errors=True)
    env = dict(os.environ, DISPLAY=":105", TZ="America/New_York", LANG="en_US.UTF-8",
               CEF_URL="https://x.com/", CEF_CACHE=cache, CEF_PORT=str(PORT),
               CEF_SINGLE=str(single), CEF_PROXY="http://127.0.0.1:18080",
               CEF_SPKI=spki(), MALLOC_ARENA_MAX="1",
               CEF_WIDTH=os.environ.get("CEF_WIDTH","1280"), CEF_HEIGHT=os.environ.get("CEF_HEIGHT","800"))
    # strip egress proxy env so only relay is used
    for k in list(env):
        if k.lower().endswith("_proxy") and k != "CEF_PROXY":
            del env[k]
    log = open(f"/tmp/cef-shell-{single}.log", "wb")
    proc = subprocess.Popen(["nice", "-n", "19", os.path.join(OUT, "cef-shell"),
                            *(os.environ.get("CEF_EXTRA","").split() if os.environ.get("CEF_EXTRA") else []),
                            "--disable-features=Translate,MediaRouter,OptimizationHints,AIPromptAPI,AISummarizationAPI,LiveCaption,OnDeviceSpeechRecognition,WebOTP,MediaSessionService,AutofillServerCommunication,CalculateNativeWinOcclusion,Prerender2,BackForwardCache"],
                            env=env, stdout=log, stderr=log, start_new_session=True)
    try:
        deadline = time.time() + 60
        while time.time() < deadline:
            if proc.poll() is not None:
                raise RuntimeError(f"exited early rc={proc.returncode}, see /tmp/cef-shell-{single}.log")
            try:
                json.load(urllib.request.urlopen(f"http://127.0.0.1:{PORT}/json/version", timeout=2))
                break
            except Exception:
                time.sleep(0.5)
        else:
            raise RuntimeError("CDP never came up")
        time.sleep(settle)
        pss, rows = pss_tree(proc.pid)
        fp = json.loads(cdp_eval(FP))
        pss2, _ = pss_tree(proc.pid)
        return {"single": single, "pss_mb": pss, "pss_after_fp_mb": pss2,
                "procs": rows, "fp": fp}
    finally:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except Exception:
            pass
        proc.wait(timeout=10)
        log.close()
        shutil.rmtree(cache, ignore_errors=True)

if __name__ == "__main__":
    # Xvfb :105 separate from runner :104
    if subprocess.run(["pgrep", "-f", "Xvfb :105"], capture_output=True).returncode != 0:
        subprocess.Popen(["Xvfb", ":105", "-screen", "0", "1280x800x24"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        time.sleep(1)
    results = []
    for single in [int(x) for x in sys.argv[1:]] or [1, 1, 1, 0]:
        try:
            r = run_once(single)
            print(json.dumps(r), flush=True)
            results.append(r)
        except Exception as e:
            print(json.dumps({"single": single, "error": str(e)}), flush=True)
            results.append({"single": single, "error": str(e)})
        time.sleep(2)
    with open(os.path.join(ROOT, "build-vm/bench-cef.json"), "w") as f:
        json.dump(results, f, indent=1)
