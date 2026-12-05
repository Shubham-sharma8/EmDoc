# EmDoc 2.0 for Windows — Visual Installation & Setup Guide

**EmDoc Workstation v2.0** is a blazing-fast (~17 MB), 100% offline PDF Reader, Editor, Organizer, Scan Enhancer, and Security Suite for **Windows 10 & Windows 11** (`x64` Intel/AMD and `ARM64` Snapdragon / Surface / Parallels).

---

## 1. Choose Your Installer File (`windows/dist/`)

| File | Architecture | Recommended For |
| :--- | :--- | :--- |
| **`EmDoc-Setup-2.0.exe`** *(or `EmDoc-Setup-2.0-x64.exe`)* | **64-bit Intel / AMD (`x64`)** | **Standard Windows 10 & Windows 11 PCs & Laptops** *(Multi-Step Graphical Setup Wizard)* |
| **`EmDoc-Setup-2.0-arm64.exe`** | **64-bit ARM (`ARM64`)** | **Windows 11 on ARM** *(Snapdragon X, Surface Pro, Parallels VM on Apple Silicon)* |
| **`EmDoc-Portable-2.0-x64.exe`** | **64-bit Intel / AMD (`x64`)** | **Zero-Install Portable Mode** — run directly from a USB drive or folder |
| **`EmDoc-Portable-2.0-arm64.exe`** | **64-bit ARM (`ARM64`)** | Zero-Install ARM64 Portable Mode |

---

## 2. Step-by-Step Visual Installation Guide

### Step 1: Launch `EmDoc-Setup-2.0.exe`
Double-click **`EmDoc-Setup-2.0.exe`** to open the 5-step **EmDoc 2.0 Setup Wizard**.  
*(If Windows SmartScreen appears on an unsigned local build, click **More info** → **Run anyway**.)*

![Step 1 — EmDoc 2.0 Setup Wizard Welcome](docs/images/step1-welcome-wizard.png)

---

### Step 2: Accept Offline License & Pick Your Install Folder
Review the **Zero-Cloud Privacy Guarantee** on Step 2, then confirm or click **📂 Browse…** on Step 3 to choose your installation directory (defaults to `%LOCALAPPDATA%\Programs\EmDoc` — **no Administrator password required**).

![Step 2 — Choose Installation Folder & Disk Space](docs/images/step2-folder-location.png)

---

### Step 3: Enable Windows Explorer Right-Click Menus & Shortcuts
Keep all integration checkboxes enabled on Step 4 and click **Install EmDoc 2.0 Now**:
- **Open in EmDoc**, **Compress PDF with EmDoc**, **Convert PDF to Markdown**, and **Convert Image to PDF** are added directly to your Windows File Explorer right-click menu!
- Creates Desktop (`EmDoc.lnk`) & Start Menu shortcuts and registers a clean uninstaller in **Windows Settings → Installed apps**.

![Step 3 — Windows Explorer Right-Click & Default Setup](docs/images/step3-explorer-integration.png)

---

### Step 4: Confirm EmDoc as Your Default `.pdf` App in Windows 10 & 11
When installation completes, Windows Settings opens **Default apps** automatically (you can also open this anytime inside EmDoc via **Home → Set as Default PDF App**):
1. Type **`.pdf`** into the *Set default for file types* search box.
2. Select **EmDoc PDF Workstation** and click **Set default**.

![Step 4 — Set EmDoc as Default PDF App in Windows 11](docs/images/step4-windows11-default-pdf.png)

---

### Step 5: Enjoy EmDoc Workstation 2.0!
Double-click any PDF in File Explorer to open multiple documents as **tabs** inside EmDoc 2.0, switch between **Smart Dark Night / Sepia / E-Ink** modes (`Ctrl+Alt+D`), **Dual-Pane Split View** (`Ctrl+Alt+S`), **Presentation Mode** (`F11`), **Command Palette** (`Ctrl+K`), annotations, signatures, forms, N-Up/Booklets, QR stamps, and AES-256 encryption!

![Step 5 — EmDoc 2.0 Workstation on Windows](docs/images/step5-emdoc2-workstation.png)

---

## 3. Silent IT Deployment & Uninstalling

- **Silent Install**: `.\EmDoc-Setup-2.0-x64.exe --silent`
- **Uninstall Cleanly**: Open **Windows Settings → Apps → Installed apps → EmDoc PDF Workstation 2.0 → Uninstall**, or run `"%LOCALAPPDATA%\Programs\EmDoc\Uninstall-EmDoc.exe"`.
