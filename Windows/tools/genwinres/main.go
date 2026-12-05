package main

import (
	"bytes"
	"fmt"
	"image"
	_ "image/png"
	"os"
	"path/filepath"

	"github.com/tc-hib/winres"
	"github.com/tc-hib/winres/version"
)

type targetSpec struct {
	dir         string
	productName string
	fileDesc    string
	origName    string
}

func main() {
	iconBytes, err := os.ReadFile("internal/ui/assets/app-icon.png")
	if err != nil {
		fmt.Fprintf(os.Stderr, "failed reading app-icon.png: %v\n", err)
		os.Exit(1)
	}
	img, _, err := image.Decode(bytes.NewReader(iconBytes))
	if err != nil {
		fmt.Fprintf(os.Stderr, "failed decoding app-icon.png: %v\n", err)
		os.Exit(1)
	}

	icon, err := winres.NewIconFromResizedImage(img, nil)
	if err != nil {
		fmt.Fprintf(os.Stderr, "failed creating multi-res icon: %v\n", err)
		os.Exit(1)
	}

	// Save standalone .ico file so installer can also place EmDoc.ico in install dir
	icoOut, err := os.Create("internal/ui/assets/emdoc.ico")
	if err != nil {
		fmt.Fprintf(os.Stderr, "failed creating emdoc.ico: %v\n", err)
		os.Exit(1)
	}
	if err := icon.SaveICO(icoOut); err != nil {
		icoOut.Close()
		fmt.Fprintf(os.Stderr, "failed writing emdoc.ico: %v\n", err)
		os.Exit(1)
	}
	icoOut.Close()

	targets := []targetSpec{
		{
			dir:         "cmd/emdoc",
			productName: "EmDoc PDF Workstation",
			fileDesc:    "EmDoc 2.0 — Fast 100% Offline PDF Reader, Editor & Workstation",
			origName:    "EmDoc.exe",
		},
		{
			dir:         "cmd/installer",
			productName: "EmDoc 2.0 Setup",
			fileDesc:    "EmDoc 2.0 Installer for Windows 10 & Windows 11",
			origName:    "EmDoc-Setup-2.0.0.exe",
		},
		{
			dir:         "cmd/uninstaller",
			productName: "EmDoc 2.0 Uninstaller",
			fileDesc:    "Uninstall EmDoc PDF Workstation",
			origName:    "Uninstall-EmDoc.exe",
		},
	}

	for _, t := range targets {
		if err := buildSysoForTarget(t, icon); err != nil {
			fmt.Fprintf(os.Stderr, "failed building syso for %s: %v\n", t.dir, err)
			os.Exit(1)
		}
	}
	fmt.Println("Generated emdoc.ico and Windows PE .syso resources (amd64 + arm64) successfully.")
}

func buildSysoForTarget(spec targetSpec, icon *winres.Icon) error {
	rs := &winres.ResourceSet{}
	if err := rs.SetIcon(winres.Name("APP"), icon); err != nil {
		return err
	}

	rs.SetManifest(winres.AppManifest{
		Description:                       spec.fileDesc,
		Compatibility:                     winres.Win10AndAbove,
		ExecutionLevel:                    winres.AsInvoker,
		DPIAwareness:                      winres.DPIPerMonitorV2,
		UseCommonControlsV6:               true,
		LongPathAware:                     true,
		HighResolutionScrollingAware:      true,
		UltraHighResolutionScrollingAware: true,
	})

	vi := version.Info{}
	vi.SetFileVersion("2.0.0.0")
	vi.SetProductVersion("2.0.0.0")
	_ = vi.Set(version.LangDefault, version.CompanyName, "EmDoc Enterprise")
	_ = vi.Set(version.LangDefault, version.FileDescription, spec.fileDesc)
	_ = vi.Set(version.LangDefault, version.FileVersion, "2.0.0.0")
	_ = vi.Set(version.LangDefault, version.InternalName, spec.productName)
	_ = vi.Set(version.LangDefault, version.LegalCopyright, "Copyright © 2026 EmDoc Project. All rights reserved.")
	_ = vi.Set(version.LangDefault, version.OriginalFilename, spec.origName)
	_ = vi.Set(version.LangDefault, version.ProductName, spec.productName)
	_ = vi.Set(version.LangDefault, version.ProductVersion, "2.0.0")
	rs.SetVersionInfo(vi)

	archs := []struct {
		suffix string
		arch   winres.Arch
	}{
		{"amd64", winres.ArchAMD64},
		{"arm64", winres.ArchARM64},
	}

	for _, a := range archs {
		outPath := filepath.Join(spec.dir, fmt.Sprintf("rsrc_windows_%s.syso", a.suffix))
		f, err := os.Create(outPath)
		if err != nil {
			return err
		}
		if err := rs.WriteObject(f, a.arch); err != nil {
			f.Close()
			return err
		}
		f.Close()
	}
	return nil
}
