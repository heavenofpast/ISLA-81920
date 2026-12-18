package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

const layoutFile = "ISLA-volume-layout.json"

type layout struct {
	Schema  int              `json:"schema"`
	Volumes int              `json:"run_volumes"`
	Count   int              `json:"collections"`
	Size    map[string]int64 `json:"expected_bytes"`
}

func required(count int) []string {
	files := []string{"Museum.exe", "Museum.pck", "Collection.pck"}
	for i := 2; i <= count; i++ {
		files = append(files, fmt.Sprintf("Collection-%02d.pck", i))
	}
	return files
}

func readLayout(dir string) (layout, error) {
	var t layout
	p := filepath.Join(dir, layoutFile)
	info, err := os.Stat(p)
	if err != nil || !info.Mode().IsRegular() || info.Size() <= 0 || info.Size() > 8192 {
		return t, fmt.Errorf("缺少或无法读取 Data\\%s。", layoutFile)
	}
	raw, err := os.ReadFile(p)
	if err != nil || json.Unmarshal(raw, &t) != nil || t.Schema != 1 || t.Count < 1 || t.Count > 64 || t.Volumes < 1 || t.Volumes > t.Count+1 || len(t.Size) != len(required(t.Count)) {
		return layout{}, fmt.Errorf("Data\\%s 的分卷清单损坏。", layoutFile)
	}
	for _, name := range required(t.Count) {
		if t.Size[name] <= 0 {
			return layout{}, fmt.Errorf("Data\\%s 的分卷清单不完整。", layoutFile)
		}
	}
	return t, nil
}

func missingFiles(dir string, t layout) []string {
	var missing []string
	for _, name := range required(t.Count) {
		info, err := os.Stat(filepath.Join(dir, name))
		if err != nil || !info.Mode().IsRegular() || info.Size() != t.Size[name] {
			missing = append(missing, "Data\\"+name)
		}
	}
	return missing
}

func recovery(volumes int) string {
	if volumes == 0 {
		return "请把全部 Run 压缩包解压到同一个文件夹。保留 Data 文件夹，再双击 ISLA-81920.exe。"
	}
	return fmt.Sprintf("请把全部 %d 份 Run 压缩包解压到同一个文件夹。保留 Data 文件夹，再双击 ISLA-81920.exe。", volumes)
}

func checkData(dir string) string {
	t, err := readLayout(dir)
	if err != nil {
		return err.Error() + "\n\n" + recovery(0)
	}
	if m := missingFiles(dir, t); len(m) > 0 {
		return "下列展馆文件缺失或没有解压完整：\n" + strings.Join(m, "\n") + "\n\n" + recovery(t.Volumes)
	}
	return ""
}
