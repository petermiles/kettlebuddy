# Kettlebell Buddy

A macOS menu bar app that gets you off your chair and swinging a kettlebell during the workday, and teaches you how to do it if you've never touched one.

On the schedule you set (every hour from 9 to 5 on weekdays by default, or any interval or exact times you like), it reminds you to do a short kettlebell session: 2 to 5 minutes of kettlebell strength work, upper-back and neck mobility, leg mobility, or technique practice. By default a notification comes first and the session window opens if you don't respond within a few minutes; you can choose notification only, or the window right away. The session window is an ordinary Mac window that never steals focus on its own, and its screens scale to fit any display. You can start a session, snooze it, minimize it to the Dock or skip it with a reason, and pause reminders for an hour, the rest of the day or until you turn them back on. Reminders wait while your microphone or camera is in use and go out after the call.

**Website:** https://petermiles.github.io/kettlebuddy/

**Watch the 53-second tour:** [media/kettlebell-buddy.mp4](media/kettlebell-buddy.mp4)

## Screenshots

| | |
|---|---|
| ![A session reminder with the plate diagram](media/screens/prompt.png) | ![Coaching a set with the 3D mannequin](media/screens/coach.png) |
| **Session reminder:** what's in it, and which plates to put on the bell | **Coaching:** a 3D demo, spoken cues and a timer for every set |
| ![Morning check-in body map](media/screens/checkin.png) | ![Dashboard Today tab](media/screens/today.png) |
| **Check-in:** tap where it hurts and the day's plan adapts | **Today:** your plan, on-demand workouts and every session's status |
| ![Exercise library](media/screens/library.png) | |
| **Library:** 55 moves with the muscles they work, cues and safety notes | |

## Features

- **Your schedule:** pick the days, then either a repeating reminder (every 30 min to 3 h between a start and end time) or a list of exact times. A restart never repeats a reminder you've already had.
- **Guided sessions:** set and rep counts readable from across the room, spoken cues, automatic countdowns, rest timers and, at the end, a "how did that feel" rating for each move. Want one more? The finish screen suggests a move that works what the session didn't, or you pick any from the library, and it runs as guided sets too.
- **Teaching:** each of the 55 moves has a 3D mannequin animation you can rotate and slow down, a short real-person video, step-by-step cues, common mistakes, safety notes and a muscle map. About half also have start and end photos.
- **Morning check-in:** tap where it hurts on a front/back body map, on the side that hurts. The day's plan adapts: lighter weights, swapped moves, or mobility only. One-sided moves (rows, carries, lunges) work just the good side when the other is sore, and stretches add an extra set on a mildly sore side.
- **Progression:** a phased beginner program (fundamentals first, swings from week 3). Rate a move "Too easy" and pick more weight, more reps or both for next time; "Too hard" backs off the same way.
- **Your kettlebells:** in Plan & settings, pick the Yes4All 7.8-40 lb adjustable bell (every session shows which plates to keep on) or tap the separate bells you own, in lb or kg (every session tells you which bell to grab, and progression steps up to your next heavier one). A new install opens there first.
- **Dashboard:** today's plan, streaks and charts, history of every session, settings (hours, days, voice, which moves to include), the exercise library and on-demand workouts.

## Download

Easiest: give your AI assistant (Claude, ChatGPT, Codex, Cursor…) this prompt. It installs the app for you, or walks you through it if it can't run commands on your Mac:

> Install the Mac app Kettlebell Buddy for me. If you can run commands on my Mac, run this in a terminal: curl -fsSL https://petermiles.github.io/kettlebuddy/install.sh | sh (it downloads the latest release from github.com/petermiles/kettlebuddy, puts it in Applications and opens it). If you can't run commands, walk me through it one step at a time: open Terminal (Command-Space, type Terminal, press Return), paste that line, press Return. When it's open, remind me to allow notifications and finish the app's short setup.

The quickest way: open Terminal, paste this and press Return. It downloads the newest release, puts it in Applications and opens it, and because curl doesn't mark files as downloaded from the internet there's no security prompt to click through ([the script](docs/install.sh)):

```sh
curl -fsSL https://petermiles.github.io/kettlebuddy/install.sh | sh
```

Or get `KettlebellBuddy-<version>.dmg` from the [latest release](https://github.com/petermiles/kettlebuddy/releases/latest) (macOS 14 or later, Apple silicon and Intel), open it and drag **Kettlebell Buddy** to Applications.

With the `.dmg`, macOS blocks the first launch because the app isn't signed with an Apple Developer ID. To allow it:

1. Open Kettlebell Buddy from Applications and dismiss the warning.
2. In System Settings › Privacy & Security, scroll down and click **Open Anyway** next to Kettlebell Buddy, then confirm.

Or in Terminal: `xattr -dr com.apple.quarantine "/Applications/Kettlebell Buddy.app"`.

After the first launch it adds itself to your login items, so it starts whenever you log in.

**Updates install themselves.** A few hours after a new release (and at every launch), the app downloads it, swaps it in once no session is open and restarts; a notification says which version you now have. Kettlebell Buddy › Check for Updates… does it right away. Copies from 1.3.0 and earlier don't have this yet: download the next release once by hand.

## On your phone

**Web app:** https://petermiles.github.io/kettlebuddy/app/

The same program in your phone's browser: today's sessions, the morning check-in and body map, guided sets with the 3D figure, photos, video, spoken cues and timers, the "how did it feel" ratings and progression, history, progress, the exercise library and the workout builder. It has no reminders; open it when you have a few minutes.

- **Install it:** on iPhone, open the link in Safari, tap Share › Add to Home Screen, and set it up from the home screen icon (that copy keeps its own data, separate from Safari). On Android, Chrome › ⋮ › Install app. It works offline after the first visit.
- **Your data stays on the phone** (the browser's local storage), in the same `log.json` format the Mac app uses.
- **Bring your Mac's history over:** the Mac app keeps a copy of its log in iCloud Drive › Kettlebell Buddy › log.json. In the web app, Plan › your data › import log.json, and pick it. Sessions, check-ins and progression from both are kept; the phone takes the Mac's schedule and bells so both plan the same sessions.
- **And back:** Plan › your data › export log.json on the phone, then Session › Import Log… in the Mac app merges it in.

## Build from source

Needs macOS 14 or later and a Swift 6 toolchain (Xcode or just the Command Line Tools: `xcode-select --install`).

```sh
git clone https://github.com/petermiles/kettlebuddy.git
cd kettlebuddy
make install
```

This builds a release app into `~/Applications/KettlebellBuddy.app` and adds a LaunchAgent so it starts at login. Look for the kettlebell in the menu bar.

`make uninstall` removes the app and the LaunchAgent. Your log stays in `~/Library/Application Support/KettlebellCoach/`.

A `make install` copy doesn't update itself; pull and run `make install` again. To publish a release: `make release VERSION=1.4.0` (needs `gh`). It builds the universal disk image and creates GitHub release v1.4.0 with it; downloaded copies pick it up on their own.

## Tips

- **Voice:** the app uses the best English voice installed. For a natural one, download a Premium or Enhanced voice (System Settings > Accessibility > Spoken Content > System voice > Manage Voices), or pick "System voice" in the app's settings to use a Siri voice.
- **Videos:** replace any demo video by adding `~/Library/Application Support/KettlebellCoach/videos.json`, e.g. `{"kb_deadlift": "YouTubeID"}`.
- **Try a session now:** `make session S=SA` (SA/SB/SC strength, K1/K2 skill, M1-M3 mobility; add `ARGS=--swings` for the swing versions). Nothing is logged.

## Development

```sh
swift build
.build/debug/KettlebellCoach --session SA --mute --window-size 1280x800   # a session now, at a given window size
.build/debug/KettlebellCoach --dashboard --tab 0             # the dashboard without the scheduler
.build/debug/KettlebellCoach --render kb_deadlift,windmill /tmp/poses   # pose contact sheets, then quits
```

The 3D figure is built from SceneKit primitives in `UI/Mannequin.swift`. Moves are keyframed in `Model/Exercises.swift` and `Model/Moves+*.swift`: hands, feet and pelvis are placed as points in space and inverse kinematics bends the arms and legs to reach them. `--render` writes a contact sheet per move (each keyframe and halfway between keyframes, from three angles) and reports any target a limb can't reach.

The web app lives in `web/` (Preact, TypeScript, three.js) and builds into `docs/app/`, which GitHub Pages serves. `make web` (needs [bun](https://bun.sh)) re-exports the moves, body maps and the mannequin's motion from the Swift sources (`--export-web`, so the Swift code stays the one place they're defined; the 3D figure's frames are baked with the app's own inverse kinematics), checks that the TypeScript port of the program plans exactly the sessions the Swift program does (`bun run parity`), then builds. `cd web && bun run dev` serves it locally. `--import-log <file>` merges a log.json into this Mac's log from the command line.

## Disclaimer

This is not medical advice. Kettlebell training can injure you if done carelessly. Start light, learn the hinge before the swing, and stop and see a professional if something hurts sharply, goes numb or tingles.

## License

MIT, see [LICENSE](LICENSE). Third-party material is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
