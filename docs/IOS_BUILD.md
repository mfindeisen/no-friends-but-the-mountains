# iOS / iPhone Build via GitHub Actions

This repository includes a GitHub Actions workflow (`.github/workflows/build-ios.yml`) that builds an iPhone/iPad `.ipa` on a macOS runner — no Mac required locally.

## Option A: Quickest way — Unsigned `.ipa` (works immediately, free Apple ID)

1. Push your branch to GitHub.
2. Open **Actions → Build iOS (.ipa) → Run workflow**.
3. Keep `signing_mode = unsigned` and click **Run workflow**.
4. When finished, download the artifact `no-friends-but-the-mountains-ios-unsigned` (contains `no-friends-but-the-mountains-unsigned.ipa`).
5. Install it on your iPhone from Windows using **Sideloadly**, **AltStore**, or **SideStore** (uses your free Apple ID; on a free Apple ID iOS requires re-signing every 7 days).
6. On the iPhone, trust the developer profile under **Settings → General → VPN & Device Management**.

## Option B: Signed `.ipa` (Apple Developer Program — Ad-Hoc / TestFlight / App Store)

Add these **Repository Secrets** in GitHub (**Settings → Secrets and variables → Actions**):

| Secret | Value |
| :--- | :--- |
| `APPLE_TEAM_ID` | Your 10-character Apple Developer Team ID |
| `IOS_P12_BASE64` | Base64-encoded `.p12` distribution/development certificate |
| `IOS_P12_PASSWORD` | Password for the `.p12` certificate |
| `IOS_PROVISIONING_PROFILE_BASE64` | Base64-encoded `.mobileprovision` file matching the Bundle ID |

Optional Repository Variable:
* `IOS_BUNDLE_ID` (defaults to `com.nofriendsbutthemountains.game`)

Then run **Actions → Build iOS (.ipa) → Run workflow** with `signing_mode = signed` and your desired `export_method` (`ad-hoc`, `development`, or `app-store-connect`).
