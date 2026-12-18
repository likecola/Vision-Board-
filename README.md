# 2027 Vision Board ✨

**▶ [Try it live](https://likecola.github.io/Vision-Board-/)**

Vision boards are hard to start. This web app makes it easy: **answer 3 questions, get a board that fits your mood, then just fill in your photos.** A mascot named Stella guides you through a retro handheld-console screen.

There is no server and no account. Your board and photos stay in your own browser.

*(한국어 안내: [README.ko.md](README.ko.md))*

---

## How it works

1. **Boot intro** — PRESS START, a cartridge slides in, Stella says hello
2. **Find your mood** — 3 questions, pick 2 cards on each (Korean / English)
3. **Result** — your type, a tip on what photos to add, a mood breakdown, and your best combo
4. **Your board** — tap a photo slot to add your own picture, edit text cards (with suggested phrases), drag to move, pinch with two fingers to resize and rotate
5. **Export** — save or share a story image, an animated story video, or a board image

## The five moods

| Mood | Type | Export background |
|---|---|---|
| ✨ Pioneer (개척자) | Declares it, then makes it happen | Stage light, mountain peaks |
| 🌿 Observer (관찰자) | Chooses calm and its own pace | Forest, mist, fireflies |
| 💪 Doer (실천가) | Builds results with daily routines | Grid, activity rings, rulers |
| 🔮 Maker (창작자) | Creates a path of their own | Neon glow, perspective grid, circuit lines |
| 🌍 Explorer (탐험가) | Chases new places and experiences | Travel route, compass |

In code the keys are `manifestation`, `soft_life`, `that_girl`, `cyber_dream` and `wanderlust`.

## Features

- **Menu** — Add / Background / Find mood / Export / New board. The first time you open it, a panel explains each button.
- **2027 countdown** — counts down to 00:00 on 1 January 2027 in the device's own time zone
- **Export**
  - Story image: 1080×1920 (9:16), with a different font, background and border for each mood
  - Animated story: 720×1280, about 5 seconds. The live board and mood-specific background motion are recorded together. MP4 or WebM depending on the browser
  - Board image: a high-resolution PNG
  - A preview before saving, and the device share sheet where available
- **Sound effects** — synthesized with WebAudio, no audio files
- **Phone mode** — some animations and blurs are reduced for stability

---

## Development

Flutter 3.41 / Dart 3.11, web only (it uses `dart:html`).

```bash
flutter pub get
flutter run -d chrome
flutter test
```

Add `?intro=0` to the URL to skip the intro.

### Structure

```
lib/
├── main.dart               app entry, board screen, menu, card editing
├── src/                    part files of main.dart
│   ├── models.dart             mood themes, card and background models
│   ├── export.dart             story image / video / PNG rendering
│   ├── console_widgets.dart    console buttons
│   ├── particles.dart          per-mood particles
│   ├── background_painters.dart
│   └── card_painters.dart      tape, pins, screen effects
├── intro.dart              boot intro and mascot
├── diagnosis.dart          quiz screen
├── diagnosis_data.dart     questions, moods, copy
├── countdown.dart          2027 countdown
├── web_synth.dart          sound effect synthesis
├── fonts.dart              loading the full Korean font
└── build_info.dart         version label, light-mode detection
tools/build_web.sh          release build
```

### Changing copy

The bundled `Jua` font is a subset that holds every character used in the app's source code, so nothing has to be downloaded for normal use. **After adding or changing Korean text, rebuild the subset** with `tools/make_jua_subset.py` (the commands are at the top of that file). Korean that a user types and that is not in the subset still works: the full font is downloaded from Google Fonts the first time the text editor opens.

### Deploying (GitHub Pages)

1. Bump `kAppVersion` in `lib/build_info.dart`.
2. Run `./tools/build_web.sh`. It adds the build number to the file names so old caches are not reused.
3. Push the contents of `build/web`, plus a `.nojekyll` file, to the `gh-pages` branch.
4. Check that the `v<version> · <build>` label shown in the app matches.

---

## Anonymous usage counts (optional)

The app can count visits and a few button presses with [GoatCounter](https://www.goatcounter.com) (free, no cookies, no personal data). Photos and board contents are never sent anywhere.

1. Create a site at goatcounter.com.
2. Put its code (the `xxx` of `xxx.goatcounter.com`) into `VB_GOATCOUNTER` in `web/index.html`.
3. Rebuild and deploy. While the code is empty, nothing is counted.

Events: `quiz-done/<mood>`, `export/story-image`, `export/story-video`, `export/png`, `share/opened` (share sheet opened), `share/saved-file`, `board/photo-added`, `board/menu-opened`, `board/export-sheet`. The code is in `lib/analytics.dart`.

## Photos and licensing

The app ships with no photos. Everyone adds their own to the empty photo slots.

## Known limitations

- Boards live only in the browser's storage, so they do not move between devices.
- On phones the recorded video shows less motion inside the board than on a computer.
- A very wide board looks small in a vertical image.
