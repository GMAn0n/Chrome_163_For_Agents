// Minimal CEF shell host — one window, one browser view, CDP, strip flags.
// Env: CEF_URL CEF_CACHE CEF_PORT CEF_SINGLE CEF_SPKI CEF_PROXY CEF_WIDTH CEF_HEIGHT
#include <cstdlib>
#include <cstdio>
#include <string>
#include <unistd.h>
#include "include/cef_app.h"
#include "include/cef_browser.h"
#include "include/cef_client.h"
#include "include/cef_life_span_handler.h"
#include "include/cef_load_handler.h"
#include <X11/Xlib.h>
#include "include/wrapper/cef_helpers.h"

static std::string Env(const char* k, const char* dflt) {
  const char* v = getenv(k);
  return v && *v ? v : dflt;
}
static int EnvInt(const char* k, int dflt) {
  const char* v = getenv(k);
  return v && *v ? atoi(v) : dflt;
}

class Client : public CefClient,
               public CefLifeSpanHandler,
               public CefLoadHandler {
 public:
  CefRefPtr<CefLifeSpanHandler> GetLifeSpanHandler() override { return this; }
  CefRefPtr<CefLoadHandler> GetLoadHandler() override { return this; }
  void OnAfterCreated(CefRefPtr<CefBrowser> b) override { browser_ = b; }
  bool DoClose(CefRefPtr<CefBrowser> b) override { return false; }
  void OnBeforeClose(CefRefPtr<CefBrowser> b) override {
    browser_ = nullptr;
    CefQuitMessageLoop();
  }
  void OnLoadEnd(CefRefPtr<CefBrowser> b, CefRefPtr<CefFrame> f,
                 int status) override {
    if (f->IsMain())
      fprintf(stderr, "LOAD_END status=%d url=%s\n", status,
              f->GetURL().ToString().c_str());
  }
  void OnLoadError(CefRefPtr<CefBrowser> b, CefRefPtr<CefFrame> f,
                   ErrorCode code, const CefString& text,
                   const CefString& url) override {
    if (f->IsMain())
      fprintf(stderr, "LOAD_ERROR code=%d text=%s url=%s\n", (int)code,
              text.ToString().c_str(), url.ToString().c_str());
  }
  CefRefPtr<CefBrowser> browser_;
  IMPLEMENT_REFCOUNTING(Client);
};


class App : public CefApp, public CefBrowserProcessHandler {
 public:
  CefRefPtr<CefBrowserProcessHandler> GetBrowserProcessHandler() override {
    return this;
  }
  void OnContextInitialized() override {
    CEF_REQUIRE_UI_THREAD();
    fprintf(stderr,"CTX_INIT\n");
    Display* dpy = XOpenDisplay(nullptr);
    int w = EnvInt("CEF_WIDTH", 1280), h = EnvInt("CEF_HEIGHT", 800);
    Window win = XCreateSimpleWindow(dpy, DefaultRootWindow(dpy), 0, 0, w, h, 0, 0, 0xffffff);
    XStoreName(dpy, win, "cef-shell");
    XMapWindow(dpy, win);
    XFlush(dpy);
    CefWindowInfo wi;
    wi.SetAsChild(win, CefRect(0, 0, w, h));
    CefBrowserSettings bs;
    bs.background_color = CefColorSetARGB(255, 255, 255, 255);
    CefBrowserHost::CreateBrowser(wi, new Client(), Env("CEF_URL", "https://x.com/"), bs, nullptr, nullptr);
    fprintf(stderr,"BROWSER_CREATE_CALL_DONE\n");
  }
  void OnBeforeCommandLineProcessing(
      const CefString& process_type,
      CefRefPtr<CefCommandLine> cmd) override {
    bool strip = !EnvInt("CEF_NOSTRIP",0); std::string skip = "," + Env("CEF_SKIP","") + ","; auto skipped=[&](const char* n){ return skip.find(std::string(",")+n+",")!=std::string::npos; };
    auto sw = [&](const char* n) { if (strip && !skipped(n)) cmd->AppendSwitch(n); };
    auto swv = [&](const char* n, const std::string& v) {
      if (strip && !skipped(n)) cmd->AppendSwitchWithValue(n, v);
    };
    if (EnvInt("CEF_SINGLE", 1)) { sw("single-process"); sw("no-zygote"); }
    swv("renderer-process-limit", "1");
    sw("process-per-site");
    swv("num-raster-threads", "1");
    sw("disable-threaded-animation");
    swv("js-flags",
        "--max-old-space-size=128 --max-semi-space-size=1 "
        "--initial-old-space-size=8 --optimize-for-size "
        "--no-concurrent-marking --no-concurrent-sweeping");
    swv("disk-cache-size", "1048576");
    swv("media-cache-size", "1048576");
    swv("enable-features", "HighEfficiencyModeAvailable");
    // NOTE: --disable-features must be passed on argv; appending it here segfaults CEF 158 (verified bisect).
    sw("disable-component-update");
    sw("disable-domain-reliability");
    sw("disable-client-side-phishing-detection");
    sw("disable-speech-api");
    sw("disable-print-preview");
    sw("disable-default-apps");
    sw("disable-breakpad");
    sw("disable-crash-reporter");
    sw("disable-gpu-shader-disk-cache");
    sw("disable-application-cache");
    sw("disable-background-networking");
    sw("disable-sync");
    sw("disable-translate");
    sw("disable-extensions");
    sw("disable-dev-shm-usage");
    swv("disable-blink-features", "AutomationControlled");
    swv("use-gl", "angle");
    swv("use-angle", "swiftshader");
    swv("lang", "en-US");
    sw("no-first-run");
    sw("no-default-browser-check");
    sw("mute-audio");
    std::string proxy = Env("CEF_PROXY", "");
    if (!proxy.empty()) cmd->AppendSwitchWithValue("proxy-server", proxy);
    std::string spki = Env("CEF_SPKI", "");
    if (!spki.empty()) cmd->AppendSwitchWithValue("ignore-certificate-errors-spki-list", spki);
  }
  IMPLEMENT_REFCOUNTING(App);
};

int main(int argc, char* argv[]) {
  CefMainArgs args(argc, argv);
  CefRefPtr<App> app(new App());
  int exit_code = CefExecuteProcess(args, app, nullptr);
  if (exit_code >= 0) return exit_code;

  CefSettings settings;
  settings.no_sandbox = true;
  settings.multi_threaded_message_loop = false;
  settings.remote_debugging_port = EnvInt("CEF_PORT", 9234);
  settings.log_severity = EnvInt("CEF_LOG",0) ? LOGSEVERITY_DEFAULT : LOGSEVERITY_DISABLE;
  if (EnvInt("CEF_LOG",0)) CefString(&settings.log_file) = "/tmp/cef-shell-debug.log";
  settings.persist_session_cookies = false;
  CefString(&settings.locale) = "en-US";
  CefString(&settings.accept_language_list) = "en-US,en";
  std::string cache = Env("CEF_CACHE", "/tmp/cef-shell-cache");
  CefString(&settings.root_cache_path) = cache;
  CefString(&settings.cache_path) = cache;
  // exe dir holds libcef.so + Resources symlinks (see launch script)
  char exe[4096];
  ssize_t n = readlink("/proc/self/exe", exe, sizeof(exe) - 1);
  if (n > 0) {
    exe[n] = 0;
    CefString(&settings.browser_subprocess_path) = exe;
    std::string dir(exe);
    dir = dir.substr(0, dir.rfind('/'));
    CefString(&settings.resources_dir_path) = dir;
    CefString(&settings.locales_dir_path) = dir + "/locales";
  }
  if (!CefInitialize(args, settings, app, nullptr)) return 1;
  CefRunMessageLoop();
  CefShutdown();
  return 0;
}
