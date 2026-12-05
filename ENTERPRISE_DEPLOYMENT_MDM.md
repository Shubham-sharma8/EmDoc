# Enterprise Mass-Deployment Playbook (1,000+ Windows PCs & Macs)

**Product:** EmDoc Enterprise PDF Workstation v2.0.0  
**License:** MIT Permissive (Zero Per-Seat Licensing, Zero Activation Keys, Zero Telemetry)

---

## 1. Windows 10 & Windows 11 Deployment (Microsoft Intune / SCCM / GPO)

### Silent Installation & Upgrade Command
`EmDoc-Setup-2.0.exe` (`x64`) and `EmDoc-Setup-2.0-arm64.exe` (`ARM64`) support non-interactive silent deployment with zero UAC elevation required (per-user `%LOCALAPPDATA%\Programs\EmDoc`) or custom target paths:

```powershell
# Silent Install (x64)
.\EmDoc-Setup-2.0.exe --silent

# Silent Uninstall
"%LOCALAPPDATA%\Programs\EmDoc\Uninstall-EmDoc.exe" --silent
```

### Microsoft Intune Win32 App Configuration
- **Install command:** `EmDoc-Setup-2.0.exe --silent`
- **Uninstall command:** `"%LOCALAPPDATA%\Programs\EmDoc\Uninstall-EmDoc.exe" --silent`
- **Install behavior:** `User`
- **Detection rule:**
  - **Rule type:** `Registry`
  - **Key path:** `HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall\EmDoc`
  - **Value name:** `DisplayVersion`
  - **Detection method:** `Version comparison` → `Greater than or equal to` → `2.0.0`

### Group Policy (GPO) / Intune Default `.pdf` File Association XML
To pre-assign **EmDoc PDF Workstation** (`EmDoc.PDF.2`) as the corporate default `.pdf` and `.xfdf` handler across managed Windows 10/11 endpoints via Intune **Application Control / Default Associations** (`DefaultAssociationsConfiguration`):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<DefaultAssociations>
  <Association Identifier=".pdf" ProgId="EmDoc.PDF.2" ApplicationName="EmDoc PDF Workstation" />
  <Association Identifier=".xfdf" ProgId="EmDoc.PDF.2" ApplicationName="EmDoc PDF Workstation" />
  <Association Identifier=".fdf" ProgId="EmDoc.PDF.2" ApplicationName="EmDoc PDF Workstation" />
  <Association Identifier="emdoc" ProgId="EmDoc.Protocol" ApplicationName="EmDoc PDF Workstation" />
</DefaultAssociations>
```

### Chrome & Microsoft Edge Companion Extension Rollout
The installer automatically extracts the Manifest V3 companion extension to:
`%LOCALAPPDATA%\Programs\EmDoc\browser-extension`
and registers the Native Messaging Host `com.emdoc.workstation` under:
- `HKCU\Software\Google\Chrome\NativeMessagingHosts\com.emdoc.workstation`
- `HKCU\Software\Microsoft\Edge\NativeMessagingHosts\com.emdoc.workstation`

---

## 2. macOS Deployment (Jamf Pro / Kandji / Mosyle / Intune for Mac)

### Universal Binary Distribution (`arm64` + `x86_64`)
Deploy `EmDoc-macOS-Universal-2.0.dmg` directly via Jamf Pro / Kandji / Mosyle:
```bash
hdiutil attach EmDoc-macOS-Universal-2.0.dmg -nobrowse -quiet
cp -R "/Volumes/EmDoc/EmDoc.app" /Applications/
hdiutil detach "/Volumes/EmDoc" -quiet
```

### Air-Gapped Network Verification
macOS App Sandbox kernel policy enforces `com.apple.security.network.client = false` and `com.apple.security.network.server = false`. You can verify zero network entitlements on any endpoint via:
```bash
codesign -d --entitlements :- /Applications/EmDoc.app
```
