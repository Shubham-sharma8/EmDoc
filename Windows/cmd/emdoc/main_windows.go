//go:build windows

package main

import (
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"cogify.me/emdoc-windows/internal/pdfengine"
	"cogify.me/emdoc-windows/internal/ui"
	"cogify.me/emdoc-windows/internal/winintegration"
	"github.com/jchv/go-webview2"
)

func runNativeMessagingLoop() {
	exe, _ := os.Executable()
	for {
		var msgLen uint32
		if err := binary.Read(os.Stdin, binary.LittleEndian, &msgLen); err != nil {
			return
		}
		if msgLen == 0 || msgLen > 8*1024*1024 {
			return
		}
		buf := make([]byte, msgLen)
		if _, err := io.ReadFull(os.Stdin, buf); err != nil {
			return
		}
		var req map[string]string
		_ = json.Unmarshal(buf, &req)

		q := url.Values{}
		q.Set("cmd", req["cmd"])
		if req["url"] != "" {
			q.Set("url", req["url"])
		}
		if req["title"] != "" {
			q.Set("title", req["title"])
		}
		if req["text"] != "" {
			q.Set("text", req["text"])
		}
		deepUri := "emdoc://browser?" + q.Encode()

		if !ui.TryForwardToRunningInstance([]string{deepUri}) && exe != "" {
			_ = winintegration.LaunchDetached(exe, deepUri)
		}

		respBytes, _ := json.Marshal(map[string]any{"ok": true, "version": "2.0.0"})
		_ = binary.Write(os.Stdout, binary.LittleEndian, uint32(len(respBytes)))
		_, _ = os.Stdout.Write(respBytes)
	}
}

func main() {
	args := os.Args[1:]

	// 1. Handle Chrome / Microsoft Edge Native Messaging & Explorer Right-Click CLI Operations
	if len(args) >= 1 {
		a0 := args[0]
		if a0 == "--native-messaging" || strings.HasPrefix(a0, "chrome-extension://") || strings.HasPrefix(a0, "extension://") {
			runNativeMessagingLoop()
			return
		}

		switch a0 {
		case "--register-default":
			exe, _ := os.Executable()
			ico := filepath.Join(filepath.Dir(exe), "EmDoc.ico")
			_ = winintegration.RegisterDefaultPdfHandler(exe, ico)
			_ = winintegration.RegisterExplorerContextMenus(exe, ico)
			_, _ = winintegration.RegisterBrowserNativeMessagingHost(exe, "")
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
				args = []string{outPath}
			}

		case "--quick-markdown":
			if len(args) >= 2 {
				absP, _ := filepath.Abs(args[1])
				args = []string{"emdoc://action?cmd=markdown&path=" + url.QueryEscape(absP)}
			}

		case "--print":
			if len(args) >= 2 {
				absP, _ := filepath.Abs(args[1])
				args = []string{"emdoc://action?cmd=print&path=" + url.QueryEscape(absP)}
			}
		}
	}

	var initialFiles []string
	for _, a := range args {
		if !strings.HasPrefix(a, "-") {
			initialFiles = append(initialFiles, a)
		}
	}

	// 2. Single-Instance Check: forward files/deep-links to existing EmDoc window as new tabs!
	if ui.TryForwardToRunningInstance(initialFiles) {
		return
	}

	// 3. Ensure file associations, Open-With handler & Chrome/Edge bridge are registered
	if exe, err := os.Executable(); err == nil {
		ico := filepath.Join(filepath.Dir(exe), "EmDoc.ico")
		_ = winintegration.RegisterDefaultPdfHandler(exe, ico)
		_, _ = winintegration.RegisterBrowserNativeMessagingHost(exe, "")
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
