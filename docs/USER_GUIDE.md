# The Helm Of Skyl — What This App Does

A plain-language guide for anyone running the app day to day. No coding knowledge required.

---

## What is it?

**The Helm Of Skyl** is a Mac app that puts your whole product in one place. Instead of logging into five different websites, you open one window and see how the app is doing — traffic, users, email, builds, and more.

You can also **take action** from here: look up a user, suspend an account, send an email, clear the website cache, or pull a quick report when something breaks.

It is built for **Skyl** and the services behind it:

| Service | What it is (in plain terms) |
|--------|-----------------------------|
| **Supabase** | Where user accounts and app data live |
| **Cloudflare** | The CDN — speeds up the app and sits in front of your servers |
| **App Store Connect** | Apple’s portal for the iOS app, TestFlight, and reviews |
| **Expo / EAS** | How the mobile app gets built and shipped |
| **Resend** | Sends emails to users |

---

## How the app is laid out

A **sidebar on the left** switches between sections. Each section focuses on one part of the stack.

| Section | Purpose |
|--------|---------|
| **Overview** | Big-picture dashboard — live numbers, health checks, quick controls |
| **Supabase** | Users, data, lookup, and support actions |
| **Cloudflare** | Traffic and cache |
| **App Store** | Apple app status and builds |
| **Expo / EAS** | Build pipeline connection |
| **Resend** | Email domains and sending |
| **Settings** | API keys and connection details (one-time setup) |

---

## Overview — your command centre

This is the home screen. It answers: *“Is everything okay right now?”*

### What you can see

- **Service status** — which connections are online, linking, or having trouble
- **Live gauges** — traffic, visitors, new signups, total users, security threats (last 7 days, with trends vs the previous week)
- **Sparklines** — small charts showing whether numbers are going up or down
- **Stack health** — quick ping of Supabase, Cloudflare, your app API, and Resend (green = responding, red = problem)
- **Service rail** — tap a service on the right to jump straight to its section

### What you can do

- **Refresh All** — pull the latest numbers from every service
- **Incident Mode** — opens a firefighting panel (see below)
- **Copy Report** — copies a text summary of the whole stack to your clipboard (handy for Slack or email)
- **Settings** — jump to keys and configuration

---

## Incident Mode — when something’s wrong

Open this from **Overview → Incident Mode** when the app feels slow, users report errors, or health checks go red.

It gives you:

1. **A clear status** — how many checks are failing
2. **Re-run health probes** — test each layer again without leaving the app
3. **Copy Incident Report** — a fuller report than the normal copy, including each health check
4. **Purge Cache** — clears Cloudflare’s cached files so users get fresh content (use when a deploy didn’t show up)
5. **Open consoles** — one-click links to Supabase, Cloudflare, Resend, and App Store in the browser

---

## Supabase — users and data

### Monitoring

- **Total users** and **new signups this week**
- **Database tables** the app can see
- **Online / offline** status

### User Lookup

Search by **email** or **@username**. You get a profile card with:

- Name, email, trade, moderation status, coin balance
- Posts, likes, comments, saves, followers, following
- Recent activity summary

### User actions (from lookup)

| Action | What it does |
|--------|----------------|
| **Copy Bundle** | Copies a support snapshot (ID, email, stats, activity) — paste into a ticket or message |
| **Suspend / Restore** | Blocks or unblocks the user in your app’s moderation system |
| **+10 / −10 Coins** | Adjusts the user’s coin balance |
| **Disable / Enable Auth** | Stops or allows the user from signing in (with a confirmation step) |
| **Email User** | Opens a compose window (via Resend) addressed to that user |
| **Follow Graph** | Lists their followers or people they follow; tap **Lookup** to open another user |

### User Segments

Pre-built lists so you don’t have to search one by one:

| Segment | Who’s in it |
|---------|-------------|
| **New This Week** | Signed up in the last 7 days |
| **Suspended** | Accounts not marked as active |
| **Ghost Accounts** | Recent signups who never posted |

Tap someone in a segment to run **User Lookup** on them automatically.

### Shortcuts

Buttons to open the Supabase dashboard, SQL editor, or auth users page in the browser.

---

## Cloudflare — traffic and cache

### Monitoring

- Requests, bandwidth, unique visitors, and blocked threats (last 7 days)
- Zone status

### Actions

- **Purge Cache** — clears all cached content for the site (asks for confirmation first)
- Links to the Cloudflare dashboard and analytics

---

## App Store — Apple side

### Monitoring

- How many apps are connected
- Latest build version and state
- Review ratings (sample from recent reviews)

### Shortcuts

- Open App Store Connect, TestFlight, or reviews in the browser

---

## Expo / EAS — mobile builds

### Monitoring

- Whether your Expo account token is connected
- Account name when linked

### Shortcuts

- Open Expo dashboard, builds, and updates pages

*Full build history inside the app is planned for a later phase; for now you use the links.*

---

## Resend — email

### Monitoring

- Sending domains and whether they’re verified
- Audience and broadcast counts

### Send Email

A simple composer:

- **From** — auto-suggested from your first verified domain (e.g. `hello@yourdomain.com`)
- **To**, **Subject**, **Body**
- **Send** — delivers through Resend

You can also open Resend in the browser for broadcasts and domain settings.

---

## Settings — keys and setup

The first time you use the app, each service needs its API keys pasted in **Settings**. After that, they’re saved securely on your Mac (Keychain and a local backup).

Tabs match each service. For Supabase you can also set:

- **App Health URL** — a link the Overview pings to check your live API (e.g. `https://api.yourapp.com/health`)
- **Table names** — usually auto-detected; only change if your database uses different names

If keys don’t load on launch, use **Retry** on the yellow banner in Settings.

**Detailed key-by-key setup:** see [KEYS.md](KEYS.md).

---

## Security and safety

- Keys stay on your Mac — not in plain text files you’d email around
- **Purge Cache** and **Disable Auth** ask you to confirm — they affect real users
- **Suspend** and coin changes update live data — double-check the right user before acting
- **Copy Bundle / Copy Report** only copy text to your clipboard; they don’t change anything

---

## Typical day-to-day workflows

### “A user emailed support”

1. Go to **Supabase → User Lookup**
2. Search their email
3. Tap **Copy Bundle** for the ticket
4. Use **Suspend**, **Coins**, or **Email User** if needed

### “Is the app down?”

1. Open **Overview**
2. Check gauges and **Stack Health**
3. Open **Incident Mode** → re-run probes → **Copy Incident Report**
4. **Purge Cache** if you just shipped a fix and users still see old content

### “Who signed up but never used the app?”

1. **Supabase → User Segments → Ghost Accounts**
2. Tap a user to look them up

### “Weekly check-in”

1. **Overview → Refresh All**
2. Scan trends on traffic and signups
3. **Copy Report** for your notes or standup

---

## Launching the app

From the project folder:

```bash
./scripts/launch.sh
```

Or run from **Xcode** with ⌘R after opening `Helm.xcodeproj`.

---

## What this app is not

- It does **not** replace the full web dashboards — deep config still happens in Supabase, Cloudflare, Apple, etc.
- It does **not** automatically fix outages — it helps you **see**, **report**, and **act** faster
- It is a **Mac desktop app** — not iPhone or web

---

## Quick reference

| I want to… | Go here |
|------------|---------|
| See if everything’s healthy | **Overview** |
| Something’s broken | **Overview → Incident Mode** |
| Find a user | **Supabase → User Lookup** |
| Suspend or adjust coins | **Supabase → User Lookup** (after search) |
| Email a user | **Supabase → Email User** or **Resend → Send Email** |
| Clear CDN cache | **Cloudflare → Purge Cache** or **Incident Mode** |
| Copy status for Slack | **Overview → Copy Report** or **Incident Mode → Copy Incident Report** |
| Add or fix API keys | **Settings** |

---

*The Helm Of Skyl — one window for the whole stack.*
