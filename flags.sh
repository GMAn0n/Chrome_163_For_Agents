# Shared strip flags — sourced by launchers. Measured recipe, see OPTIMIZATIONS.md.
# Fingerprint essentials deliberately KEPT: headed, native UA, WebGL SwiftShader,
# images on, plugins. Do not add --ignore-certificate-errors or UA spoofs.
AI_BROWSER_FLAGS=(
  --single-process --no-zygote
  --renderer-process-limit=1 --process-per-site
  --num-raster-threads=1
  --disable-threaded-compositing --disable-threaded-animation
  --js-flags="--max-old-space-size=128 --max-semi-space-size=1 --initial-old-space-size=8 --optimize-for-size --no-concurrent-marking --no-concurrent-sweeping"
  --disk-cache-size=1048576 --media-cache-size=1048576
  --enable-features=HighEfficiencyModeAvailable
  --disable-features=Translate,MediaRouter,OptimizationHints,AIPromptAPI,AISummarizationAPI,LiveCaption,OnDeviceSpeechRecognition,WebOTP,MediaSessionService,AutofillServerCommunication,CalculateNativeWinOcclusion,Prerender2,BackForwardCache,SpareRendererForSitePerProcess,MediaEngagementBypassAutoplayPolicies,PreloadMediaEngagementData
  --disable-component-update --disable-domain-reliability
  --disable-client-side-phishing-detection --disable-speech-api
  --disable-print-preview --disable-default-apps
  --disable-breakpad --disable-crash-reporter
  --disable-gpu-shader-disk-cache --disable-application-cache
  --disable-background-networking --disable-sync --disable-translate
  --disable-extensions --disable-dev-shm-usage
  --disable-blink-features=AutomationControlled
  --use-gl=angle --use-angle=swiftshader
  --lang=en-US --no-first-run --no-default-browser-check
  --hide-crash-restore-bubble --mute-audio --autoplay-policy=user-gesture-required --host-resolver-rules="MAP *.doubleclick.net 127.0.0.1, MAP *.googlesyndication.com 127.0.0.1, MAP *.googleadservices.com 127.0.0.1, MAP *.ads-twitter.com 127.0.0.1, MAP *.analytics.twitter.com 127.0.0.1, MAP ads.x.com 127.0.0.1, MAP *.amazon-adsystem.com 127.0.0.1, MAP *.criteo.com 127.0.0.1, MAP *.taboola.com 127.0.0.1, MAP *.outbrain.com 127.0.0.1, MAP video.twimg.com 127.0.0.1"
)
# macOS (Darwin): single-process Canary was killed on macOS launch
# (allocator/crashpad failure, 2026-12-14). Strip the flags below so
# macOS runs multi-process with native GL and a 384 MB JS heap;
# Linux flags above are unchanged.
if [ "$(uname -s)" = "Darwin" ]; then
  _filtered=()
  for _flag in "${AI_BROWSER_FLAGS[@]}"; do
    case "$_flag" in
      --single-process|--no-zygote|--use-gl=angle|--use-angle=swiftshader|--disable-dev-shm-usage|--disable-threaded-compositing|--disable-threaded-animation|--disable-gpu-shader-disk-cache|--disable-blink-features=AutomationControlled|--renderer-process-limit=*|--process-per-site)
        ;;
      --js-flags=*)
        _filtered+=(--js-flags="--max-old-space-size=1024 --max-semi-space-size=1 --initial-old-space-size=8 --optimize-for-size --no-concurrent-marking --no-concurrent-sweeping")
        ;;
      *)
        _filtered+=("$_flag")
        ;;
    esac
  done
  AI_BROWSER_FLAGS=("${_filtered[@]}" --window-size=800,600)
  unset _filtered _flag
fi
# Notes:
# --no-sandbox is added by launchers only when AI_BROWSER_NO_SANDBOX=1
# (VM/container need; it shows a banner — a UI tell, not JS-detectable).
# Ad sinkhole: prefer relay/proxy-level (AI_BROWSER_PROXY). Host-resolver
# variant banners; enable only with AI_BROWSER_SINKHOLE=1.
