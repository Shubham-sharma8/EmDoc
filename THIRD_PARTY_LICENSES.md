# Third-Party Open-Source Licenses (SBOM)

EmDoc Enterprise PDF Workstation v2.0 uses **exclusively permissive open-source licenses** (`MIT`, `Apache-2.0`, `BSD-3-Clause`, `0BSD`).  
**Zero GPL, AGPL, LGPL, or copyleft components are linked or distributed.**

---

## 1. macOS Application (`Mac/`)

| Component | License | Usage |
| :--- | :--- | :--- |
| Apple Frameworks (`SwiftUI`, `AppKit`, `PDFKit`, `Vision`, `CoreGraphics`, `CoreImage`, `AVFoundation`) | Apple macOS SDK | Native UI, PDF rendering, Neural OCR, crypto & TTS |
| `liboffline_pdf_core` / `liboffline_pdf_sdk` | First-Party Internal Static Library | Local PDF page geometry & C++ core bridge |

---

## 2. Windows Application & Setup Wizard (`Windows/`)

| Package | Version | SPDX License | Purpose |
| :--- | :--- | :--- | :--- |
| `github.com/pdfcpu/pdfcpu` | `v0.16.4` | `Apache-2.0` | Native Go PDF merge, split, N-Up, booklet, AES-256 & optimization |
| `github.com/jchv/go-webview2` | `v0.0.0-20260205` | `MIT` | Pure-Go Microsoft Edge WebView2 Win32 window host |
| `github.com/jchv/go-winloader` | `v0.0.0-20250406` | `MIT` (WebView2 SDK: `BSD-3-Clause`) | In-memory WebView2Loader binding |
| `github.com/skip2/go-qrcode` | `v0.0.0-20200617` | `MIT` | Offline QR code PNG generation |
| `github.com/tc-hib/winres` | `v0.3.1` | `0BSD` | Build-time Windows PE `.ico`, Manifest & VersionInfo generator |
| `golang.org/x/sys` | `v0.49.0` | `BSD-3-Clause` | Native Win32 Registry & Shell syscalls |
| `golang.org/x/image` / `golang.org/x/crypto` / `golang.org/x/text` | Go Standard Ext | `BSD-3-Clause` | Image & text codecs |
| `pdfjs-dist` (Mozilla PDF.js) | `3.11.174` | `Apache-2.0` | Offline embedded PDF canvas & text-layer renderer |
| `pdf-lib` | `1.17.1` | `MIT` | Offline embedded PDF annotation, AcroForm & page mutation engine |
