<p align="center">
  <img src="docs/images/icon.png" width="96" alt="Helm app icon">
</p>

<h1 align="center">The Helm Of Skyl</h1>

<p align="center">
  A native macOS command centre for running a mobile product.<br>
  One window over Supabase, Cloudflare, App Store Connect, Expo/EAS and Resend,
  with live metrics, health checks, and the actions you'd otherwise need five dashboards for.
</p>

<p align="center">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-macOS%2014%2B-0A84FF?logo=apple&logoColor=white">
  <img alt="Dependencies" src="https://img.shields.io/badge/dependencies-none-2ea44f">
</p>

<!-- Screenshots: add images to docs/images/ and reference them here. -->

## Why

Running a small app means living in a dozen browser tabs: Supabase for users,
Cloudflare for traffic, App Store Connect for builds and reviews, Expo for
releases, Resend for email. Helm pulls all of it into a single frosted-glass Mac
window and puts the common support and incident actions one click away.

## Features

**Monitoring**
- **Overview**: live gauges for traffic, visitors, signups, total users and
  blocked threats, each with a week-over-week trend and sparkline.
- **Analytics**: daily / weekly / monthly charts (Swift Charts) of signups,
  engagement ratios, review volume and average rating.
- **Stack health**: pings Supabase, Cloudflare, your API and Resend, and shows
  green/red status per layer.
- Per-service screens for **Supabase**, **Cloudflare**, **App Store Connect**,
  **Expo/EAS** and **Resend**.

**Actions**
- **User lookup** by email or `@username`: profile, activity stats, follow
  graph, then suspend/restore, adjust coins, disable sign-in, or email the user.
- **User segments**: new this week, suspended, and "ghost" accounts that signed
  up but never posted.
- **Incident mode**: re-run health probes, purge the Cloudflare cache, copy a
  full incident report, and jump to each provider's console.
- **Email composer** that sends through Resend from your verified domain.
- Destructive actions (cache purge, disabling auth) require confirmation, and
  every action is written to a session **audit terminal** (⌘J).

**Interface**
- **Command palette** (⌘K) with fuzzy search over every screen and action.
- **War Room**: full-screen mission-control view of live telemetry and health.
- **Board Room** (⌘B): executive summary with a 0–100 composite "pulse" score
  and the latest customer review sentiment.
- Native `NSVisualEffectView` vibrancy, a Matrix-style boot sequence, and
  power-on sounds synthesized at runtime with `AVAudioEngine` (no audio assets).

## Engineering highlights

- **Pure Swift, zero third-party dependencies.** About 10k lines of SwiftUI on
  the Observation framework (`@Observable`) and Swift concurrency
  (`async`/`await`, structured tasks).
- **App Store Connect auth done locally.** Short-lived ES256 JWTs are signed
  with CryptoKit from the `.p8` key, with no server in between.
- **Secrets never touch the repo.** Credentials are stored in the macOS
  Keychain, backed by an owner-only (`0600`) file in Application Support so
  ad-hoc-signed debug rebuilds don't trigger Keychain re-prompts.
- **One client per provider** on a shared `APIClient`: Supabase PostgREST and
  GoTrue admin, Cloudflare GraphQL analytics, App Store Connect REST, Expo, and
  Resend.
- **Schema-tolerant Supabase integration.** Table names are auto-detected and
  can be overridden in Settings, so it adapts to different backends.

## Getting started

Requires **macOS 14 (Sonoma)+** and **Xcode 16+**.

```bash
git clone https://github.com/cwestgarde/Helm.git
cd Helm
open Helm.xcodeproj        # then press ⌘R
```

Or build and launch from the terminal:

```bash
xcodebuild -project Helm.xcodeproj -scheme Helm -configuration Debug build
./scripts/launch.sh
```

On first launch the dashboard is empty. Open **Settings** (⌘,) and paste
credentials for whichever services you use; each one is optional.

| Service | What you need |
| --- | --- |
| Supabase | Project URL + service-role key |
| Cloudflare | API token (Analytics + Zone read; Cache Purge optional) + Zone ID |
| App Store Connect | Issuer ID + Key ID + `AuthKey_XXXX.p8` contents |
| Expo / EAS | Access token |
| Resend | API key |

Step-by-step instructions for every key: **[docs/KEYS.md](docs/KEYS.md)**.
A plain-language tour of every screen: **[docs/USER_GUIDE.md](docs/USER_GUIDE.md)**.

## Project layout

```
Helm/
├── App/          Entry point, window and translucency setup
├── Models/       Service kinds, credentials, metrics, load state
├── Networking/   APIClient, ES256 JWT signer, one service client per provider
├── State/        Observable app, credential, analytics and audit-log models
├── Support/      Keychain, visual-effect bridge, theme, synthesized audio
└── Views/
    ├── Sections/    Overview, Analytics, one screen per service, Settings
    └── Components/  Glass cards, gauges, charts, command palette,
                     incident mode, War Room / Board Room
```

## Roadmap

- Expo/EAS build and OTA history inside the app
- App Store sales and TestFlight metrics
- Trigger EAS builds from the command palette
- Background auto-refresh and notifications
- Signed, notarized release builds
