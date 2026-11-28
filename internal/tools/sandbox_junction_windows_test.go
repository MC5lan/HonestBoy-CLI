//go:build windows

package tools

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

// Junction 不需要管理员权限，正好补上 Windows 上 symlink 测试被跳过的缺口。
func TestSandboxJunctionEscape(t *testing.T) {
	sb, root := newTempSandbox(t)
	outside := t.TempDir()
	if err := os.WriteFile(filepath.Join(outside, "secret.txt"), []byte("outside-secret"), 0o600); err != nil {
		t.Fatal(err)
	}

	link := filepath.Join(root, "link")
	out, err := exec.Command("cmd", "/c", "mklink", "/J", link, outside).CombinedOutput()
	if err != nil {
		t.Skipf("junction creation failed: %v: %s", err, out)
	}
	if _, err := sb.ReadFile(filepath.Join("link", "secret.txt")); err == nil {
		t.Fatal("junction escape must be rejected by os.Root")
	}
}
