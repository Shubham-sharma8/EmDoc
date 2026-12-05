//go:build windows

package winintegration

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"unsafe"

	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
)

const (
	ProgID             = "EmDoc.PDF.2"
	ProtocolProgID     = "EmDoc.Protocol"
	AppRegisteredName  = "EmDoc PDF Workstation"
	CapabilitiesKeyRel = `Software\EmDoc\Capabilities`
	UninstallKeyRel    = `Software\Microsoft\Windows\CurrentVersion\Uninstall\EmDoc`
)

type IntegrationStatus struct {
	IsDefaultPDFApp       bool   `json:"isDefaultPdfApp"`
	CurrentDefaultProgID  string `json:"currentDefaultProgId"`
	IsContextMenuEnabled  bool   `json:"isContextMenuEnabled"`
	IsProtocolRegistered  bool   `json:"isProtocolRegistered"`
	IsBrowserHostReady    bool   `json:"isBrowserHostReady"`
	BrowserExtensionDir   string `json:"browserExtensionDir"`
	ExecutablePath        string `json:"executablePath"`
}

var (
	modShell32          = windows.NewLazySystemDLL("shell32.dll")
	modComdlg32         = windows.NewLazySystemDLL("comdlg32.dll")
	modUser32           = windows.NewLazySystemDLL("user32.dll")
	procSHChangeNotify  = modShell32.NewProc("SHChangeNotify")
	procGetOpenFileName = modComdlg32.NewProc("GetOpenFileNameW")
	procGetSaveFileName = modComdlg32.NewProc("GetSaveFileNameW")
	procMessageBoxW     = modUser32.NewProc("MessageBoxW")
	procShowWindow      = modUser32.NewProc("ShowWindow")
	procSetForeground   = modUser32.NewProc("SetForegroundWindow")
	procIsIconic        = modUser32.NewProc("IsIconic")
)

func BringWindowToFront(hwnd uintptr) {
	if hwnd == 0 {
		return
	}
	const SW_RESTORE = 9
	iconic, _, _ := procIsIconic.Call(hwnd)
	if iconic != 0 {
		_, _, _ = procShowWindow.Call(hwnd, SW_RESTORE)
	}
	_, _, _ = procSetForeground.Call(hwnd)
}

func BrowseFolderDialog(description, initialDir string) (string, error) {
	esc := func(s string) string { return strings.ReplaceAll(s, `'`, `''`) }
	ps := fmt.Sprintf(
		`Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.FolderBrowserDialog; $f.Description = '%s'; $f.ShowNewFolderButton = $true;`,
		esc(description),
	)
	if initialDir != "" {
		ps += fmt.Sprintf(` $f.SelectedPath = '%s';`, esc(initialDir))
	}
	ps += ` if ($f.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Write-Output $f.SelectedPath }`

	cmd := exec.Command("powershell.exe", "-NoProfile", "-STA", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", ps)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	out, err := cmd.Output()
	if err != nil {
		return "", err
	}
	return strings.TrimSpace(string(out)), nil
}

func TerminateRunningAppProcess(exeName string) {
	// Handled cleanly via authenticated local loopback IPC (/api/ipc/quit) to remain 100% EDR-friendly.
	_ = exeName
}

func NotifyShellAssociationsChanged() {
	const SHCNE_ASSOCCHANGED = 0x08000000
	const SHCNF_IDLIST = 0x0000
	_, _, _ = procSHChangeNotify.Call(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, 0, 0)
}

func ShowMessageBox(title, message string, flags uintptr) int {
	tPtr, _ := syscall.UTF16PtrFromString(title)
	mPtr, _ := syscall.UTF16PtrFromString(message)
	ret, _, _ := procMessageBoxW.Call(0, uintptr(unsafe.Pointer(mPtr)), uintptr(unsafe.Pointer(tPtr)), flags)
	return int(ret)
}

func setRegString(root registry.Key, subKey, valueName, valueData string) error {
	k, _, err := registry.CreateKey(root, subKey, registry.SET_VALUE|registry.QUERY_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	return k.SetStringValue(valueName, valueData)
}

func setRegDWORD(root registry.Key, subKey, valueName string, valueData uint32) error {
	k, _, err := registry.CreateKey(root, subKey, registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	return k.SetDWordValue(valueName, valueData)
}

// RegisterDefaultPdfHandler registers EmDoc in HKCU\Software\Classes, OpenWithProgids, Capabilities & RegisteredApplications.
func RegisterDefaultPdfHandler(exePath string, iconPath string) error {
	if exePath == "" {
		exe, err := os.Executable()
		if err != nil {
			return err
		}
		exePath = exe
	}
	exePath, _ = filepath.Abs(exePath)
	if iconPath == "" || !fileExists(iconPath) {
		iconPath = exePath
	}

	iconRef := fmt.Sprintf(`"%s",0`, iconPath)
	openCmd := fmt.Sprintf(`"%s" "%%1"`, exePath)
	printCmd := fmt.Sprintf(`"%s" --print "%%1"`, exePath)

	// 1. ProgID: HKCU\Software\Classes\EmDoc.PDF.2
	progBase := `Software\Classes\` + ProgID
	_ = setRegString(registry.CURRENT_USER, progBase, "", "EmDoc PDF Document")
	_ = setRegString(registry.CURRENT_USER, progBase, "FriendlyTypeName", "EmDoc PDF Document")
	_ = setRegString(registry.CURRENT_USER, progBase+`\DefaultIcon`, "", iconRef)
	_ = setRegString(registry.CURRENT_USER, progBase+`\Application`, "ApplicationName", AppRegisteredName)
	_ = setRegString(registry.CURRENT_USER, progBase+`\Application`, "ApplicationCompany", "EmDoc Enterprise")
	_ = setRegString(registry.CURRENT_USER, progBase+`\Application`, "ApplicationDescription", "Fast 100% Offline PDF Reader, Editor & Productivity Workstation")
	_ = setRegString(registry.CURRENT_USER, progBase+`\Application`, "ApplicationIcon", iconRef)
	_ = setRegString(registry.CURRENT_USER, progBase+`\shell\open`, "FriendlyAppName", AppRegisteredName)
	_ = setRegString(registry.CURRENT_USER, progBase+`\shell\open\command`, "", openCmd)
	_ = setRegString(registry.CURRENT_USER, progBase+`\shell\print\command`, "", printCmd)

	// 2. .pdf OpenWithProgids & fallback default
	_ = setRegString(registry.CURRENT_USER, `Software\Classes\.pdf`, "Content Type", "application/pdf")
	_ = setRegString(registry.CURRENT_USER, `Software\Classes\.pdf`, "PerceivedType", "document")
	if k, _, err := registry.CreateKey(registry.CURRENT_USER, `Software\Classes\.pdf`, registry.QUERY_VALUE|registry.SET_VALUE); err == nil {
		cur, _, errRead := k.GetStringValue("")
		if errRead != nil || strings.TrimSpace(cur) == "" {
			_ = k.SetStringValue("", ProgID)
		}
		k.Close()
	}
	_ = setRegString(registry.CURRENT_USER, `Software\Classes\.pdf\OpenWithProgids`, ProgID, "")

	// 3. Applications\EmDoc.exe + App Paths\EmDoc.exe + .xfdf / .fdf ISO Form Associations
	appBase := `Software\Classes\Applications\` + filepath.Base(exePath)
	_ = setRegString(registry.CURRENT_USER, appBase, "FriendlyAppName", AppRegisteredName)
	_ = setRegString(registry.CURRENT_USER, appBase+`\DefaultIcon`, "", iconRef)
	for _, ext := range []string{".pdf", ".xfdf", ".fdf"} {
		_ = setRegString(registry.CURRENT_USER, appBase+`\SupportedTypes`, ext, "")
		_ = setRegString(registry.CURRENT_USER, `Software\Classes\`+ext+`\OpenWithProgids`, ProgID, "")
	}
	_ = setRegString(registry.CURRENT_USER, appBase+`\shell\open\command`, "", openCmd)
	_ = setRegString(registry.CURRENT_USER, appBase+`\shell\print\command`, "", printCmd)

	appPathsKey := `Software\Microsoft\Windows\CurrentVersion\App Paths\` + filepath.Base(exePath)
	_ = setRegString(registry.CURRENT_USER, appPathsKey, "", exePath)
	_ = setRegString(registry.CURRENT_USER, appPathsKey, "Path", filepath.Dir(exePath))

	// 4. Default Programs Capabilities & RegisteredApplications (Windows 10 & 11 Default Apps UI)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel, "ApplicationName", AppRegisteredName)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel, "ApplicationDescription", "Fast 100% Offline PDF Reader, Editor, OCR & Security Workstation")
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel, "ApplicationIcon", iconRef)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel+`\FileAssociations`, ".pdf", ProgID)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel+`\FileAssociations`, ".xfdf", ProgID)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel+`\FileAssociations`, ".fdf", ProgID)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel+`\MIMEAssociations`, "application/pdf", ProgID)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel+`\MIMEAssociations`, "application/vnd.adobe.xfdf", ProgID)
	_ = setRegString(registry.CURRENT_USER, CapabilitiesKeyRel+`\URLAssociations`, "emdoc", ProtocolProgID)
	_ = setRegString(registry.CURRENT_USER, `Software\RegisteredApplications`, AppRegisteredName, CapabilitiesKeyRel)

	// 5. Custom URI scheme: emdoc://
	for _, protoKey := range []string{`Software\Classes\emdoc`, `Software\Classes\` + ProtocolProgID} {
		_ = setRegString(registry.CURRENT_USER, protoKey, "", "URL:EmDoc Protocol")
		_ = setRegString(registry.CURRENT_USER, protoKey, "URL Protocol", "")
		_ = setRegString(registry.CURRENT_USER, protoKey+`\DefaultIcon`, "", iconRef)
		_ = setRegString(registry.CURRENT_USER, protoKey+`\shell\open\command`, "", openCmd)
	}

	NotifyShellAssociationsChanged()
	return nil
}

// RegisterExplorerContextMenus adds "Open in EmDoc", "Compress PDF with EmDoc", "Export PDF to Markdown" & "Convert Image to PDF" to Windows File Explorer right-click menu.
func RegisterExplorerContextMenus(exePath string, iconPath string) error {
	if exePath == "" {
		exe, err := os.Executable()
		if err != nil {
			return err
		}
		exePath = exe
	}
	exePath, _ = filepath.Abs(exePath)
	if iconPath == "" || !fileExists(iconPath) {
		iconPath = exePath
	}
	iconRef := fmt.Sprintf(`"%s",0`, iconPath)

	pdfRoots := []string{
		`Software\Classes\SystemFileAssociations\.pdf\shell`,
		`Software\Classes\.pdf\shell`,
	}

	for _, root := range pdfRoots {
		// 1. Open in EmDoc
		openKey := root + `\EmDocOpen`
		_ = setRegString(registry.CURRENT_USER, openKey, "", "Open in EmDoc")
		_ = setRegString(registry.CURRENT_USER, openKey, "Icon", iconRef)
		_ = setRegString(registry.CURRENT_USER, openKey+`\command`, "", fmt.Sprintf(`"%s" "%%1"`, exePath))

		// 2. Compress PDF with EmDoc
		compKey := root + `\EmDocCompress`
		_ = setRegString(registry.CURRENT_USER, compKey, "", "Compress PDF with EmDoc")
		_ = setRegString(registry.CURRENT_USER, compKey, "Icon", iconRef)
		_ = setRegString(registry.CURRENT_USER, compKey+`\command`, "", fmt.Sprintf(`"%s" --quick-compress "%%1"`, exePath))

		// 3. Export PDF to Markdown (.md)
		mdKey := root + `\EmDocMarkdown`
		_ = setRegString(registry.CURRENT_USER, mdKey, "", "Convert PDF to Markdown (EmDoc)")
		_ = setRegString(registry.CURRENT_USER, mdKey, "Icon", iconRef)
		_ = setRegString(registry.CURRENT_USER, mdKey+`\command`, "", fmt.Sprintf(`"%s" --quick-markdown "%%1"`, exePath))
	}

	// 4. Right-click any image (.png, .jpg, .jpeg, .tiff) -> Convert Image to PDF with EmDoc
	for _, ext := range []string{".png", ".jpg", ".jpeg", ".tiff"} {
		imgKey := fmt.Sprintf(`Software\Classes\SystemFileAssociations\%s\shell\EmDocImageToPDF`, ext)
		_ = setRegString(registry.CURRENT_USER, imgKey, "", "Convert Image to PDF with EmDoc")
		_ = setRegString(registry.CURRENT_USER, imgKey, "Icon", iconRef)
		_ = setRegString(registry.CURRENT_USER, imgKey+`\command`, "", fmt.Sprintf(`"%s" --image-to-pdf "%%1"`, exePath))
	}

	NotifyShellAssociationsChanged()
	return nil
}

// PromptSetDefaultPdfApp registers EmDoc for Default Programs and opens Windows 11's direct per-app Default Apps page (falling back to Default Apps on Win 10).
func PromptSetDefaultPdfApp(exePath, iconPath string) error {
	if err := RegisterDefaultPdfHandler(exePath, iconPath); err != nil {
		return err
	}
	verb, _ := syscall.UTF16PtrFromString("open")
	deepUri, _ := syscall.UTF16PtrFromString("ms-settings:defaultapps?registeredAppUser=EmDoc%20PDF%20Workstation")
	if err := windows.ShellExecute(0, verb, deepUri, nil, nil, windows.SW_SHOWNORMAL); err != nil {
		fallbackUri, _ := syscall.UTF16PtrFromString("ms-settings:defaultapps")
		return windows.ShellExecute(0, verb, fallbackUri, nil, nil, windows.SW_SHOWNORMAL)
	}
	return nil
}

// RegisterBrowserNativeMessagingHost registers com.emdoc.workstation for both Google Chrome and Microsoft Edge under HKCU.
func RegisterBrowserNativeMessagingHost(exePath, extensionID string) (string, error) {
	if exePath == "" {
		exe, err := os.Executable()
		if err != nil {
			return "", err
		}
		exePath = exe
	}
	exePath, _ = filepath.Abs(exePath)
	hostDir := filepath.Dir(exePath)
	manifestPath := filepath.Join(hostDir, "com.emdoc.workstation.json")

	origins := `"chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/"`
	if strings.TrimSpace(extensionID) != "" {
		cleanID := strings.Trim(strings.TrimSpace(extensionID), "/")
		cleanID = strings.TrimPrefix(cleanID, "chrome-extension://")
		origins = fmt.Sprintf(`"chrome-extension://%s/"`, cleanID)
	}
	escapedExe := strings.ReplaceAll(exePath, `\`, `\\`)
	manifestJSON := fmt.Sprintf("{\n  \"name\": \"com.emdoc.workstation\",\n  \"description\": \"EmDoc Enterprise Native Messaging Bridge\",\n  \"path\": \"%s\",\n  \"type\": \"stdio\",\n  \"allowed_origins\": [%s]\n}\n", escapedExe, origins)
	if err := os.WriteFile(manifestPath, []byte(manifestJSON), 0644); err != nil {
		return "", err
	}

	_ = setRegString(registry.CURRENT_USER, `Software\Google\Chrome\NativeMessagingHosts\com.emdoc.workstation`, "", manifestPath)
	_ = setRegString(registry.CURRENT_USER, `Software\Microsoft\Edge\NativeMessagingHosts\com.emdoc.workstation`, "", manifestPath)
	return manifestPath, nil
}

func CheckStatus() IntegrationStatus {
	exe, _ := os.Executable()
	extDir := ""
	if exe != "" {
		extDir = filepath.Join(filepath.Dir(exe), "browser-extension")
	}
	st := IntegrationStatus{ExecutablePath: exe, BrowserExtensionDir: extDir}

	if k, err := registry.OpenKey(registry.CURRENT_USER, `Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.pdf\UserChoice`, registry.QUERY_VALUE); err == nil {
		if prog, _, errVal := k.GetStringValue("ProgId"); errVal == nil {
			st.CurrentDefaultProgID = prog
			if strings.EqualFold(prog, ProgID) || strings.Contains(strings.ToLower(prog), "emdoc") {
				st.IsDefaultPDFApp = true
			}
		}
		k.Close()
	}

	if k, err := registry.OpenKey(registry.CURRENT_USER, `Software\Classes\SystemFileAssociations\.pdf\shell\EmDocOpen\command`, registry.QUERY_VALUE); err == nil {
		st.IsContextMenuEnabled = true
		k.Close()
	}

	if k, err := registry.OpenKey(registry.CURRENT_USER, `Software\Classes\emdoc\shell\open\command`, registry.QUERY_VALUE); err == nil {
		st.IsProtocolRegistered = true
		k.Close()
	}

	if k, err := registry.OpenKey(registry.CURRENT_USER, `Software\Google\Chrome\NativeMessagingHosts\com.emdoc.workstation`, registry.QUERY_VALUE); err == nil {
		st.IsBrowserHostReady = true
		k.Close()
	}

	return st
}

// RegisterUninstaller registers EmDoc in Windows Settings > Apps > Installed Apps (Add or Remove Programs).
func RegisterUninstaller(installDir, exePath, uninstallerPath, iconPath string, estimatedSizeKB uint32) error {
	if iconPath == "" {
		iconPath = exePath
	}
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "DisplayName", "EmDoc Enterprise PDF Workstation 2.0")
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "DisplayVersion", "2.0.0")
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "Publisher", "EmDoc Enterprise")
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "DisplayIcon", fmt.Sprintf(`"%s",0`, iconPath))
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "InstallLocation", installDir)
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "UninstallString", fmt.Sprintf(`"%s"`, uninstallerPath))
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "QuietUninstallString", fmt.Sprintf(`"%s" --silent`, uninstallerPath))
	_ = setRegString(registry.CURRENT_USER, UninstallKeyRel, "URLInfoAbout", "https://github.com/Shubham-sharma8/EmDoc")
	_ = setRegDWORD(registry.CURRENT_USER, UninstallKeyRel, "NoModify", 1)
	_ = setRegDWORD(registry.CURRENT_USER, UninstallKeyRel, "NoRepair", 1)
	if estimatedSizeKB > 0 {
		_ = setRegDWORD(registry.CURRENT_USER, UninstallKeyRel, "EstimatedSize", estimatedSizeKB)
	}
	return nil
}

// CreateShortcut creates a Windows .lnk shortcut file (Desktop or Start Menu) using WScript.Shell COM via PowerShell with hidden window.
func CreateShortcut(lnkPath, targetPath, arguments, description, iconPath string) error {
	if err := os.MkdirAll(filepath.Dir(lnkPath), 0755); err != nil {
		return err
	}
	esc := func(s string) string { return strings.ReplaceAll(s, `'`, `''`) }
	psScript := fmt.Sprintf(
		`$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%s'); $s.TargetPath = '%s'; $s.WorkingDirectory = '%s'; $s.Description = '%s';`,
		esc(lnkPath), esc(targetPath), esc(filepath.Dir(targetPath)), esc(description),
	)
	if arguments != "" {
		psScript += fmt.Sprintf(` $s.Arguments = '%s';`, esc(arguments))
	}
	if iconPath != "" {
		psScript += fmt.Sprintf(` $s.IconLocation = '%s,0';`, esc(iconPath))
	}
	psScript += ` $s.Save()`

	cmd := exec.Command("powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", psScript)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	return cmd.Run()
}

// UnregisterAll removes all per-user Registry entries, context menus, capabilities, and uninstall records created by EmDoc.
func UnregisterAll() {
	keysToDelete := []string{
		`Software\Classes\` + ProgID + `\shell\open\command`,
		`Software\Classes\` + ProgID + `\shell\open`,
		`Software\Classes\` + ProgID + `\shell\print\command`,
		`Software\Classes\` + ProgID + `\shell\print`,
		`Software\Classes\` + ProgID + `\shell`,
		`Software\Classes\` + ProgID + `\DefaultIcon`,
		`Software\Classes\` + ProgID + `\Application`,
		`Software\Classes\` + ProgID,
		`Software\Classes\` + ProtocolProgID + `\shell\open\command`,
		`Software\Classes\` + ProtocolProgID + `\shell\open`,
		`Software\Classes\` + ProtocolProgID + `\shell`,
		`Software\Classes\` + ProtocolProgID + `\DefaultIcon`,
		`Software\Classes\` + ProtocolProgID,
		`Software\Classes\emdoc\shell\open\command`,
		`Software\Classes\emdoc\shell\open`,
		`Software\Classes\emdoc\shell`,
		`Software\Classes\emdoc\DefaultIcon`,
		`Software\Classes\emdoc`,
		`Software\Classes\Applications\EmDoc.exe\shell\open\command`,
		`Software\Classes\Applications\EmDoc.exe\shell\open`,
		`Software\Classes\Applications\EmDoc.exe\shell`,
		`Software\Classes\Applications\EmDoc.exe\SupportedTypes`,
		`Software\Classes\Applications\EmDoc.exe\DefaultIcon`,
		`Software\Classes\Applications\EmDoc.exe`,
		`Software\Classes\SystemFileAssociations\.pdf\shell\EmDocOpen\command`,
		`Software\Classes\SystemFileAssociations\.pdf\shell\EmDocOpen`,
		`Software\Classes\SystemFileAssociations\.pdf\shell\EmDocCompress\command`,
		`Software\Classes\SystemFileAssociations\.pdf\shell\EmDocCompress`,
		`Software\Classes\SystemFileAssociations\.pdf\shell\EmDocMarkdown\command`,
		`Software\Classes\SystemFileAssociations\.pdf\shell\EmDocMarkdown`,
		`Software\Classes\.pdf\shell\EmDocOpen\command`,
		`Software\Classes\.pdf\shell\EmDocOpen`,
		`Software\Classes\.pdf\shell\EmDocCompress\command`,
		`Software\Classes\.pdf\shell\EmDocCompress`,
		`Software\Classes\.pdf\shell\EmDocMarkdown\command`,
		`Software\Classes\.pdf\shell\EmDocMarkdown`,
		CapabilitiesKeyRel + `\FileAssociations`,
		CapabilitiesKeyRel + `\MIMEAssociations`,
		CapabilitiesKeyRel + `\URLAssociations`,
		CapabilitiesKeyRel,
		`Software\EmDoc`,
		UninstallKeyRel,
	}
	for _, ext := range []string{".png", ".jpg", ".jpeg", ".tiff"} {
		keysToDelete = append([]string{
			fmt.Sprintf(`Software\Classes\SystemFileAssociations\%s\shell\EmDocImageToPDF\command`, ext),
			fmt.Sprintf(`Software\Classes\SystemFileAssociations\%s\shell\EmDocImageToPDF`, ext),
		}, keysToDelete...)
	}

	for _, k := range keysToDelete {
		_ = registry.DeleteKey(registry.CURRENT_USER, k)
	}

	if k, err := registry.OpenKey(registry.CURRENT_USER, `Software\Classes\.pdf\OpenWithProgids`, registry.SET_VALUE); err == nil {
		_ = k.DeleteValue(ProgID)
		k.Close()
	}
	if k, err := registry.OpenKey(registry.CURRENT_USER, `Software\RegisteredApplications`, registry.SET_VALUE); err == nil {
		_ = k.DeleteValue(AppRegisteredName)
		k.Close()
	}

	NotifyShellAssociationsChanged()
}

// Native Win32 OPENFILENAMEW Dialogs (comdlg32.dll)
type openFileNameW struct {
	lStructSize       uint32
	hwndOwner         uintptr
	hInstance         uintptr
	lpstrFilter       *uint16
	lpstrCustomFilter *uint16
	nMaxCustFilter    uint32
	nFilterIndex      uint32
	lpstrFile         *uint16
	nMaxFile          uint32
	lpstrFileTitle    *uint16
	nMaxFileTitle     uint32
	lpstrInitialDir   *uint16
	lpstrTitle        *uint16
	flags             uint32
	nFileOffset       uint16
	nFileExtension    uint16
	lpstrDefExt       *uint16
	lCustData         uintptr
	lpfnHook          uintptr
	lpTemplateName    *uint16
	pvReserved        uintptr
	dwReserved        uint32
	flagsEx           uint32
}

func buildFilterUTF16(pairs []string) []uint16 {
	var out []uint16
	for _, s := range pairs {
		u, _ := syscall.UTF16FromString(s)
		out = append(out, u...)
	}
	out = append(out, 0)
	return out
}

func OpenFileDialog(title string, filterPairs []string, multiSelect bool) ([]string, error) {
	if len(filterPairs) == 0 {
		filterPairs = []string{"PDF Documents (*.pdf)", "*.pdf", "All Files (*.*)", "*.*"}
	}
	filterBuf := buildFilterUTF16(filterPairs)
	fileBuf := make([]uint16, 32768)
	titlePtr, _ := syscall.UTF16PtrFromString(title)

	const (
		OFN_EXPLORER        = 0x00080000
		OFN_FILEMUSTEXIST   = 0x00001000
		OFN_PATHMUSTEXIST   = 0x00000800
		OFN_ALLOWMULTISELECT = 0x00000200
		OFN_NOCHANGEDIR     = 0x00000008
	)

	flags := uint32(OFN_EXPLORER | OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR)
	if multiSelect {
		flags |= OFN_ALLOWMULTISELECT
	}

	ofn := openFileNameW{
		lStructSize: uint32(unsafe.Sizeof(openFileNameW{})),
		lpstrFilter: &filterBuf[0],
		lpstrFile:   &fileBuf[0],
		nMaxFile:    uint32(len(fileBuf)),
		lpstrTitle:  titlePtr,
		flags:       flags,
	}

	ret, _, _ := procGetOpenFileName.Call(uintptr(unsafe.Pointer(&ofn)))
	if ret == 0 {
		return nil, nil
	}

	if !multiSelect {
		return []string{syscall.UTF16ToString(fileBuf)}, nil
	}

	// Parse null-separated multi-select buffer: dir\0file1\0file2\0\0
	var parts []string
	start := 0
	for i := 0; i < len(fileBuf); i++ {
		if fileBuf[i] == 0 {
			if i == start {
				break
			}
			parts = append(parts, syscall.UTF16ToString(fileBuf[start:i]))
			start = i + 1
		}
	}
	if len(parts) == 0 {
		return nil, nil
	}
	if len(parts) == 1 {
		return parts, nil
	}
	dir := parts[0]
	var fullPaths []string
	for _, name := range parts[1:] {
		fullPaths = append(fullPaths, filepath.Join(dir, name))
	}
	return fullPaths, nil
}

func SaveFileDialog(title, defaultFileName, defaultExt string, filterPairs []string) (string, error) {
	if len(filterPairs) == 0 {
		filterPairs = []string{"PDF Document (*.pdf)", "*.pdf", "All Files (*.*)", "*.*"}
	}
	filterBuf := buildFilterUTF16(filterPairs)
	fileBuf := make([]uint16, 4096)
	defNameUTF16, _ := syscall.UTF16FromString(defaultFileName)
	copy(fileBuf, defNameUTF16)

	titlePtr, _ := syscall.UTF16PtrFromString(title)
	defExtPtr, _ := syscall.UTF16PtrFromString(strings.TrimPrefix(defaultExt, "."))

	const (
		OFN_EXPLORER      = 0x00080000
		OFN_OVERWRITEPROMPT = 0x00000002
		OFN_PATHMUSTEXIST = 0x00000800
		OFN_NOCHANGEDIR   = 0x00000008
	)

	ofn := openFileNameW{
		lStructSize: uint32(unsafe.Sizeof(openFileNameW{})),
		lpstrFilter: &filterBuf[0],
		lpstrFile:   &fileBuf[0],
		nMaxFile:    uint32(len(fileBuf)),
		lpstrTitle:  titlePtr,
		lpstrDefExt: defExtPtr,
		flags:       OFN_EXPLORER | OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR,
	}

	ret, _, _ := procGetSaveFileName.Call(uintptr(unsafe.Pointer(&ofn)))
	if ret == 0 {
		return "", nil
	}
	return syscall.UTF16ToString(fileBuf), nil
}

func RevealInExplorer(filePath string) error {
	abs, err := filepath.Abs(filePath)
	if err != nil {
		abs = filePath
	}
	cmd := exec.Command("explorer.exe", "/select,"+abs)
	return cmd.Start()
}

func OpenExternalURL(url string) error {
	verb, _ := syscall.UTF16PtrFromString("open")
	target, _ := syscall.UTF16PtrFromString(url)
	return windows.ShellExecute(0, verb, target, nil, nil, windows.SW_SHOWNORMAL)
}

func LaunchDetached(exePath string, args ...string) error {
	cmd := exec.Command(exePath, args...)
	return cmd.Start()
}

func fileExists(p string) bool {
	st, err := os.Stat(p)
	return err == nil && !st.IsDir()
}
