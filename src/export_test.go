package main

import (
	"net/url"
	"os"
	"path/filepath"
	"testing"
)

func TestPrepareSharedExportKeepsOnlyTheLatestFile(t *testing.T) {
	directory := filepath.Join(t.TempDir(), "exports")
	if _, err := prepareSharedExport(directory, "first.json", `{}`); err != nil {
		t.Fatal(err)
	}
	link, err := prepareSharedExport(directory, "../My API.postman_collection.json", `{"item":[]}`)
	if err != nil {
		t.Fatal(err)
	}
	parsed, err := url.Parse(link)
	if err != nil || parsed.Scheme != "file" {
		t.Fatalf("link %q is not a file URL: %v", link, err)
	}
	want := filepath.Join(directory, "My API.postman_collection.json")
	if parsed.Path != want {
		t.Fatalf("path = %q, want %q", parsed.Path, want)
	}
	contents, err := os.ReadFile(want)
	if err != nil || string(contents) != `{"item":[]}` {
		t.Fatalf("contents = %q, err = %v", contents, err)
	}
	entries, err := os.ReadDir(directory)
	if err != nil || len(entries) != 1 {
		t.Fatalf("entries = %v, err = %v, want only the latest export", entries, err)
	}
}
