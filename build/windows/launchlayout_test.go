package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func fixture(t *testing.T, n, volumes int) (string, layout) {
	t.Helper()
	d := filepath.Join(t.TempDir(), "展馆测试", "Data")
	if err := os.MkdirAll(d, 0700); err != nil {
		t.Fatal(err)
	}
	t0 := layout{1, volumes, n, map[string]int64{}}
	for i, name := range required(n) {
		data := []byte(strings.Repeat("P", i+17))
		t0.Size[name] = int64(len(data))
		if err := os.WriteFile(filepath.Join(d, name), data, 0600); err != nil {
			t.Fatal(err)
		}
	}
	raw, _ := json.Marshal(t0)
	if err := os.WriteFile(filepath.Join(d, layoutFile), raw, 0600); err != nil {
		t.Fatal(err)
	}
	return d, t0
}
func TestFourrunCompleteThenMissingAndTruncated(t *testing.T) {
	d, _ := fixture(t, 4, 4)
	if r := checkData(d); r != "" {
		t.Fatal(r)
	}
	if err := os.Remove(filepath.Join(d, "Collection-04.pck")); err != nil {
		t.Fatal(err)
	}
	if err := os.Truncate(filepath.Join(d, "Collection-03.pck"), 1); err != nil {
		t.Fatal(err)
	}
	r := checkData(d)
	if !strings.Contains(r, "Data\\Collection-04.pck") || !strings.Contains(r, "Data\\Collection-03.pck") || !strings.Contains(r, "全部 4 份") || strings.Contains(r, "Run-01 和 Run-02") {
		t.Fatal(r)
	}
}
func TestNoLegacyTwoVolumeGuess(t *testing.T) {
	d := t.TempDir()
	r := checkData(d)
	if !strings.Contains(r, layoutFile) || !strings.Contains(r, "全部 Run") || strings.Contains(r, "4 份") {
		t.Fatal(r)
	}
}
func TestFuturePackCountMatchesActualVolumes(t *testing.T) {
	d, _ := fixture(t, 5, 6)
	if err := os.Remove(filepath.Join(d, "Collection-05.pck")); err != nil {
		t.Fatal(err)
	}
	r := checkData(d)
	if !strings.Contains(r, "全部 6 份") || !strings.Contains(r, "Collection-05.pck") {
		t.Fatal(r)
	}
}
func TestCorruptManifest(t *testing.T) {
	d := t.TempDir()
	if err := os.WriteFile(filepath.Join(d, layoutFile), []byte("{\"schema\":1,\"run_volumes\":4}"), 0600); err != nil {
		t.Fatal(err)
	}
	if r := checkData(d); !strings.Contains(r, "清单损坏") {
		t.Fatal(r)
	}
}
