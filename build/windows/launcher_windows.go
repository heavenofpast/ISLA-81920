package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"unsafe"
)

func fail(msg string) {
	title, _ := syscall.UTF16PtrFromString("艾拉展馆 · 81920")
	message, _ := syscall.UTF16PtrFromString(msg)
	user32 := syscall.NewLazyDLL("user32.dll")
	user32.NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(message)), uintptr(unsafe.Pointer(title)), 0x10)
	os.Exit(2)
}

func main() {
	exe, err := os.Executable()
	if err != nil {
		fail("找不到展馆所在的文件夹。\n" + err.Error())
		return
	}
	data := filepath.Join(filepath.Dir(exe), "Data")
	if problem := checkData(data); problem != "" {
		fail(problem)
		return
	}
	cmd := exec.Command(filepath.Join(data, "Museum.exe"))
	cmd.Dir = data
	if err := cmd.Start(); err != nil {
		fail("无法打开展馆。\n" + err.Error())
		return
	}
	_ = cmd.Process.Release()
}
