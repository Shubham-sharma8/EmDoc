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
		if st != nil {
			w.Header().Set("X-EmDoc-ModTime", fmt.Sprintf("%d", st.ModTime().UnixMilli()))
			w.Header().Set("X-EmDoc-FileSize", fmt.Sprintf("%d", st.Size()))
		}
		_, _ = io.Copy(w, f)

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

	case "/qr-preview":
		text := r.URL.Query().Get("text")
		if strings.TrimSpace(text) == "" {
			text = "https://cogify.me/emdoc"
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
			Path       string `json:"path"`
			Password   string `json:"password"`
			AllowPrint bool   `json:"allowPrint"`
			AllowCopy  bool   `json:"allowCopy"`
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
		if err := pdfengine.EncryptAES256(req.Path, outPath, req.Password, req.Password, req.AllowPrint, req.AllowCopy); err != nil {
			writeErr(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "path": outPath})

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

	default:
		http.NotFound(w, r)
	}
}
