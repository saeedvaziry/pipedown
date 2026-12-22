<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="PipeDown logo">
</p>

<h1 align="center">PipeDown</h1>

<p align="center">Squeeze your AirPods stem to shut your Mac's mic up, in any app.</p>

## Why

The AirPods mute button works only in apps that support it. In the others, macOS says "Cannot Control Mic with AirPods" and you stay live. PipeDown catches that press and mutes every microphone on your Mac.

## Install

[Download the latest release](https://github.com/saeedvaziry/pipedown/releases/latest) and move the app to Applications. It updates itself.

Needs macOS 14 or later and an administrator account. Allow microphone access when asked: it hides the macOS warning, and no audio is recorded.

## Good to know

- The button mutes only while an app is using the mic. At other times it is play/pause.
- macOS plays its "failed" chime when you press. To replace it, turn on **Use PipeDown Sounds** in the menu. This also silences other alert sounds during calls.
- An iPhone used as a microphone cannot be muted.
- If you hide the menu bar icon, open the app again to bring it back.

## Build

PipeDown is written in [Blood](https://blood-lang.org). To build it you need an Apple silicon Mac, the Xcode Command Line Tools and [mise](https://mise.jdx.dev), which installs the Blood compiler. The app also runs on Intel Macs.

```sh
mise trust && mise install
mise exec -- blood test
scripts/build-app.sh
open "dist/PipeDown.app"
```

To publish a version, see [Releasing](docs/RELEASING.md).

AirPods is a trademark of Apple Inc. This project is not affiliated with Apple.
