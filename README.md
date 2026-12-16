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
3. Build the app, copy it to `/Applications`, and open it:
   ```sh
   scripts/install.sh
   ```
4. Open Control Center, click **Edit Controls**, and add the **VPN** control from **VPN Control**.

At first launch, the app turns on **Open at Login**, because the control shows a live state only while the app runs. You can turn it off in the menu bar menu.

To hide the menu bar icon, click **Hide Menu Bar Icon…** in the menu bar menu. The app continues to run, and the control continues to work. To show the icon again, open **VPN Control** again (for example, from Spotlight).

To control more than one VPN, add the control more than one time. Then select a VPN for each control. A control without a selected VPN uses the VPN that you used last.

To find your team ID, open the generated project in Xcode and select your team in **Signing & Capabilities**. Xcode then writes `DEVELOPMENT_TEAM` into `VPNControl.xcodeproj/project.pbxproj`. Copy this value to `Config/Local.xcconfig`, because `xcodegen generate` replaces the project file.

## VPN apps with their own on/off state

Some VPN apps keep their own on/off state next to the macOS VPN state. Tailscale is an example:

- When the VPN stops, Tailscale sets its `WantRunning` setting to `false`.
- When the VPN starts, the Tailscale app sets `WantRunning` back to `true`, but only if the Tailscale app runs.

If the Tailscale app does not run, the macOS VPN shows as connected, but Tailscale does not connect to the tailnet. To prevent this, keep the Tailscale app running (for example, turn on its login item). To repair the state, run `tailscale up`.

Each `tailscale` command can also start the VPN. Do not run `tailscale` commands while you test a toggle.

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
swift run vpnctl connect <service-id>
swift run vpnctl disconnect <service-id>
```

To see who started or stopped a VPN, read the macOS VPN log. Use the full path `/usr/bin/log`, because in zsh `log` is a different built-in command:

```sh
/usr/bin/log show --last 10m --style compact \
  --predicate 'process == "nesessionmanager" AND eventMessage CONTAINS "command from"'
```

macOS blocks other apps (also Terminal) from the App Group folder, so you cannot read `snapshot.json` directly.
