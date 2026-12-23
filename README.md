# Snorega Nidra

An iOS sleep companion that plays **Yoga Nidra** until you drift off, watches
your night using only **sound and vibration**, and wakes you **softly at the
right moment** — all wrapped in a calm watercolor sea of blues and purples.

## The night, start to finish

1. **Drift off** — a ~25-minute guided Yoga Nidra (synthesized narration over
   procedurally generated ocean waves), or any YouTube video you paste in.
   You can sign in to YouTube inside the player; the session persists.
2. **Sleep onset** — 10 consecutive minutes of stillness and quiet and the app
   knows you're gone: the narration fades out over a minute and the screen
   sinks into a near-black night sea.
3. **Monitoring** — every 30 seconds the mic and accelerometer are fused into
   one sensor epoch: motion activity (actigraphy), loudness,
   breathing-band regularity, and Apple's built-in **snore classifier**.
   An honest 3-stage model (awake / light / deep — no fake REM claims) builds
   your hypnogram on-device. Nothing is recorded or uploaded.
4. **Soft wake** — inside the window **[T−15 min, T+15 min]** the first drift
   into light sleep starts the wake ramp: waves fade in from silence over
   3 minutes while the sea warms from indigo to dawn rose, with gentle haptics.
   Still deep at T+15? The alarm fires anyway — the deadline is a contract.
5. **Morning** — sleep score, watercolor hypnogram, snore timeline, saved to
   history (SwiftData) and exported to **Apple Health** as sleep-analysis
   samples (inBed / asleepCore / asleepDeep / awake).

Safety nets: local **fail-safe notifications** are scheduled at the deadline
the moment a session starts (cancelled when the in-app wake plays), and a
**battery alarm** wakes you to plug in if the charge drops below 7 % unplugged.

## Architecture

```
SnoregaNidraKit (Swift package — zero UIKit/HealthKit imports)
  SensorEpoch ──► SleepSessionEngine ──► [EngineCommand]
                    │  OnsetDetector · StageClassifier · SnoreDetector
                    │  WakeScheduler · BatteryGuard · SleepScore
                    └─ HealthKitMapping (pure) · Simulation (DSL + simulator)

App (SwiftUI shell)
  LiveEpochAggregator (mic + CoreMotion + battery → epochs)
  SessionRunner (executes commands: audio, haptics, notifications, HealthKit)
  Watercolor UI (wave dial, nidra player, night monitor, wake, summary)
```

The engine is **pull-based**: it owns no clocks and no sensors. The app feeds
it real epochs; the testing framework feeds it scripted ones. Time comes from
epoch timestamps, so a full night runs in milliseconds under test.

## The testing framework

Scripted nights are written in a scenario DSL and driven through the *same
engine the app ships*:

```swift
NightScenario(start: lightsOut, segments: [
    .restless(minutes: 20),
    .still(minutes: 12),          // onset fires 10 min in
    .sleep(.deep, minutes: 90),
    .snoring(minutes: 15, intensity: 0.8),
    .sleep(.light, minutes: 150), // wake fires when the window opens
], seed: 42)
```

The simulator asserts phase order, onset accuracy, snore recall, the
wake-window contract, battery alarms, HealthKit sample boundaries, and a
**golden ASCII hypnogram** that pins the staging algorithm.

```bash
./scripts/test.sh        # 49 tests — works with Command Line Tools alone
swift run nidra-sim      # watch three full nights play out in your terminal
```

`nidra-sim` prints, for each canned night (typical / deep sleeper / dying
battery): the phase log, every engine command with its wall-clock time, the
hypnogram, score, snore minutes, and the exact HealthKit export.

The app itself has a UI smoke test that walks all phases in ~40 s using the
`-simulatedNight` launch argument (scripted sensors, compressed time):

```bash
cd App
xcodebuild -project SnoregaNidra.xcodeproj -scheme SnoregaNidra \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

## Running the app

```bash
open App/SnoregaNidra.xcodeproj    # run the SnoregaNidra scheme on a device
```

`App/SnoregaNidra.xcodeproj` is committed, so no generation step is needed.
It is the output of `scripts/gen-xcodeproj.py`, which mirrors `App/project.yml`.
After you change targets, settings or add/remove source files, regenerate and
commit the result (object ids are stable, so diffs stay small):

```bash
python3 scripts/gen-xcodeproj.py   # works on Linux and macOS
# or, on macOS: brew install xcodegen && (cd App && xcodegen generate)
```

Nightly ritual: plug the phone in, place it face-down on the mattress near
your chest, start the session. The screen dims itself; the app stays
foreground all night (standard for sensor-based sleep apps — iOS suspends
backgrounded apps, and a suspended app can hear nothing and wake no one; the
`audio` background mode plus the fail-safe notifications cover accidents).

## Honest limitations

- **Staging accuracy**: motion + sound is real actigraphy-class sensing, but
  it is not polysomnography. Light/deep boundaries are estimates; REM is not
  claimed at all.
- **YouTube login**: plain youtube.com sign-in inside the player usually
  sticks (persistent cookie store), but Google sometimes blocks web-view
  logins. Proper OAuth + playlist browsing needs a Google Cloud client (v2).
- **Snore detection** uses Apple's built-in classifier; very quiet snoring
  below the mic's noise floor won't register.
- Phones on nightstands (not on the mattress) degrade gracefully to
  sound-dominated sensing.
