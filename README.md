# VPN Control

A VPN toggle for macOS Control Center, like the VPN control on iPhone. It works with each VPN that macOS has in **System Settings > VPN**, also VPNs that VPN apps add (for example, Tailscale).

## How it works

The app has two parts:

- **VPN Control.app** runs in the menu bar, outside the App Sandbox. It reads the VPNs through the SystemConfiguration framework and gets a callback when a VPN or its status changes. It does not poll. It also does the connects and disconnects.
- **The Control Center extension** runs in the App Sandbox, which blocks VPN control. It reads the state that the app shares, and it sends commands to the app.

The two parts share an App Group container:

- `snapshot.json` has the VPN list and the status of each VPN. Only the app writes it, except for a "connecting" or "disconnecting" mark from the extension.
- `commands/` has one file for each command from the extension. The app reads each file, then deletes it. The app ignores commands that are older than 30 seconds.

When the extension writes a command, it sends a Darwin notification to wake the app. If the app does not run, the extension starts it.

The shared code is in `Packages/VPNKit`.

## Requirements

- macOS 26 or later
- Xcode 26 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- An Apple ID in **Xcode > Settings > Accounts**. A free account is sufficient.

## Build

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`.
2. Set `DEVELOPMENT_TEAM` and `BUNDLE_ID_PREFIX` in `Config/Local.xcconfig`.
3. Generate the Xcode project:
   ```sh
   xcodegen generate
   ```
4. Build and run the `VPNControl` scheme in Xcode.
5. Move `VPN Control.app` to `/Applications`, and open it one time.
6. Open Control Center, click **Edit Controls**, and add the **VPN** control.

To control more than one VPN, add the control more than one time. Then select a VPN for each control. A control without a selected VPN uses the VPN that you used last.

## Develop

Run the checks:

```sh
scripts/check.sh
```

This script runs the unit tests, the `swift format` linter, and a build without code signing.

`vpnctl` is a small command-line tool for manual checks:

```sh
cd Packages/VPNKit
swift run vpnctl list
swift run vpnctl watch
```
