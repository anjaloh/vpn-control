import Foundation

/// Names and locations that the app and the Control Center extension share.
public enum SharedContainer {
    /// The Darwin notification that tells the app to read the command inbox.
    public static let commandNotification = "com.anjalo.vpncontrol.command"
    /// The kind of the Control Center control.
    public static let controlKind = "com.anjalo.vpncontrol.toggle"

    /// The App Group identifier from the `VPNControlAppGroup` key in Info.plist.
    public static var appGroup: String {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "VPNControlAppGroup") as? String,
            !group.isEmpty
        else { fatalError("VPNControlAppGroup is missing from Info.plist") }
        return group
    }

    public static var directory: URL {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            fatalError("No container for App Group \(appGroup). Examine the entitlements.")
        }
        return url
    }

    public static var snapshots: SnapshotStore {
        SnapshotStore(file: directory.appending(path: "snapshot.json"))
    }

    public static var inbox: CommandInbox {
        CommandInbox(directory: directory.appending(path: "commands", directoryHint: .isDirectory))
    }
}
