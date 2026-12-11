# LASKO — App Store Connect metadata draft

Apple ID: `6845801142`  
Bundle ID: `com.tls.LASKO`  
SKU: `LASKO-001`  
Version: `1.0` (build `1`)  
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
• Manage a display username and profile surface in-app  
• Switch light/dark theme and reach support contact details  

How sign-in works
LASKO does not create a separate email/password account. It asks Zeroa (the companion Telestai wallet) to approve access. Approval uses App Groups plus optional deep links (`lasko://` / `zeroa://`). Your TLS address and Halo session token are what authorize posting.

Built for iPhone and iPad. Part of the Telestai ecosystem.

### Keywords (max 100 chars)
telestai,social,decentralized,wallet,zeroa,tls,feed,posts,web3,blockchain

Character count: 90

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

Based on a social feed + optional photo picker for attachments; no gambling, no unrestricted web browser, no frequent mature themes in the binary.

| Question | Suggested answer |
|----------|------------------|
| Cartoon or Fantasy Violence | None |
| Realistic Violence | None |
| Prolonged Graphic or Sadistic Violence | None |
| Profanity or Crude Humor | None / Infrequent (UGC risk — see note) |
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

UGC note: enable App Store “Users Can Share Content” / moderation controls declaration. In-app support email exists; a public reporting/blocking flow is limited — owner should confirm moderation process for review.

Suggested age band: **12+** (because of UGC social networking).

---

## App Privacy (nutrition label) — based on code

External host used by LASKO:
- `https://halo.telestai.io/api` — feed, posts, comments, Halo JWT auth

On-device / App Group:
- Display username (`UserDefaults`)
- Auth request/response, TLS address, Halo token, compressed pubkey via App Group `group.com.tls.zeroa-lasko` (shared with Zeroa)
- Optional image attach via `PHPicker` (user-selected photos only)

| Data type | Collect? | Linked to identity? | Tracking? | Purpose |
|-----------|----------|---------------------|-----------|---------|
| User ID / wallet address (TLS) | Yes (from Zeroa; sent as `X-TLS-Address` / post author) | Yes | No | App functionality |
| User content (posts, comments, optional images) | Yes (sent to Halo API when posting) | Yes | No | App functionality |
| Device ID | No (not observed) | — | — | — |
| Contact info | No automatic collection; support email is user-initiated only | — | — | — |
| Location | No | — | — | — |
| Purchases | None. Subscription / FluxDrive "Select" buttons are non-functional placeholders (no StoreKit, no payment sent) | — | — | — |
| Usage / analytics SDKs | No third-party analytics SDK observed | — | — | — |
| Diagnostics | Only if Apple crash reporting enabled by developer | Possibly | No | App functionality / diagnostics |
| Advertising data | No | — | No | — |

**Tracking:** No ATT / advertising SDK observed → declare **No, we do not track users**.

Private keys / recovery phrases: **not handled by LASKO**; they remain in Zeroa. Do not claim LASKO stores seed phrases.

---

## App Review notes (paste into ASC)

App name: LASKO  
Bundle: com.tls.LASKO  
Version: 1.0 (1)

Sign-in / test account
• LASKO has no email/password login and no demo password.  
• Identity is provided by the companion wallet app **Zeroa** (same developer team).  
• To review posting: install Zeroa from the same account/team, create or restore a TestNet/MainNet wallet as appropriate, then in LASKO tap **Log in via Zeroa**.  
• LASKO writes an auth request to App Group `group.com.tls.zeroa-lasko` and may open `zeroa://`; after approval, LASKO reads the response (or `lasko://auth/callback`).  
• If Zeroa is not installed, LASKO remains readable for the welcome screen and will show “Not connected to Zeroa” / waiting UI; posting and live Halo feed require Zeroa + network access to `halo.telestai.io`.

What to tap
1. Launch LASKO → welcome (“Decentralized Social Media”).  
2. Tap **Log in via Zeroa** → approve in Zeroa.  
3. Feed loads; use the pencil button to compose (authenticated only).  
4. Side menu (☰): FluxDrive, Subscription, Settings, Support.

No special demo credentials are shipped in this build. If Apple needs a pre-provisioned wallet, the owner must supply one (MISSING).

Contact for review questions: support@telestai.org (in-app). HTTPS support page: MISSING.

---

## App Review risks (fix before submitting)

1. **Placeholder paywalls (Guideline 2.1 / 3.1.1).** Side menu → *Subscription* ("Unlock AI Features", 10 TLS / month) and *FluxDrive Storage* (Basic/Plus/Pro, TLS / mo) present digital upgrades priced in crypto. `SubscriptionSheetView.subscribe()` just waits and dismisses; FluxDrive "Select" is a TODO; storage usage is a hard-coded `0.8 GB`. Reviewers will treat these as either broken features or digital goods sold outside IAP. **Recommend hiding both menu items for 1.0** (or wiring StoreKit IAP).
2. **"AI Features" copy** in the subscription sheet — LASKO has no AI feature in this build.
3. **Reviewer cannot sign in without Zeroa.** No in-app demo mode is reachable by reviewers (the screenshot demo flag is launch-argument only). Zeroa must be live on the store (or provided via TestFlight) and review notes must explain the flow.
4. **UGC (Guideline 1.2).** Social apps need: a way to report objectionable content, block abusive users, and a published contact. Only an email row exists in Support. Add report/block or expect rejection.
5. **Feed requires Zeroa + Halo token.** Without auth, `fetchPosts()` returns early with "Missing TLS address. Connect Zeroa." — reviewers will see an empty feed unless they connect.

---

## Screenshots

Captured on iOS 27.2 Simulator with launch arg `-UI_TEST_SCREENSHOTS` (mock posts from `Post.mockPosts`, fake TLS address `tLsDemoScreenshotAddress0001`; no real keys or personal data). Re-run via `LASKOUITests/AppStoreScreenshotTests`.

Upload set:

| File | iPhone 6.9" (1320×2868) | iPad 13" (2064×2752) |
|------|------|------|
| `01-welcome.png` | ✓ | ✓ |
| `02-feed.png` | ✓ | ✓ |
| `03-side-menu.png` | ✓ | ✓ |

`screenshots/not-for-upload/` holds `04-subscription` and `05-fluxdrive` for both sizes — **do not upload** while those screens are placeholders.

Not captured: post composer, comments, profile (composer needs a real Zeroa signature; profile nav didn't trigger in the UI test). Can be added after the risks above are resolved.

---

## Owner input still MISSING

1. Public **Support URL** (https)  
2. Confirm **Privacy Policy URL** covers LASKO (`https://docs.telestai.com/privacy` or new page)  
3. **Marketing URL** (optional)  
4. **Copyright** string  
5. Whether ASC should use a **reviewer Zeroa wallet / seed** (do not put real funds)  
6. Final **category** confirmation  
7. UGC **moderation / reporting** description for App Review if required  
8. Decision: **hide Subscription + FluxDrive** for 1.0, or implement IAP (see risks)
9. Report/block approach for UGC
10. Is **Zeroa** live on the App Store / available to reviewers?
