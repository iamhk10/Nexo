# Nexo

Share files, folders and clipboard text directly between nearby devices over
Wi-Fi or a mobile hotspot. No account, no internet, no server.

Android · iOS · Windows · macOS · Linux — built with Flutter.

## How to use
0. On first launch pick an avatar and name and read the short guide.
1. Put both devices on the same Wi-Fi network or hotspot and open Nexo on both.
2. Tap a device bubble, then choose what to send. The other device taps **Accept**.
3. Files land in `Download/Nexo` (on iPhone: Files app → On My iPhone → Nexo).

If devices do not find each other (some routers block mDNS), use the **QR**
button: scan the code or type the IP address.

## Limits
- Traffic is plain HTTP inside your local network and is **not encrypted**. Do
  not send sensitive files on public Wi-Fi.
- Keep Nexo open while sending or receiving; there is no background service.
- Folder sending is desktop only.
- Linux discovery needs `avahi-daemon`. Windows may ask to allow Nexo through
  the firewall: allow it on private networks.

## Build
`flutter pub get`, then `flutter run`. Every push builds all five platforms in
GitHub Actions; download the results from the run's **Artifacts** section.

### Release signing (Android)
Add two repository secrets (Settings → Secrets and variables → Actions):
`ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD` (key alias `nexo`).
For local builds create `android/key.properties` with `storeFile`,
`storePassword`, `keyAlias`, `keyPassword`. Never commit the keystore.

## Protocol (port 53317, mDNS `_nexo._tcp`)
| Endpoint | Purpose |
|---|---|
| `GET /ping` | Device details |
| `POST /offer` | Ask to send files; answered when the user accepts or declines |
| `GET /thumbnail/<id>` | Image preview |
| `GET /download/<id>` | File stream (only after acceptance) |
| `POST /beam-text` | Clipboard text or link |
| `POST /status` | Completed, cancelled or failed |

## License
BSD 3-Clause, see [LICENSE](LICENSE). Font: Plus Jakarta Sans (OFL).
