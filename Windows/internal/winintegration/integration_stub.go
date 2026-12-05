//go:build !windows

package winintegration

import (
	"os"
	"os/exec"
)

type IntegrationStatus struct {
	IsDefaultPDFApp      bool   `json:"isDefaultPdfApp"`
	CurrentDefaultProgID string `json:"currentDefaultProgId"`
	IsContextMenuEnabled bool   `json:"isContextMenuEnabled"`
	IsProtocolRegistered bool   `json:"isProtocolRegistered"`
	IsBrowserHostReady   bool   `json:"isBrowserHostReady"`
	BrowserExtensionDir  string `json:"browserExtensionDir"`
	ExecutablePath       string `json:"executablePath"`
}

func NotifyShellAssociationsChanged() {}

func BringWindowToFront(hwnd uintptr) {}

func BrowseFolderDialog(description, initialDir string) (string, error) { return initialDir, nil }

func TerminateRunningAppProcess(exeName string) {}

func ShowMessageBox(title, message string, flags uintptr) int { return 1 }

func RegisterDefaultPdfHandler(exePath string, iconPath string) error { return nil }

func RegisterExplorerContextMenus(exePath string, iconPath string) error { return nil }

func PromptSetDefaultPdfApp(exePath, iconPath string) error { return nil }

func RegisterBrowserNativeMessagingHost(exePath, extensionID string) (string, error) {
	return "", nil
}

func CheckStatus() IntegrationStatus {
	exe, _ := os.Executable()
	return IntegrationStatus{ExecutablePath: exe}
}

func RegisterUninstaller(installDir, exePath, uninstallerPath, iconPath string, estimatedSizeKB uint32) error {
	return nil
}

func CreateShortcut(lnkPath, targetPath, arguments, description, iconPath string) error {
	return nil
}

func UnregisterAll() {}

func OpenFileDialog(title string, filterPairs []string, multiSelect bool) ([]string, error) {
	return nil, nil
}

func SaveFileDialog(title, defaultFileName, defaultExt string, filterPairs []string) (string, error) {
	return "", nil
}

func RevealInExplorer(filePath string) error { return nil }

func OpenExternalURL(url string) error { return nil }

func LaunchDetached(exePath string, args ...string) error {
	return exec.Command(exePath, args...).Start()
}
