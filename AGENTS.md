# VPN Control

A macOS Control Center toggle for the VPNs in System Settings. `README.md` has the architecture and the setup.

## Where code goes

- `Packages/VPNKit`: all logic. It is the only part with tests, so put each rule and decision here as a pure type.
- `App` (menu bar app, outside the sandbox) and `Widgets` (Control Center extension, sandboxed): thin layers that call VPNKit and macOS.
- `project.yml` is the source of the Xcode project and of `Config/*-Info.plist`. Edit `project.yml`; `xcodegen` writes the others.

Swift files use the Swift convention: Pascal case, named for the main type. Scripts and configuration files use lowercase.

## Workflow

- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`). Write the test first.
- Before a commit: `swift format --in-place --recursive App Widgets Packages`, then `scripts/check.sh`. The linter is strict, and CI runs the same script.
- To see a change in Control Center: `scripts/install.sh`. It also stops the old widget extension process, which macOS otherwise keeps alive with the old code.
- Mutation testing is manual, with no tool: change one operator or constant in VPNKit, run `swift test`, and expect a failure. A mutant that survives is a missing test.

## Ask first

A connect or disconnect changes the network of this Mac. Ask before you run `vpnctl connect`, `vpnctl disconnect`, a `tailscale` command, or anything else that starts or stops a VPN. `vpnctl list` and `vpnctl watch` only read.

## Control Center facts

These cost hours to find and are not visible in the code:

- **Text width:** the medium tile fits approximately 11 characters on one line. Control texts come from `VPNStatus.controlLabel`, and a test holds the limit.
- **Look and sizes:** Control Center draws the tile. WidgetKit lets a control set only its symbol, its texts, and a tint. The large size and the look of the Wi-Fi tile are not available to an app.
- **One registered copy:** macOS must know only the app in `/Applications`. The scripts remove the Launch Services record of each build product. Keep that step in each new script that builds.
- **Placeholder app icon in "Edit Controls":** the system icon store is stale. Delete the contents of `/Library/Caches/com.apple.iconservices.store` with `sudo`, then restart the Mac. A restart of Control Center or a new build number does not help.
- **Unreadable folders:** macOS blocks the App Group folder and the Control Center data, so read state through logs: `/usr/bin/log show` (the full path, because `log` is a zsh built-in).

## CI

`.github/workflows/ci.yml` runs tests, lint, and build as parallel jobs, and the `Gate` job is the one required check. Pin each action to a commit SHA with the version in a comment; Dependabot updates them.
