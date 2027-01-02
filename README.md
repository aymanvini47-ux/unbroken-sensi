# unbroken sensi — iOS wrapper

Native iOS wrapper: **Objective-C + UIKit + WKWebView** (no SwiftUI), for maximum compatibility.

- `IPHONEOS_DEPLOYMENT_TARGET = 12.0` — the lowest target current Apple tools allow
  (Xcode 15 line). **iOS 10–11 cannot be targeted with current Apple tools**; Xcode
  dropped them, and no current macOS runner can build for them. The app therefore
  runs on **iOS 12 up to the latest iOS** (including future versions such as iOS 26/27
  as long as Apple keeps backward compatibility).
- On launch it loads the web app immediately. The HTML app plays its own
  entrance splash video (with Skip/Sound), so there is no native video layer.
- Loads bundled `UnbrokenSensi/www/index.html` (self-contained exported app).
- Real device info is injected into JS before page scripts run:

  ```js
  window.UnbrokenDevice = {
    model: "iPhone12,8",      // hardware identifier, e.g. iPhone SE 2
    deviceName: "iPhone",
    iosVersion: "17.4",
    systemName: "iOS",
    totalStorage: 128000000000,  // bytes
    freeStorage: 44000000000,
    usedStorage: 84000000000
  };
  // Refresh on demand:
  window.onDeviceInfo = function(d){ /* ... */ };
  window.webkit.messageHandlers.deviceInfo.postMessage(null);
  // Open Free Fire:
  window.webkit.messageHandlers.openFreeFire.postMessage(null);
  ```

## Build an unsigned IPA (GitHub Actions)

Push this folder as the **root of a GitHub repository** (so `.github/workflows/`
sits at the repo root; if this folder is a subfolder of a bigger repo, move
`.github/` to that repo's root and adjust the paths in the workflow).
Then run **Actions → Build unsigned IPA → Run workflow** and download the
`UnbrokenSensi-unsigned-ipa` artifact.

The result is an **unsigned** `.ipa`. It will not install until it is signed
with your own Apple ID — see `README-SIGNING.md` (Moroccan Darija).


### FPS window (no picture-in-picture)
See `CHANGES-FPS-WINDOW-NO-PIP.md`: ACTIVE FPS shows the app's own small draggable window, then opens Free Fire. All picture-in-picture code was removed. A normal app window cannot stay over Free Fire on iOS; the `fps-tweak/` SpringBoard window can, on a jailbroken device only.
