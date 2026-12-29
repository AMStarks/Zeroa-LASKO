# LASKO 1.0.1 — Look UI refresh (for Chief / App Review)

**Version:** 1.0.1 (4) · **Bundle:** `com.tls.LASKO` · **Team:** `6G7Y6HSS5H`

## What changed
- Orange Look design system, light canvas, floating Home + Profile tab bar (`safeAreaInset` clearance).
- Welcome restyle: **Join as me** (Zeroa) + **Guest** (public feed, read-only). Apple/Google IdP not offered in LASKO (Zeroa-only).
- Feed, post cards, thread, composer, profile, settings restyled; wired to `LASKOService` / Halo — no LookSession dummy data.

## Kept for App Review (Guideline 1.2 / 5.1.1)
| Requirement | Where in 1.0.1 |
|-------------|----------------|
| Report + Block | `…` on every post and comment |
| Blocked Users | Profile → Blocked Users, or Settings → Blocked Users |
| Community Guidelines | Welcome zero-tolerance line; Profile / Settings |
| Delete Account | Profile → Settings → Delete Account |
| Support | Profile → Support & Help → halo.telestai.io/support |

## Hidden (no backend / not for 1.0.1)
Channels, Events, Notifications tabs; Following / Pulse / Discover feed segments; Studio; invites; youth/guardian; FluxDrive; Subscription. Flags in `LASKOFeatureFlags`.

## Screenshots
`app-store-screenshots/iphone-6.9/` and `iphone-6.3/`, plus `scripts/capture-lasko-look-screenshots.sh`.
Demo launch: `-UI_TEST_SCREENSHOTS` (add `-UI_TEST_WELCOME_ONLY` to stay on welcome).

## Not in this PR
Archive / upload / App Store submit — Chief reviews screenshots first.
