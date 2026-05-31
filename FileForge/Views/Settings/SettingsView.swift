import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = "general"

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsPane()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag("general")

            ConversionSettingsPane()
                .tabItem { Label("Conversion", systemImage: "arrow.2.squarepath") }
                .tag("conversion")

            AboutPane()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag("about")
        }
        .padding(20)
        .frame(width: 480, height: 340)
        .environmentObject(appState)
    }
}

// MARK: - General Settings
struct GeneralSettingsPane: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $appState.theme) {
                    ForEach(AppTheme.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: appState.theme) { _ in appState.saveSettings() }
            }

            Section("Output") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Default Output Folder")
                        Text(appState.defaultOutputFolder?.abbreviatedPath ?? "Same as source file")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Choose…") { chooseDefaultFolder() }
                        .buttonStyle(.bordered)
                    if appState.defaultOutputFolder != nil {
                        Button("Clear") {
                            appState.defaultOutputFolder = nil
                            appState.saveSettings()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    }
                }

                Toggle("Open output folder after conversion", isOn: $appState.openOutputFolderAfterConversion)
                    .onChange(of: appState.openOutputFolderAfterConversion) { _ in appState.saveSettings() }

                Toggle("Show notification when complete", isOn: $appState.showNotificationOnComplete)
                    .onChange(of: appState.showNotificationOnComplete) { _ in appState.saveSettings() }
            }
        }
        .formStyle(.grouped)
    }

    func chooseDefaultFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.message = "Choose default output folder"
        panel.prompt = "Select"
        if panel.runModal() == .OK {
            appState.defaultOutputFolder = panel.url
            appState.saveSettings()
        }
    }
}

// MARK: - Conversion Settings
struct ConversionSettingsPane: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("Images") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Default JPEG Quality")
                        Spacer()
                        Text("\(Int(appState.defaultImageQuality * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                    Slider(value: $appState.defaultImageQuality, in: 0.1...1.0, step: 0.05)
                        .onChange(of: appState.defaultImageQuality) { _ in appState.saveSettings() }
                }
            }

            Section("PDFs") {
                Picker("Default Compression Level", selection: $appState.defaultPDFCompression) {
                    ForEach(PDFCompressionLevel.allCases, id: \.self) { l in
                        Text(l.displayName).tag(l)
                    }
                }
                .onChange(of: appState.defaultPDFCompression) { _ in appState.saveSettings() }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About
struct AboutPane: View {
    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(LinearGradient(
                        colors: [Color.blue.opacity(0.8), Color.purple.opacity(0.8)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 72, height: 72)
                Image(systemName: "doc.on.doc.fill")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 4) {
                Text("FileForge")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("Version 1.0.0")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 4) {
                Text("Offline file conversion for macOS.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                Text("No cloud. No account. Just your files.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                featureBadge(icon: "lock.shield", label: "100% Private")
                featureBadge(icon: "wifi.slash", label: "Works Offline")
                featureBadge(icon: "bolt", label: "Fast & Native")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    @ViewBuilder
    func featureBadge(icon: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.blue)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(width: 90)
        .padding(.vertical, 10)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
