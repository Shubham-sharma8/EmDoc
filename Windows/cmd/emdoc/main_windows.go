//go:build windows

package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"cogify.me/emdoc-windows/internal/pdfengine"
	"cogify.me/emdoc-windows/internal/ui"
	"cogify.me/emdoc-windows/internal/winintegration"
	"github.com/jchv/go-webview2"
)

func main() {
	args := os.Args[1:]

	// 1. Handle Explorer Right-Click Quick CLI Operations
	if len(args) >= 1 {
		switch args[0] {
		case "--register-default":
			exe, _ := os.Executable()
			ico := filepath.Join(filepath.Dir(exe), "EmDoc.ico")
			_ = winintegration.RegisterDefaultPdfHandler(exe, ico)
			_ = winintegration.RegisterExplorerContextMenus(exe, ico)
			return

		case "--unregister":
			winintegration.UnregisterAll()
			return

		case "--quick-compress":
			if len(args) >= 2 {
				inPath := args[1]
				ext := filepath.Ext(inPath)
				outPath := strings.TrimSuffix(inPath, ext) + "_Compressed.pdf"
				if err := pdfengine.OptimizeCompress(inPath, outPath); err != nil {
					winintegration.ShowMessageBox("EmDoc Quick Compress", "Compression failed: "+err.Error(), 0x10)
					return
				}
				_ = winintegration.RevealInExplorer(outPath)
			}
			return

		case "--image-to-pdf":
			if len(args) >= 2 {
				imgPath := args[1]
				ext := filepath.Ext(imgPath)
				outPath := strings.TrimSuffix(imgPath, ext) + ".pdf"
				if err := pdfengine.ImagesToPDF([]string{imgPath}, outPath); err != nil {
					winintegration.ShowMessageBox("EmDoc Image to PDF", "Conversion failed: "+err.Error(), 0x10)
					return
				}
				// Continue and open the newly created PDF directly in EmDoc!
				args = []string{outPath}
			}

		case "--quick-markdown":
			if len(args) >= 2 {
				args = []string{args[1]}
			}
		}
	}

	var initialFiles []string
	for _, a := range args {
		if !strings.HasPrefix(a, "-") {
			initialFiles = append(initialFiles, a)
		}
	}

	// 2. Single-Instance Check: forward files to existing EmDoc window as new tabs!
	if ui.TryForwardToRunningInstance(initialFiles) {
		return
	}

	// 3. Ensure file associations & Open-With handler are registered for this user
	if exe, err := os.Executable(); err == nil {
		ico := filepath.Join(filepath.Dir(exe), "EmDoc.ico")
		_ = winintegration.RegisterDefaultPdfHandler(exe, ico)
	}

	// 4. Start Local Air-Gapped Loopback Workstation Engine
	srv, err := ui.NewServer(initialFiles)
	if err != nil {
		winintegration.ShowMessageBox("EmDoc 2.0 Error", fmt.Sprintf("Failed to start local PDF engine: %v", err), 0x10)
		return
	}
	defer srv.Cleanup()
	srv.StartBackground()

	dataPath := filepath.Join(ui.AppDataDir(), "WebView2Profile")
	_ = os.MkdirAll(dataPath, 0755)

	// 5. Launch Native Win32 WebView2 Desktop Window
	w := webview2.NewWithOptions(webview2.WebViewOptions{
		Debug:     false,
		AutoFocus: true,
		DataPath:  dataPath,
		WindowOptions: webview2.WindowOptions{
			Title:  "EmDoc 2.0 — Enterprise Offline PDF Workstation",
			Width:  1340,
			Height: 860,
			IconId: 1,
			Center: true,
		},
	})

	if w != nil {
		hwnd := uintptr(w.Window())
		srv.OnActivateWindow = func() {
			w.Dispatch(func() {
				winintegration.BringWindowToFront(hwnd)
			})
		}
		srv.OnQuitRequested = func() {
			w.Terminate()
		}
		defer w.Destroy()
		w.SetSize(1340, 860, webview2.HintNone)
		w.Navigate(srv.URL())
		w.Run()
		return
	}

	// 6. Fallback for older Windows Server RDS without WebView2 Runtime: Edge App Mode
	edgePaths := []string{
		filepath.Join(os.Getenv("ProgramFiles(x86)"), `Microsoft\Edge\Application\msedge.exe`),
		filepath.Join(os.Getenv("ProgramFiles"), `Microsoft\Edge\Application\msedge.exe`),
	}
	for _, ep := range edgePaths {
		if st, err := os.Stat(ep); err == nil && !st.IsDir() {
			cmd := exec.Command(ep, "--app="+srv.URL(), "--window-size=1340,860")
			_ = cmd.Run()
			return
		}
	}

	_ = winintegration.OpenExternalURL(srv.URL())
	select {}
}
