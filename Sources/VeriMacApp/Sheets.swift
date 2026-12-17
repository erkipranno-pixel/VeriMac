import SwiftUI
import VeriMacAppCore

struct PortTestView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Test the USB ports").font(.title2.weight(.semibold))
            Text("Plug your phone into each USB-C port of this Mac, one at a time, with a cable that carries data. "
                 + "Wait for the tick, unplug, then try the next port. Use the same phone and cable for every port. "
                 + "A Thunderbolt dock, display or drive works too.")
                .fixedSize(horizontal: false, vertical: true)
            Text("If macOS asks whether to allow the accessory to connect, click Allow. If your iPhone asks “Trust "
                 + "This Computer?”, tap Don't Trust: the port still counts, and this Mac can't reach your phone's data.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            status
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 6) {
                Text("Working ports").font(.headline)
                if let ports = model.testedPorts, !ports.isEmpty {
                    ForEach(ports, id: \.number) { port in
                        Label(port.line, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                } else {
                    Text("None yet.").foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
            HStack {
                Button("Start over") { model.restartPortTest() }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520, height: 520)
        .onAppear { model.startPortPolling() }
        .onDisappear { model.stopPortPolling() }
    }

    @ViewBuilder private var status: some View {
        switch model.lastPortEvent {
        case .portWorks(let port)?:
            Label("Port \(port.number) works: \(port.deviceName)\(port.speed.map { ", \($0)" } ?? ""). "
                  + "Unplug, then try the next port.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .portAlreadyTested(let port)?:
            Label("This is port \(port.number) again. Try a different port.", systemImage: "arrow.triangle.2.circlepath")
                .foregroundStyle(.orange)
        case .powerWithoutData(let power)?:
            Label("Power is coming in (\(power.watts) W), but no data. If that's your phone or another Mac, "
                  + "the cable only charges: use a data cable, or a Thunderbolt cable between two Macs. "
                  + "If you just plugged in a charger, carry on.", systemImage: "bolt.slash")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        case .unplugged?, nil:
            if let waiting = model.portTest?.alreadyConnected.first {
                Label("\(waiting.name) was already plugged in. Unplug it and plug it back in to count its port.",
                      systemImage: "arrow.uturn.down.circle")
                    .foregroundStyle(.orange)
            } else {
                waitingIndicator
            }
        }
    }

    private var waitingIndicator: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(model.testedPorts?.isEmpty == false
                     ? "Waiting for the next port…" : "Waiting for your phone…")
            }
            Text("Nothing after a few seconds? Unlock the phone. Many USB-C cables only charge: try another cable. "
                 + "On Android, tap the USB notification and choose File transfer.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct QRCodeSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        VStack(spacing: 16) {
            Text("Take the summary with you").font(.title2.weight(.semibold))
            if let text = model.qrText, let image = QRCode.image(for: text) {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 300, height: 300)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 8))
                Text("Point your phone's camera at it and tap the link. The result opens in VeriMac's web page "
                     + "with the checks only you can do, and stays on your phone: it isn't sent anywhere. "
                     + "The VeriMac iPhone app can scan it too.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Run the check first.").foregroundStyle(.secondary)
            }
            HStack {
                if let text = model.qrText {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        copied = true
                    } label: {
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .help("Copies the link. With the same Apple ID on both, paste it into Safari or the iPhone app.")
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
    }
}
