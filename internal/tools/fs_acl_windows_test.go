//go:build windows

package tools

import (
	"context"
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func aclUser(t *testing.T) string {
	t.Helper()
	if _, err := exec.LookPath("icacls"); err != nil {
		t.Skip("icacls not available")
	}
	user := os.Getenv("USERNAME")
	if user == "" {
		t.Skip("USERNAME not set")
	}
	if domain := os.Getenv("USERDOMAIN"); domain != "" {
		user = domain + `\` + user
	}
	return user
}

// denyACL 用真实 ACL 拒绝权限；cleanup 必须恢复，否则临时目录删不掉。
func denyACL(t *testing.T, path, user, perm string) {
	t.Helper()
	out, err := exec.Command("icacls", path, "/deny", user+":"+perm).CombinedOutput()
	if err != nil {
		t.Skipf("icacls deny unavailable: %v: %s", err, out)
	}
	t.Cleanup(func() {
		out, err := exec.Command("icacls", path, "/remove:d", user).CombinedOutput()
		if err != nil {
			t.Errorf("reset ACL: %v: %s", err, out)
		}
	})
}

func TestReadFilePermissionDenied(t *testing.T) {
	root := t.TempDir()
	path := filepath.Join(root, "locked.txt")
	if err := os.WriteFile(path, []byte("secret\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	denyACL(t, path, aclUser(t), "(R)")

	sb, err := Open(root)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = sb.Close() }()

	res, err := NewReadFileTool(sb, NewReadGuard()).Run(context.Background(), json.RawMessage(`{"path":"locked.txt"}`))
	if err != nil {
		t.Fatal(err)
	}
	if res.OK {
		t.Fatal("read should fail under deny-read ACL")
	}
	if !strings.Contains(res.Output, "HB-IO-001") {
		t.Fatalf("permission error lacks actionable advice: %s", res.Output)
	}
}

func TestWriteFilePermissionDenied(t *testing.T) {
	root := t.TempDir()
	denied := filepath.Join(root, "denied")
	if err := os.MkdirAll(denied, 0o755); err != nil {
		t.Fatal(err)
	}
	denyACL(t, denied, aclUser(t), "(W)")

	sb, err := Open(root)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = sb.Close() }()

	res, err := NewWriteFileTool(sb, NewReadGuard()).Run(context.Background(),
		json.RawMessage(`{"path":"denied/a.txt","content":"x"}`))
	if err != nil {
		t.Fatal(err)
	}
	if res.OK {
		t.Fatal("write should fail under deny-write ACL")
	}
	if !strings.Contains(res.Output, "HB-IO-001") {
		t.Fatalf("permission error lacks actionable advice: %s", res.Output)
	}
}
