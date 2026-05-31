import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager

    var body: some View {
        NavigationSplitView(
            sidebar: {
                SidebarView()
            },
            detail: {
                DetailView()
            }
        )
        .navigationSplitViewStyle(.balanced)
        .preferredColorScheme(colorScheme)
    }

    var colorScheme: ColorScheme? {
        switch appState.theme {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

// MARK: - Sidebar
struct SidebarView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        List(selection: $appState.currentDestination) {
            // Dashboard
            NavigationLink(value: NavigationDestination.dashboard) {
                Label(NavigationDestination.dashboard.rawValue,
                      systemImage: NavigationDestination.dashboard.icon)
            }

            Divider()

            Section("PDF Tools") {
                ForEach([
                    NavigationDestination.pdfMerge,
                    .pdfSplit,
                    .pdfCompress,
                    .pdfRotate,
                    .pdfRearrange,
                    .pdfExtract,
                    .pdfWatermark,
                    .pdfProtect,
                    .pdfUnlock,
                    .imagesToPDF,
                    .pdfToImages
                ]) { dest in
                    NavigationLink(value: dest) {
                        Label(dest.rawValue, systemImage: dest.icon)
                    }
                }
            }

            Section("Image Tools") {
                ForEach([
                    NavigationDestination.imageConvert,
                    .imageResize,
                    .imageCompress,
                    .imageMerge
                ]) { dest in
                    NavigationLink(value: dest) {
                        Label(dest.rawValue, systemImage: dest.icon)
                    }
                }
            }

            Section("Document Tools") {
                ForEach([NavigationDestination.documentConvert]) { dest in
                    NavigationLink(value: dest) {
                        Label(dest.rawValue, systemImage: dest.icon)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("FileForge")
    }
}

// MARK: - Detail
struct DetailView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            switch appState.currentDestination {
            case .dashboard:
                DashboardView()
            case .pdfMerge:
                PDFMergeView()
            case .pdfSplit:
                PDFSplitView()
            case .pdfCompress:
                PDFCompressView()
            case .pdfRotate:
                PDFRotateView()
            case .pdfRearrange:
                PDFRearrangeView()
            case .pdfExtract:
                PDFExtractView()
            case .pdfWatermark:
                PDFWatermarkView()
            case .pdfProtect:
                PDFProtectView()
            case .pdfUnlock:
                PDFUnlockView()
            case .imagesToPDF:
                ImagesToPDFView()
            case .pdfToImages:
                PDFToImagesView()
            case .imageConvert:
                ImageConvertView()
            case .imageResize:
                ImageResizeView()
            case .imageCompress:
                ImageCompressView()
            case .imageMerge:
                ImagesToPDFView()
            case .documentConvert:
                DocumentConvertView()
            case .settings:
                SettingsView()
            }
        }
    }
}
