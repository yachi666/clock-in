# Presence

[简体中文](./README.zh-CN.md)

![Stage](https://img.shields.io/badge/stage-active%20prototype-22C55E)
![Platform](https://img.shields.io/badge/platform-iOS-0A84FF)
![Swift](https://img.shields.io/badge/Swift-6.0-F05138)
![UI](https://img.shields.io/badge/UI-SwiftUI-111827)

> A quiet, privacy-first iOS attendance companion that turns office presence into automatic local records.

Presence is a native SwiftUI app for people who want attendance tracking to fade into the background. Set an office location once, let Core Location detect arrivals and departures, and review your month through a calm dashboard built around real workday progress.

## ✨ Preview

The screenshots below were captured from the iOS Simulator with seeded debug data.

| Monthly records | Dashboard | Office setup |
| --- | --- | --- |
| ![Presence monthly records demo](./screenshots/records-demo.jpg) | ![Presence dashboard demo](./screenshots/dashboard-demo.jpg) | ![Presence office setup demo](./screenshots/setup-demo.jpg) |

## Why Presence?

- **Set-and-forget tracking**: geofencing records office entry and exit candidates in the background.
- **Local-first data**: workplace configuration, region events, and attendance days are stored with SwiftData.
- **Workday-aware summaries**: the dashboard uses a holiday calendar cache to separate working days from public holidays.
- **Native iOS feel**: SwiftUI screens, haptics, MapKit setup, dark mode, and a Live Activity target.
- **Debuggable product surface**: a demo data launch argument makes it easy to review the real dashboard state without waiting for location events.

## Current Status

Presence is an **active prototype**, not a production App Store release. The repository already contains the native app, widget target, shared domain logic, persistence layer, and unit tests. The location and attendance flows are still being validated on simulator and device.

## Features

- 📍 Office setup with MapKit and current-location confirmation
- 🧭 Geofence monitoring through `CLCircularRegion`
- 🕒 Arrival and departure validation with debounce rules
- 📆 Monthly dashboard with present, pending, future, holiday, and transfer-workday states
- 📋 Swipeable monthly records view with per-day check-in/check-out times
- 🌗 System, light, and dark appearance modes
- 🧩 Live Activity widget target for in-office duration
- 🧪 Unit tests for rules, tracking coordination, dashboard loading, holidays, and persistence

## Quick Start

Requirements:

- Xcode 16 or newer
- iOS 17.0+ simulator or device
- Swift 6.0 toolchain

Run from Xcode:

1. Open `Presence.xcodeproj`.
2. Select the `Presence` scheme.
3. Choose an iOS simulator.
4. Build and run.

Run tests from the command line:

```bash
xcodebuild test \
  -project Presence.xcodeproj \
  -scheme Presence \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## Demo Data

To launch straight into a realistic dashboard during development, pass this debug-only launch argument:

```text
--presence-demo-data
```

It seeds:

- a completed workplace setup near Shanghai,
- current-month attendance records with varied arrival/leave times,
- a small holiday calendar cache so workday totals render immediately.

The seeder is compiled only in `DEBUG` builds and is safe to leave out of release builds.

## Architecture

```text
Presence/
  App/          Root routing, app state, location-event bridge, debug data seeding
  Dashboard/    Monthly calendar, records page, dashboard loading coordinator
  Setup/        MapKit workplace setup and current-location flow
  Tracking/     Core Location monitoring and attendance coordination
  LiveActivity/ ActivityKit controller

Shared/
  Domain/       Attendance rules, day identifiers, summaries, clock abstractions
  Persistence/  SwiftData models and attendance store
  Holidays/     Holiday calendar parsing, caching, and API loading
  LiveActivity/ Shared ActivityKit attributes

PresenceTests/  Unit tests for domain, persistence, dashboard, setup, and tracking
```

## Repository Notes

- `requirement.md` contains the original product requirements.
- `docs/superpowers/specs/` keeps design and implementation specs.
- `docs/superpowers/plans/` keeps execution plans for approved work.
- `scripts/install-to-device.sh` helps install a local build on a connected device.

## Roadmap

- [x] Native SwiftUI app foundation
- [x] Dashboard, monthly records, and setup surfaces
- [x] Local SwiftData persistence
- [x] Debug data path for visual review
- [ ] Device validation for background location behavior
- [ ] More complete China holiday data handling and offline fallback
- [ ] Notification and Live Activity polish
- [ ] Public release checklist, privacy copy, and license decision

## Contributing

Issues, design notes, test cases, and focused pull requests are welcome. For code changes, please keep PRs small, include the user-facing behavior being changed, and run the unit tests before submitting.

## License

No license has been published yet. Until a license is added, all rights are reserved by the repository owner.
