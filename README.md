<div align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="EmDoc Workstation Icon" />
  <h1>EmDoc Enterprise PDF Workstation — Version 2.0</h1>
  <p><strong>100% Air-Gapped, On-Device PDF Reader, Editor, Organizer, Scan Enhancer &amp; Security Suite for macOS and Windows 10/11</strong></p>
  <p>
    <img src="https://img.shields.io/badge/Version-2.0.0-2563eb?style=for-the-badge" alt="Version 2.0.0" />
    <img src="https://img.shields.io/badge/Platforms-macOS%20%7C%20Windows%2010%2F11-0f172a?style=for-the-badge" alt="Platforms" />
    <img src="https://img.shields.io/badge/Privacy-100%25%20Air--Gapped%20Offline-059669?style=for-the-badge" alt="100% Offline" />
    <img src="https://img.shields.io/badge/License-MIT%20Permissive-4f46e5?style=for-the-badge" alt="MIT License" />
  </p>
</div>

---

## Executive Overview

**EmDoc Workstation 2.0** is an enterprise-grade desktop PDF suite built for organizations with strict data-governance, regulatory, legal, financial, and air-gapped security requirements. Every document operation — vector rendering, text editing, optical character recognition (OCR), form completion, imposition, pixel-diff comparison, redaction burn-in, and FIPS AES-256 encryption — executes **100% locally in workstation memory** with **zero external network connections, zero cloud uploads, zero accounts, and zero telemetry**.

### Repository Structure

| Directory / File | Description |
| :--- | :--- |
| **[`Mac/`](./Mac)** | Native **macOS** application (`Swift 6`, `SwiftUI`, `AppKit`, `PDFKit`, `Vision` Neural OCR, `CoreImage`, `CoreGraphics` + Menu Bar Quick-Drop Extension). Universal Binary (`arm64` + `x86_64`). |
| **[`Windows/`](./Windows)** | Native **Windows 10 & Windows 11** application (~45 MB self-contained suite: `Go 1.27`, Win32 API, `WebView2`, `pdfcpu`, bundled 4-language `Tesseract` WASM SIMD LSTM Neural OCR, 168 CJK/CID CMaps, 14 Standard Fonts, native `.docx`/`.xlsx`/`.pptx` Office Open XML exporters, X.509/ECDSA-P256 & PKCS#7 crypto) + **5-Step Graphical Setup Wizard (`EmDoc-Setup-2.0.exe`, ~40 MB)** (`x64` & `ARM64`). |
| **[`docs/images/`](./docs/images)** | High-DPI product screenshots and step-by-step visual Windows installation diagrams. |
| **[`SECURITY_AND_COMPLIANCE.md`](./SECURITY_AND_COMPLIANCE.md)** | Enterprise InfoSec architecture audit, sandbox entitlements, air-gapped proof, and cryptographic posture. |
| **[`ENTERPRISE_DEPLOYMENT_MDM.md`](./ENTERPRISE_DEPLOYMENT_MDM.md)** | Mass-deployment playbook for **1,000+ Windows PCs & Macs** (Microsoft Intune, SCCM, GPO Default `.pdf` XML, Chrome/Edge Extension policy, Jamf Pro, Kandji). |
| **[`THIRD_PARTY_LICENSES.md`](./THIRD_PARTY_LICENSES.md)** | Software Bill of Materials (SBOM) — **100% permissive licenses (`MIT`, `Apache-2.0`, `BSD-3-Clause`, `0BSD`)**, zero GPL/AGPL copyleft. |

---

## Product Screenshots

### 1. macOS Native Workstation & Dual-Pane Split View
![EmDoc 2.0 on macOS — Smart Dark Night Mode, Dual-Pane Split View & Calibrated Measurement](docs/images/macos-workstation-v2.png)

### 2. macOS Menu Bar Quick-Drop Extension (`EmDoc Quick Hub`)
![EmDoc 2.0 macOS Menu Bar Extension](docs/images/macos-menubar-extension-v2.png)

### 3. Windows 10 & 11 Native Workstation
![EmDoc 2.0 on Windows 10 & 11](docs/images/step5-emdoc2-workstation.png)

---

## Enterprise Feature Matrix (v2.0)

| Category | Capabilities (macOS & Windows) |
| :--- | :--- |
| **Reading & Navigation** | Multi-tab sessions, Named Workspace Sessions, Per-file page/zoom/mode memory, Configurable Default Zoom, Back/Forward jump history, Content-aware **Smart Dark Night Mode**, Warm Sepia, E-Ink Grayscale, Eye Comfort, **Two-Up Facing Book View**, **Dual-Pane Split View**, **3× Precision Loupe Magnifier**, **Page Rulers & Alignment Grid**, **Smooth Auto-Scroll**, Full-Screen Presentation Mode, Offline Read-Aloud TTS, Live External File Watcher. |
| **Editing, Markup & Review** | **Direct In-Place PDF Text Editing** (click any existing PDF text block to edit in-place with font/size/bold/italic/color & whiteout mask), **Find & Replace**, Rich Text Boxes, Highlighter (Text & Box Area), **Underline, Strikethrough & Squiggly**, Freehand Vector Pen, **Precision Eraser**, **Line, Arrow, Rectangle, Oval & Cloud Revision Polygons**, Sticky Notes, **Callout Leader Arrows**, **Threaded Replies & Review Status (`Open`, `Accepted`, `Rejected`, `Completed`)**, Comment Summary & **JSON / XFDF Export/Import**, Auto-Generated & Color-Coded Bookmarks. |
| **Page Organization & Imposition** | Visual Drag-and-Drop Page Grid, Rotate CW/CCW, Duplicate, Insert Blank / **Paper Templates (`Blank`, `Ruled Legal Pad`, `5mm Graph Grid`, `Dot Grid`)**, Replace, Extract, Reverse Order, **Detect & Remove Blank Pages**, **Auto-Crop White Margins**, **Split Double-Page Spreads**, **Combine & Duplex Scan Interleave Merge**, **Split PDF**, **N-Up Multi-Page Sheets** (`2/4/6/9-Up`), **Saddle-Stitch Booklet Imposition**, Standardize Page Sizes (`Letter`, `A4`, `Legal`, `A3`), Single Continuous Tall Page, **Overlay Letterhead PDF**, Running Headers/Footers, Watermarks, Sequential Multi-File **Bates Numbering**. |
| **Forms, Signing & Measurement** | Fill & Create AcroForms (**Text**, **Checkbox**, **Radio**, **Dropdown**, **Date**, **Signature**), **Form Data Export (`CSV` / `JSON`)**, Reset & Flatten Forms, Unlock Read-Only Forms, Cursive/Drawn/Image Signatures, **Cryptographic X.509 / ECDSA-P256-SHA256 / PKCS#12 / PKCS#7 Digital Signatures & Offline Signature Verification**, Standard & **Dynamic Timestamp Rubber Stamps**, **Offline QR Code Stamp Generator**, Calibrated **Distance, Perimeter & Area Measurement** (`pt`, `in`, `mm`, `cm`, `ft`, `m` + CSV export), Tamper-Evident SHA-256 Certified Audit Copy. |
| **OCR, Scan Cleanup, Compare & Export** | **Air-Gapped Neural OCR** (Apple Vision on macOS; bundled 4-language `eng`/`deu`/`fra`/`spa` WebAssembly SIMD LSTM Neural OCR on Windows creating Searchable PDFs), **Enhance Scanned PDF**, **Visual Side-by-Side & Magenta Pixel-Diff PDF Compare**, **Iterative Compression**, Native Offline Export to **Word (`.docx`)**, **Excel (`.xlsx` with table column detection)**, **PowerPoint (`.pptx`)**, **Markdown (`.md`)**, **HTML**, **RTF**, **CSV**, **Plain Text**, and **PNG/JPEG Archives**. |
| **Security, Redaction & Governance** | **FIPS AES-256 Encryption**, Password Strength Meter & 16-Char Generator, Separate User/Owner Passwords, **Change Password & Remove Password (`Decrypt`)**, **Smart PII Pattern Find & Redact** (`SSN`, `Payment Cards`, `Email`, `Phone`, `IBAN`, `IPv4`, `Custom Regex`) with **FOIA / GDPR / HIPAA Exemption Overlay Codes**, **Faux-Redaction Security Detector + 220 DPI Burn-In Redacted Export**, **Embedded File Attachments & PDF Portfolio (`/EmbeddedFiles` / Factur-X XML)**, **12-Point PDF/UA Accessibility, Space Audit & XRef Repair**, **Multi-File Enterprise Batch Pipelines** (with SHA-256 CSV Audit Log). |
| **OS Shell & Browser Integration** | **Windows**: File Explorer Right-Click Context Menus (*Open in EmDoc*, *Compress PDF*, *Convert to Markdown*, *Convert Image to PDF*, *Print*), Windows 11 Direct Per-App Default `.pdf`/`.xfdf`/`.fdf` Deep-Link (`ms-settings:defaultapps?registeredAppUser=...`), `App Paths\EmDoc.exe`, **Google Chrome & Microsoft Edge Manifest V3 Browser Extension + Native Messaging Host (`com.emdoc.workstation`)**, Single-Instance Tabbed IPC, Silent Installer (`--silent`), Clean Uninstaller. **macOS**: Menu Bar Quick-Drop Extension, Finder `NSServices`, Default `.pdf` Handler, `emdoc://` Local Automation URI Scheme. |

---

## Windows Installation Guide (`Windows/dist/EmDoc-Setup-2.0.exe`)

Pre-compiled Windows installers are available in [`Windows/dist/`](./Windows/dist) (and on the **GitHub Releases** page):
- **`EmDoc-macOS-Universal-2.0.dmg`** (macOS 14+ Universal Binary — Apple Silicon `M1–M4` & Intel `x86_64`)
- **`EmDoc-Setup-2.0.exe`** (`x64` — 64-bit Intel & AMD Windows 10 / 11)
- **`EmDoc-Setup-2.0-arm64.exe`** (`ARM64` — Windows 11 on ARM / Snapdragon / Surface / Parallels)
- **`EmDoc-Portable-2.0-x64.exe`** (Zero-install standalone executable)
- **`EmDoc-Chrome-Edge-Extension-2.0.zip`** (Manifest V3 Browser Companion for Google Chrome & Microsoft Edge; also extracted automatically by `EmDoc-Setup-2.0.exe` into `%LOCALAPPDATA%\Programs\EmDoc\browser-extension\`)

### Step 1: Launch `EmDoc-Setup-2.0.exe`
Double-click `EmDoc-Setup-2.0.exe` to start the 5-step Setup Wizard. No administrator password is required (installs cleanly to `%LOCALAPPDATA%\Programs\EmDoc`; silent IT deployment supported via `EmDoc-Setup-2.0.exe --silent`).

![Step 1 — Setup Wizard Welcome](docs/images/step1-welcome-wizard.png)

### Step 2: Confirm Installation Directory
Keep the default user-profile path or click **Browse…** to select a custom folder.

![Step 2 — Destination Directory & Footprint](docs/images/step2-folder-location.png)

### Step 3: Enable Explorer Right-Click Menus & Default Handler
Keep **Enable Explorer Right-Click** and **Register as Default .pdf Handler** checked, then click **Install EmDoc 2.0 Now**.

![Step 3 — Windows Explorer Right-Click Integration](docs/images/step3-explorer-integration.png)

### Step 4: Confirm Default `.pdf` Handler in Windows Settings
In Windows **Settings › Apps › Default apps**, search **`.pdf`**, select **EmDoc PDF Workstation**, and click **Set default**.

![Step 4 — Confirm Default PDF App in Windows 11](docs/images/step4-windows11-default-pdf.png)

---

## Building & Running Automated Verification From Source

### macOS (`Mac/`)
Requires macOS 14+ and Xcode 16+:
```bash
cd Mac
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project pdf.xcodeproj -scheme pdf -configuration Release build
```
Run the 35-suite (576-assertion) automated verification runner:
```bash
./path/to/DerivedData/.../EmDoc.app/Contents/MacOS/EmDoc --run-tests
```

### Windows (`Windows/`)
Requires Go 1.22+ (cross-compiles cleanly from macOS, Linux, or Windows with `CGO_ENABLED=0`):
```bash
cd Windows
./build_windows.sh
go test -v ./...
```

---

## License

Licensed under the permissive **[MIT License](./LICENSE)** for internal enterprise, academic, and commercial deployment. See [`THIRD_PARTY_LICENSES.md`](./THIRD_PARTY_LICENSES.md) and [`SECURITY_AND_COMPLIANCE.md`](./SECURITY_AND_COMPLIANCE.md) for full compliance documentation.
