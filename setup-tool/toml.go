package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/pelletier/go-toml/v2"
)

type table = map[string]any

// The repo defines the keys we own. New settings created by the app stay local
// until added to the repo explicitly, even inside tables shared with the app.
func syncTOML(cmd, src, dst string, data, old []byte) ([]byte, []byte, error) {
	source, target := table{}, table{}
	if err := toml.Unmarshal(data, &source); err != nil {
		return nil, nil, fmt.Errorf("%s: invalid TOML", src)
	}
	if err := toml.Unmarshal(old, &target); err != nil {
		return nil, nil, fmt.Errorf("%s: invalid TOML", dst)
	}
	repo, local := source, target
	if cmd == "pull" {
		repo, local = target, source
	}
	var before []byte
	if cmd != "diff" {
		var err error
		before, err = toml.Marshal(target)
		if err != nil {
			return nil, nil, err
		}
	}
	current, err := mergeKeys(cmd, repo, local)
	if err != nil {
		return nil, nil, err
	}
	if cmd == "diff" {
		before, err = toml.Marshal(current)
		if err != nil {
			return nil, nil, err
		}
		target = repo
	}
	after, err := toml.Marshal(target)
	return after, before, err
}

func mergeKeys(cmd string, repo, local table) (table, error) {
	current := table{}
	for key, want := range repo {
		have, exists := local[key]
		sub, nested := want.(table)
		installed, isTable := have.(table)
		if exists && nested != isTable {
			return nil, fmt.Errorf("incompatible TOML table at %q", key)
		}
		if nested {
			if !exists {
				installed = table{}
			}
			visible, err := mergeKeys(cmd, sub, installed)
			if err != nil {
				return nil, err
			}
			if exists {
				current[key] = visible
			}
			if cmd == "install" {
				local[key] = installed
			}
			continue
		}
		if path, ok := want.(string); ok && strings.HasPrefix(path, "$HOME/") {
			home, err := os.UserHomeDir()
			if err != nil {
				return nil, err
			}
			want = filepath.Join(home, filepath.FromSlash(path[len("$HOME/"):]))
			if have == want {
				have = path
			} else if exists && cmd == "pull" {
				return nil, fmt.Errorf("cannot pull machine-specific path for %q", key)
			}
		}
		if exists {
			current[key] = have
			if cmd == "pull" {
				repo[key] = have
			}
		}
		if cmd == "install" {
			local[key] = want
		}
	}
	return current, nil
}
