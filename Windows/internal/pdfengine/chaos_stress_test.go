package pdfengine

import (
	"archive/zip"
	"encoding/xml"
	"io"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
)

func TestChaosMalformedAndHostileInputs(t *testing.T) {
	tmp := t.TempDir()

	// 1. Zero-byte PDF
	emptyPdf := filepath.Join(tmp, "empty.pdf")
	_ = os.WriteFile(emptyPdf, []byte{}, 0644)
	if _, err := InspectFile(emptyPdf, ""); err != nil {
		// InspectFile should gracefully return PageCount=0 or clean error without panicking
		t.Logf("empty pdf inspect returned expected err: %v", err)
	}
	if _, err := RunPreflightAudit(emptyPdf, 0, 0, 0, ""); err != nil {
		t.Logf("empty pdf preflight returned expected err: %v", err)
	}

	// 2. Corrupted / Truncated binary garbage PDF
	corruptPdf := filepath.Join(tmp, "corrupt_#1 & (draft).pdf")
	_ = os.WriteFile(corruptPdf, []byte("%PDF-1.7\n1 0 obj\n<< /Type /Catalog /Broken \xff\x00\xfe >>\n%%EOF"), 0644)
	_, _ = InspectFile(corruptPdf, "")
	_, _ = ListAttachments(corruptPdf, "")
	_, _ = VerifyPDFSignatures(corruptPdf, "")
	_ = OptimizeCompress(corruptPdf, filepath.Join(tmp, "out_corrupt.pdf"))
	_ = RepairAndOptimizePDF(corruptPdf, filepath.Join(tmp, "out_repair_corrupt.pdf"), "Corrupt")

	// 3. Single-page PDF edge cases (Booklet on 1 page, Split span > pageCount, Rotate 270)
	onePage := createSampleImagePDF(t, tmp, "single_page_unicode_Ümlaut", 1)
	if err := CreateBookletPDF(onePage, filepath.Join(tmp, "booklet_1p.pdf"), true); err != nil {
		t.Errorf("CreateBookletPDF on 1-page PDF failed: %v", err)
	}
	if err := CreateNUpPDF(onePage, filepath.Join(tmp, "nup9_1p.pdf"), 9, true); err != nil {
		t.Errorf("CreateNUpPDF 9-up on 1-page PDF failed: %v", err)
	}
	parts, err := SplitEveryNPages(onePage, filepath.Join(tmp, "split_big_span"), 50)
	if err != nil || len(parts) != 1 {
		t.Errorf("SplitEveryNPages span=50 on 1p failed: parts=%d, err=%v", len(parts), err)
	}

	// 4. Special characters, commas, colons, quotes & Unicode in Watermark, Header/Footer, Bates & Digital Signatures!
	trickyText := `CONFIDENTIAL, "Q4: 2026" — O'Connor & Co. (100% Verified)`
	if err := AddTextWatermark(onePage, filepath.Join(tmp, "wm_tricky.pdf"), trickyText, 0.3, -35, 36, "DC2626", true, nil); err != nil {
		t.Errorf("AddTextWatermark tricky text failed: %v", err)
	}
	if err := AddHeaderFooter(onePage, filepath.Join(tmp, "hf_tricky.pdf"), `Header, "A:B"`, `Page %p — Confidential, Legal`, 9, nil); err != nil {
		t.Errorf("AddHeaderFooter tricky text failed: %v", err)
	}
	signedTricky := filepath.Join(tmp, "signed_tricky.pdf")
	if _, err := SignPDFCryptographically(
		onePage, signedTricky, filepath.Join(tmp, "keys"),
		`Jane O'Connor, Esq.`, `Legal & Compliance: EMEA`, `jane+legal@corp.org`,
		`Approved, Subject to Clause 4:2`, `Zürich, CH`, true, 1,
	); err != nil {
		t.Errorf("SignPDFCryptographically with punctuation/Unicode failed: %v", err)
	}

	// 5. Double-signing the same document sequentially (multi-signer chain!)
	signedTwice := filepath.Join(tmp, "signed_twice.pdf")
	if _, err := SignPDFCryptographically(
		signedTricky, signedTwice, filepath.Join(tmp, "keys"),
		`Second Approver (CFO)`, `Finance Dept`, `cfo@corp.org`,
		`Final Counter-Signature`, `London, UK`, true, 1,
	); err != nil {
		t.Errorf("Second sequential digital signature failed: %v", err)
	}
	sigs, err := VerifyPDFSignatures(signedTwice, "")
	if err != nil || len(sigs) != 2 || !sigs[0].IsValid || !sigs[1].IsValid {
		t.Errorf("Expected 2 valid sequential signatures, got len=%d, sigs=%+v, err=%v", len(sigs), sigs, err)
	}

	// 6. Unicode & XML-injection characters in Office Exporters (.docx, .xlsx, .pptx, .rtf, .html)
	hostilePages := []string{
		"Title <script>alert(1)</script> & \"Quotes\" 'Apostrophes' \x00\x07\x1f ControlChars\nCol1\t\tCol2 & <XmlTag>   €45,000 ₹99,000 日本語",
		"",
		"Line-break hyph-\nenation test with } { \\ RTF braces.",
	}
	docxPath := filepath.Join(tmp, "hostile.docx")
	xlsxPath := filepath.Join(tmp, "hostile.xlsx")
	pptxPath := filepath.Join(tmp, "hostile.pptx")
	if err := ExportToDocx(`Report <2026> & "Audit" `+"\x01\x0c", hostilePages, docxPath); err != nil {
		t.Errorf("ExportToDocx hostile chars failed: %v", err)
	}
	if err := ExportToXlsx(hostilePages, xlsxPath); err != nil {
		t.Errorf("ExportToXlsx hostile chars failed: %v", err)
	}
	if err := ExportToPptx("Deck & <Slides>\x00\x0c", hostilePages, pptxPath); err != nil {
		t.Errorf("ExportToPptx hostile chars failed: %v", err)
	}
	// Strictly parse every single XML part inside .docx, .xlsx, and .pptx to guarantee Microsoft Office never sees invalid XML 1.0!
	for _, ooxmlFile := range []string{docxPath, xlsxPath, pptxPath} {
		zr, errZ := zip.OpenReader(ooxmlFile)
		if errZ != nil {
			t.Fatalf("failed opening zip %s: %v", ooxmlFile, errZ)
		}
		for _, zf := range zr.File {
			if !strings.HasSuffix(zf.Name, ".xml") && !strings.HasSuffix(zf.Name, ".rels") {
				continue
			}
			rc, _ := zf.Open()
			dec := xml.NewDecoder(rc)
			for {
				_, errTok := dec.Token()
				if errTok == io.EOF {
					break
				}
				if errTok != nil {
					t.Errorf("Invalid XML 1.0 inside %s -> %s: %v", filepath.Base(ooxmlFile), zf.Name, errTok)
					break
				}
			}
			rc.Close()
		}
		zr.Close()
	}

	// Verify in-memory AES-256 EncryptBytes & DecryptBytes round-trip
	rawOne, _ := os.ReadFile(onePage)
	encMem, errEM := EncryptBytesAES256(rawOne, "MemSecret#2026!")
	if errEM != nil || len(encMem) == 0 {
		t.Errorf("EncryptBytesAES256 failed: %v", errEM)
	}
	decMem, errDM := DecryptBytes(encMem, "MemSecret#2026!")
	if errDM != nil || len(decMem) < 100 {
		t.Errorf("DecryptBytes failed: %v", errDM)
	}
	if err := ExportToRtf("RTF {Braces} \\ Slash", hostilePages, filepath.Join(tmp, "hostile.rtf")); err != nil {
		t.Errorf("ExportToRtf hostile chars failed: %v", err)
	}
	if err := ExportToHtml("HTML <tag>", hostilePages, filepath.Join(tmp, "hostile.html")); err != nil {
		t.Errorf("ExportToHtml hostile chars failed: %v", err)
	}

	// 7. High-Concurrency Parallel Engine Stress (24 goroutines simultaneously signing, encrypting, exporting & auditing)
	base4p := createSampleImagePDF(t, tmp, "concurrent_base", 4)
	var wg sync.WaitGroup
	errCh := make(chan error, 48)
	for g := 0; g < 16; g++ {
		wg.Add(1)
		go func(id int) {
			defer wg.Done()
			sub := filepath.Join(tmp, "g", string(rune('A'+id)))
			_ = os.MkdirAll(sub, 0755)
			outEnc := filepath.Join(sub, "enc.pdf")
			pw := GenerateStrongPassword(18)
			if err := EncryptPDFAdvanced(base4p, outEnc, pw, pw, 256, true, false, false); err != nil {
				errCh <- err
				return
			}
			outDec := filepath.Join(sub, "dec.pdf")
			if err := DecryptPDF(outEnc, outDec, pw); err != nil {
				errCh <- err
				return
			}
			outSign := filepath.Join(sub, "sig.pdf")
			if _, err := SignPDFCryptographically(outDec, outSign, filepath.Join(tmp, "shared_keys"), "Signer", "Org", "s@o.com", "OK", "NYC", true, 1); err != nil {
				errCh <- err
				return
			}
			if _, err := RunPreflightAudit(outSign, 4, 1, 0, ""); err != nil {
				errCh <- err
				return
			}
		}(g)
	}
	wg.Wait()
	close(errCh)
	for e := range errCh {
		t.Errorf("Concurrent worker error: %v", e)
	}
}
