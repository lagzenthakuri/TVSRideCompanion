import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var link: ClusterLink
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Rider name", text: $name)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .onSubmit(save)
                    Button("Save", action: save).disabled(name == link.riderName)
                } header: {
                    Text("Greeting")
                } footer: {
                    let shown = Outbound.sanitize(name)
                    Text(shown.isEmpty
                        ? "Your cluster shows its own greeting when this is blank."
                        : "Sent to the cluster as \u{201C}\(shown)\u{201D}, now or on the next connection.")
                }
                if let saved = link.savedName {
                    Section("Scooter") {
                        Text(saved)
                        Button("Forget this scooter", role: .destructive) { link.forget() }
                    }
                }
                Section {
                    Text("Supports TVS Ntorq and Raider. An independent app, not made or endorsed by TVS Motor Company. Nothing leaves your phone.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear { name = link.riderName }
        }
    }

    private func save() {
        link.saveRiderName(name)
        name = link.riderName
    }
}
