package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

// Private ENCH records are declared by existing Requiem LOAD owners, not
// necessarily serialized in a source plugin. Verify their registration and
// snapshot those same installed source files along with the policy inputs.
func installedLoadOwners(root string) (map[string]bool, map[string]string, error) {
	owners, hashes := map[string]bool{}, map[string]string{}
	manifest := filepath.Join(root, "Requiem.omwscripts")
	data, err := os.ReadFile(manifest)
	if err != nil {
		return nil, nil, err
	}
	digest := sha256.Sum256(data)
	hashes[manifest] = hex.EncodeToString(digest[:])
	scanner := bufio.NewScanner(bytes.NewReader(data))
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if !strings.HasPrefix(line, "LOAD:") {
			continue
		}
		path := strings.TrimSpace(strings.SplitN(strings.TrimPrefix(line, "LOAD:"), "#", 2)[0])
		path = strings.ReplaceAll(path, "\\", "/")
		clean := filepath.ToSlash(filepath.Clean(filepath.FromSlash(path)))
		if clean != path || filepath.IsAbs(path) || strings.HasPrefix(path, "../") || !strings.HasSuffix(path, ".lua") {
			return nil, nil, fmt.Errorf("invalid LOAD owner path: %s", path)
		}
		full := filepath.Join(root, filepath.FromSlash(path))
		source, readErr := os.ReadFile(full)
		if readErr != nil {
			return nil, nil, readErr
		}
		digest = sha256.Sum256(source)
		hashes[full] = hex.EncodeToString(digest[:])
		owners[strings.ReplaceAll(strings.TrimSuffix(path, ".lua"), "/", ".")] = true
		owners[path] = true
	}
	if err = scanner.Err(); err != nil {
		return nil, nil, err
	}
	return owners, hashes, nil
}
