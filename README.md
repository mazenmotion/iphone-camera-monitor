# Shooting Monitor: see your iPhone camera in landscape on your Mac

**English** · [العربية](README.ar.md)

A small free macOS app that turns a Mac into a **wireless iPhone camera monitor**. It takes the iPhone screen you mirror with AirPlay, rotates it to landscape, and shows it full screen, so you can check your framing, focus and light while you film yourself.

![Illustration: a sideways iPhone camera screen on the left, the same picture rotated to landscape on the right](docs/demo.png)

*Illustration, not a real recording.*

## Why

Film in landscape with the iPhone Camera app and the app only turns its icons. The screen itself stays portrait, so on the Mac the mirrored picture lies on its side. This app rotates it.

You keep using Apple's own Camera app, with its modes, including **Cinematic mode** with background blur. Nothing to install on the iPhone.

## Features

- Rotates the mirrored iPhone screen to landscape, full screen
- Works over Wi-Fi with Apple's Screen Mirroring, no cable
- Opens by itself when the iPhone connects
- Warns you when the mirroring drops
- Optional quick tour on first launch
- Flip and mirror the picture
- Shortcuts that work from any app
- English and Arabic, with right-to-left layout
- Records nothing, saves no video, and has no network code

## Install

You need macOS 15 or later and the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/mazenmotion/iphone-camera-monitor.git
cd iphone-camera-monitor
./build.sh
open "Shooting Monitor.app"
```

The first time:

1. Press **Open settings** and turn on **Shooting Monitor** in System Settings.
2. Press **Reopen the app**. macOS applies the permission after a restart of the app.

macOS calls it "screen recording" because the app reads the AirPlay window to rotate it.

## Use

The app shows a short tour the first time. You can skip it, and open it again from **How it works**.

![The four steps of the tour: prepare the Mac, connect the iPhone, turn the phone, control the picture](docs/tour-en.png)

1. On the Mac: in System Settings, search for **AirPlay Receiver** and turn it on.
2. Open Shooting Monitor.
3. On the iPhone: Control Center → **Screen Mirroring** → choose your Mac.
4. Open the Camera app and turn the phone sideways.

| Shortcut | Action |
|---|---|
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>R</kbd> | Show or hide |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>F</kbd> | Flip, if the picture is upside down |
| <kbd>⌃</kbd><kbd>⌥</kbd><kbd>Q</kbd> | Quit |
| <kbd>M</kbd> / <kbd>Esc</kbd> | Mirror / hide, while the picture is showing (<kbd>F</kbd> also flips) |

## Good to know

- Version 1.0 was used with an iPhone 15 Pro Max on an Apple silicon Mac with macOS 27.3. Version 1.1 keeps the same capture and rotation, with a new interface and new reconnect handling, and has not been tried with an iPhone yet. Other iPhones and Intel Macs should work but are not tested.
- AirPlay has a small delay. Use the picture for framing, not for lip sync.
- Do a short test recording before a real shoot. Mirroring can drop, so check the iPhone itself too.
- Apple's iPhone Mirroring app is a different feature. Close it first: AirPlay stops while it is in use.
- With the AirPlay window in full screen, the app expects a portrait Face ID iPhone. If the crop looks wrong, use the normal window.
- After you rebuild, macOS may ask for the permission again. If the switch is on but the app still asks, remove it from the list and add it again.

## Checks

`./test.sh` checks the crop maths and draws every screen in both languages, light and dark. It does not test a live connection. It needs no iPhone and no permission.

## License

[MIT](LICENSE). Made by [Mazen Motion](https://mazenmotion.com). Not affiliated with Apple.
