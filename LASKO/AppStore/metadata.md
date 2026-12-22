# LASKO — App Store Connect metadata draft

Apple ID: `6845801142`  
Bundle ID: `com.tls.LASKO`  
SKU: `LASKO-001`  
Version: `1.0` (build `3`)  
Team: MEOW MINING PTY LTD (`6G7Y6HSS5H`)

Drafted from `LASKO/README.md`, integration notes, and the shipping SwiftUI code. Do not paste marketing claims the binary does not support.

---

## Listing

### Name
LASKO

### Subtitle (max 30)
Decentralized social on TLS

### Promotional text (max 170)
Post and follow conversations on LASKO — a Telestai-powered social client that signs in through the Zeroa wallet instead of email and passwords.

### Description (max 4000)

LASKO is a social client for the Telestai ecosystem. Read a chronological feed, open posts and comments, and publish when your Zeroa wallet approves the session.

What you can do
• Browse a feed of posts from the LASKO / Halo network  
• Open comments on a post  
• Compose posts and replies after connecting Zeroa  
• Report posts/comments and block abusive users  
• Delete your LASKO account / local data from Settings  
• Manage a display username and profile surface in-app  
• Switch light/dark theme and reach support contact details  

How sign-in works
LASKO does not create a separate email/password account. It asks Zeroa (the companion Telestai wallet, free on the App Store) to approve access. Approval uses App Groups plus deep links (`lasko://` / `zeroa://`). Your TLS address and Halo session token are what authorize posting. LASKO itself stores no passwords.

Built for iPhone and iPad. Part of the Telestai ecosystem.

### Keywords (max 100 chars)
telestai,social,decentralized,wallet,zeroa,tls,feed,posts,web3,blockchain

### Suggested categories
- Primary: Social Networking  
- Secondary: Utilities  

### Support URL
`mailto:support@telestai.org` is shown in-app (`LASKOSupportView`).  
**HTTPS support URL for ASC:** MISSING (owner must provide a public https:// page).

### Marketing URL
MISSING

### Privacy Policy URL
LASKO itself does not hard-code a privacy policy link.  
Sibling Zeroa app uses `https://docs.telestai.com/privacy`.  
**Confirm whether that page covers LASKO before submitting, otherwise: MISSING.**

### Copyright
MISSING (suggest: `© {year} MEOW MINING PTY LTD` — confirm legal name/year).

---

## Age rating (suggested answers)

| Question | Suggested answer |
|----------|------------------|
| Cartoon or Fantasy Violence | None |
| Realistic Violence | None |
| Prolonged Graphic or Sadistic Violence | None |
| Profanity or Crude Humor | None / Infrequent (UGC) |
| Mature / Suggestive Themes | None |
| Horror / Fear Themes | None |
| Medical / Treatment Information | None |
| Alcohol, Tobacco, or Drug Use | None |
| Simulated Gambling | None |
| Contests | None |
| Unrestricted Web Access | No |
| Gambling / Contests | No |
| **User-Generated Content** | **Yes** (posts & comments) |
| Messaging / Chat | Yes (public posts/comments; not private IMs in this build) |

Suggested age band: **12+** (UGC social networking). Report/Block and in-app Account Deletion are available in 1.0 (3).

---

## App Privacy (nutrition label) — based on code

External hosts used by LASKO:
- `https://halo.telestai.io/api` — feed, posts, comments, Halo JWT auth
- `https://www.telestai.io/api/ticket` (and `/lasko/api/ticket` if routed) — report / account-deletion tickets

On-device / App Group:
- Display username (`UserDefaults`)
- Auth request/response, TLS address, Halo token, compressed pubkey via App Group `group.com.tls.zeroa-lasko` (shared with Zeroa)
- Blocked user IDs and hidden post IDs (`UserDefaults`)
- Optional image attach via `PHPicker` (user-selected photos only)

| Data type | Collect? | Linked to identity? | Tracking? | Purpose |
|-----------|----------|---------------------|-----------|---------|
| User ID / wallet address (TLS) | Yes (from Zeroa; sent as `X-TLS-Address` / post author) | Yes | No | App functionality |
| User content (posts, comments, optional images) | Yes (sent to Halo API when posting) | Yes | No | App functionality |
| Support / report tickets | Yes (when user submits report or deletes account) | Yes | No | App functionality / safety |
| Device ID | No | — | — | — |
| Contact info | No automatic collection; support email is user-initiated only | — | — | — |
| Location | No | — | — | — |
| Purchases | No (subscription / storage UI gated off for 1.0) | — | — | — |
| Usage / analytics SDKs | No third-party analytics SDK observed | — | — | — |
| Diagnostics | Only if Apple crash reporting enabled by developer | Possibly | No | App functionality / diagnostics |
| Advertising data | No | — | No | — |

**Tracking:** No ATT / advertising SDK observed → declare **No, we do not track users**.

Private keys / recovery phrases: **not handled by LASKO**; they remain in Zeroa. LASKO stores no passwords.

---

## App Review notes (ready to paste)

```
LASKO 1.0 (3) — App Review notes

SIGN-IN (required — Zeroa wallet auth, not email/password)
LASKO has no email/password login and stores no passwords. Identity comes from the companion wallet app Zeroa (App Store Apple ID 6799855792), free to download.

Steps for the reviewer:
1. Install Zeroa from the App Store (search “Zeroa” or use Apple ID 6799855792).
2. Open Zeroa and create a new wallet, or open an existing one. No cryptocurrency funds are needed to review LASKO.
3. Open LASKO and tap “Log in via Zeroa” (or Get Started after connecting).
4. LASKO hands off to Zeroa via the zeroa:// URL scheme and an App Group auth request (group.com.tls.zeroa-lasko).
5. In Zeroa, approve the LASKO access request.
6. Control returns to LASKO via lasko://auth/callback (and/or App Group). LASKO then shows Connected to Zeroa / the feed.

REPORT & BLOCK (Guideline 1.2 — User-Generated Content)
• On any post or comment, tap the “…” (ellipsis) menu.
• Choose “Report Post/Comment” → pick a reason (Spam, Harassment or Abuse, Hate Speech, Inappropriate Content, Other), optionally add details, submit. The content is hidden locally immediately; a ticket is sent to Telestai support.
• Choose “Block User” → confirm. That user’s posts and comments are filtered from the feed and threads. Blocks persist on-device.
• Settings (side menu ☰ → Settings) → Blocked Users: view and unblock.
• Welcome screen and Settings → Community Guidelines state zero tolerance for objectionable content and abusive users.

ACCOUNT DELETION (Guideline 5.1.1(v))
• Side menu ☰ → Settings → Delete Account (Account / danger section).
• Confirmation explains: local LASKO data (session, cache, blocks/reports, preferences) is wiped and you are signed out; an off-chain deletion request is submitted for the connected TLS address; public on-chain Telestai records are immutable and cannot be erased.
• After confirm, LASKO returns to the signed-out Welcome screen.

WHAT TO TEST AFTER SIGN-IN
• Browse the chronological feed (Halo network).
• Open a post and view comments.
• Compose a new post with the pencil button.
• Comment on a post.
• Report and/or block from a post’s “…” menu; confirm the content disappears.
• Settings → Blocked Users → Unblock.
• Settings → Delete Account (optional; will sign you out).
• Open the side menu (☰): Settings, Support & Help, Theme.
• Profile via the person icon.

NOTES
• LASKO itself stores no passwords and does not hold recovery phrases; those stay in Zeroa.
• Network access to https://halo.telestai.io/api is required for the live feed and posting.
• Report / deletion tickets use https://www.telestai.io (ticket API).
• Contact: support@telestai.org (shown under Support & Help).
• Subscription and FluxDrive remain hidden in this build.
```

---

## Feature gates (1.0)

`LASKOFeatureFlags.swift`:
- `fluxDriveEnabled = false` — hides FluxDrive menu + sheet
- `subscriptionEnabled = false` — hides Subscription menu + sheet

Source files for those screens remain in the project for a later release.

---

## Screenshots

Upload set under `LASKO/AppStore/screenshots/`:

| File | iPhone 6.9" (1320×2868) | iPad 13" (2064×2752) |
|------|------|------|
| `01-welcome.png` | ✓ | ✓ |
| `02-feed.png` | ✓ | ✓ |
| `03-side-menu.png` | ✓ (Settings / Support / Theme only) | ✓ |

Older Subscription / FluxDrive captures (if any) stay under `screenshots/not-for-upload/` — do not upload.

---

## Owner input still MISSING (listing only)

1. Public **Support URL** (https)  
2. Confirm **Privacy Policy URL** covers LASKO  
3. **Marketing URL** (optional)  
4. **Copyright** string  
