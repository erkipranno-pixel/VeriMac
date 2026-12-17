/// Software that lets someone else see or control a Mac.
public struct KnownTool: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case remoteControl
        case deviceManagement

        public var label: String {
            switch self {
            case .remoteControl: "remote control"
            case .deviceManagement: "device management"
            }
        }
    }

    public let name: String
    public let kind: Kind
    /// Lowercase fragments found in process paths, app names or background-service file names.
    let markers: [String]

    func matches(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return markers.contains { lowered.contains($0) }
    }
}

public enum KnownSoftware {
    // Markers are chosen to avoid Apple's own components; for example Apple's Spotlight
    // helper is called "parsecd", so Parsec is only matched by its app bundle and service id.
    public static let tools: [KnownTool] = [
        KnownTool(name: "TeamViewer", kind: .remoteControl, markers: ["teamviewer"]),
        KnownTool(name: "AnyDesk", kind: .remoteControl, markers: ["anydesk"]),
        KnownTool(name: "RustDesk", kind: .remoteControl, markers: ["rustdesk"]),
        KnownTool(name: "Splashtop", kind: .remoteControl, markers: ["splashtop"]),
        KnownTool(name: "ConnectWise ScreenConnect", kind: .remoteControl, markers: ["screenconnect", "connectwise"]),
        KnownTool(name: "LogMeIn", kind: .remoteControl, markers: ["logmein"]),
        KnownTool(name: "GoTo Resolve", kind: .remoteControl, markers: ["gotoassist", "gotoresolve", "goto resolve"]),
        KnownTool(name: "Chrome Remote Desktop", kind: .remoteControl,
                  markers: ["chromoting", "remoting_me2me_host", "chrome remote desktop"]),
        KnownTool(name: "NoMachine", kind: .remoteControl, markers: ["nomachine", "nxserver", "nxnode"]),
        KnownTool(name: "RealVNC", kind: .remoteControl, markers: ["realvnc", "vncserver", "vncagent"]),
        KnownTool(name: "Jump Desktop Connect", kind: .remoteControl,
                  markers: ["jump desktop connect", "jumpconnect", "p5sys.jump.connect"]),
        KnownTool(name: "Zoho Assist", kind: .remoteControl, markers: ["zohoassist", "zoho assist", "zoho.assist"]),
        KnownTool(name: "BeyondTrust (Bomgar)", kind: .remoteControl, markers: ["bomgar", "beyondtrust"]),
        KnownTool(name: "Parsec", kind: .remoteControl, markers: ["parsec.app", "tv.parsec"]),
        KnownTool(name: "UltraViewer", kind: .remoteControl, markers: ["ultraviewer"]),
        KnownTool(name: "Supremo", kind: .remoteControl, markers: ["supremo"]),
        KnownTool(name: "DWService", kind: .remoteControl, markers: ["dwagent", "dwservice"]),
        KnownTool(name: "MeshCentral", kind: .remoteControl, markers: ["meshagent", "meshcentral"]),
        KnownTool(name: "Remote Utilities", kind: .remoteControl, markers: ["rutserv", "remote utilities"]),
        KnownTool(name: "Atera", kind: .remoteControl, markers: ["ateraagent", "com.atera"]),
        KnownTool(name: "NinjaOne", kind: .remoteControl, markers: ["ninjarmm", "ninjaone"]),
        KnownTool(name: "Kaseya", kind: .remoteControl, markers: ["kaseya"]),
        KnownTool(name: "Datto RMM", kind: .remoteControl, markers: ["aemagent", "dattormm", "centrastage"]),
        KnownTool(name: "N-able", kind: .remoteControl, markers: ["n-able", "solarwinds"]),
        KnownTool(name: "Tactical RMM", kind: .remoteControl, markers: ["tacticalagent", "tacticalrmm"]),

        KnownTool(name: "Jamf", kind: .deviceManagement, markers: ["jamf"]),
        KnownTool(name: "Kandji", kind: .deviceManagement, markers: ["kandji"]),
        KnownTool(name: "Mosyle", kind: .deviceManagement, markers: ["mosyle"]),
        KnownTool(name: "Addigy", kind: .deviceManagement, markers: ["addigy"]),
        KnownTool(name: "Microsoft Intune", kind: .deviceManagement,
                  markers: ["intune", "companyportal", "company portal"]),
        KnownTool(name: "Workspace ONE", kind: .deviceManagement,
                  markers: ["airwatch", "intelligenthub", "intelligent hub", "workspace one"]),
        KnownTool(name: "Hexnode", kind: .deviceManagement, markers: ["hexnode"]),
        KnownTool(name: "FileWave", kind: .deviceManagement, markers: ["filewave"]),
        KnownTool(name: "Cisco Meraki", kind: .deviceManagement, markers: ["meraki"]),
        KnownTool(name: "SimpleMDM", kind: .deviceManagement, markers: ["simplemdm"]),
        KnownTool(name: "ManageEngine", kind: .deviceManagement, markers: ["manageengine", "desktopcentral"]),
        KnownTool(name: "Munki", kind: .deviceManagement, markers: ["munki", "managedsoftwareupdate"]),
        KnownTool(name: "Fleet", kind: .deviceManagement, markers: ["fleetdm"]),
    ]

    public static func firstMatch(_ text: String) -> KnownTool? {
        tools.first { $0.matches(text) }
    }

    /// Paths that only hold Apple's own programs.
    static func isAppleSystemPath(_ path: String) -> Bool {
        ["/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/bin/", "/Library/Apple/"]
            .contains { path.hasPrefix($0) }
    }
}
