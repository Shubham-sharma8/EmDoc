//go:build windows

package main

import (
	"archive/zip"
	"bytes"
	"compress/gzip"
	"embed"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"cogify.me/emdoc-windows/internal/ui"
	"cogify.me/emdoc-windows/internal/winintegration"
	"github.com/jchv/go-webview2"
)

//go:embed payload/*
var installerPayload embed.FS

type InstallOptions struct {
	InstallDir          string `json:"installDir"`
	DesktopShortcut     bool   `json:"desktopShortcut"`
	StartMenuShortcut   bool   `json:"startMenuShortcut"`
	ExplorerContextMenu bool   `json:"explorerContextMenu"`
	SetDefaultPdfApp    bool   `json:"setDefaultPdfApp"`
	LaunchAfterInstall  bool   `json:"launchAfterInstall"`
}

func defaultInstallDir() string {
	localAppData := os.Getenv("LOCALAPPDATA")
	if localAppData == "" {
		userProfile := os.Getenv("USERPROFILE")
		if userProfile != "" {
			localAppData = filepath.Join(userProfile, `AppData\Local`)
		} else {
			localAppData = `C:\EmDoc`
		}
	}
	return filepath.Join(localAppData, `Programs\EmDoc`)
}

func extractGzipAsset(embedPath, destPath string) (int64, error) {
	raw, err := installerPayload.ReadFile(embedPath)
	if err != nil {
		return 0, err
	}
	gr, err := gzip.NewReader(bytes.NewReader(raw))
	if err != nil {
		return 0, err
	}
	defer gr.Close()

	if err := os.MkdirAll(filepath.Dir(destPath), 0755); err != nil {
		return 0, err
	}
	out, err := os.OpenFile(destPath, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0755)
	if err != nil {
		return 0, err
	}
	defer out.Close()
	return io.Copy(out, gr)
}

func extractZipBytes(raw []byte, destDir string) error {
	zr, err := zip.NewReader(bytes.NewReader(raw), int64(len(raw)))
	if err != nil {
		return err
	}
	for _, f := range zr.File {
		target := filepath.Join(destDir, filepath.Clean(f.Name))
		if f.FileInfo().IsDir() {
			_ = os.MkdirAll(target, 0755)
			continue
		}
		_ = os.MkdirAll(filepath.Dir(target), 0755)
		rc, errO := f.Open()
		if errO != nil {
			continue
		}
		data, _ := io.ReadAll(rc)
		rc.Close()
		_ = os.WriteFile(target, data, 0644)
	}
	return nil
}

func performInstallation(opts InstallOptions) error {
	if strings.TrimSpace(opts.InstallDir) == "" {
		opts.InstallDir = defaultInstallDir()
	}

	// Gracefully ask any running EmDoc instance to close via local loopback IPC before updating files
	if ui.TryQuitRunningInstance() {
		time.Sleep(280 * time.Millisecond)
	}

	if err := os.MkdirAll(opts.InstallDir, 0755); err != nil {
		return fmt.Errorf("cannot create directory %s: %w", opts.InstallDir, err)
	}

	exeDest := filepath.Join(opts.InstallDir, "EmDoc.exe")
	uninstDest := filepath.Join(opts.InstallDir, "Uninstall-EmDoc.exe")
	icoDest := filepath.Join(opts.InstallDir, "EmDoc.ico")

	appBytes, err := extractGzipAsset("payload/EmDoc.exe.gz", exeDest)
	if err != nil {
		return fmt.Errorf("extracting EmDoc.exe failed: %w", err)
	}
	uninstBytes, err := extractGzipAsset("payload/Uninstall-EmDoc.exe.gz", uninstDest)
	if err != nil {
		return fmt.Errorf("extracting Uninstall-EmDoc.exe failed: %w", err)
	}
	if icoRaw, errIco := installerPayload.ReadFile("payload/EmDoc.ico"); errIco == nil {
		_ = os.WriteFile(icoDest, icoRaw, 0644)
	}

	// Extract bundled Chrome & Microsoft Edge Manifest V3 Browser Extension
	if extZipRaw, errZip := installerPayload.ReadFile("payload/browser-extension.zip"); errZip == nil {
		extDestDir := filepath.Join(opts.InstallDir, "browser-extension")
		_ = extractZipBytes(extZipRaw, extDestDir)
	}
	_, _ = winintegration.RegisterBrowserNativeMessagingHost(exeDest, "")

	// Register Capabilities, ProgID & OpenWithProgids
	_ = winintegration.RegisterDefaultPdfHandler(exeDest, icoDest)

	// Register Explorer Right-Click Menus if selected
	if opts.ExplorerContextMenu {
		_ = winintegration.RegisterExplorerContextMenus(exeDest, icoDest)
	}

	// Create Desktop & Start Menu Shortcuts
	userProfile := os.Getenv("USERPROFILE")
	appData := os.Getenv("APPDATA")
	if opts.DesktopShortcut && userProfile != "" {
		deskLnk := filepath.Join(userProfile, "Desktop", "EmDoc.lnk")
		_ = winintegration.CreateShortcut(deskLnk, exeDest, "", "EmDoc 2.0 — Offline PDF Reader & Editor", icoDest)
	}
	if opts.StartMenuShortcut && appData != "" {
		smFolder := filepath.Join(appData, `Microsoft\Windows\Start Menu\Programs\EmDoc`)
		_ = winintegration.CreateShortcut(filepath.Join(smFolder, "EmDoc.lnk"), exeDest, "", "EmDoc 2.0 — Offline PDF Workstation", icoDest)
		_ = winintegration.CreateShortcut(filepath.Join(smFolder, "Uninstall EmDoc.lnk"), uninstDest, "", "Uninstall EmDoc 2.0", icoDest)
	}

	// Register in Windows Settings > Apps > Installed Apps
	estKB := uint32((appBytes + uninstBytes) / 1024)
	_ = winintegration.RegisterUninstaller(opts.InstallDir, exeDest, uninstDest, icoDest, estKB)
	winintegration.NotifyShellAssociationsChanged()

	if opts.SetDefaultPdfApp {
		_ = winintegration.PromptSetDefaultPdfApp(exeDest, icoDest)
	}
	if opts.LaunchAfterInstall {
		_ = winintegration.LaunchDetached(exeDest)
	}
	return nil
}

func main() {
	defOpts := InstallOptions{
		InstallDir:          defaultInstallDir(),
		DesktopShortcut:     true,
		StartMenuShortcut:   true,
		ExplorerContextMenu: true,
		SetDefaultPdfApp:    true,
		LaunchAfterInstall:  true,
	}

	for _, arg := range os.Args[1:] {
		if strings.EqualFold(arg, "--silent") || strings.EqualFold(arg, "/S") {
			defOpts.SetDefaultPdfApp = false
			defOpts.LaunchAfterInstall = false
			if err := performInstallation(defOpts); err != nil {
				os.Exit(1)
			}
			return
		}
	}

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		runFallbackMessageBoxInstaller(defOpts)
		return
	}
	defer ln.Close()

	var wizardWindow webview2.WebView

	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		escapedDir := strings.ReplaceAll(defOpts.InstallDir, `\`, `\\`)
		_, _ = w.Write([]byte(strings.ReplaceAll(installerWizardHTML, "{{DEFAULT_DIR}}", escapedDir)))
	})
	mux.HandleFunc("/app-icon.png", func(w http.ResponseWriter, r *http.Request) {
		if pngRaw, errPng := installerPayload.ReadFile("payload/app-icon.png"); errPng == nil {
			w.Header().Set("Content-Type", "image/png")
			_, _ = w.Write(pngRaw)
			return
		}
		http.NotFound(w, r)
	})
	mux.HandleFunc("/guide-default-pdf.png", func(w http.ResponseWriter, r *http.Request) {
		if pngRaw, errPng := installerPayload.ReadFile("payload/guide-default-pdf.png"); errPng == nil {
			w.Header().Set("Content-Type", "image/png")
			_, _ = w.Write(pngRaw)
			return
		}
		http.NotFound(w, r)
	})
	mux.HandleFunc("/browse", func(w http.ResponseWriter, r *http.Request) {
		initDir := r.URL.Query().Get("initial")
		chosen, _ := winintegration.BrowseFolderDialog("Select Installation Folder for EmDoc 2.0", initDir)
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{"path": chosen})
	})
	mux.HandleFunc("/install", func(w http.ResponseWriter, r *http.Request) {
		var req InstallOptions
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		if err := performInstallation(req); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			_ = json.NewEncoder(w).Encode(map[string]any{"ok": false, "error": err.Error()})
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{"ok": true})
	})
	mux.HandleFunc("/finish", func(w http.ResponseWriter, r *http.Request) {
		launch := r.URL.Query().Get("launch") == "1"
		dir := strings.TrimSpace(r.URL.Query().Get("dir"))
		if dir == "" {
			dir = defOpts.InstallDir
		}
		if launch {
			exeDest := filepath.Join(dir, "EmDoc.exe")
			_ = winintegration.LaunchDetached(exeDest)
		}
		w.WriteHeader(http.StatusOK)
		if wizardWindow != nil {
			wizardWindow.Terminate()
		}
	})
	mux.HandleFunc("/close", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		if wizardWindow != nil {
			wizardWindow.Terminate()
		}
	})

	go func() {
		_ = http.Serve(ln, mux)
	}()

	wizardWindow = webview2.NewWithOptions(webview2.WebViewOptions{
		Debug:     false,
		AutoFocus: true,
		WindowOptions: webview2.WindowOptions{
			Title:  "EmDoc 2.0 Setup Wizard — Offline PDF Workstation",
			Width:  780,
			Height: 560,
			IconId: 1,
			Center: true,
		},
	})

	if wizardWindow == nil {
		runFallbackMessageBoxInstaller(defOpts)
		return
	}
	defer wizardWindow.Destroy()
	wizardWindow.SetSize(780, 560, webview2.HintFixed)
	wizardWindow.Navigate("http://" + ln.Addr().String() + "/")
	wizardWindow.Run()
}

func runFallbackMessageBoxInstaller(opts InstallOptions) {
	msg := fmt.Sprintf(
		"Welcome to EmDoc PDF Workstation v2.0 Setup!\n\nInstall Location:\n%s\n\n• Creates Desktop & Start Menu Shortcuts\n• Adds 'Open in EmDoc' to Windows Explorer Right-Click Menu\n• Registers EmDoc for Default PDF App\n\nClick OK to install EmDoc 2.0 now.",
		opts.InstallDir,
	)
	if winintegration.ShowMessageBox("EmDoc 2.0 Installer", msg, 0x01|0x40) == 1 {
		if err := performInstallation(opts); err != nil {
			winintegration.ShowMessageBox("EmDoc 2.0 Setup Failed", err.Error(), 0x10)
		}
	}
}
