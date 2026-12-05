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
	if err := AddQRCodeStamp(pdfA, qrOut, "EMDOC-VERIFY-SHA256-2026", "br", 220, []string{"1"}); err != nil {
		t.Fatalf("AddQRCodeStamp failed: %v", err)
	}

	// Encrypt AES-256, Change Password & Decrypt
	encOut := filepath.Join(tmp, "encrypted.pdf")
	if err := EncryptAES256(pdfA, encOut, "SecretPass2026!", "", true, false); err != nil {
		t.Fatalf("EncryptAES256 failed: %v", err)
	}
	changedOut := filepath.Join(tmp, "changed_pw.pdf")
	if err := ChangePDFPassword(encOut, changedOut, "SecretPass2026!", "NewCorpPass2026!", "", true, true); err != nil {
		t.Fatalf("ChangePDFPassword failed: %v", err)
	}
	decOut := filepath.Join(tmp, "decrypted.pdf")
	if err := DecryptPDF(changedOut, decOut, "NewCorpPass2026!"); err != nil {
		t.Fatalf("DecryptPDF failed: %v", err)
	}

	// Cryptographic ECDSA-P256-SHA256 Digital Signature & Verification
	signedOut := filepath.Join(tmp, "signed.pdf")
	rec, err := SignPDFCryptographically(pdfA, signedOut, filepath.Join(tmp, "keys"), "Chief Legal Officer", "Enterprise Corp", "clo@enterprise.org", "Approved", "New York", true, 1)
	if err != nil || rec == nil {
		t.Fatalf("SignPDFCryptographically failed: %v", err)
	}
	sigs, err := VerifyPDFSignatures(signedOut, "")
	if err != nil || len(sigs) == 0 || !sigs[0].IsValid {
		t.Fatalf("VerifyPDFSignatures failed: sigs=%+v, err=%v", sigs, err)
	}

	// Embedded File Attachments (/EmbeddedFiles)
	xmlInvoice := filepath.Join(tmp, "factur-x.xml")
	_ = os.WriteFile(xmlInvoice, []byte("<Invoice><Total>9500.00</Total></Invoice>"), 0644)
	attPdf := filepath.Join(tmp, "with_attachment.pdf")
	if err := AddAttachments(pdfA, attPdf, []string{xmlInvoice}, false, ""); err != nil {
		t.Fatalf("AddAttachments failed: %v", err)
	}
	attList, err := ListAttachments(attPdf, "")
	if err != nil || len(attList) != 1 {
		t.Fatalf("ListAttachments expected 1 item, got %+v, err=%v", attList, err)
	}

	// Native Office Open XML Exporters (.docx, .xlsx, .pptx, .rtf, .html)
	samplePages := []string{"Quarterly Revenue   $1,250,000\nOperating Margin   34.2%", "Second Page Executive Summary"}
	for _, tc := range []struct {
		ext string
		fn  func(string) error
	}{
		{"docx", func(p string) error { return ExportToDocx("Audit Report", samplePages, p) }},
		{"xlsx", func(p string) error { return ExportToXlsx(samplePages, p) }},
		{"pptx", func(p string) error { return ExportToPptx("Audit Report", samplePages, p) }},
		{"rtf", func(p string) error { return ExportToRtf("Audit Report", samplePages, p) }},
		{"html", func(p string) error { return ExportToHtml("Audit Report", samplePages, p) }},
	} {
		outP := filepath.Join(tmp, "export."+tc.ext)
		if err := tc.fn(outP); err != nil {
			t.Fatalf("export %s failed: %v", tc.ext, err)
		}
		if st, errSt := os.Stat(outP); errSt != nil || st.Size() < 64 {
			t.Fatalf("export %s produced invalid file", tc.ext)
		}
	}

	// Header & Footer + Preflight + Repair + Multi-File Batch Pipeline
	hfOut := filepath.Join(tmp, "header_footer.pdf")
	if err := AddHeaderFooter(pdfA, hfOut, "INTERNAL AUDIT", "Page %p", 9, nil); err != nil {
		t.Fatalf("AddHeaderFooter failed: %v", err)
	}
	rep, err := RunPreflightAudit(attPdf, 4, 2, 0, "")
	if err != nil || rep.PageCount != 4 || rep.AttachmentCount != 1 {
		t.Fatalf("RunPreflightAudit unexpected: %+v, err=%v", rep, err)
	}
	repairedOut := filepath.Join(tmp, "repaired.pdf")
	if err := RepairAndOptimizePDF(pdfA, repairedOut, "Repaired Audit PDF"); err != nil {
		t.Fatalf("RepairAndOptimizePDF failed: %v", err)
	}
	batchDir := filepath.Join(tmp, "batch_out")
	batchRes, err := RunBatchPipeline([]string{pdfA, pdfB}, batchDir, "bates", "", "DISC-", "")
	if err != nil || len(batchRes) != 2 || batchRes[0].Status != "SUCCESS" {
		t.Fatalf("RunBatchPipeline failed: %+v, err=%v", batchRes, err)
	}

	// ISO 19005-2 PDF/A-2b Archival Export
	pdfaOut := filepath.Join(tmp, "archive_pdfa2b.pdf")
	if err := ExportToPdfA(pdfA, pdfaOut, "Board Archive 2026", "Corporate Secretary"); err != nil {
		t.Fatalf("ExportToPdfA failed: %v", err)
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
