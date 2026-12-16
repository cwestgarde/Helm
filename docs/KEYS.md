# The Helm Of Skyl — API Keys & Credentials Guide

Everything **The Helm Of Skyl** needs to talk to your stack. Paste these into **Settings** (⌘,). All values are stored in the **macOS Keychain** on this machine — never written to disk in plaintext.

---

## Quick reference

| Service | Required fields | Optional fields |
|---|---|---|
| **Supabase** | Project URL, Service Role Key | Project Ref, Management Token |
| **Cloudflare** | API Token, Zone ID | Account ID |
| **App Store Connect** | Issuer ID, Key ID, Private Key (.p8) | App Apple ID |
| **Expo / EAS** | Access Token | Account / Owner |
| **Resend** | API Key | — |

---

## Supabase

The Helm Of Skyl reads your database shape (tables/views via PostgREST) and counts auth users via the GoTrue admin API.

### Project URL — **required**

| | |
|---|---|
| **What it is** | The base URL for your Supabase project |
| **Looks like** | `https://abcdefghijklmnop.supabase.co` |
| **Used for** | All Supabase API calls (REST + Auth) |

**Where to find it:**
1. Go to [supabase.com/dashboard](https://supabase.com/dashboard)
2. Open your project
3. **Project Settings** (gear icon, bottom of sidebar) → **API**
4. Copy **Project URL**

---

### Service Role Key — **required**

| | |
|---|---|
| **What it is** | A secret API key with admin-level access to your project |
| **Looks like** | `eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...` (long JWT) |
| **Used for** | Listing tables and counting auth users |

**Where to find it:**
1. Same page: **Project Settings → API**
2. Under **Project API keys**, copy **`service_role`** (not `anon`)

> **Security:** The service role key bypasses Row Level Security. The Helm Of Skyl stores it in Keychain, but treat it like a database password — don't share it or commit it to git.

---

### Project Ref — optional

| | |
|---|---|
| **What it is** | The short project identifier in your Supabase URL |
| **Looks like** | `abcdefghijklmnop` (the subdomain before `.supabase.co`) |
| **Used for** | Reserved for future Supabase Management API features |

**Where to find it:**
- It's the subdomain in your Project URL: `https://**abcdefghijklmnop**.supabase.co`
- Or on **Project Settings → General** under **Reference ID**

---

### Management Token — optional

| | |
|---|---|
| **What it is** | A personal access token for the Supabase Management API (org/project admin) |
| **Looks like** | `sbp_xxxxxxxxxxxxxxxxxxxxxxxx` |
| **Used for** | Not wired yet — reserved for future project health / billing metrics |

**Where to find it:**
1. [supabase.com/dashboard/account/tokens](https://supabase.com/dashboard/account/tokens)
2. **Generate new token** → copy it

---

## Cloudflare

The Helm Of Skyl pulls CDN analytics for your zone: requests, bandwidth, unique visitors, and threats blocked (last 7 days).

### API Token — **required**

| | |
|---|---|
| **What it is** | A scoped token that grants read access to your zone analytics |
| **Looks like** | A long alphanumeric string |
| **Used for** | Zone details + GraphQL analytics queries |

**Where to create it:**
1. Go to [dash.cloudflare.com/profile/api-tokens](https://dash.cloudflare.com/profile/api-tokens)
2. **Create Token** → use the **"Read analytics and logs"** template, or build a custom token with:
   - **Zone → Analytics → Read**
   - **Zone → Zone → Read**
   - **Zone → Cache Purge → Purge** (only needed for the Purge Cache action)
3. Scope it to the specific zone for your app
4. Copy the token immediately — Cloudflare only shows it once

---

### Zone ID — **required**

| | |
|---|---|
| **What it is** | The unique identifier for your Cloudflare zone (domain) |
| **Looks like** | `a1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6` (32-char hex) |
| **Used for** | Fetching zone status and analytics |

**Where to find it:**
1. [dash.cloudflare.com](https://dash.cloudflare.com) → select your domain
2. On the **Overview** page, scroll to the right sidebar under **API**
3. Copy **Zone ID**

---

### Account ID — optional

| | |
|---|---|
| **What it is** | Your Cloudflare account identifier |
| **Looks like** | `a1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6` (32-char hex) |
| **Used for** | Stored for future account-level features; not required for current analytics |

**Where to find it:**
1. Same **Overview** page for your zone
2. Right sidebar under **API** → **Account ID**

---

## App Store Connect

The Helm Of Skyl lists your apps, shows the latest build status, and averages recent customer review ratings.

### Issuer ID — **required**

| | |
|---|---|
| **What it is** | Your organization's App Store Connect API issuer UUID |
| **Looks like** | `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` |
| **Used for** | Signing JWT auth tokens for every API request |

**Where to find it:**
1. [appstoreconnect.apple.com](https://appstoreconnect.apple.com)
2. **Users and Access** → **Integrations** tab → **App Store Connect API**
3. Copy **Issuer ID** at the top of the page

---

### Key ID — **required**

| | |
|---|---|
| **What it is** | The identifier for a specific API key you generated |
| **Looks like** | `XXXXXXXXXX` (10 alphanumeric characters) |
| **Used for** | JWT header (`kid`) when signing API requests |

**Where to find it:**
1. Same page: **Users and Access → Integrations → App Store Connect API**
2. Under **Active** keys, copy the **Key ID** column
3. Or it's in the filename when you download the key: `AuthKey_**XXXXXXXXXX**.p8`

---

### Private Key (.p8) — **required**

| | |
|---|---|
| **What it is** | The private key file Apple gives you when you create an API key |
| **Looks like** | PEM text starting with `-----BEGIN PRIVATE KEY-----` |
| **Used for** | The Helm Of Skyl signs a short-lived ES256 JWT locally (CryptoKit) — the key never leaves your Mac |

**Where to get it:**
1. **Users and Access → Integrations → App Store Connect API**
2. Click **Generate API Key** (or use an existing one)
3. Download `AuthKey_XXXXXXXXXX.p8` — **Apple only lets you download this once**
4. Open the file in a text editor and paste the **entire contents** into The Helm Of Skyl (including the `BEGIN` / `END` lines)

> **Permissions:** The API key needs at least **App Manager** or **Developer** role access to read apps, builds, and reviews. An **Admin** key works too.

---

### App Apple ID — optional

| | |
|---|---|
| **What it is** | The numeric ID for a specific app in App Store Connect |
| **Looks like** | `1234567890` (digits only) |
| **Used for** | Narrows build and review queries to one app instead of defaulting to the first app in your account |

**Where to find it:**
1. App Store Connect → **Apps** → select your app
2. **App Information** → **Apple ID** (numeric)
3. Or in the URL: `.../apps/**1234567890**/appstore`

---

## Expo / EAS

The Helm Of Skyl validates your Expo access token and shows which account you're connected as. Build and OTA history will use additional fields later.

### Access Token — **required**

| | |
|---|---|
| **What it is** | A personal access token for the Expo API |
| **Looks like** | A long alphanumeric string |
| **Used for** | Authenticating GraphQL calls to `api.expo.dev` |

**Where to create it:**
1. Go to [expo.dev](https://expo.dev) and sign in
2. Click your avatar → **Account Settings**
3. **Access Tokens** → **Create Token**
4. Name it (e.g. `The Helm Of Skyl`) and copy the token

> **Scope:** A read-capable token is enough for current features. You'll need broader permissions when build/submission actions are wired up.

---

### Account / Owner — optional

| | |
|---|---|
| **What it is** | Your Expo username or organization slug |
| **Looks like** | `your-username` or `your-org` |
| **Used for** | Display fallback if the API doesn't return a username |

**Where to find it:**
- Your profile URL on expo.dev: `expo.dev/accounts/**your-username**`
- Or in `app.json` / `app.config.js` under `owner` or `extra.eas.projectId` context

---

## Resend

The Helm Of Skyl lists your sending domains (with verification status), audience count, and broadcast count.

### API Key — **required**

| | |
|---|---|
| **What it is** | A secret key for the Resend REST API |
| **Looks like** | `re_xxxxxxxxxxxxxxxxxxxxxxxxxx` |
| **Used for** | Listing domains, audiences, and broadcasts |

**Where to create it:**
1. Go to [resend.com/api-keys](https://resend.com/api-keys)
2. **Create API Key**
3. Name it (e.g. `The Helm Of Skyl`) — **read-only / sending** permission is enough for current features
4. Copy the key immediately — Resend only shows the full key once

---

## Security checklist

- **Never commit keys to git.** The Helm Of Skyl's `.gitignore` blocks `.p8` files, but always double-check before pushing.
- **Use least-privilege tokens** where the provider allows it (Cloudflare scoped tokens, Resend read-only keys).
- **Service role key is powerful.** Only paste it on a trusted Mac (the boss's machine).
- **App Store `.p8` keys can't be re-downloaded.** Keep a backup in a password manager or secure vault.
- **Rotate keys** if you suspect they've been exposed. Update them in The Helm Of Skyl Settings — Keychain updates immediately.

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Supabase shows 0 users | Service role key missing or wrong | Re-copy `service_role` from Project Settings → API |
| Cloudflare "HTTP 403" | Token lacks Analytics permission | Recreate token with Zone → Analytics → Read |
| App Store "HTTP 401" | Bad Issuer ID, Key ID, or `.p8` contents | Re-paste all three; ensure `.p8` includes PEM headers |
| App Store "HTTP 403" | API key role too limited | Generate a key with App Manager or Admin access |
| EAS "Token invalid" | Expired or revoked token | Create a new token at expo.dev |
| Resend empty / error | Wrong API key or no domains set up | Verify key at resend.com; add a sending domain first |

---

## Where to paste in The Helm Of Skyl

1. Launch The Helm Of Skyl (`./scripts/launch.sh` or ⌘R in Xcode)
2. Open **Settings** — sidebar → Settings, or press **⌘,**
3. Pick the service tab
4. Paste values and close Settings — they're saved to Keychain automatically
5. Navigate to that service in the sidebar; data loads on open (hit refresh ↻ if needed)
