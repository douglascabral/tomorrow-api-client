//go:build ios

package main

import "C"

import (
	"encoding/json"
	"log"
	"os"
	"path/filepath"

	"github.com/wailsapp/wails/v3/pkg/application"
)

// sharedExportDirectory holds the plaintext file handed to the share sheet.
var sharedExportDirectory = filepath.Join(os.TempDir(), "exports")

// WailsIOSMain is called by the Wails app delegate once UIKit has launched.
//
//export WailsIOSMain
func WailsIOSMain() {
	main()
}

func configurePlatform(options *application.Options) {
	options.DisableDefaultSignalHandler = true
	// Keep Safari Web Inspector away from decrypted workspace data.
	options.IOS.DisableInspectable = true
	// Do not keep an export from a previous session around.
	if err := os.RemoveAll(sharedExportDirectory); err != nil {
		log.Printf("could not remove previous export: %v", err)
	}
}

// SavePostmanExport opens the share sheet because iOS has no save dialog.
func (s *WorkspaceService) SavePostmanExport(filename, contents string) error {
	link, err := prepareSharedExport(sharedExportDirectory, filename, contents)
	if err != nil {
		return err
	}
	payload, err := json.Marshal(map[string]string{"url": link})
	if err != nil {
		return err
	}
	application.IOS.Share(string(payload))
	return nil
}
