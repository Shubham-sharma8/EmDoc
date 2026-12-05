package pdfengine

import (
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func createSampleImagePDF(t *testing.T, dir string, prefix string, pages int) string {
	t.Helper()
	var imgPaths []string
	for i := 0; i < pages; i++ {
		img := image.NewRGBA(image.Rect(0, 0, 400, 520))
		for y := 0; y < 520; y++ {
			for x := 0; x < 400; x++ {
				if x > 40 && x < 360 && y > 40 && y < 90 {
					img.Set(x, y, color.RGBA{R: 30, G: 64, B: 175, A: 255})
				} else {
					img.Set(x, y, color.RGBA{R: 255, G: 255, B: 255, A: 255})
				}
			}
		}
		p := filepath.Join(dir, prefix+"_page_"+string(rune('a'+i))+".png")
		f, err := os.Create(p)
		if err != nil {
			t.Fatalf("create image: %v", err)
		}
		if err := png.Encode(f, img); err != nil {
			f.Close()
			t.Fatalf("encode png: %v", err)
		}
		f.Close()
		imgPaths = append(imgPaths, p)
	}
	outPdf := filepath.Join(dir, prefix+".pdf")
	if err := ImagesToPDF(imgPaths, outPdf); err != nil {
		t.Fatalf("ImagesToPDF failed: %v", err)
	}
	return outPdf
}

func TestPDFEngineFullPipeline(t *testing.T) {
	tmp := t.TempDir()
	pdfA := createSampleImagePDF(t, tmp, "docA", 4)
	pdfB := createSampleImagePDF(t, tmp, "docB", 4)

	stats, err := InspectFile(pdfA, "")
	if err != nil || stats.PageCount != 4 {
		t.Fatalf("expected 4 pages, got %+v, err=%v", stats, err)
	}

	// Merge & Duplex Interleave
	merged := filepath.Join(tmp, "merged.pdf")
	if err := MergePDFs([]string{pdfA, pdfB}, merged, true); err != nil {
		t.Fatalf("MergePDFs interleave failed: %v", err)
	}
	mStats, _ := InspectFile(merged, "")
	if mStats.PageCount != 8 {
		t.Fatalf("expected 8 interleaved pages, got %d", mStats.PageCount)
	}

	// Rotate
	rotated := filepath.Join(tmp, "rotated.pdf")
	if err := RotatePages(pdfA, rotated, 90, []string{"1-2"}); err != nil {
		t.Fatalf("RotatePages failed: %v", err)
	}

	// N-Up (4-Up) & Booklet
	nupOut := filepath.Join(tmp, "4up.pdf")
	if err := CreateNUpPDF(pdfA, nupOut, 4, true); err != nil {
		t.Fatalf("CreateNUpPDF failed: %v", err)
	}
	bookletOut := filepath.Join(tmp, "booklet.pdf")
	if err := CreateBookletPDF(pdfA, bookletOut, true); err != nil {
		t.Fatalf("CreateBookletPDF failed: %v", err)
	}

	// Watermark, Bates & Offline QR Stamp
	wmOut := filepath.Join(tmp, "watermarked.pdf")
	if err := AddTextWatermark(pdfA, wmOut, "CONFIDENTIAL", 0.25, -45, 42, "#DC2626", true, nil); err != nil {
		t.Fatalf("AddTextWatermark failed: %v", err)
	}
	batesOut := filepath.Join(tmp, "bates.pdf")
	if err := AddBatesStamp(pdfA, batesOut, "DOC-00", 1, "br", nil); err != nil {
		t.Fatalf("AddBatesStamp failed: %v", err)
	}
	qrOut := filepath.Join(tmp, "qr.pdf")
	if err := AddQRCodeStamp(pdfA, qrOut, "https://cogify.me/emdoc", "br", 220, []string{"1"}); err != nil {
		t.Fatalf("AddQRCodeStamp failed: %v", err)
	}

	// Encrypt AES-256 & Decrypt
	encOut := filepath.Join(tmp, "encrypted.pdf")
	if err := EncryptAES256(pdfA, encOut, "SecretPass2026!", "", true, false); err != nil {
		t.Fatalf("EncryptAES256 failed: %v", err)
	}
	decOut := filepath.Join(tmp, "decrypted.pdf")
	if err := DecryptPDF(encOut, decOut, "SecretPass2026!"); err != nil {
		t.Fatalf("DecryptPDF failed: %v", err)
	}

	// Split
	splitDir := filepath.Join(tmp, "splits")
	parts, err := SplitEveryNPages(pdfA, splitDir, 2)
	if err != nil || len(parts) != 2 {
		t.Fatalf("SplitEveryNPages expected 2 parts, got %d, err=%v", len(parts), err)
	}

	// Dehyphenator
	clean := DehyphenateAndUnwrapText("Multi-platform docu-\nment workstation\nfor Windows.")
	if !strings.Contains(clean, "document workstation for Windows.") {
		t.Fatalf("unexpected dehyphenated output: %q", clean)
	}
}
