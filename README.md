# FileForge — Offline File Converter for macOS

A fully offline, native macOS file conversion app built with SwiftUI. No cloud, no account, no server — everything runs locally on your Mac.

---

## Features

### PDF Tools
| Tool | What it does |
|------|-------------|
| Merge PDF | Combine multiple PDFs into one |
| Split PDF | Split into one file per page, or by custom page ranges |
| Compress PDF | Reduce file size (Low / Medium / High / Maximum) |
| Rotate PDF | Rotate all pages 90°, 180°, or 270° |
| Rearrange Pages | Drag-and-drop page reordering |
| Extract Pages | Pull out specific pages or ranges into a new PDF |
| Watermark PDF | Add text or image watermarks with adjustable opacity |
| Protect PDF | Add an open password |
| Unlock PDF | Remove password protection |
| Images to PDF | Pack multiple images into a single PDF |
| PDF to Images | Export each page as JPEG, PNG, or TIFF |

### Image Tools
| Tool | What it does |
|------|-------------|
| Convert Images | Convert between JPEG, PNG, TIFF, BMP, GIF, WebP |
| Resize Images | Resize by exact dimensions or percentage |
| Compress Images | Reduce file size with quality control |
| Merge to PDF | Combine images into a PDF document |

### Document Tools
| Tool | What it does |
|------|-------------|
| Convert Documents | Convert between TXT, RTF, HTML, PDF; DOCX text extraction |

---

## Requirements

| Requirement | Version |
|-------------|---------|
| macOS | 13.0 Ventura or later |
| Xcode | 15.0 or later |
| Swift | 5.9+ |

No third-party dependencies. Uses only Apple frameworks:
- **SwiftUI** — all UI
- **PDFKit** — PDF processing
- **AppKit** — native controls, file panels
- **CoreGraphics** — PDF rendering and image processing
- **CoreImage** — HEIC/HEIF image reading
- **CoreText** — text-to-PDF layout

---

## Project Structure

```
FileForge/
├── FileForge.xcodeproj/
│   └── project.pbxproj
├── FileForge/
│   ├── App/
│   │   ├── FileForgeApp.swift      # @main entry point, AppDelegate
│   │   └── AppState.swift          # Navigation, settings, commands
│   ├── Models/
│   │   └── Models.swift            # FileItem, ConversionTask, formats
│   ├── Services/
│   │   ├── ConversionEngine.swift  # Async task runner, per-file dispatch
│   │   ├── PDFService.swift        # All PDF operations
│   │   ├── ImageService.swift      # Image convert/resize/compress
│   │   ├── DocumentService.swift   # DOCX/TXT/RTF/HTML conversion
│   │   └── RecentFilesManager.swift
│   ├── Views/
│   │   ├── ContentView.swift       # NavigationSplitView root
│   │   ├── Dashboard/
│   │   │   └── DashboardView.swift
│   │   ├── PDF/
│   │   │   ├── PDFMergeView.swift
│   │   │   ├── PDFSplitView.swift
│   │   │   └── PDFToolViews.swift  # Compress, Rotate, Rearrange, Extract,
│   │   │                           #   Watermark, Protect, Unlock, Images↔PDF
│   │   ├── Images/
│   │   │   └── ImageToolViews.swift
│   │   ├── Documents/
│   │   │   └── DocumentConvertView.swift
│   │   ├── Settings/
│   │   │   └── SettingsView.swift
│   │   └── Components/
│   │       ├── BaseToolView.swift  # Reusable tool scaffold with drag-drop
│   │       └── SharedComponents.swift
│   ├── Assets.xcassets/
│   │   ├── AppIcon.appiconset/
│   │   └── AccentColor.colorset/
│   ├── Info.plist
│   └── FileForge.entitlements
├── generate_icon.py                # Generates app icon PNGs (no Pillow needed)
└── README.md
```

---

## Setup & Build

### Step 1 — Clone or unzip the project

```bash
cd ~/Desktop
# (unzip FileForge.zip or move the folder here)
```

### Step 2 — Open in Xcode

Double-click `FileForge.xcodeproj` in Finder, or:

```bash
open FileForge.xcodeproj
```

### Step 3 — Configure signing

1. In Xcode, click **FileForge** in the Project Navigator (top left)
2. Select the **FileForge** target
3. Go to the **Signing & Capabilities** tab
4. Under "Team", select your Apple ID (free account works for local dev)
5. Xcode will auto-manage provisioning

> **No Apple ID?** You can still build and run in Debug by selecting "Sign to Run Locally" or disabling code signing entirely for personal use:
> In Build Settings → Code Signing Identity → set to `-` (dash) for Debug.

### Step 4 — Build and Run

Press **⌘R** or click the **Run** button (▶).

The app will launch as a normal macOS window. You can also use **Product → Build** (⌘B) to build without running.

---

## Running Without Xcode (After Building)

Once built, find the app at:

```
~/Library/Developer/Xcode/DerivedData/FileForge-*/Build/Products/Debug/FileForge.app
```

You can copy this `.app` to `/Applications` and launch it from there like any Mac app.

---

## Release Build (Distribution)

### Build a release binary

```bash
xcodebuild \
  -project FileForge.xcodeproj \
  -scheme FileForge \
  -configuration Release \
  -derivedDataPath build/ \
  clean build
```

The built app will be at:

```
build/Build/Products/Release/FileForge.app
```

### Create a distributable DMG (manual method)

```bash
# 1. Copy the app to a staging folder
mkdir -p staging
cp -r build/Build/Products/Release/FileForge.app staging/

# 2. Create DMG
hdiutil create \
  -volname "FileForge" \
  -srcfolder staging \
  -ov -format UDZO \
  FileForge.dmg

# 3. Clean up
rm -rf staging
```

### Notarization (for distributing outside Mac App Store)

If you have an Apple Developer account ($99/year):

```bash
# Archive
xcodebuild archive \
  -project FileForge.xcodeproj \
  -scheme FileForge \
  -archivePath FileForge.xcarchive

# Export (choose "Developer ID" distribution)
xcodebuild -exportArchive \
  -archivePath FileForge.xcarchive \
  -exportPath FileForgeExport \
  -exportOptionsPlist ExportOptions.plist

# Notarize
xcrun notarytool submit FileForgeExport/FileForge.app \
  --apple-id "your@email.com" \
  --password "app-specific-password" \
  --team-id "YOURTEAMID" \
  --wait

# Staple
xcrun stapler staple FileForgeExport/FileForge.app
```

---

## App Icon

The project includes `generate_icon.py`, a zero-dependency Python script that generates the app icon PNGs using only the Python standard library.

To regenerate the icons (e.g. if you want to customize the design):

```bash
python3 generate_icon.py
```

To use your own icon, replace the PNG files in:
```
FileForge/Assets.xcassets/AppIcon.appiconset/
```

Required sizes: 16, 32, 128, 256, 512 (all at 1x and 2x).

---

## Customisation & Extension

### Adding a new file format

1. Add a case to `SupportedImageFormat` or create a new enum in `Models.swift`
2. Add handling in `ImageService.swift` or `DocumentService.swift`
3. Add a case to `ConversionEngine.processFile()`
4. Create a new view in the appropriate `Views/` subfolder
5. Add the destination to `NavigationDestination` in `AppState.swift`
6. Wire it up in `ContentView.swift` `DetailView` and the sidebar

### Adding a new tool category

Same pattern — add a `Section` to `SidebarView`, add cases to `NavigationDestination`, implement the view, and wire the service.

---

## Format Support Notes

| Format | Read | Write | Notes |
|--------|------|-------|-------|
| PDF | ✅ | ✅ | Full PDFKit support |
| JPEG | ✅ | ✅ | Quality control |
| PNG | ✅ | ✅ | Lossless |
| TIFF | ✅ | ✅ | |
| HEIC/HEIF | ✅ | ❌ | Read only (macOS 10.13+); write as JPEG/PNG |
| WebP | ✅* | ✅* | *Read via CIImage; write as PNG (macOS lacks native WebP encoder) |
| BMP | ✅ | ✅ | |
| GIF | ✅ | ✅ | Static frames only |
| DOCX | ✅ (text) | ❌ | Text extracted via XML unzip; no formatting preservation |
| RTF | ✅ | ✅ | Uses NSAttributedString |
| HTML | ✅ | ✅ | |
| TXT / MD | ✅ | ✅ | |

---

## Privacy

FileForge processes all files locally on your Mac. It:
- Makes **zero network requests**
- Requires **no account or login**
- Stores **no file data** outside the output folder you choose
- Saves only preferences (output folder path, quality settings) to `UserDefaults`

---

## Troubleshooting

**"FileForge.app can't be opened because it is from an unidentified developer"**
→ Right-click the app → Open → Open anyway. Or: System Settings → Privacy & Security → Open Anyway.

**Build fails with "No such module 'SwiftUI'"**
→ Make sure you're targeting macOS 13+. Check: Target → Build Settings → macOS Deployment Target.

**Large PDFs are slow**
→ PDF compression re-renders every page as an image. Large or image-heavy PDFs take proportionally longer. This runs on a background thread so the UI stays responsive.

**HEIC files not loading**
→ Requires macOS 10.13+. If CIImage fails, the file may be from an older iOS device format variant. Try converting on the device to JPEG first.

**WebP write outputs PNG**
→ macOS does not include a native WebP encoder. The file is saved as PNG with a `.webp` extension. For true WebP encoding, integrate `libwebp` via Swift Package Manager.
