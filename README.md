# Timewise

Alarms, timers and a talking clock — living in the macOS menu bar.

- **Menu bar** shows the next alarm or timer (or the clock time, or both — your call).
- **Alarm groups** keep related alarms together: one group named *Eat Medicine* can hold three alarms with their own repeat rules.
- **Individual alarms** live outside any group — use *New alarm* on the Alarms screen.
- **Intervals** — any alarm can repeat every N minutes / hours / days from its start time, resetting each night (09:00 + 4 hours → 09 · 13 · 17 · 21).
- **Timers** are named countdowns, startable from the menu bar panel.
- **Talking clock** speaks “It is 9:45 AM” at a chosen interval (1, 2, 3, 5, 10, 15, 30, 60 minutes) in slow, normal or fast speech.
- **Desktop panel** — optional card pinned to the desktop with the next up and a live countdown; drag it anywhere, position is remembered.
- **World clock** — add any city from the system zone table, see its time, offset and day/night state, and star the ones you want in the menu bar as `☀ LON 06:41`.
- **Meeting planner** — set a time in one city, read it in all of them, graded green (business hours) to red (night), with a slot finder for the next three days.
- **Snooze and nag** — `Snooze 9m` parks a ringing alert (5/9/10/15), and an alert that's still on screen can re-ring every 60 seconds.
- **Missed-while-asleep report** — one card after a sleep or relaunch: `3 alarms missed while asleep · latest …`, with `Ring once` or `Skip` instead of a burst or silence.
- **Desk facts** — optional `W50` and `68%` (day elapsed) in the menu bar.

## Install

Download `Timewise.dmg` (or `Timewise.zip`) from [Releases](https://github.com/nixonshock/timewise/releases/latest), open it and drag **Timewise** onto the `Applications` alias.

The build is ad-hoc signed, so the first launch is blocked by Gatekeeper. Pick one:

```bash
xattr -dr com.apple.quarantine /Applications/Timewise.app
```

or dismiss the dialog → **System Settings › Privacy & Security › Open Anyway**.

## Build from source

```bash
./install.sh        # builds, ad-hoc signs and installs into /Applications
```

Requires Xcode Command Line Tools (`xcode-select --install`). No Xcode project needed.

## Where the data lives

`~/Library/Application Support/Timewise/state.json` — alarms, timers and preferences.
Settings → *Show data file* reveals it in Finder.

## Notes

- Menu bar only (`LSUIElement`). The Dock icon appears while the main window is open.
- Alarms play a chime and speak the name through the system voice. Notification Center banners are optional (Settings → Notifications).
- Recurrence: once, daily, or selected weekdays.
