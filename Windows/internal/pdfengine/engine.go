package pdfengine

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/pdfcpu/pdfcpu/pkg/api"
	"github.com/pdfcpu/pdfcpu/pkg/pdfcpu"
	"github.com/pdfcpu/pdfcpu/pkg/pdfcpu/model"
	"github.com/pdfcpu/pdfcpu/pkg/pdfcpu/types"
	qrcode "github.com/skip2/go-qrcode"
)

type DocumentStats struct {
	Path          string `json:"path"`
	Name          string `json:"name"`
	PageCount     int    `json:"pageCount"`
	FileSizeBytes int64  `json:"fileSizeBytes"`
	SHA256        string `json:"sha256"`
}

func defaultConf() *model.Configuration {
	conf := model.NewDefaultConfiguration()
	conf.ValidationMode = model.ValidationRelaxed
	return conf
}

func InspectFile(path string, password string) (*DocumentStats, error) {
	st, err := os.Stat(path)
	if err != nil {
		return nil, err
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	sum := sha256.Sum256(raw)

	conf := defaultConf()
	if password != "" {
		conf.UserPW = password
		conf.OwnerPW = password
	}

	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()

	count, err := api.PageCount(context.Background(), f, conf)
	if err != nil {
		count = 0
	}

	return &DocumentStats{
		Path:          path,
		Name:          filepath.Base(path),
		PageCount:     count,
		FileSizeBytes: st.Size(),
		SHA256:        hex.EncodeToString(sum[:]),
	}, nil
}

func MergePDFs(inFiles []string, outFile string, interleave bool) error {
	if len(inFiles) == 0 {
		return fmt.Errorf("no input PDF files provided")
	}
	ctx := context.Background()
	conf := defaultConf()
	if interleave && len(inFiles) == 2 {
		return api.MergeCreateZipFile(ctx, inFiles[0], inFiles[1], outFile, conf)
	}
	return api.MergeCreateFile(ctx, inFiles, outFile, false, conf)
}

func SplitEveryNPages(inFile, outDir string, span int) ([]string, error) {
	if span < 1 {
		span = 1
	}
	if err := os.MkdirAll(outDir, 0755); err != nil {
		return nil, err
	}
	if err := api.SplitFile(context.Background(), inFile, outDir, span, defaultConf()); err != nil {
		return nil, err
	}
	entries, err := os.ReadDir(outDir)
	if err != nil {
		return nil, err
	}
	var out []string
	for _, e := range entries {
		if !e.IsDir() && strings.HasSuffix(strings.ToLower(e.Name()), ".pdf") {
			out = append(out, filepath.Join(outDir, e.Name()))
		}
	}
	return out, nil
}

func ExtractPages(inFile, outFile string, pageSelection []string) error {
	return api.TrimFile(context.Background(), inFile, outFile, pageSelection, defaultConf())
}

func RemovePages(inFile, outFile string, pageSelection []string) error {
	return api.RemovePagesFile(context.Background(), inFile, outFile, pageSelection, defaultConf())
}

func RotatePages(inFile, outFile string, degrees int, pageSelection []string) error {
	return api.RotateFile(context.Background(), inFile, outFile, degrees, pageSelection, defaultConf())
}

func CropPages(inFile, outFile, boxSpec string, pageSelection []string) error {
	box, err := api.Box(boxSpec, types.POINTS)
	if err != nil {
		return err
	}
	return api.CropFile(context.Background(), inFile, outFile, pageSelection, box, defaultConf())
}

func CreateNUpPDF(inFile, outFile string, n int, border bool) error {
	borderVal := "on"
	if !border {
		borderVal = "off"
	}
	desc := fmt.Sprintf("form:Letter, border:%s, margin:18", borderVal)
	conf := defaultConf()
	nup, err := api.PDFNUpConfig(n, desc, conf)
	if err != nil {
		return err
	}
	return api.NUpFile(context.Background(), []string{inFile}, outFile, nil, nup, conf)
}

func CreateBookletPDF(inFile, outFile string, border bool) error {
	borderVal := "on"
	if !border {
		borderVal = "off"
	}
	desc := fmt.Sprintf("form:Letter, border:%s", borderVal)
	conf := defaultConf()
	nup, err := api.PDFBookletConfig(2, desc, conf)
	if err != nil {
		return err
	}
	return api.BookletFile(context.Background(), []string{inFile}, outFile, nil, nup, conf)
}

func AddTextWatermark(inFile, outFile, text string, opacity float64, rotation float64, fontSize int, fillColorHex string, onTop bool, selectedPages []string) error {
	if fontSize <= 0 {
		fontSize = 42
	}
	if opacity <= 0 || opacity > 1 {
		opacity = 0.28
	}
	if !strings.HasPrefix(fillColorHex, "#") {
		fillColorHex = "#DC2626"
	}
	desc := fmt.Sprintf("font:Helvetica-Bold, points:%d, fillc:%s, op:%.2f, rot:%.1f, scalefactor:0.75 rel", fontSize, fillColorHex, opacity, rotation)
	conf := defaultConf()
	wm, err := pdfcpu.ParseTextWatermarkDetails(context.Background(), text, desc, onTop, types.POINTS, conf)
	if err != nil {
		return err
	}
	return api.AddWatermarksFile(context.Background(), inFile, outFile, selectedPages, wm, conf)
}

func AddBatesStamp(inFile, outFile, prefix string, startNumber int, position string, selectedPages []string) error {
	if position == "" {
		position = "br"
	}
	label := fmt.Sprintf("%s%%p", prefix)
	desc := fmt.Sprintf("font:Courier-Bold, points:10, pos:%s, off: -18 18, scale:1.0 abs, fillc:#111827, op:1.0, rot:0", position)
	_ = startNumber
	conf := defaultConf()
	wm, err := pdfcpu.ParseTextWatermarkDetails(context.Background(), label, desc, true, types.POINTS, conf)
	if err != nil {
		return err
	}
	return api.AddWatermarksFile(context.Background(), inFile, outFile, selectedPages, wm, conf)
}

func AddQRCodeStamp(inFile, outFile, payload, position string, sizePx int, selectedPages []string) error {
	if sizePx <= 32 {
		sizePx = 220
	}
	if position == "" {
		position = "br"
	}
	pngBytes, err := qrcode.Encode(payload, qrcode.Medium, sizePx)
	if err != nil {
		return err
	}
	tmpQr, err := os.CreateTemp("", "emdoc_qr_*.png")
	if err != nil {
		return err
	}
	tmpPath := tmpQr.Name()
	defer os.Remove(tmpPath)
	if _, err := tmpQr.Write(pngBytes); err != nil {
		tmpQr.Close()
		return err
	}
	tmpQr.Close()

	conf := defaultConf()
	desc := fmt.Sprintf("pos:%s, off:-20 20, scale:0.18 rel, rot:0, op:1.0", position)
	wm, err := pdfcpu.ParseImageWatermarkDetails(context.Background(), tmpPath, desc, true, types.POINTS, conf)
	if err != nil {
		return err
	}
	return api.AddWatermarksFile(context.Background(), inFile, outFile, selectedPages, wm, conf)
}

func GenerateQRCodePNG(payload string, sizePx int) ([]byte, error) {
	if sizePx <= 32 {
		sizePx = 256
	}
	return qrcode.Encode(payload, qrcode.Medium, sizePx)
}

func EncryptAES256(inFile, outFile, userPW, ownerPW string, allowPrint, allowCopy bool) error {
	if ownerPW == "" {
		ownerPW = userPW
	}
	conf := model.NewAESConfiguration(userPW, ownerPW, 256)
	conf.ValidationMode = model.ValidationRelaxed
	if allowPrint && allowCopy {
		conf.Permissions = model.PermissionsAll
	} else if allowPrint {
		conf.Permissions = model.PermissionsPrint
	} else {
		conf.Permissions = model.PermissionsNone
	}
	return api.EncryptFile(context.Background(), inFile, outFile, conf)
}

func DecryptPDF(inFile, outFile, password string) error {
	conf := defaultConf()
	conf.UserPW = password
	conf.OwnerPW = password
	return api.DecryptFile(context.Background(), inFile, outFile, conf)
}

func OptimizeCompress(inFile, outFile string) error {
	return api.OptimizeFile(context.Background(), inFile, outFile, defaultConf(), nil)
}

func ImagesToPDF(imgFiles []string, outFile string) error {
	_ = os.Remove(outFile)
	imp, err := pdfcpu.ParseImportDetails("form:Letter, pos:c, scale:0.92", types.POINTS)
	if err != nil {
		return err
	}
	return api.ImportImagesFile(context.Background(), imgFiles, outFile, imp, defaultConf())
}

func ExtractImages(inFile, outDir string) error {
	if err := os.MkdirAll(outDir, 0755); err != nil {
		return err
	}
	return api.ExtractImagesFile(context.Background(), inFile, outDir, nil, defaultConf())
}

func UpdateProperties(inFile, outFile string, props map[string]string) error {
	return api.AddPropertiesFile(context.Background(), inFile, outFile, props, defaultConf())
}

func SanitizeProperties(inFile, outFile string) error {
	return api.RemovePropertiesFile(context.Background(), inFile, outFile, nil, defaultConf())
}

// DehyphenateAndUnwrapText joins line-wrapped hyphens ("docu-\nment" -> "document") while keeping paragraphs & bullet lists.
func DehyphenateAndUnwrapText(raw string) string {
	normalized := strings.ReplaceAll(strings.ReplaceAll(raw, "\r\n", "\n"), "\r", "\n")
	lines := strings.Split(normalized, "\n")
	var paragraphs []string
	var buf string

	for _, ln := range lines {
		trimmed := strings.TrimSpace(ln)
		if trimmed == "" {
			if buf != "" {
				paragraphs = append(paragraphs, buf)
				buf = ""
			}
			continue
		}
		isBullet := strings.HasPrefix(trimmed, "•") || strings.HasPrefix(trimmed, "- ") || strings.HasPrefix(trimmed, "* ")
		if isBullet {
			if buf != "" {
				paragraphs = append(paragraphs, buf)
			}
			buf = trimmed
			continue
		}
		if buf == "" {
			buf = trimmed
		} else if strings.HasSuffix(buf, "-") && len(buf) > 2 && len(trimmed) > 0 && trimmed[0] >= 'a' && trimmed[0] <= 'z' {
			buf = buf[:len(buf)-1] + trimmed
		} else {
			buf += " " + trimmed
		}
	}
	if buf != "" {
		paragraphs = append(paragraphs, buf)
	}
	return strings.Join(paragraphs, "\n\n")
}
