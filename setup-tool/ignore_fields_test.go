package main

import (
	"encoding/json/jsontext"
	"os"
	"strings"
	"testing"
)

func TestIgnoreFieldsRoundTrip(t *testing.T) {
	t.Chdir(t.TempDir())
	const repo, home = "tools/app/common/settings.json", "home/settings.json"
	if err := os.MkdirAll("tools/app/common", 0o755); err != nil {
		t.Fatal(err)
	}
	write := func(path, data string) {
		t.Helper()
		if err := os.WriteFile(path, []byte(data), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	check := func(path, want string) {
		t.Helper()
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		got := jsontext.Value(data)
		if err := got.Canonicalize(); err != nil || string(got) != want {
			t.Fatalf("%s: got %s, want %s (error: %v)", path, got, want, err)
		}
	}
	sync := func(cmd string) {
		t.Helper()
		if err := run([]string{cmd, "app"}); err != nil {
			t.Fatal(err)
		}
	}
	write("tools/app/manifest.json", `{
		"destinationRoot": "home",
		"files": [{"source":"common/settings.json","destination":"settings.json","ignoreFields":["deviceId","local.name"]}]
	}`)

	write(repo, `{"deviceId":"foreign","local.name":false,"theme":"dark"}`)
	sync("install")
	check(home, `{"theme":"dark"}`)

	write(home, `{"deviceId":"mine","local.name":{"n":1},"theme":"light"}`)
	sync("install")
	check(home, `{"deviceId":"mine","local.name":{"n":1},"theme":"dark"}`)

	const edited = `{"deviceId":"mine","local":{"name":"shared"},"local.name":null,"theme":"light"}`
	write(home, edited)
	sync("pull")
	check(repo, `{"local":{"name":"shared"},"theme":"light"}`)
	check(home, edited)
}

func TestIgnoreFieldsDiff(t *testing.T) {
	t.Chdir(t.TempDir())
	write := func(path, data string) {
		t.Helper()
		if err := os.WriteFile(path, []byte(data), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	write("repo", `{"limit":9007199254740993,"deviceId":"foreign"}`)
	write("home", `{"\u0064eviceId":"private", "limit":9007199254740992}`)
	out, err := (file{ignoreFields: []string{"deviceId"}}).sync("diff", "repo", "home")
	if err != nil || strings.Contains(out, "private") || strings.Contains(out, "foreign") ||
		strings.Contains(out, "deviceId") || !strings.Contains(out, "9007199254740993") ||
		!strings.Contains(out, "9007199254740992") {
		t.Fatalf("expected only the changed limit, got %q (%v)", out, err)
	}

	write("repo", "{\n  \"limit\": 9007199254740992\n}\n")
	if out, err := (file{ignoreFields: []string{"deviceId"}}).sync("diff", "repo", "home"); err != nil || out != "" {
		t.Fatalf("diff should be silent for local-only differences: %q (%v)", out, err)
	}
	for _, cmd := range []string{"install", "pull"} {
		src, dst := "repo", "home"
		if cmd == "pull" {
			src, dst = dst, src
		}
		if out, err := (file{ignoreFields: []string{"deviceId"}}).sync(cmd, src, dst); err != nil || !strings.HasPrefix(out, "same ") {
			t.Fatalf("%s should ignore local-only differences: %q (%v)", cmd, out, err)
		}
	}
}

func TestIgnoreFieldsInvalidJSON(t *testing.T) {
	t.Chdir(t.TempDir())
	for _, invalid := range []string{"", "null", "[]", `{"deviceId":"private","deviceId":1}`, `{"deviceId":"private"`, "{} {}"} {
		if err := os.WriteFile("home", []byte(invalid), 0o600); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile("repo", []byte("{}"), 0o644); err != nil {
			t.Fatal(err)
		}
		for _, cmd := range []string{"diff", "install", "pull"} {
			src, dst := "repo", "home"
			if cmd == "pull" {
				src, dst = dst, src
			}
			out, err := (file{ignoreFields: []string{"deviceId"}}).sync(cmd, src, dst)
			if err == nil || out != "" || strings.Contains(err.Error(), "private") {
				t.Fatalf("%s must fail without displaying file contents: %q (%v)", cmd, out, err)
			}
		}
		for path, want := range map[string]string{"home": invalid, "repo": "{}"} {
			if got, err := os.ReadFile(path); err != nil || string(got) != want {
				t.Fatalf("%s was changed on error", path)
			}
		}
	}
}
