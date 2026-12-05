package ui

import (
	"bytes"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
)

func TestServerHighConcurrencyAndRaceStress(t *testing.T) {
	tmp := t.TempDir()
	samplePdf := filepath.Join(tmp, "Stress File #1 & (2026).pdf")
	_ = os.WriteFile(samplePdf, []byte("%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF"), 0644)

	srv, err := NewServer([]string{samplePdf})
	if err != nil {
		t.Fatalf("NewServer failed: %v", err)
	}
	defer srv.Cleanup()
	srv.StartBackground()

	base := strings.Split(srv.URL(), "/?token=")[0]
	tok := srv.token
	client := &http.Client{}

	// 1. Unauthorized requests must be rejected
	respUnauth, err := client.Get(base + "/api/state")
	if err != nil || respUnauth.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 unauthorized without token, got %v / %v", respUnauth, err)
	}
	respUnauth.Body.Close()

	// 2. Hammer server with 40 concurrent goroutines across endpoints (testing with `go test -race`!)
	var wg sync.WaitGroup
	errCh := make(chan error, 200)

	for i := 0; i < 40; i++ {
		wg.Add(1)
		go func(id int) {
			defer wg.Done()

			// Stage temp PDF with weird filename
			reqStage, _ := http.NewRequest("POST", fmt.Sprintf("%s/api/file/stage-temp?name=%s", base, "Doc_%20#"+fmt.Sprint(id)), bytes.NewReader([]byte("%PDF-1.4\n%%EOF")))
			reqStage.Header.Set("X-EmDoc-Token", tok)
			r1, e1 := client.Do(reqStage)
			if e1 != nil || r1.StatusCode != 200 {
				errCh <- fmt.Errorf("stage-temp failed: %v status=%v", e1, r1)
				return
			}
			_, _ = io.Copy(io.Discard, r1.Body)
			r1.Body.Close()

			// Record & update recents concurrently
			recBody := fmt.Sprintf(`{"path":%q,"name":"Doc_%d.pdf","lastPage":%d,"lastZoom":1.25}`, samplePdf, id, id%5)
			reqRec, _ := http.NewRequest("POST", base+"/api/recents/record", strings.NewReader(recBody))
			reqRec.Header.Set("X-EmDoc-Token", tok)
			reqRec.Header.Set("Content-Type", "application/json")
			r2, e2 := client.Do(reqRec)
			if e2 != nil || r2.StatusCode != 200 {
				errCh <- fmt.Errorf("recents/record failed: %v", e2)
				return
			}
			_, _ = io.Copy(io.Discard, r2.Body)
			r2.Body.Close()

			// HTTP Range partial content request on /api/file/bytes (note '#' & '&' in filename!)
			reqBytes, _ := http.NewRequest("GET", base+"/api/file/bytes?path="+urlQueryEscapeStrict(samplePdf), nil)
			reqBytes.Header.Set("X-EmDoc-Token", tok)
			reqBytes.Header.Set("Range", "bytes=0-7")
			r3, e3 := client.Do(reqBytes)
			if e3 != nil || (r3.StatusCode != http.StatusPartialContent && r3.StatusCode != http.StatusOK) {
				errCh <- fmt.Errorf("range bytes failed: err=%v status=%v", e3, r3)
				return
			}
			chunk, _ := io.ReadAll(r3.Body)
			r3.Body.Close()
			if len(chunk) != 8 || string(chunk[:5]) != "%PDF-" {
				errCh <- fmt.Errorf("unexpected range bytes: %q", string(chunk))
				return
			}

			// IPC open + poll race test
			reqOpen, _ := http.NewRequest("POST", base+"/api/ipc/open", strings.NewReader(fmt.Sprintf(`{"files":[%q]}`, samplePdf)))
			reqOpen.Header.Set("X-EmDoc-Token", tok)
			r4, e4 := client.Do(reqOpen)
			if e4 == nil {
				_, _ = io.Copy(io.Discard, r4.Body)
				r4.Body.Close()
			}

			reqPoll, _ := http.NewRequest("GET", base+"/api/ipc/poll", nil)
			reqPoll.Header.Set("X-EmDoc-Token", tok)
			r5, e5 := client.Do(reqPoll)
			if e5 == nil {
				_, _ = io.Copy(io.Discard, r5.Body)
				r5.Body.Close()
			}
		}(i)
	}

	wg.Wait()
	close(errCh)
	for e := range errCh {
		t.Errorf("Concurrency stress failure: %v", e)
	}
}

func urlQueryEscapeStrict(s string) string {
	r := strings.NewReplacer("%", "%25", " ", "%20", "#", "%23", "&", "%26", "+", "%2B", "(", "%28", ")", "%29")
	return r.Replace(s)
}
