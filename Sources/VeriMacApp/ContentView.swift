import AppKit
import VeriMacKit
import SwiftUI
import VeriMacAppCore
import VeriMacShared

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            switch model.phase {
            case .welcome:
                WelcomeView()
            case .scanning(let current):
                ScanningView(current: current)
            case .results:
                ResultsView()
            }
        }
        .frame(minWidth: 700, minHeight: 600)
        .sheet(isPresented: $model.showingPortTest) {
            PortTestView().environmentObject(model)
        }
        .sheet(isPresented: $model.showingQRCode) {
            QRCodeSheet().environmentObject(model)
        }
        .confirmationDialog("Remove VeriMac from this Mac?", isPresented: $model.confirmingRemoval) {
            Button("Move to Trash and Quit", role: .destructive) { model.removeFromThisMac() }
        } message: {
            Text("VeriMac doesn't save anything on this Mac, so this removes it completely. "
                 + "A PDF you exported stays where you saved it.")
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.notice != nil }, set: { if !$0 { model.notice = nil } }
        )) {
            Button("OK") { model.notice = nil }
        } message: {
            Text(model.notice ?? "")
        }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Check this Mac before you buy it")
                    .font(.largeTitle.weight(.semibold))
                Text("Looks for signs that this Mac is fake, locked to someone else, or remotely controlled. "
                     + "It only reads: nothing on this Mac is changed and nothing is sent anywhere.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Label("For the best result", systemImage: "lightbulb").font(.headline)
                    step(1, "Ask the seller to erase this Mac (System Settings › General › Transfer or Reset › "
                         + "Erase All Content and Settings) and set it up in front of you.")
                    step(2, "Watch setup: if it asks for the previous owner's Apple ID, or shows a Remote "
                         + "Management screen, stop there.")
                    step(3, "Create your own account, then run this check.")
                }
                .padding(6)
                .frame(maxWidth: 520, alignment: .leading)
            }

            SellerNote()

            Button {
                model.runScan()
            } label: {
                Text("Run check").frame(minWidth: 160)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            Spacer()
        }
        .padding(40)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).").bold().monospacedDigit()
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ScanningView: View {
    let current: String

    var body: some View {
        VStack(spacing: 16) {
            ProgressView().controlSize(.large)
            Text("Checking \(current)…")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension Status {
    var color: Color {
        switch self {
        case .problem: .red
        case .attention: .orange
        case .unverified: .blue
        case .good: .green
        }
    }

    // Same icons and headings as the iPhone app.
    var iconName: String { SummaryStatus(self).symbolName }
    var friendlyHeading: String { SummaryStatus(self).heading }
}

/// What the seller sees before letting a stranger's app run on their Mac.
struct SellerNote: View {
    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Label("For the seller", systemImage: "person.badge.shield.checkmark").font(.headline)
                Text("VeriMac only reads this Mac's settings: it changes nothing and installs nothing. Account "
                     + "names and Apple IDs are hidden; the buyer sees the model, serial number and the result of "
                     + "each check. Nothing goes over the internet, except that the optional Full scan (which asks "
                     + "for an administrator password) lets macOS ask Apple whether a company owns this Mac. "
                     + "When you're done, choose VeriMac › Remove VeriMac from This Mac.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(6)
            .frame(maxWidth: 520, alignment: .leading)
        }
    }
}
