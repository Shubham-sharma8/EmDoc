# Security, Privacy & Enterprise Compliance Architecture

**Product:** EmDoc Enterprise PDF Workstation  
**Version:** 2.0.0  
**Platforms:** macOS (Universal `arm64` / `x86_64`) & Windows 10 / 11 (`x64` / `ARM64`)

---

## 1. Zero-Cloud, Air-Gapped Data Sovereignty

EmDoc is architected from the ground up to satisfy regulated enterprise environments (financial services, legal discovery, defense contractors, healthcare/HIPAA, and GDPR-governed organizations):

1. **Zero Outbound Network Policy**
   - **macOS (`Mac/pdf.xcodeproj`)**: Explicitly sets `ENABLE_APP_SANDBOX = YES`, `ENABLE_HARDENED_RUNTIME = YES`, `ENABLE_OUTGOING_NETWORK_CONNECTIONS = NO`, and `ENABLE_INCOMING_NETWORK_CONNECTIONS = NO`. The macOS kernel Sandbox enforces at the OS level that the application cannot open external sockets.
   - **Windows (`Windows/`)**: Uses strictly local loopback IPC (`127.0.0.1:<ephemeral-port>`) protected by a 128-bit cryptographic random per-session `X-EmDoc-Token`. All rendering libraries (`pdf.min.js`, `pdf.worker.min.js`, `pdf-lib.min.js`) are compiled directly into the `.exe` binary via Go `//go:embed` with zero CDN or internet calls.
2. **Zero Telemetry, Analytics, or Accounts**
   - Contains no crash-reporting SDKs, no telemetry beacons, no cloud AI endpoints, and no user account registration.
3. **MDM & Enterprise Software Update Governance**
   - Contains no background auto-updaters or shell-based self-patching scripts. Enterprise IT teams control rollout versions exclusively via MDM (`Jamf`, `Microsoft Intune`, `SCCM`, `Kandji`).

---

## 2. Cryptographic & Redaction Controls

- **Encryption**: Password-protected PDFs are written using standard ISO 32000 **AES-256** (`pdfcpu` `NewAESConfiguration(..., 256)` on Windows; Apple `CoreGraphics` / `PDFKit` cryptographic dictionary on macOS).
- **Verifiable Burn-In Redaction**: Unlike superficial black-rectangle annotations that leave underlying text selectable or recoverable, EmDoc's **Burn-In Redacted Export** rasterizes redacted pages at 220 DPI, strips the `DocumentInfo` metadata dictionary, and runs an automated post-redaction search audit verifying zero recoverable text matches remain.
- **Tamper-Evident Audit Copies**: Generates SHA-256 document digests (`CryptoKit` / `crypto/sha256`) for certified read-only copies.

---

## 3. Windows Endpoint Detection & Response (EDR) Compatibility

- **User-Space Installation**: `EmDoc-Setup-2.0.exe` installs into `%LOCALAPPDATA%\Programs\EmDoc` (`ExecutionLevel = asInvoker`) and writes file associations strictly under `HKEY_CURRENT_USER\Software\Classes` and `HKEY_CURRENT_USER\Software\EmDoc\Capabilities`.
- **Graceful IPC Lifecycle**: Upgrades signal running instances cleanly over authenticated loopback HTTP (`/api/ipc/quit`) rather than invoking forced process-termination commands (`taskkill /F`).
- **Standard Uninstaller**: Registers cleanly under `HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\EmDoc` with silent `--silent` support for automated IT lifecycle management.
