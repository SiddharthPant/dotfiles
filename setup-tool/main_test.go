package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

// TestLoadFiles checks platform folders, folder sources, variables and tool names.
func TestLoadFiles(t *testing.T) {
	dir, home := t.TempDir(), t.TempDir()
	t.Setenv("SETUP_TOOL_TEST_HOME", home)
	write := func(path, data string) {
		t.Helper()
		path = filepath.Join(dir, path)
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(data), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	for _, path := range []string{"app/common/a.conf", "app/posix/themes/dark.conf", "app/posix/themes/sub/light.conf", "app/windows/b.conf", "other/common/c.conf"} {
		write(path, "")
	}
	write("app/manifest.json", `{
		"destinationRoot": "$SETUP_TOOL_TEST_HOME",
		"files": [
			{"source": "common/a.conf", "destination": "a.conf"},
			{"source": "posix/themes", "destination": ".config/themes"},
			{"source": "windows/b.conf", "destination": "$WINDOWS_ONLY_VARIABLE/b.conf"}
		]
	}`)
	write("other/manifest.json", `{
		"destinationRoot": "$SETUP_TOOL_TEST_HOME",
		"files": [{"source": "common/c.conf", "destination": "c.conf"}]
	}`)

	load := func(names ...string) []string {
		t.Helper()
		files, err := loadFiles(dir, names, "linux")
		if err != nil {
			t.Fatal(err)
		}
		var got []string
		for _, f := range files {
			src, _ := filepath.Rel(dir, f.repo)
			dst, _ := filepath.Rel(home, f.home)
			got = append(got, filepath.ToSlash(src)+" -> "+filepath.ToSlash(dst))
		}
		slices.Sort(got)
		return got
	}
	want := []string{
		"app/common/a.conf -> a.conf",
		"app/posix/themes/dark.conf -> .config/themes/dark.conf",
		"app/posix/themes/sub/light.conf -> .config/themes/sub/light.conf",
		"other/common/c.conf -> c.conf",
	}
	if got := load(); !slices.Equal(got, want) {
		t.Errorf("every tool: got %q\nwant %q", got, want)
	}
	if got := load("app"); !slices.Equal(got, want[:3]) {
		t.Errorf("one tool: got %q\nwant %q", got, want[:3])
	}

	if _, err := loadFiles(dir, []string{"nope"}, "linux"); err == nil {
		t.Error("an unknown tool name should fail")
	}
	if _, err := loadFiles(dir, nil, "windows"); err == nil || !strings.Contains(err.Error(), "$WINDOWS_ONLY_VARIABLE is not set") {
		t.Errorf("an unset variable should fail where its entry applies, got %v", err)
	}

	write(filepath.Join("installed", "a.conf"), "")
	write(filepath.Join("installed", ".config/themes/dark.conf"), "changed")
	t.Setenv("SETUP_TOOL_TEST_HOME", filepath.Join(dir, "installed"))
	t.Chdir(dir)
	files, err := loadFiles(".", []string{"app"}, allSystems)
	if err != nil {
		t.Fatal(err)
	}
	var out strings.Builder
	if err := listFiles(&out, files, "linux", statusFilter{}); err != nil {
		t.Fatal(err)
	}
	rows := []string{
		"SOURCE STATUS GROUP SYSTEMS DESTINATION",
		"app/common/a.conf synced common linux, macos, windows, wsl $SETUP_TOOL_TEST_HOME/a.conf",
		"app/posix/themes/dark.conf changed posix linux, macos, wsl $SETUP_TOOL_TEST_HOME/.config/themes/dark.conf",
		"app/posix/themes/sub/light.conf missing posix linux, macos, wsl $SETUP_TOOL_TEST_HOME/.config/themes/sub/light.conf",
		"app/windows/b.conf n/a windows windows $WINDOWS_ONLY_VARIABLE/b.conf",
	}
	if !slices.Equal(strings.Fields(out.String()), strings.Fields(strings.Join(rows, "\n"))) {
		t.Errorf("unexpected listing for app:\n%s", out.String())
	}
	out.Reset()
	if err := listFiles(&out, files, "linux", statusFilter{include: []string{"changed", "missing"}}); err != nil {
		t.Fatal(err)
	}
	wantRows := strings.Join([]string{rows[0], rows[2], rows[3]}, "\n")
	if !slices.Equal(strings.Fields(out.String()), strings.Fields(wantRows)) {
		t.Errorf("unexpected filtered listing:\n%s", out.String())
	}
}

func TestParseListArgs(t *testing.T) {
	names, statuses, err := parseListArgs([]string{"--status", "changed,missing", "pi", "--status=error", "zed"})
	if err != nil || !slices.Equal(names, []string{"pi", "zed"}) || !slices.Equal(statuses.include, []string{"changed", "missing", "error"}) {
		t.Fatalf("names %v, statuses %v, error %v", names, statuses, err)
	}
	for _, args := range [][]string{{"--status"}, {"--status="}, {"--status", "synced,unknown"}, {"--exclude-status"}, {"--exclude-status="}, {"--exclude-status=unknown"}} {
		if _, _, err := parseListArgs(args); err == nil {
			t.Errorf("expected an error for %v", args)
		}
	}
}

func TestExcludeStatus(t *testing.T) {
	names, filter, err := parseListArgs([]string{"--exclude-status", "synced,n/a", "pi", "--exclude-status=error"})
	if err != nil || !slices.Equal(names, []string{"pi"}) || filter.matches("synced") || filter.matches("n/a") || filter.matches("error") || !filter.matches("missing") {
		t.Fatalf("names %v, filter %v, error %v", names, filter, err)
	}
	_, filter, err = parseListArgs([]string{"--exclude-status=missing", "--status", "changed,missing"})
	if err != nil || filter.matches("missing") || !filter.matches("changed") || filter.matches("synced") {
		t.Fatalf("combined filter %v, error %v", filter, err)
	}
}

// TestSyncFile walks one file through diff, install, an unchanged install and a pull back.
func TestSyncFile(t *testing.T) {
	dir := t.TempDir()
	repo, home := filepath.Join(dir, "repo.sh"), filepath.Join(dir, "home", "bin", "script.sh")
	if err := os.WriteFile(repo, []byte("echo hi\n"), 0o755); err != nil {
		t.Fatal(err)
	}
	for _, step := range []struct{ cmd, want string }{
		{"diff", "new "},
		{"install", "copied "},
		{"install", "same "},
	} {
		if out, err := (file{}).sync(step.cmd, repo, home); err != nil || !strings.HasPrefix(out, step.want) {
			t.Fatalf("%s: got %q, %v; want a line starting %q", step.cmd, out, err, step.want)
		}
	}
	if info, err := os.Stat(home); err != nil || info.Mode().Perm()&0o100 == 0 {
		t.Errorf("the copy should stay executable: %v, %v", info, err)
	}
	if out, err := (file{}).sync("diff", repo, home); err != nil || out != "" {
		t.Fatalf("diff should be silent for matching files, got %q, %v", out, err)
	}

	if err := os.WriteFile(home, []byte("echo bye\n"), 0o755); err != nil {
		t.Fatal(err)
	}
	if out, err := (file{}).sync("diff", repo, home); err != nil || !strings.Contains(out, "\n-echo bye\n+echo hi\n") {
		t.Fatalf("diff: %q, %v", out, err)
	}
	if out, err := (file{}).sync("pull", home, repo); err != nil || !strings.HasPrefix(out, "copied ") {
		t.Fatalf("pull: %q, %v", out, err)
	}
	if data, _ := os.ReadFile(repo); string(data) != "echo bye\n" {
		t.Errorf("pull should update the repo file, got %q", data)
	}
}

// TestRenderDiffDeletedComment checks that a deleted "-- comment" line, which starts with "---"
// like a file header, is still colored as a deletion.
func TestRenderDiffDeletedComment(t *testing.T) {
	useColor = true
	t.Cleanup(func() { useColor = false })
	out := renderDiff("home", "repo", "a\n-- note\n", "a\n")
	if !strings.Contains(out, "\x1b["+red+"m--- note") {
		t.Errorf("deleted comment is not colored as a deletion:\n%q", out)
	}
}

func TestStatusLocalSettings(t *testing.T) {
	t.Chdir(t.TempDir())
	for _, tc := range []struct {
		f                file
		repo, home, want string
	}{
		{file{ignoreFields: []string{"device"}}, `{"theme":"dark"}`, `{"theme":"dark","device":"mine"}`, "synced"},
		{file{mergeTOML: true}, "model='a'", "model='a'\n[local]\nx=1", "synced"},
		{file{mergeTOML: true}, "model='a'", "model='b'\n[local]\nx=1", "changed"},
		{file{mergeTOML: true}, "model='a'", "[invalid", "error"},
	} {
		f := tc.f
		f.repo, f.home, f.platform = "repo", "home", "common"
		for path, data := range map[string]string{f.repo: tc.repo, f.home: tc.home} {
			if err := os.WriteFile(path, []byte(data), 0o600); err != nil {
				t.Fatal(err)
			}
		}
		if got := f.status("linux"); got != tc.want {
			t.Errorf("status for %q: got %s, want %s", tc.home, got, tc.want)
		}
		if data, err := os.ReadFile(f.home); err != nil || string(data) != tc.home {
			t.Fatalf("status changed the home file: %q, %v", data, err)
		}
	}
}
