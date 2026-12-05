package ui

import (
	"crypto/rand"
	"embed"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"cogify.me/emdoc-windows/internal/pdfengine"
	"cogify.me/emdoc-windows/internal/winintegration"
)

//go:embed assets
var embeddedAssets embed.FS

type InstanceLock struct {
	Addr  string `json:"addr"`
	Token string `json:"token"`
	PID   int    `json:"pid"`
}

type RecentItem struct {
	Path       string  `json:"path"`
	Name       string  `json:"name"`
	SizeBytes  int64   `json:"sizeBytes"`
	LastOpened string  `json:"lastOpened"`
	Starred    bool    `json:"starred"`
	LastPage   int     `json:"lastPage"`
	LastZoom   float64 `json:"lastZoom"`
	Filter     string  `json:"filter"`
}

type SavedSessionTab struct {
	Path   string  `json:"path"`
	Page   int     `json:"page"`
	Zoom   float64 `json:"zoom"`
	Filter string  `json:"filter"`
}

type NamedSession struct {
	ID        string            `json:"id"`
	Name      string            `json:"name"`
	CreatedAt string            `json:"createdAt"`
	Tabs      []SavedSessionTab `json:"tabs"`
}

type AppPersistedState struct {
	Recents            []RecentItem   `json:"recents"`
	Sessions           []NamedSession `json:"sessions"`
	DefaultInitialZoom string         `json:"defaultInitialZoom"`
	RememberPerFile    bool           `json:"rememberPerFile"`
	WatchExternalFiles bool           `json:"watchExternalFiles"`
	Theme              string         `json:"theme"`
	AuthorName         string         `json:"authorName"`
}

type Server struct {
	listener         net.Listener
	token            string
	statePath        string
	instancePath     string
	OnActivateWindow func()
	OnQuitRequested  func()

	mu           sync.Mutex
	state        AppPersistedState
	pendingFiles []string
	stagedFiles  []string
}

func AppDataDir() string {
	cfg, err := os.UserConfigDir()
	if err != nil || cfg == "" {
		cfg = os.TempDir()
	}
	dir := filepath.Join(cfg, "EmDoc")
	_ = os.MkdirAll(dir, 0755)
	return dir
}

func InstanceFilePath() string {
	return filepath.Join(AppDataDir(), "instance_v2.json")
}

// TryQuitRunningInstance sends a graceful shutdown signal via authenticated loopback IPC to any active EmDoc process.
func TryQuitRunningInstance() bool {
	data, err := os.ReadFile(InstanceFilePath())
	if err != nil {
		return false
	}
	var lock InstanceLock
	if err := json.Unmarshal(data, &lock); err != nil || lock.Addr == "" {
		return false
	}
	client := &http.Client{Timeout: 500 * time.Millisecond}
	req, err := http.NewRequest(http.MethodPost, "http://"+lock.Addr+"/api/ipc/quit", nil)
	if err != nil {
		return false
	}
	req.Header.Set("X-EmDoc-Token", lock.Token)
	resp, err := client.Do(req)
	if err != nil {
		return false
	}
	resp.Body.Close()
	return resp.StatusCode == http.StatusOK
}
func TryForwardToRunningInstance(files []string) bool {
	data, err := os.ReadFile(InstanceFilePath())
	if err != nil {
		return false
	}
	var lock InstanceLock
	if err := json.Unmarshal(data, &lock); err != nil || lock.Addr == "" {
		return false
	}

	client := &http.Client{Timeout: 650 * time.Millisecond}
	payload, _ := json.Marshal(map[string]any{"files": files})
	req, err := http.NewRequest(http.MethodPost, "http://"+lock.Addr+"/api/ipc/open", strings.NewReader(string(payload)))
	if err != nil {
		return false
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-EmDoc-Token", lock.Token)
	resp, err := client.Do(req)
	if err != nil {
		return false
	}
	defer resp.Body.Close()
	return resp.StatusCode == http.StatusOK
}

func NewServer(initialFiles []string) (*Server, error) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return nil, err
	}

	tokBytes := make([]byte, 16)
	_, _ = rand.Read(tokBytes)
	token := hex.EncodeToString(tokBytes)

	dataDir := AppDataDir()
	srv := &Server{
		listener:     ln,
		token:        token,
		statePath:    filepath.Join(dataDir, "state_v2.json"),
		instancePath: InstanceFilePath(),
		pendingFiles: cleanExistingPDFs(initialFiles),
		state: AppPersistedState{
			Recents:            []RecentItem{},
			Sessions:           []NamedSession{},
			DefaultInitialZoom: "remember",
			RememberPerFile:    true,
			WatchExternalFiles: true,
			Theme:              "dark",
			AuthorName:         os.Getenv("USERNAME"),
		},
	}
	if srv.state.AuthorName == "" {
		srv.state.AuthorName = "Reviewer"
	}
	srv.loadState()
	srv.writeInstanceLock()
	return srv, nil
}

func cleanExistingPDFs(paths []string) []string {
	var out []string
	for _, p := range paths {
		p = strings.TrimSpace(p)
		if p == "" {
			continue
		}
		if strings.HasPrefix(strings.ToLower(p), "emdoc://") {
			out = append(out, p)
			continue
		}
		if abs, err := filepath.Abs(p); err == nil {
			if st, errSt := os.Stat(abs); errSt == nil && !st.IsDir() {
				out = append(out, abs)
			}
		}
	}
	return out
}

func (s *Server) URL() string {
	return fmt.Sprintf("http://%s/?token=%s", s.listener.Addr().String(), s.token)
}

func (s *Server) Cleanup() {
	s.mu.Lock()
	staged := append([]string(nil), s.stagedFiles...)
	s.stagedFiles = nil
	s.mu.Unlock()
	for _, f := range staged {
		_ = os.Remove(f)
	}
	_ = os.Remove(s.instancePath)
	_ = s.listener.Close()
}

func (s *Server) writeInstanceLock() {
	lock := InstanceLock{
		Addr:  s.listener.Addr().String(),
		Token: s.token,
		PID:   os.Getpid(),
	}
	if b, err := json.Marshal(lock); err == nil {
		_ = os.WriteFile(s.instancePath, b, 0600)
	}
}

func (s *Server) loadState() {
	b, err := os.ReadFile(s.statePath)
	if err != nil {
		return
	}
	var loaded AppPersistedState
	if err := json.Unmarshal(b, &loaded); err == nil {
		if loaded.Recents == nil {
			loaded.Recents = []RecentItem{}
		}
		if loaded.Sessions == nil {
			loaded.Sessions = []NamedSession{}
		}
		s.state = loaded
	}
}

func (s *Server) saveStateLocked() {
	if b, err := json.MarshalIndent(s.state, "", "  "); err == nil {
		_ = os.WriteFile(s.statePath, b, 0600)
	}
}

func (s *Server) StartBackground() {
	mux := http.NewServeMux()

	assetsSub, _ := fs.Sub(embeddedAssets, "assets")
	fileServer := http.FileServer(http.FS(assetsSub))

	mux.HandleFunc("/api/", s.authMiddleware(s.handleAPI))
	mux.Handle("/", fileServer)

	go func() {
		_ = http.Serve(s.listener, mux)
	}()
}

func (s *Server) authMiddleware(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		tok := r.Header.Get("X-EmDoc-Token")
		if tok == "" {
			tok = r.URL.Query().Get("token")
		}
		if tok != s.token {
			http.Error(w, "unauthorized", http.StatusUnauthorized)
			return
		}
		next(w, r)
	}
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func writeErr(w http.ResponseWriter, err error) {
	writeJSON(w, http.StatusBadRequest, map[string]any{"ok": false, "error": err.Error()})
}

func (s *Server) handleAPI(w http.ResponseWriter, r *http.Request) {
	route := strings.TrimPrefix(r.URL.Path, "/api")

	switch route {
	case "/ipc/open":
		var req struct {
			Files []string `json:"files"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		cleaned := cleanExistingPDFs(req.Files)
		s.mu.Lock()
		s.pendingFiles = append(s.pendingFiles, cleaned...)
		activateFn := s.OnActivateWindow
		s.mu.Unlock()
		if activateFn != nil {
			go activateFn()
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})

	case "/ipc/quit":
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})
		if s.OnQuitRequested != nil {
			go s.OnQuitRequested()
		} else {
			go func() {
				time.Sleep(120 * time.Millisecond)
				os.Exit(0)
			}()
		}

	case "/file/stage-temp":
		rawName := filepath.Base(r.URL.Query().Get("name"))
		if rawName == "" || rawName == "." || rawName == "/" {
			rawName = "Document.pdf"
		}
		if !strings.HasSuffix(strings.ToLower(rawName), ".pdf") {
			rawName += ".pdf"
		}
		body, err := io.ReadAll(r.Body)
		if err != nil {
			writeErr(w, err)
			return
		}
		stageDir := filepath.Join(os.TempDir(), "emdoc_stage")
		_ = os.MkdirAll(stageDir, 0755)
		tmpFile, err := os.CreateTemp(stageDir, "*_"+rawName)
		if err != nil {
			writeErr(w, err)
			return
		}
		stagePath := tmpFile.Name()
		if _, err := tmpFile.Write(body); err != nil {
			tmpFile.Close()
			writeErr(w, err)
			return
		}
		tmpFile.Close()
		s.mu.Lock()
		s.stagedFiles = append(s.stagedFiles, stagePath)
		s.mu.Unlock()
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": stagePath, "name": rawName})

	case "/ipc/poll":
		s.mu.Lock()
		files := s.pendingFiles
		s.pendingFiles = nil
		s.mu.Unlock()
		if files == nil {
			files = []string{}
		}
		writeJSON(w, http.StatusOK, map[string]any{"files": files})

	case "/state":
		if r.Method == http.MethodGet {
			s.mu.Lock()
			st := s.state
			s.mu.Unlock()
			writeJSON(w, http.StatusOK, st)
			return
		}
		var updated AppPersistedState
		if err := json.NewDecoder(r.Body).Decode(&updated); err != nil {
			writeErr(w, err)
			return
		}
		s.mu.Lock()
		s.state = updated
		s.saveStateLocked()
		s.mu.Unlock()
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})

	case "/recents/record":
		var rec RecentItem
		if err := json.NewDecoder(r.Body).Decode(&rec); err != nil {
			writeErr(w, err)
			return
		}
		if st, err := os.Stat(rec.Path); err == nil {
			rec.SizeBytes = st.Size()
			rec.Name = filepath.Base(rec.Path)
		}
		rec.LastOpened = time.Now().Format(time.RFC3339)

		s.mu.Lock()
		var filtered []RecentItem
		for _, item := range s.state.Recents {
			if strings.EqualFold(item.Path, rec.Path) {
				rec.Starred = item.Starred
				if rec.LastPage == 0 && item.LastPage > 0 {
					rec.LastPage = item.LastPage
				}
				if rec.LastZoom == 0 && item.LastZoom > 0 {
					rec.LastZoom = item.LastZoom
				}
				if rec.Filter == "" && item.Filter != "" {
					rec.Filter = item.Filter
				}
				continue
			}
			filtered = append(filtered, item)
		}
		s.state.Recents = append([]RecentItem{rec}, filtered...)
		if len(s.state.Recents) > 35 {
			s.state.Recents = s.state.Recents[:35]
		}
		s.saveStateLocked()
		stCopy := s.state
		s.mu.Unlock()
		writeJSON(w, http.StatusOK, stCopy)

	case "/recents/update-session":
		var req struct {
			Path    string  `json:"path"`
			Page    int     `json:"page"`
			Zoom    float64 `json:"zoom"`
			Filter  string  `json:"filter"`
			Starred *bool   `json:"starred"`
			Remove  bool    `json:"remove"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		s.mu.Lock()
		if req.Remove {
			var next []RecentItem
			for _, it := range s.state.Recents {
				if !strings.EqualFold(it.Path, req.Path) {
					next = append(next, it)
				}
			}
			s.state.Recents = next
		} else {
			for i := range s.state.Recents {
				if strings.EqualFold(s.state.Recents[i].Path, req.Path) {
					if req.Page >= 0 {
						s.state.Recents[i].LastPage = req.Page
					}
					if req.Zoom > 0 {
						s.state.Recents[i].LastZoom = req.Zoom
					}
					if req.Filter != "" {
						s.state.Recents[i].Filter = req.Filter
					}
					if req.Starred != nil {
						s.state.Recents[i].Starred = *req.Starred
					}
				}
			}
		}
		s.saveStateLocked()
		stCopy := s.state
		s.mu.Unlock()
		writeJSON(w, http.StatusOK, stCopy)

	case "/file/bytes":
		p := r.URL.Query().Get("path")
		if p == "" {
			http.Error(w, "missing path", http.StatusBadRequest)
			return
		}
		f, err := os.Open(p)
		if err != nil {
			http.Error(w, err.Error(), http.StatusNotFound)
			return
		}
		defer f.Close()
		st, _ := f.Stat()
		w.Header().Set("Content-Type", "application/pdf")
		w.Header().Set("Cache-Control", "no-store")
		var modTime time.Time
		if st != nil {
			modTime = st.ModTime()
			w.Header().Set("X-EmDoc-ModTime", fmt.Sprintf("%d", st.ModTime().UnixMilli()))
			w.Header().Set("X-EmDoc-FileSize", fmt.Sprintf("%d", st.Size()))
		}
		http.ServeContent(w, r, filepath.Base(p), modTime, f)

	case "/file/stat":
		p := r.URL.Query().Get("path")
		st, err := os.Stat(p)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"ok":          true,
			"modTimeUnix": st.ModTime().UnixMilli(),
			"sizeBytes":   st.Size(),
		})

	case "/file/save-bytes":
		dest := r.URL.Query().Get("path")
		askAs := r.URL.Query().Get("saveAs") == "1"
		defaultName := r.URL.Query().Get("defaultName")
		if defaultName == "" {
			defaultName = "Document.pdf"
		}
		body, err := io.ReadAll(r.Body)
		if err != nil {
			writeErr(w, err)
			return
		}
		if reEncPW := strings.TrimSpace(r.Header.Get("X-EmDoc-ReEncrypt-Password")); reEncPW != "" {
			if encBytes, errEnc := pdfengine.EncryptBytesAES256(body, reEncPW); errEnc == nil && len(encBytes) > 0 {
				body = encBytes
			}
		}
		if dest == "" || askAs {
			chosen, errDlg := winintegration.SaveFileDialog("Save PDF Document", defaultName, "pdf", []string{"PDF Document (*.pdf)", "*.pdf"})
			if errDlg != nil {
				writeErr(w, errDlg)
				return
			}
			if chosen == "" {
				writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
				return
			}
			dest = chosen
		}
		tmpFile := dest + ".emdoc_tmp"
		if err := os.WriteFile(tmpFile, body, 0644); err != nil {
			writeErr(w, err)
			return
		}
		if err := os.Rename(tmpFile, dest); err != nil {
			_ = os.WriteFile(dest, body, 0644)
			_ = os.Remove(tmpFile)
		}
		st, _ := os.Stat(dest)
		var modMs int64
		if st != nil {
			modMs = st.ModTime().UnixMilli()
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"ok":          true,
			"path":        dest,
			"name":        filepath.Base(dest),
			"modTimeUnix": modMs,
		})

	case "/export/write-text":
		var req struct {
			DefaultName string `json:"defaultName"`
			Ext         string `json:"ext"`
			FilterLabel string `json:"filterLabel"`
			Content     string `json:"content"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		chosen, err := winintegration.SaveFileDialog("Export Document", req.DefaultName, req.Ext, []string{req.FilterLabel, "*." + req.Ext, "All Files (*.*)", "*.*"})
		if err != nil {
			writeErr(w, err)
			return
		}
		if chosen == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := os.WriteFile(chosen, []byte(req.Content), 0644); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": chosen})

	case "/dialog/open":
		var req struct {
			Title       string   `json:"title"`
			MultiSelect bool     `json:"multiSelect"`
			Filters     []string `json:"filters"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		if req.Title == "" {
			req.Title = "Open PDF in EmDoc"
		}
		paths, err := winintegration.OpenFileDialog(req.Title, req.Filters, req.MultiSelect)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "paths": paths})

	case "/win/status":
		writeJSON(w, http.StatusOK, winintegration.CheckStatus())

	case "/win/set-default":
		exe, _ := os.Executable()
		ico := filepath.Join(filepath.Dir(exe), "EmDoc.ico")
		if err := winintegration.PromptSetDefaultPdfApp(exe, ico); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "status": winintegration.CheckStatus()})

	case "/win/register-context-menu":
		exe, _ := os.Executable()
		ico := filepath.Join(filepath.Dir(exe), "EmDoc.ico")
		if err := winintegration.RegisterExplorerContextMenus(exe, ico); err != nil {
			writeErr(w, err)
			return
		}
		_ = winintegration.RegisterDefaultPdfHandler(exe, ico)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "status": winintegration.CheckStatus()})

	case "/win/reveal":
		var req struct {
			Path string `json:"path"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		_ = winintegration.RevealInExplorer(req.Path)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})

	case "/win/open-url":
		var req struct {
			URL string `json:"url"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		_ = winintegration.OpenExternalURL(req.URL)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})

	case "/win/open-extension-folder":
		st := winintegration.CheckStatus()
		extDir := st.BrowserExtensionDir
		if extDir == "" {
			if abs, err := filepath.Abs("browser-extension"); err == nil {
				extDir = abs
			}
		}
		_ = winintegration.RevealInExplorer(extDir)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "extensionDir": extDir})

	case "/win/register-browser-host":
		var req struct {
			ExtensionID string `json:"extensionId"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		exe, _ := os.Executable()
		manifestPath, err := winintegration.RegisterBrowserNativeMessagingHost(exe, req.ExtensionID)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "manifestPath": manifestPath, "status": winintegration.CheckStatus()})

	case "/pdf/pdfa-export":
		var req struct {
			Path   string `json:"path"`
			Title  string `json:"title"`
			Author string `json:"author"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_PDFA2b.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save ISO PDF/A-2b Archive", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.ExportToPdfA(req.Path, outPath, req.Title, req.Author); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/qr-preview":
		text := r.URL.Query().Get("text")
		if strings.TrimSpace(text) == "" {
			text = "EMDOC-VERIFY-SHA256"
		}
		pngBytes, err := pdfengine.GenerateQRCodePNG(text, 240)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "image/png")
		_, _ = w.Write(pngBytes)

	case "/pdf/merge":
		var req struct {
			Files      []string `json:"files"`
			Interleave bool     `json:"interleave"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		outPath, err := winintegration.SaveFileDialog("Save Merged PDF", "Merged_Document.pdf", "pdf", nil)
		if err != nil || outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.MergePDFs(req.Files, outPath, req.Interleave); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/split":
		var req struct {
			Path string `json:"path"`
			Span int    `json:"span"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		baseDir := filepath.Dir(req.Path)
		baseName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path))
		outDir := filepath.Join(baseDir, baseName+"_Split")
		parts, err := pdfengine.SplitEveryNPages(req.Path, outDir, req.Span)
		if err != nil {
			writeErr(w, err)
			return
		}
		_ = winintegration.RevealInExplorer(outDir)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "outDir": outDir, "count": len(parts)})

	case "/pdf/nup":
		var req struct {
			Path   string `json:"path"`
			N      int    `json:"n"`
			Border bool   `json:"border"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := fmt.Sprintf("%s_%dUp.pdf", strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)), req.N)
		outPath, _ := winintegration.SaveFileDialog("Save N-Up PDF", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.CreateNUpPDF(req.Path, outPath, req.N, req.Border); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/booklet":
		var req struct {
			Path   string `json:"path"`
			Border bool   `json:"border"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_Booklet.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save Saddle-Stitch Booklet PDF", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.CreateBookletPDF(req.Path, outPath, req.Border); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/compress":
		var req struct {
			Path string `json:"path"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_Compressed.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save Compressed PDF", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.OptimizeCompress(req.Path, outPath); err != nil {
			writeErr(w, err)
			return
		}
		st, _ := os.Stat(outPath)
		var outBytes int64
		if st != nil {
			outBytes = st.Size()
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath, "sizeBytes": outBytes})

	case "/pdf/encrypt":
		var req struct {
			Path          string `json:"path"`
			Password      string `json:"password"`
			OwnerPassword string `json:"ownerPassword"`
			KeyBits       int    `json:"keyBits"`
			AllowPrint    bool   `json:"allowPrint"`
			AllowCopy     bool   `json:"allowCopy"`
			AllowModify   bool   `json:"allowModify"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_Protected.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save AES-256 Encrypted PDF", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.EncryptPDFAdvanced(req.Path, outPath, req.Password, req.OwnerPassword, req.KeyBits, req.AllowPrint, req.AllowCopy, req.AllowModify); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/generate-password":
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "password": pdfengine.GenerateStrongPassword(16)})

	case "/pdf/change-password":
		var req struct {
			Path          string `json:"path"`
			OldPassword   string `json:"oldPassword"`
			NewPassword   string `json:"newPassword"`
			OwnerPassword string `json:"ownerPassword"`
			AllowPrint    bool   `json:"allowPrint"`
			AllowCopy     bool   `json:"allowCopy"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_UpdatedSecurity.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save PDF With Updated Password", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.ChangePDFPassword(req.Path, outPath, req.OldPassword, req.NewPassword, req.OwnerPassword, req.AllowPrint, req.AllowCopy); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/decrypt-bytes":
		pw := r.Header.Get("X-EmDoc-Password")
		if pw == "" {
			pw = r.URL.Query().Get("password")
		}
		raw, err := io.ReadAll(r.Body)
		if err != nil {
			writeErr(w, err)
			return
		}
		dec, err := pdfengine.DecryptBytes(raw, pw)
		if err != nil {
			writeErr(w, err)
			return
		}
		w.Header().Set("Content-Type", "application/pdf")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(dec)

	case "/pdf/decrypt":
		var req struct {
			Path     string `json:"path"`
			Password string `json:"password"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_Unlocked.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save Unlocked PDF", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.DecryptPDF(req.Path, outPath, req.Password); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/images-to-pdf":
		imgs, err := winintegration.OpenFileDialog("Select Images to Combine into PDF", []string{"Images (*.png;*.jpg;*.jpeg;*.tiff)", "*.png;*.jpg;*.jpeg;*.tiff"}, true)
		if err != nil || len(imgs) == 0 {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		outPath, _ := winintegration.SaveFileDialog("Save Created PDF", "Images_Combined.pdf", "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		if err := pdfengine.ImagesToPDF(imgs, outPath); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/extract-images":
		var req struct {
			Path string `json:"path"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		baseDir := filepath.Dir(req.Path)
		baseName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path))
		outDir := filepath.Join(baseDir, baseName+"_Images")
		if err := pdfengine.ExtractImages(req.Path, outDir); err != nil {
			writeErr(w, err)
			return
		}
		_ = winintegration.RevealInExplorer(outDir)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "outDir": outDir})

	case "/pdf/header-footer":
		var req struct {
			Path       string   `json:"path"`
			HeaderText string   `json:"headerText"`
			FooterText string   `json:"footerText"`
			FontSize   int      `json:"fontSize"`
			Pages      []string `json:"pages"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		tmpOut, err := os.CreateTemp("", "emdoc_hf_out_*.pdf")
		if err != nil {
			writeErr(w, err)
			return
		}
		outPath := tmpOut.Name()
		tmpOut.Close()
		s.mu.Lock()
		s.stagedFiles = append(s.stagedFiles, outPath)
		s.mu.Unlock()
		if err := pdfengine.AddHeaderFooter(req.Path, outPath, req.HeaderText, req.FooterText, req.FontSize, req.Pages); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "stagedPath": outPath})

	case "/pdf/overlay":
		var req struct {
			BasePath string `json:"basePath"`
			OnTop    bool   `json:"onTop"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		picked, err := winintegration.OpenFileDialog("Select Letterhead / Stamp PDF to Overlay", []string{"PDF Document (*.pdf)", "*.pdf"}, false)
		if err != nil || len(picked) == 0 {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		tmpOut, err := os.CreateTemp("", "emdoc_ov_out_*.pdf")
		if err != nil {
			writeErr(w, err)
			return
		}
		outPath := tmpOut.Name()
		tmpOut.Close()
		s.mu.Lock()
		s.stagedFiles = append(s.stagedFiles, outPath)
		s.mu.Unlock()
		if err := pdfengine.OverlayPDFs(req.BasePath, picked[0], outPath, req.OnTop); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "stagedPath": outPath})

	case "/pdf/attachments/list":
		var req struct {
			Path     string `json:"path"`
			Password string `json:"password"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		items, err := pdfengine.ListAttachments(req.Path, req.Password)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "attachments": items})

	case "/pdf/attachments/add":
		var req struct {
			Path        string `json:"path"`
			AsPortfolio bool   `json:"asPortfolio"`
			Password    string `json:"password"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		files, err := winintegration.OpenFileDialog("Select File(s) to Embed in PDF", []string{"All Files (*.*)", "*.*"}, true)
		if err != nil || len(files) == 0 {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		tmpOut, err := os.CreateTemp("", "emdoc_att_*.pdf")
		if err != nil {
			writeErr(w, err)
			return
		}
		outPath := tmpOut.Name()
		tmpOut.Close()
		s.mu.Lock()
		s.stagedFiles = append(s.stagedFiles, outPath)
		s.mu.Unlock()
		if err := pdfengine.AddAttachments(req.Path, outPath, files, req.AsPortfolio, req.Password); err != nil {
			writeErr(w, err)
			return
		}
		items, _ := pdfengine.ListAttachments(outPath, req.Password)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "stagedPath": outPath, "attachments": items})

	case "/pdf/attachments/extract":
		var req struct {
			Path      string   `json:"path"`
			FileNames []string `json:"fileNames"`
			Password  string   `json:"password"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		baseDir := filepath.Dir(req.Path)
		baseName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path))
		outDir := filepath.Join(baseDir, baseName+"_ExtractedAttachments")
		if err := pdfengine.ExtractAttachments(req.Path, outDir, req.FileNames, req.Password); err != nil {
			writeErr(w, err)
			return
		}
		_ = winintegration.RevealInExplorer(outDir)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "outDir": outDir})

	case "/pdf/attachments/remove":
		var req struct {
			Path      string   `json:"path"`
			FileNames []string `json:"fileNames"`
			Password  string   `json:"password"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		tmpOut, err := os.CreateTemp("", "emdoc_rmatt_*.pdf")
		if err != nil {
			writeErr(w, err)
			return
		}
		outPath := tmpOut.Name()
		tmpOut.Close()
		s.mu.Lock()
		s.stagedFiles = append(s.stagedFiles, outPath)
		s.mu.Unlock()
		if err := pdfengine.RemoveAttachments(req.Path, outPath, req.FileNames, req.Password); err != nil {
			writeErr(w, err)
			return
		}
		items, _ := pdfengine.ListAttachments(outPath, req.Password)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "stagedPath": outPath, "attachments": items})

	case "/pdf/sign-digital":
		var req struct {
			Path         string `json:"path"`
			SignerName   string `json:"signerName"`
			Organization string `json:"organization"`
			Email        string `json:"email"`
			Reason       string `json:"reason"`
			Location     string `json:"location"`
			VisibleSeal  bool   `json:"visibleSeal"`
			PageNum      int    `json:"pageNum"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		defName := strings.TrimSuffix(filepath.Base(req.Path), filepath.Ext(req.Path)) + "_Signed.pdf"
		outPath, _ := winintegration.SaveFileDialog("Save Digitally Signed PDF", defName, "pdf", nil)
		if outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		rec, err := pdfengine.SignPDFCryptographically(
			req.Path, outPath, filepath.Join(AppDataDir(), "keys"),
			req.SignerName, req.Organization, req.Email, req.Reason, req.Location,
			req.VisibleSeal, req.PageNum,
		)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath, "record": rec})

	case "/pdf/verify-signatures":
		var req struct {
			Path     string `json:"path"`
			Password string `json:"password"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		sigs, err := pdfengine.VerifyPDFSignatures(req.Path, req.Password)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "signatures": sigs})

	case "/pdf/preflight":
		var req struct {
			Path               string `json:"path"`
			NonEmptyTextPages  int    `json:"nonEmptyTextPages"`
			BookmarkCount      int    `json:"bookmarkCount"`
			UnburnedRedactions int    `json:"unburnedRedactions"`
			Password           string `json:"password"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		rep, err := pdfengine.RunPreflightAudit(req.Path, req.NonEmptyTextPages, req.BookmarkCount, req.UnburnedRedactions, req.Password)
		if err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "report": rep})

	case "/pdf/repair":
		var req struct {
			Path  string `json:"path"`
			Title string `json:"title"`
		}
		_ = json.NewDecoder(r.Body).Decode(&req)
		tmpOut, err := os.CreateTemp("", "emdoc_repaired_*.pdf")
		if err != nil {
			writeErr(w, err)
			return
		}
		outPath := tmpOut.Name()
		tmpOut.Close()
		s.mu.Lock()
		s.stagedFiles = append(s.stagedFiles, outPath)
		s.mu.Unlock()
		if err := pdfengine.RepairAndOptimizePDF(req.Path, outPath, req.Title); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "stagedPath": outPath})

	case "/export/office":
		var req struct {
			Format    string   `json:"format"` // docx, xlsx, pptx, rtf, html, csv, txt, md
			Title     string   `json:"title"`
			PageTexts []string `json:"pageTexts"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		base := strings.TrimSuffix(req.Title, filepath.Ext(req.Title))
		if base == "" {
			base = "Document"
		}
		ext := strings.ToLower(req.Format)
		labelMap := map[string]string{
			"docx": "Word Document (*.docx)",
			"xlsx": "Excel Workbook (*.xlsx)",
			"pptx": "PowerPoint Presentation (*.pptx)",
			"rtf":  "Rich Text Format (*.rtf)",
			"html": "Web Page (*.html)",
			"csv":  "CSV Spreadsheet (*.csv)",
			"txt":  "Plain Text (*.txt)",
			"md":   "Markdown Document (*.md)",
		}
		lbl := labelMap[ext]
		if lbl == "" {
			ext = "docx"
			lbl = labelMap["docx"]
		}
		outPath, err := winintegration.SaveFileDialog("Export Document", base+"."+ext, ext, []string{lbl, "*." + ext})
		if err != nil || outPath == "" {
			writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
			return
		}
		var expErr error
		switch ext {
		case "docx":
			expErr = pdfengine.ExportToDocx(req.Title, req.PageTexts, outPath)
		case "xlsx":
			expErr = pdfengine.ExportToXlsx(req.PageTexts, outPath)
		case "pptx":
			expErr = pdfengine.ExportToPptx(req.Title, req.PageTexts, outPath)
		case "rtf":
			expErr = pdfengine.ExportToRtf(req.Title, req.PageTexts, outPath)
		case "html":
			expErr = pdfengine.ExportToHtml(req.Title, req.PageTexts, outPath)
		case "csv":
			var lines []string
			for pIdx, pg := range req.PageTexts {
				for _, ln := range strings.Split(pg, "\n") {
					if strings.TrimSpace(ln) != "" {
						lines = append(lines, fmt.Sprintf("%d,\"%s\"", pIdx+1, strings.ReplaceAll(strings.TrimSpace(ln), "\"", "\"\"")))
					}
				}
			}
			expErr = os.WriteFile(outPath, []byte("Page,Content\n"+strings.Join(lines, "\n")), 0644)
		case "txt":
			expErr = os.WriteFile(outPath, []byte(strings.Join(req.PageTexts, "\n\n--- Page Break ---\n\n")), 0644)
		default:
			var md []string
			md = append(md, "# "+req.Title)
			for i, pg := range req.PageTexts {
				md = append(md, fmt.Sprintf("---\n*Page %d*\n\n%s", i+1, pdfengine.DehyphenateAndUnwrapText(pg)))
			}
			expErr = os.WriteFile(outPath, []byte(strings.Join(md, "\n\n")), 0644)
		}
		if expErr != nil {
			writeErr(w, expErr)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

	case "/pdf/batch-pipeline":
		var req struct {
			Files         []string `json:"files"`
			Preset        string   `json:"preset"`
			WatermarkText string   `json:"watermarkText"`
			BatesPrefix   string   `json:"batesPrefix"`
			Password      string   `json:"password"`
		}
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeErr(w, err)
			return
		}
		if len(req.Files) == 0 {
			picked, errP := winintegration.OpenFileDialog("Select PDFs for Enterprise Batch Pipeline", []string{"PDF Documents (*.pdf)", "*.pdf"}, true)
			if errP != nil || len(picked) == 0 {
				writeJSON(w, http.StatusOK, map[string]any{"ok": false, "cancelled": true})
				return
			}
			req.Files = picked
		}
		outDir := filepath.Join(filepath.Dir(req.Files[0]), "EmDoc_Batch_Output_"+time.Now().Format("20060102_150405"))
		rows, err := pdfengine.RunBatchPipeline(req.Files, outDir, req.Preset, req.WatermarkText, req.BatesPrefix, req.Password)
		if err != nil {
			writeErr(w, err)
			return
		}
		_ = winintegration.RevealInExplorer(outDir)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "outDir": outDir, "results": rows})

	default:
		http.NotFound(w, r)
	}
}
