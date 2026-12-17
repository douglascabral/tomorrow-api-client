package main

import (
	"net/url"
	"os"
	"path/filepath"
)

// prepareSharedExport replaces the content of directory with the exported file
// and returns its file URL.
func prepareSharedExport(directory, filename, contents string) (string, error) {
	if err := os.RemoveAll(directory); err != nil {
		return "", err
	}
	if err := os.MkdirAll(directory, 0o700); err != nil {
		return "", err
	}
	path := filepath.Join(directory, filepath.Base(filename))
	if err := writePostmanExport(path, contents); err != nil {
		return "", err
	}
	return (&url.URL{Scheme: "file", Path: path}).String(), nil
}
