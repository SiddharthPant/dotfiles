package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/pelletier/go-toml/v2"
)

func TestMergeTOML(t *testing.T) {
	t.Chdir(t.TempDir())
	const repo = "config.toml"
	const home = "local.toml"
	const shared = "model = 'a'\n[mcp.footer]\ncommand = '$HOME/.codex/footer'\n"
	write := func(path, content string) {
		t.Helper()
		if err := os.WriteFile(path, []byte(content), 0600); err != nil {
			t.Fatal(err)
		}
	}
	read := func(path string) table {
		t.Helper()
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		var values table
		if err := toml.Unmarshal(data, &values); err != nil {
			t.Fatal(err)
		}
		return values
	}
	f := file{mergeTOML: true}
	write(repo, shared)
	if _, err := f.sync("install", repo, home); err != nil {
		t.Fatal(err)
	}
	dir, err := os.UserHomeDir()
	if err != nil {
		t.Fatal(err)
	}
	if cmd := read(home)["mcp"].(table)["footer"].(table)["command"]; cmd != filepath.Join(dir, ".codex", "footer") {
		t.Fatalf("wrong command %v", cmd)
	}
	write(home, "model = 'b'\n[mcp.footer]\nlocal = 'private'\n[mcp.other]\ntoken = 'secret'\n")
	if out, err := f.sync("diff", repo, home); err != nil || strings.Contains(out, "private") || strings.Contains(out, "secret") || !strings.Contains(out, "model") {
		t.Fatalf("diff: %s %v", out, err)
	}
	if _, err := f.sync("pull", home, repo); err != nil {
		t.Fatal(err)
	}
	got := read(repo)
	if got["model"] != "b" || len(got["mcp"].(table)) != 1 || len(got["mcp"].(table)["footer"].(table)) != 1 {
		t.Fatalf("pull: %v", got)
	}
	if _, err := f.sync("install", repo, home); err != nil {
		t.Fatal(err)
	}
	mcp := read(home)["mcp"].(table)
	if mcp["footer"].(table)["local"] != "private" || mcp["other"].(table)["token"] != "secret" {
		t.Fatalf("lost local fields: %v", mcp)
	}
	if out, err := f.sync("diff", repo, home); err != nil || out != "" {
		t.Fatalf("diff after install: %s %v", out, err)
	}
	for _, invalid := range []string{"[invalid", "mcp = 'private'"} {
		write(home, invalid)
		if _, err := f.sync("install", repo, home); err == nil {
			t.Fatal("accepted incompatible TOML")
		}
	}
}
