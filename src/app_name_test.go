package main

import (
	"os"
	"strings"
	"testing"
)

func TestEveryPlatformUsesTheApplicationName(t *testing.T) {
	const name = "Tomorrow API Client"
	if applicationName != name {
		t.Errorf("window and application name = %q, want %q", applicationName, name)
	}
	plistEntry := func(key string) string {
		return "<key>" + key + "</key>\n    <string>" + name + "</string>"
	}
	for path, entries := range map[string][]string{
		"macos/Info.plist":                    {plistEntry("CFBundleName"), plistEntry("CFBundleDisplayName")},
		"ios/Info.plist":                      {plistEntry("CFBundleDisplayName")},
		"linux/org.tomorrow.Tomorrow.desktop": {"\nName=" + name + "\n"},
		"windows/info.json":                   {`"ProductName": "` + name + `"`, `"FileDescription": "` + name + `"`},
	} {
		contents, err := os.ReadFile(path)
		if err != nil {
			t.Errorf("%s: %v", path, err)
			continue
		}
		for _, entry := range entries {
			if !strings.Contains(string(contents), entry) {
				t.Errorf("%s does not contain %q", path, entry)
			}
		}
	}
}
