<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="AirPod Mute logo">
</p>

<h1 align="center">AirPod Mute</h1>

<p align="center">Press your AirPods stem to mute your Mac's mic, in any app.</p>

## Why

The AirPods mute button works only in apps that support it. In the others, macOS says "Cannot Control Mic with AirPods" and you stay live. AirPod Mute catches that press and mutes every microphone on your Mac.

## Install

[Download the latest release](https://github.com/saeedvaziry/airpods-mute/releases/latest) and move the app to Applications. It updates itself.

Needs macOS 14 or later and an administrator account. Allow microphone access when asked: it hides the macOS warning, and no audio is recorded.

## Good to know

- The button mutes only while an app is using the mic. At other times it is play/pause.
- macOS still plays its "failed" sound when you press.
- An iPhone used as a microphone cannot be muted.
- If you hide the menu bar icon, open the app again to bring it back.

## Build

```sh
scripts/build-app.sh
open "dist/AirPod Mute.app"
```

To publish a version, see [Releasing](docs/RELEASING.md).

AirPods is a trademark of Apple Inc. This project is not affiliated with Apple.
