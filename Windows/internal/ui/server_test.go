package ui

import (
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestServerEndpointsAndSingleInstanceIPC(t *testing.T) {
	tmpHome := t.TempDir()
	t.Setenv("APPDATA", tmpHome)
	t.Setenv("LOCALAPPDATA", tmpHome)
	t.Setenv("HOME", tmpHome)

	samplePdf := filepath.Join(tmpHome, "test.pdf")
	_ = os.WriteFile(samplePdf, []byte("%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF"), 0644)

	srv, err := NewServer([]string{samplePdf})
	if err != nil {
		t.Fatalf("NewServer failed: %v", err)
	}
	defer srv.Cleanup()
	srv.StartBackground()

	// 1. Verify embedded UI & offline vendor bundles load cleanly
	for _, assetPath := range []string{"/", "/styles.css", "/app.js", "/vendor/pdf.min.js", "/vendor/pdf-lib.min.js"} {
		resp, err := http.Get("http://" + srv.listener.Addr().String() + assetPath)
		if err != nil || resp.StatusCode != http.StatusOK {
			t.Fatalf("asset %s failed: status=%v err=%v", assetPath, resp, err)
		}
		resp.Body.Close()
	}

	// 2. Verify unauthorized API access is blocked
	unauthResp, err := http.Get("http://" + srv.listener.Addr().String() + "/api/state")
	if err != nil || unauthResp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 unauthorized without token, got %v", unauthResp)
	}
	unauthResp.Body.Close()

	// 3. Verify Single-Instance IPC forwarding works for newly double-clicked PDFs
	secondPdf := filepath.Join(tmpHome, "second.pdf")
	_ = os.WriteFile(secondPdf, []byte("%PDF-1.4\n%%EOF"), 0644)
	if !TryForwardToRunningInstance([]string{secondPdf}) {
		t.Fatalf("expected TryForwardToRunningInstance to succeed")
	}

	// 4. Poll pending IPC files
	req, _ := http.NewRequest(http.MethodGet, "http://"+srv.listener.Addr().String()+"/api/ipc/poll", nil)
	req.Header.Set("X-EmDoc-Token", srv.token)
	pollResp, err := http.DefaultClient.Do(req)
	if err != nil || pollResp.StatusCode != http.StatusOK {
		t.Fatalf("ipc poll failed: %v", err)
	}
	pollResp.Body.Close()

	// 5. Verify offline QR preview endpoint returns PNG bytes
	qrResp, err := http.Get("http://" + srv.listener.Addr().String() + "/api/qr-preview?text=EmDoc2&token=" + srv.token)
	if err != nil || qrResp.StatusCode != http.StatusOK || !strings.Contains(qrResp.Header.Get("Content-Type"), "image/png") {
		t.Fatalf("qr-preview failed: %v", err)
	}
	qrResp.Body.Close()

	// 6. Verify /api/file/stage-temp stages unsaved/dropped PDF bytes cleanly to disk
	stageResp, err := http.Post(
		"http://"+srv.listener.Addr().String()+"/api/file/stage-temp?name=UnsavedDoc.pdf&token="+srv.token,
		"application/pdf",
		strings.NewReader("%PDF-1.4\n%%EOF"),
	)
	if err != nil || stageResp.StatusCode != http.StatusOK {
		t.Fatalf("stage-temp failed: %v", err)
	}
	stageResp.Body.Close()
}
