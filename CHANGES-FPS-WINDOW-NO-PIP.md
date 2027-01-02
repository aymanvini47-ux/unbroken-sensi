# unbroken sensi — FPS window changes (as in the prompt)

## What was changed
- Removed ALL picture-in-picture code from the app: no AVPictureInPictureController,
  no AVPictureInPictureVideoCallViewController, no AVSampleBufferDisplayLayer,
  no PiP delegate, no silent keep-alive player.
- ACTIVE FPS now: starts the real FPS/CPU/RAM/temperature metrics, shows the
  app's own small 140x60 draggable UIWindow with the selected metrics
  (FPS by default, green/yellow/red by value), then after 0.35s opens
  Free Fire Normal or MAX, whichever is installed.
- The window updates every 0.5s from the same live metrics as the FPS tab.
  It is a normal app window: no video, no live/AO VIVO controls, no +15/-15.
- Both copies were changed identically: `ios/UnbrokenSensi/ViewController.m`
  and `github-upload/UnbrokenSensi/ViewController.m`. Nothing else in the
  design, menus or finished tabs was touched.

## The one iOS limit (unchanged, stated plainly)
A normal / ESign-signed app cannot draw its own window over another app.
When Free Fire comes to the front, iOS hides every window of this app, so
the FPS window is visible inside unbroken sensi and again when you return,
but not over Free Fire. Only two routes can show FPS over Free Fire:
1. Picture-in-picture (removed here, as requested), or
2. The SpringBoard tweak in `github-upload/fps-tweak/` (fixed 92x60 window
   over every app) — that route needs a jailbroken device.

So this source does exactly the prompt's code changes; whether the window
stays visible inside Free Fire depends on the route above, not on more code
in the normal app.
