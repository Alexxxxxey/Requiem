package main

import (
	"bytes"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
)

const outputMarker = ".reqtificator-output"

var outputSignature = []byte("Requiem Reqtificator output directory, schema 1\n")

// The output is a dedicated data directory. Never replace an arbitrary mod
// directory or follow a generated-file symlink into someone else's sources.
func validateOutput(out string, files map[string][]byte) (bool, error) {
	st, err := os.Lstat(out)
	if os.IsNotExist(err) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if !st.IsDir() || st.Mode()&os.ModeSymlink != 0 {
		return false, fmt.Errorf("output must be a dedicated ordinary directory: %s", out)
	}
	entries, err := os.ReadDir(out)
	if err != nil {
		return false, err
	}
	if len(entries) == 0 {
		return true, nil
	}
	marker, err := os.ReadFile(filepath.Join(out, outputMarker))
	if err != nil || !bytes.Equal(marker, outputSignature) {
		return false, fmt.Errorf("refusing to replace a non-Reqtificator directory: %s (choose a new --out directory)", out)
	}
	err = filepath.WalkDir(out, func(path string, d fs.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		relative, e := filepath.Rel(out, path)
		if e != nil {
			return e
		}
		relative = filepath.ToSlash(relative)
		if relative == "." {
			return nil
		}
		if d.Type()&os.ModeSymlink != 0 {
			return fmt.Errorf("unexpected symlink in generated output: %s", path)
		}
		if d.IsDir() {
			for name := range files {
				if strings.HasPrefix(name, relative+"/") {
					return nil
				}
			}
			return fmt.Errorf("unexpected directory in generated output: %s", path)
		}
		if relative == outputMarker || d.Name() == ".DS_Store" {
			return nil
		}
		if _, ok := files[relative]; !ok {
			return fmt.Errorf("unexpected file in generated output; preserve it elsewhere first: %s", path)
		}
		return nil
	})
	return true, err
}

func writeOutput(out string, files map[string][]byte, check bool) error {
	out = filepath.Clean(out)
	for name := range files {
		clean := filepath.ToSlash(filepath.Clean(filepath.FromSlash(name)))
		if clean != name || name == outputMarker || filepath.IsAbs(name) || strings.HasPrefix(name, "../") {
			return fmt.Errorf("invalid generated output path: %s", name)
		}
	}
	exists, err := validateOutput(out, files)
	if err != nil {
		return err
	}
	if check {
		if !exists {
			return fmt.Errorf("generated output does not exist: %s", out)
		}
		for _, name := range sortedKeys(files) {
			path := filepath.Join(out, filepath.FromSlash(name))
			actual, e := os.ReadFile(path)
			if e != nil {
				return e
			}
			if !bytes.Equal(actual, files[name]) {
				return fmt.Errorf("stale generated file: %s", path)
			}
		}
		return nil
	}
	parent := filepath.Dir(out)
	if err = os.MkdirAll(parent, 0755); err != nil {
		return err
	}
	lock := out + ".reqtificator-lock"
	if err = os.Mkdir(lock, 0700); err != nil {
		return fmt.Errorf("cannot lock output (another generator may be running): %s: %w", lock, err)
	}
	defer os.Remove(lock)
	// Recheck after taking the lock, before preparing any replacement.
	exists, err = validateOutput(out, files)
	if err != nil {
		return err
	}
	stage, err := os.MkdirTemp(parent, ".reqtificator-stage-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(stage)
	for _, name := range sortedKeys(files) {
		path := filepath.Join(stage, filepath.FromSlash(name))
		if err = os.MkdirAll(filepath.Dir(path), 0755); err != nil {
			return err
		}
		if err = os.WriteFile(path, files[name], 0644); err != nil {
			return err
		}
	}
	if err = os.WriteFile(filepath.Join(stage, outputMarker), outputSignature, 0644); err != nil {
		return err
	}
	backup := ""
	if exists {
		backup, err = os.MkdirTemp(parent, ".reqtificator-previous-")
		if err != nil {
			return err
		}
		if err = os.Remove(backup); err != nil {
			return err
		}
		if err = os.Rename(out, backup); err != nil {
			return err
		}
	}
	if err = os.Rename(stage, out); err != nil {
		if backup != "" {
			if restoreErr := os.Rename(backup, out); restoreErr != nil {
				return fmt.Errorf("install failed: %v; previous output remains at %s (restore failed: %v)", err, backup, restoreErr)
			}
		}
		return err
	}
	if backup != "" {
		if err = os.RemoveAll(backup); err != nil {
			return fmt.Errorf("new output installed, but previous output could not be removed at %s: %w", backup, err)
		}
	}
	return nil
}
