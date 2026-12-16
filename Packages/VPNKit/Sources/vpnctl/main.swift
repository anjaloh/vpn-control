import Foundation
import VPNKit

// A small command-line tool for the shared VPN code.
// Usage: vpnctl list | vpnctl watch | vpnctl connect <id> | vpnctl disconnect <id>

@MainActor
func run(_ arguments: [String]) -> Int32 {
    let monitor = SystemVPNMonitor()
    monitor.start()

    func printList(_ services: [VPNService]) {
        for service in services {
            let enabled = service.isEnabled ? "" : " (disabled)"
            print(
                "\(service.id)  \(service.status.label.padding(toLength: 15, withPad: " ", startingAt: 0))  \(service.name)\(enabled)"
            )
        }
    }

    switch arguments.first {
    case "list", nil:
        printList(monitor.services)
        return 0
    case "watch":
        printList(monitor.services)
        monitor.onChange = { services in
            print("--")
            printList(services)
        }
        RunLoop.main.run()
        return 0
    case "connect" where arguments.count == 2, "disconnect" where arguments.count == 2:
        do {
            if arguments[0] == "connect" {
                try monitor.connect(arguments[1])
            } else {
                try monitor.disconnect(arguments[1])
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("vpnctl: \(error.localizedDescription)\n".utf8))
            return 1
        }
    default:
        FileHandle.standardError.write(Data("usage: vpnctl list | watch | connect <id> | disconnect <id>\n".utf8))
        return 64
    }
}

// Print each line at once, so `watch` output shows also through a pipe.
setvbuf(stdout, nil, _IOLBF, 0)
exit(MainActor.assumeIsolated { run(Array(CommandLine.arguments.dropFirst())) })
