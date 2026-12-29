# Notes for App Review — Zeroa 1.1.2

## Scope of this build
This build is a **Telestai (TLS) wallet** with a Look UI refresh.

- Included: create or restore a TLS wallet, view TLS balance, Send, Receive, History, Settings, Support, Delete Account
- Asset list shows **Telestai only**. Bitcoin, USDT, USDC, Litecoin, Flux, and Kaspa are hidden behind `ZeroaFeatureFlags` and make no background network calls.
- Not in this build: Switchboard messaging, AI / Nova / xAI, Network Stats

Messaging and AI are not in the menu (Board tab shows “Coming soon” with no network). Their network clients stay off.

## Account deletion (Guideline 5.1.1)
1. Create an account, or sign in with a recovery phrase.
2. Open the floating **Menu** tab, then **Settings**, then **Delete Account**. The same action is on **Profile** and as a Delete Account row on the Menu tab.
3. The screen says deleting the account does not affect on-chain funds, and it asks the user to back up the recovery phrase.
4. Turn on **I have written down my recovery phrase**, tap **Delete Account**, then confirm.
5. The app signs a Halo challenge and calls `POST https://halo.telestai.io/api/halo/account/delete`. Posts stay in place and are shown as "deleted user - <name>", with the TLS address still visible. Profile, sign-in sessions, and contact details are removed. It does not move coins.
6. After Halo accepts the deletion, the app wipes the wallet from this device and returns to the login screen.

There is no website step. Deletion finishes in the app.

## Demo / screenshot mode
Launch with `-DEMO_MODE` or `-UI_TEST_SCREENSHOTS` for screenshots. A normal App Review install does not use that mode.

## How to reach each feature
1. Wallet balances — Wallet tab after sign-in (Telestai only).
2. Send / Receive / History — wallet action buttons. Send does not broadcast a transaction in this version and says so. It does not show a fake success.
3. Settings / Support — Menu tab.
4. Delete Account — Menu → Settings → Delete Account (also on Profile and Menu).

## Support URL
Set the App Store Connect Support URL to `https://halo.telestai.io/support`. In-app support is Support & Help, plus `mailto:support@telestai.com`.
