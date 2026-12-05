//go:build windows

package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"

	"cogify.me/emdoc-windows/internal/winintegration"
)

func main() {
	silent := false
	for _, arg := range os.Args[1:] {
		if strings.EqualFold(arg, "--silent") || strings.EqualFold(arg, "/S") {
			silent = true
		}
	}

	if !silent {
		// MB_YESNO (0x04) | MB_ICONQUESTION (0x20) -> IDYES == 6
		resp := winintegration.ShowMessageBox(
			"Uninstall EmDoc 2.0",
			"Are you sure you want to uninstall EmDoc PDF Workstation 2.0 and remove its Windows Explorer shortcuts and file associations?",
			0x04|0x20,
		)
		if resp != 6 {
			return
		}
	}

	// 1. Remove Registry entries, Default Programs Capabilities & Explorer Context Menus
	winintegration.UnregisterAll()

	// 2. Remove Desktop & Start Menu Shortcuts
	userProfile := os.Getenv("USERPROFILE")
	appData := os.Getenv("APPDATA")
	if userProfile != "" {
		_ = os.Remove(filepath.Join(userProfile, "Desktop", "EmDoc.lnk"))
	}
	if appData != "" {
		_ = os.RemoveAll(filepath.Join(appData, `Microsoft\Windows\Start Menu\Programs\EmDoc`))
	}

	// 3. Schedule clean removal of install folder once uninstaller exits
	exe, err := os.Executable()
	if err == nil {
		installDir := filepath.Dir(exe)
		if strings.Contains(strings.ToLower(installDir), "emdoc") {
			cleanupCmd := fmt.Sprintf(`ping 127.0.0.1 -n 3 > nul & rmdir /s /q "%s"`, installDir)
			cmd := exec.Command("cmd.exe", "/C", cleanupCmd)
			cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
			_ = cmd.Start()
		}
	}

	if !silent {
		winintegration.ShowMessageBox(
			"EmDoc 2.0 Uninstalled",
			"EmDoc PDF Workstation 2.0 has been cleanly uninstalled from your Windows PC.",
			0x40,
		)
	}
}
