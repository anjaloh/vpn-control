![VPN Control: your VPN, one tap away in Control Center on the Mac](docs/banner.png)

# VPN Control

A VPN toggle for macOS Control Center, like the VPN control on iPhone. It works with each VPN that macOS has in **System Settings > VPN**, also VPNs that VPN apps add (for example, Tailscale).

## How it works

The app has two parts:

- **VPN Control.app** runs in the menu bar, outside the App Sandbox. It reads the VPNs through the SystemConfiguration framework and gets a callback when a VPN or its status changes. It does not poll. It also does the connects and disconnects.
- **The Control Center extension** runs in the App Sandbox, which blocks VPN control. It reads the state that the app shares, and it sends commands to the app.

The two parts share an App Group container:

- `snapshot.json` has the VPN list, the status of each VPN, and the requests that macOS did not start yet. The app writes it. The extension only adds a request, so that the control shows "Starting…" or "Stopping…" immediately. A request ends after 30 seconds.
- `commands/` has one file for each command from the extension. The app reads each file, then deletes it. The app ignores commands that are older than 30 seconds.

When the extension writes a command, it sends a Darwin notification to wake the app. If the app does not run, the extension starts it.

The shared code is in `Packages/VPNKit`.

## Requirements

- macOS 26 or later
- Xcode 26 or later
- [Homebrew](https://brew.sh), which the setup script uses to install [XcodeGen](https://github.com/yonaskolb/XcodeGen) and [xcode-build-server](https://github.com/SolaWing/xcode-build-server)
- An Apple ID in **Xcode > Settings > Accounts**. A free account is sufficient.

## Setup

Run the setup script one time after you clone the repository, before you open the code in an editor:

```sh
scripts/setup.sh
```

The script does these steps:

- It installs XcodeGen and xcode-build-server with Homebrew, if they are missing.
- It makes `Config/Local.xcconfig` from the example, if the file is missing.
- It makes the Xcode project and builds it without code signing.
- It writes `buildServer.json`, which connects SourceKit-LSP to the Xcode project.

Without `buildServer.json`, an editor that uses SourceKit-LSP (for example, Zed or VS Code) shows the error "No such module 'VPNKit'" in the app and the extension. The file has paths of your machine, so it is not in git.

If the editor was open during the setup, restart its language server. After you add a Swift file, build one time, so that the editor knows the file.

## Build

1. Set `DEVELOPMENT_TEAM` and `BUNDLE_ID_PREFIX` in `Config/Local.xcconfig`.
2. Build the app, copy it to `/Applications`, and open it:
   ```sh
   scripts/install.sh
   ```
3. Open Control Center, click **Edit Controls**, and add the **VPN** control from **VPN Control**.

To build the signed app without an install, run `scripts/build.sh`. The app is then in `build.noindex/Build/Products/Debug`.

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

This script runs the unit tests, the `swift format` linter, and a build without code signing. To run only some of them, give their names: `scripts/check.sh test lint`.

GitHub Actions runs the three checks as parallel jobs for each push to `main` and for each pull request. A last job, **Gate**, passes only if all three passed. Require only **Gate** in the branch protection rules. The workflow is in `.github/workflows/ci.yml`.

Dependabot opens a pull request each week for new versions of the GitHub Actions and of the Swift packages in `Packages/VPNKit`. Its configuration is in `.github/dependabot.yml`.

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

## License

VPN Control has the MIT license. See `LICENSE`.
