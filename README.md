# Focusly — Pomodoro timer

<img src="docs/flyer.png" alt="focusly flyer" width="420">

**[Download the Android APK](https://github.com/kwyankson10-crypto/focusly/releases/latest)**

Dark, tomato-red productivity timer.

## Features
- Focus / Short break / Long break modes (long break after every 4 focus sessions)
- Start, pause, reset and skip; animated gradient ring
- Timer is based on wall-clock end time, so it stays accurate if the UI lags
- Haptic + system sound when a session ends
- Adjustable lengths (sliders), saved locally
- **Stats** tab: today's sessions & minutes, day streak, all-time hours,
  7-day bar chart and recent session log (with Clear history)

## Limitations
- No background notification: if Android suspends the app, the alert plays
  when you return (the remaining time is still correct).

## Run
```
flutter pub get
flutter run
flutter test
flutter build apk --release
```
