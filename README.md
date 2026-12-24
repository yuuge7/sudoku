# SUDOKU

**Nine by nine. No mercy.**

An offline, ad-free Sudoku for Android, built in Flutter with a neo-brutalist
interface: flat blocks, 3px ink borders, hard shadows with zero blur, and no
gradients anywhere.

Every puzzle it generates is proven to have **exactly one solution** and to be
**solvable by pure logic** — you are never asked to guess, and the hint engine
always has a real deduction to show you.

[![Release](https://img.shields.io/github/v/release/yuuge7/sudoku?label=release&style=flat-square)](https://github.com/yuuge7/sudoku/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/yuuge7/sudoku/ci.yml?branch=main&style=flat-square)](https://github.com/yuuge7/sudoku/actions)
[![Flutter](https://img.shields.io/badge/flutter-3.47-blue?style=flat-square)](https://flutter.dev)
[![License](https://img.shields.io/badge/license-MIT-black?style=flat-square)](LICENSE)

---

## Screenshots

| Home | Game (dark) | Game (light) |
| --- | --- | --- |
| ![Home](docs/screenshots/home.png) | ![Game](docs/screenshots/game.png) | ![Game light](docs/screenshots/game-light.png) |

| Daily Challenge | History | Settings |
| --- | --- | --- |
| ![Daily](docs/screenshots/daily.png) | ![History](docs/screenshots/history.png) | ![Settings](docs/screenshots/settings.png) |

---

## Features

**Play**
- Five difficulties — Casual, Easy, Medium, Hard, Brutal — graded by the
  *technique* a puzzle requires, not by clue count, which lies.
- Pencil marks with a 3×3 micro-grid per cell. Long-press a digit to jot a note
  without leaving the mode you are in.
- Full undo/redo, including the notes a placement wiped out.
- Hints that teach: each one names the technique (*hidden single*,
  *locked candidates*, *X-Wing*, …) and explains the deduction before you
  choose whether to place the digit. When something has to be ruled out first,
  the hint walks through it one step at a time and shades the cells involved.
- Configurable mistake limit — 3, 5, or off entirely for a zen run.
- Auto-save on every move. Kill the app mid-puzzle and it comes back untouched,
  timer included. There is one save slot, and starting another puzzle asks
  before it replaces a game you have made progress in.

**Daily Challenge**
- One puzzle per calendar day, derived from the date, so every device gets the
  same grid without a server.
- Capped at Medium and eased off at weekends: a streak is only motivating while
  it stays reachable, so no daily is ever harder than Medium and Saturday and
  Sunday are the gentlest days of the week.
- Calendar of solved days with streak tracking. Missed days stay playable.

**Progress**
- Per-difficulty records: played, win rate, best and average time, streaks.
- Bar chart of recent games, coloured by win / flawless / loss.
- Seven achievements, all derived from stored aggregates.
- A **year heatmap** of every day you played, one square per day, with a day
  detail panel and an **on this day** list showing the same date in earlier
  years.

**Your data stays yours**
- **Export** writes every setting, record, streak, calendar day and the game in
  progress to a JSON file, through the system save dialog — it opens on
  Downloads and you can put it anywhere.
- **Import** restores that file on a new phone. There is no account and no
  cloud, so this file is the migration path.

**The rest**
- Five palettes (Acid, Riso, Terminal, Newsprint, Blueprint), light and dark.
- Optional extras, each its own switch in Settings: peer and same-digit
  highlighting, completion flashes, remaining-digit counts, the timer,
  auto-cleaning notes, a one-tap fill-notes key, the quit confirmation,
  animations, haptics and sound.
- Custom puzzle entry — type in a grid from a newspaper; it is rejected unless
  it is legal and uniquely solvable.
- English and Romanian.
- Tablet and landscape layout.
- **No internet permission, no ads, no analytics, no accounts.** Everything is
  on the device.

---

## Download

Grab the latest signed APK from the
[Releases page](https://github.com/yuuge7/sudoku/releases/latest). Every push to
`main` publishes a new one.

It is a universal APK (~46 MB) carrying arm64, arm32 and x86_64 binaries, so it
installs on any phone or emulator without you having to pick a variant.

---

## Tech

| Layer | Choice | Why |
| --- | --- | --- |
| State | `flutter_riverpod` (Notifier API) | No codegen, testable without a widget tree |
| Storage | `hive_ce` with hand-written JSON codecs | No build_runner step; a model change can't corrupt an old save, and the same codecs are the backup format |
| Engine | Pure Dart, zero Flutter imports | Unit-testable, runs in an isolate |
| Type | System fonts, heavy weights | No font downloads, so no network permission |

### Project structure

```
lib/
├── engine/        Pure Dart: solver, generator, technique-based rater, hints
├── data/          Models with JSON codecs, Hive boxes, repositories, backup
├── state/         Riverpod controllers (game, settings, stats, daily)
├── theme/         Design tokens, ThemeData, the Brutal widget kit
├── screens/       home · game · stats · history · daily · custom · settings
├── l10n/          ARB files (en, ro); the .dart files are generated
└── utils/         Formatting, achievements
test/
├── engine/        Solver, generator uniqueness, difficulty rating, hints
├── data/          Backup round-trip, per-day activity aggregation
├── state/         Game controller: moves, mistakes, undo, win, persistence
└── widget/        Screen smoke tests
tool/
├── generate_icons.dart   Regenerates the launcher icon from code
└── render_history.dart   Renders the History screen preview image
```

### How the engine works

1. **Solver** — bitmask constraint propagation with minimum-remaining-values
   backtracking. `countSolutions(limit: 2)` is the uniqueness gate.
2. **Logic solver** — solves the way a person does, one named technique at a
   time, hardest-technique-last. This both rates difficulty and powers hints.
3. **Generator** — fills a random complete grid, then removes clues one at a
   time, rejecting any removal that creates a second solution *or* pushes the
   puzzle past the tier's technique ceiling. Generation runs in an isolate.

A seed produces the same puzzle every time, which is what makes the Daily
Challenge reproducible offline.

---

## Getting started on another machine

**Prerequisites**

- Flutter **3.47** or newer on the `stable` channel (Dart 3.13+)
- Android SDK with platform 34+ and the **cmdline-tools** component installed
- A JDK — 17, 21 or 25 all work with the Gradle 9.3 / AGP 9.1 setup here

```bash
git clone https://github.com/yuuge7/sudoku.git
cd sudoku

flutter pub get
flutter gen-l10n          # generates lib/l10n/app_localizations*.dart
flutter doctor            # fix anything it flags
flutter run               # or: flutter run -d <device-id>
```

The generated localization files are gitignored on purpose — `flutter run` and
`flutter build` regenerate them, so never commit them.

If `flutter doctor` complains about Android licenses:

```bash
flutter doctor --android-licenses
```

A fresh clone has **no keystore**, and that is fine: `android/app/build.gradle.kts`
falls back to the debug signing key, so debug and release builds both work
without any secrets.

**Checks before you push**

```bash
dart format lib test
flutter analyze
flutter test
```

CI runs exactly these three, plus a debug build.

---

## Release signing

> **Read this before touching the keystore.**
>
> The keystore is the app's identity. **If you lose it**, Android will refuse to
> install any future build over an existing install, and the app can only ever
> be republished under a new package name. **If it leaks**, anyone can sign a
> package that Android treats as a legitimate update to your app.
>
> `*.jks`, `*.keystore`, `android/key.properties` and `keystore.b64` are all in
> `.gitignore`. Never commit them, never paste them into an issue, never mail
> them to yourself.

### What is already set up

`sudoku-release.jks` lives in the project root, with `android/key.properties`
pointing at it:

```properties
storePassword=<the password you were given>
keyPassword=<the same password>
keyAlias=sudoku
storeFile=../sudoku-release.jks
```

Back the keystore up in **at least two places outside the repo** — a password
manager attachment and an encrypted drive, for instance — together with the
password and the alias. None of it is recoverable.

Record the certificate fingerprint so you can prove later that a build came
from the same key:

```bash
keytool -list -v -keystore sudoku-release.jks -alias sudoku | grep SHA256
```

The current key's fingerprint is
`C2:E4:6D:74:90:D6:0F:78:18:E6:8C:45:00:7A:FD:74:7C:3F:95:1C:DC:1B:55:21:51:EE:76:0C:7A:C3:82:FF`.

### Using the key on another machine

1. Copy `sudoku-release.jks` to the new machine's project root over an
   encrypted channel. Not a public repo, not chat, not email.
2. Recreate `android/key.properties` by hand with the same four values.
3. Build and confirm the signature matches the fingerprint above. Use
   `apksigner` from the Android build-tools — modern APKs carry only v2/v3
   signatures, so `keytool -printcert -jarfile` reports "Not a signed jar file"
   even on a correctly signed build:

   ```bash
   flutter build apk --release
   "$ANDROID_HOME/build-tools/36.0.0/apksigner" verify --print-certs \
     build/app/outputs/flutter-apk/app-release.apk
   ```

### Giving CI the key

The keystore never enters git. Encode it once:

```bash
base64 -w0 sudoku-release.jks > keystore.b64      # macOS: base64 -i sudoku-release.jks -o keystore.b64
```

Then in **Settings → Secrets and variables → Actions**, add four repository
secrets:

| Secret | Value |
| --- | --- |
| `KEYSTORE_BASE64` | the entire contents of `keystore.b64` |
| `KEYSTORE_PASSWORD` | the store password |
| `KEY_PASSWORD` | the key password (same as the store password here) |
| `KEY_ALIAS` | `sudoku` |

Delete `keystore.b64` afterwards. The workflow decodes it into the runner at
build time, wipes it in a step that always runs, and the runner is destroyed
after the job.

Without these secrets the release workflow **fails on purpose** rather than
publishing a debug-signed APK.

---

## Release automation

Every push to `main` runs `.github/workflows/release.yml`:

1. Reads `version:` from `pubspec.yaml` and bumps the **minor** component.
2. Walks forward until it finds a tag that does not exist yet, so a re-run
   produces the next version rather than colliding with a published release.
3. Runs `flutter analyze` and `flutter test` — a failure aborts before any tag
   or release is created.
4. Restores the keystore from secrets and builds a signed universal APK with
   `--build-name=X.Y --build-number=<n>`.
5. Commits the bumped `pubspec.yaml` back to `main` as
   `chore: release vX.Y [skip ci]`, tags it `vX.Y`, and publishes a GitHub
   Release named **`Sudoku vX.Y`** with the APK attached and auto-generated
   notes.

```
push 1  →  tag v1.1  →  release "Sudoku v1.1"  (build 2)
push 2  →  tag v1.2  →  release "Sudoku v1.2"  (build 3)
push 3  →  tag v1.3  →  release "Sudoku v1.3"  (build 4)
```

`pubspec.yaml` keeps a full semver (`1.2.0+3`) because pub requires three
components; the tag, the release title and the Android `versionName` all use
the two-part `X.Y` form. The build number only ever increases, so Android and
the Play Store always accept the upgrade.

**A release can never overwrite another one**: the version is bumped before the
tag exists, and the tag is checked for collisions first. Two guards stop the
bump commit from re-triggering the workflow — the `[skip ci]` marker, and the
fact that pushes made with `GITHUB_TOKEN` do not start new workflow runs.

To cut a **major** version, edit `version:` in `pubspec.yaml` by hand (say to
`2.0.0+n`) and push; CI takes it from there.

`.github/workflows/ci.yml` covers pull requests and side branches: format,
analyze, test, debug build. It signs nothing and releases nothing.

---

## Contributing

1. Branch off `main` — `feat/daily-notifications`, `fix/undo-notes`, and so on.
2. Conventional commits: `feat:`, `fix:`, `chore:`, `docs:`, `refactor:`,
   `test:`.
3. `dart format lib test`, `flutter analyze` and `flutter test` must all pass.
4. Open a pull request. CI runs the same checks.

**Pushing to `main` publishes a release.** Work on a branch and merge when the
change is ready to ship.

House rules worth knowing:

- The engine (`lib/engine/`) must never import Flutter. It is pure Dart so it
  can be tested and run inside an isolate.
- Colours come from `BrutalTokens`, never from a literal in a widget. That is
  what keeps the five palettes swappable.
- No gradients, no blurred shadows, no corner radius beyond 2px. The design
  rules are the design.
- `.gitignore` hides **every** `.md` file except this one. To track a new
  Markdown file on purpose: `git add -f FILE.md`. That also applies to
  `.github/` issue and pull request templates.

### Regenerating the launcher icon

The icon is painted in code, not exported from a design tool:

```bash
flutter test tool/generate_icons.dart
```

It rewrites the mipmap PNGs and the splash mark. It lives in `tool/` rather
than `test/` so a normal `flutter test` run never touches the repo.

---

## Roadmap

- Killer Sudoku and a 6×6 kids mode
- A tutor that walks the whole deduction chain for a cell
- Practice mode targeting one specific technique
- Local streak notifications and a weekly recap card
- Unlockable palettes earned by streaks
- Camera capture of a printed grid

---

## License

[MIT](LICENSE)
