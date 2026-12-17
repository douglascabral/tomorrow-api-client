//go:build !ios

package main

import (
	"path/filepath"

	"github.com/wailsapp/wails/v3/pkg/application"
)

func configurePlatform(_ *application.Options) {}

func (s *WorkspaceService) SavePostmanExport(filename, contents string) error {
	path, err := s.app.Dialog.SaveFileWithOptions(&application.SaveFileDialogOptions{
		Title:    "Export Postman JSON",
		Filename: filepath.Base(filename),
	}).
		AddFilter("JSON files", "*.json").
		PromptForSingleSelection()
	if err != nil || path == "" {
		return err
	}
	return writePostmanExport(path, contents)
}
