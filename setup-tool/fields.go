package main

import (
	"bytes"
	"encoding/json/jsontext"
	"fmt"
	"slices"
)

// syncJSON always drops ignored fields from the source. Only the existing
// installation may supply their values. Diff never sees either copy.
func syncJSON(cmd, src, dst string, data, old []byte, fields []string) ([]byte, []byte, error) {
	shared, _, err := splitFields(src, data, fields)
	if err != nil {
		return nil, nil, err
	}
	var current, local [][]byte
	if old != nil {
		current, local, err = splitFields(dst, old, fields)
		if err != nil {
			return nil, nil, err
		}
	}
	if cmd == "install" {
		shared = append(shared, local...)
	}
	// On pull, include stale repo fields in the comparison so they get removed.
	if cmd != "diff" {
		current = append(current, local...)
	}
	want, err := formatObject(shared)
	if err != nil {
		return nil, nil, err
	}
	have, err := formatObject(current)
	return want, have, err
}

// Keep the source order and raw values, including numbers too large for float64.
func splitFields(path string, data jsontext.Value, fields []string) (shared, local [][]byte, err error) {
	invalid := fmt.Errorf("%s: ignoreFields requires a valid JSON object with unique keys", path)
	if data.Kind() != '{' || !data.IsValid() {
		return nil, nil, invalid
	}
	d := jsontext.NewDecoder(bytes.NewReader(data))
	if _, err := d.ReadToken(); err != nil {
		return nil, nil, invalid
	}
	for d.PeekKind() == '"' {
		start := d.InputOffset()
		key, err := d.ReadToken()
		if err != nil {
			return nil, nil, invalid
		}
		ignored := slices.Contains(fields, key.String())
		if err := d.SkipValue(); err != nil {
			return nil, nil, invalid
		}
		member := bytes.TrimLeft(data[start:d.InputOffset()], ", \n\r\t")
		if ignored {
			local = append(local, member)
		} else {
			shared = append(shared, member)
		}
	}
	return shared, local, nil
}

func formatObject(members [][]byte) ([]byte, error) {
	obj := append([]byte{'{'}, bytes.Join(members, []byte(","))...)
	return jsontext.AppendFormat(nil, append(obj, '}'), jsontext.WithIndent("  "))
}
