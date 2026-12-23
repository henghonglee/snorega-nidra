import SwiftUI

/// Pre-flight: choose the nidra source, read the placement ritual, begin.
struct SessionSetupView: View {
    @Environment(AppModel.self) private var model
    @State private var urlText = ""

    var body: some View {
        @Bindable var model = model
        ZStack {
            WaveBackground()
            VStack(spacing: 26) {
                HStack {
                    Button {
                        model.route = .home
                    } label: {
                        Image(systemName: "chevron.left")
                            .foregroundStyle(Theme.periwinkle)
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)

                Text("Tonight's practice")
                    .font(Theme.titleFont)
                    .foregroundStyle(Theme.moonlight)

                VStack(spacing: 12) {
                    ForEach(NidraSource.allCases) { source in
                        Button {
                            model.nidraSource = source
                        } label: {
                            HStack {
                                Image(systemName: source == .inApp ? "waveform" : "play.rectangle")
                                Text(source.label)
                                Spacer()
                                if model.nidraSource == source {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.lavender)
                                }
                            }
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.moonlight)
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: 18)
                                    .fill(Theme.violet.opacity(model.nidraSource == source ? 0.55 : 0.25)))
                        }
                        .accessibilityIdentifier("source-\(source.rawValue)")
                    }

                    if model.nidraSource == .youtube {
                        TextField("Paste a YouTube link…", text: $urlText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.moonlight)
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Theme.indigo.opacity(0.6)))
                            .onAppear { urlText = model.youtubeURL }
                            .onChange(of: urlText) { _, new in model.youtubeURL = new }
                        Text("You can also sign in to YouTube inside the player — your session is remembered.")
                            .font(.footnote)
                            .foregroundStyle(Theme.periwinkle)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 28)

                Toggle("Simulated night (no sensors)", isOn: $model.simulatedNight)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.mist)
                    .tint(Theme.lavender)
                    .padding(.horizontal, 36)
                    .accessibilityIdentifier("simulatedNightToggle")

                VStack(alignment: .leading, spacing: 10) {
                    Label("Plug in your phone", systemImage: "bolt.fill")
                    Label("Place it face-down on the mattress, near your chest", systemImage: "bed.double.fill")
                    Label("The screen dims by itself; sound & motion do the listening", systemImage: "moon.zzz.fill")
                }
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.mist)
                .padding(.horizontal, 36)

                Text("wake around \(model.wakeTimeLabel) · ±15 min")
                    .font(.footnote)
                    .foregroundStyle(Theme.periwinkle)

                Spacer()

                Button {
                    model.beginSession()
                } label: {
                    Text("Drift off")
                        .font(Theme.sectionFont)
                        .foregroundStyle(Theme.midnight)
                        .padding(.vertical, 14)
                        .padding(.horizontal, 52)
                        .background(Capsule().fill(Theme.lavender))
                }
                .accessibilityIdentifier("driftOff")
                .padding(.bottom, 30)
            }
        }
    }
}
