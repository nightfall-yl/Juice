import Foundation

public enum LocalControlIdentity {
    public static let label = "com.juice.app.control.local"
    public static let directory = "/Library/PrivilegedHelperTools/com.juice.app.local"
    public static let executable = directory + "/JuiceControl"
    public static let manifest = directory + "/client.plist"
    public static let launchPlist = "/Library/LaunchDaemons/" + label + ".plist"
    /// Boot-time one-shot restore: a separate LaunchDaemon because launchd
    /// cannot pass different arguments to RunAtLoad vs MachService launches.
    public static let bootLabel = "com.juice.app.control.local.bootrestore"
    public static let bootLaunchPlist = "/Library/LaunchDaemons/" + bootLabel + ".plist"
    public static let clientPath = "/Applications/Juice.app/Contents/MacOS/Juice"
    /// The installed app bundle (clientPath's grandparent). Distinct from
    /// `clientPath` because reading bundle metadata needs the .app directory.
    public static let clientBundle = "/Applications/Juice.app"

    public static func isHex(_ value: String, length: Int) -> Bool {
        value.utf8.count == length && value.utf8.allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        }
    }

    public static func requirement(cdHash: String) -> String? {
        guard isHex(cdHash, length: 40) else { return nil }
        return "identifier \"com.juice.app\" and cdhash H\"\(cdHash)\""
    }
}
