package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
)

// Configuration lists data directories from low to high priority, including
// data-local last. Files records the selected configuration chain in merge order.
type Configuration struct {
	DataDirs []string
	Content  []string
	Encoding string
	Files    []string
	Hashes   map[string]string
}

type configSource struct {
	file     string
	hash     string
	data     []string
	content  []string
	includes []string
	replace  map[string]bool
	local    string
	hasLocal bool
	encoding string
}

func userConfigurationDirectory() (string, error) {
	home, err := os.UserHomeDir()
	if err != nil {
		return "", err
	}
	switch runtime.GOOS {
	case "darwin":
		return filepath.Join(home, "Library", "Preferences", "openmw"), nil
	case "windows":
		documents, err := platformDocumentsPath()
		if err != nil {
			return "", err
		}
		return filepath.Join(documents, "My Games", "OpenMW"), nil
	default:
		base := os.Getenv("XDG_CONFIG_HOME")
		if base == "" {
			base = filepath.Join(home, ".config")
		}
		return filepath.Join(base, "openmw"), nil
	}
}

func userDataDirectory() (string, error) {
	home, err := os.UserHomeDir()
	if err != nil {
		return "", err
	}
	switch runtime.GOOS {
	case "darwin":
		return filepath.Join(home, "Library", "Application Support", "openmw"), nil
	case "windows":
		return userConfigurationDirectory()
	default:
		base := os.Getenv("XDG_DATA_HOME")
		if base == "" {
			base = filepath.Join(home, ".local", "share")
		}
		return filepath.Join(base, "openmw"), nil
	}
}

func defaultConfigPath() (string, error) {
	directory, err := userConfigurationDirectory()
	if err != nil {
		return "", err
	}
	candidates := []string{filepath.Join(directory, "openmw.cfg")}
	if runtime.GOOS == "linux" {
		home, err := os.UserHomeDir()
		if err == nil {
			candidates = append(candidates, filepath.Join(home, ".var", "app", "org.openmw.OpenMW", "config", "openmw", "openmw.cfg"))
		}
	}
	for _, path := range candidates {
		info, err := os.Stat(path)
		if err == nil && info.Mode().IsRegular() {
			return path, nil
		}
	}
	return "", fmt.Errorf("OpenMW configuration not found; specify --config PATH (searched %s)", strings.Join(candidates, ", "))
}

// OpenMW path quoting uses '&', not '\\', as its escape character. Trailing
// text after the closing quote is ignored. Unquoted '#' is part of a path.
// https://openmw.readthedocs.io/en/openmw-0.51.0/reference/modding/paths.html
func configurationPathValue(value string) (string, error) {
	value = strings.TrimSpace(value)
	if !strings.HasPrefix(value, `"`) {
		return value, nil
	}
	var result strings.Builder
	escaped := false
	for _, character := range value[1:] {
		if escaped {
			result.WriteRune(character)
			escaped = false
		} else if character == '&' {
			escaped = true
		} else if character == '"' {
			return result.String(), nil
		} else {
			result.WriteRune(character)
		}
	}
	return "", fmt.Errorf("unterminated quoted OpenMW path")
}

func quoteConfigurationPath(path string) string {
	return `"` + strings.NewReplacer("&", "&&", `"`, `&"`).Replace(path) + `"`
}

func resolveConfigurationPath(value, base string) (string, error) {
	path, err := configurationPathValue(value)
	if err != nil {
		return "", err
	}
	if path == "" {
		return "", fmt.Errorf("empty OpenMW path")
	}
	if strings.HasPrefix(path, "?") {
		end := strings.Index(path[1:], "?")
		if end < 0 {
			return "", fmt.Errorf("invalid OpenMW path token: %s", path)
		}
		end += 2
		token, suffix := path[:end], path[end:]
		var prefix string
		switch token {
		case "?userconfig?":
			prefix, err = userConfigurationDirectory()
		case "?userdata?":
			prefix, err = userDataDirectory()
		default:
			return "", fmt.Errorf("cannot resolve %s without the OpenMW installation; use a configuration with explicit absolute paths", token)
		}
		if err != nil {
			return "", err
		}
		path = filepath.Join(prefix, suffix)
	}
	if !filepath.IsAbs(path) {
		path = filepath.Join(base, path)
	}
	return filepath.Abs(filepath.Clean(path))
}

func parseConfigurationFile(path string) (configSource, error) {
	result := configSource{file: path, replace: make(map[string]bool)}
	data, err := os.ReadFile(path)
	if err != nil {
		return result, err
	}
	result.hash = fmt.Sprintf("%x", sha256.Sum256(data))
	scanner := bufio.NewScanner(bytes.NewReader(data))
	scanner.Buffer(make([]byte, 4096), 4*1024*1024)
	lineNumber := 0
	for scanner.Scan() {
		lineNumber++
		line := strings.TrimSpace(strings.TrimPrefix(scanner.Text(), "\ufeff"))
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		key, value, found := strings.Cut(line, "=")
		if !found {
			return result, fmt.Errorf("%s:%d: expected option=value", path, lineNumber)
		}
		key, value = strings.TrimSpace(key), strings.TrimSpace(value)
		var resolved string
		if key == "data" || key == "data-local" || key == "config" {
			resolved, err = resolveConfigurationPath(value, filepath.Dir(path))
			if err != nil {
				return result, fmt.Errorf("%s:%d: %w", path, lineNumber, err)
			}
		}
		switch key {
		case "data":
			result.data = append(result.data, resolved)
		case "data-local":
			result.local, result.hasLocal = resolved, true
		case "config":
			result.includes = append(result.includes, filepath.Join(resolved, "openmw.cfg"))
		case "content":
			if value == "" {
				return result, fmt.Errorf("%s:%d: empty content entry", path, lineNumber)
			}
			result.content = append(result.content, value)
		case "replace":
			for _, name := range strings.Fields(value) {
				result.replace[name] = true
			}
		case "encoding":
			result.encoding = value
		}
	}
	if err := scanner.Err(); err != nil {
		return result, fmt.Errorf("%s: %w", path, err)
	}
	return result, nil
}

func canonicalConfigurationPath(path string) (string, error) {
	absolute, err := filepath.Abs(path)
	if err != nil {
		return "", err
	}
	return filepath.EvalSymlinks(absolute)
}

// The engine implementation (0.51) uses a stack with reverse insertion, i.e.
// depth-first config traversal. This follows configurationmanager.cpp rather
// than the contradictory breadth-first example in the 0.51 Paths prose.
// https://github.com/OpenMW/openmw/blob/openmw-0.51.0/components/files/configurationmanager.cpp
func readConfiguration(path string) (Configuration, error) {
	result := Configuration{Hashes: make(map[string]string)}
	seen, active := map[string]bool{}, map[string]bool{}
	var sources []configSource
	var visit func(string) error
	visit = func(path string) error {
		absolute, err := filepath.Abs(path)
		if err != nil {
			return err
		}
		canonical, err := canonicalConfigurationPath(path)
		if err != nil {
			return fmt.Errorf("read OpenMW configuration %s: %w", path, err)
		}
		if active[canonical] {
			return fmt.Errorf("cyclic OpenMW config chain: %s", canonical)
		}
		if seen[absolute] {
			return nil // Same noncyclic config source, like the engine, is applied once.
		}
		seen[absolute], active[canonical] = true, true
		defer delete(active, canonical)
		// A symlink identifies the same file for cycle detection, but relative
		// paths still resolve against the directory the user selected, as in OpenMW.
		source, err := parseConfigurationFile(absolute)
		if err != nil {
			return err
		}
		// Hash the same immutable byte slice that was parsed. Keep even sources
		// later removed by replace=config: their include directives were read.
		result.Hashes[source.file] = source.hash
		if source.replace["config"] && len(sources) > 1 {
			sources = sources[:1]
		}
		sources = append(sources, source)
		for _, include := range source.includes {
			if err := visit(include); err != nil {
				return err
			}
		}
		return nil
	}
	if err := visit(path); err != nil {
		return result, err
	}
	local := ""
	for _, source := range sources {
		result.Files = append(result.Files, source.file)
		if source.replace["data"] {
			result.DataDirs = nil
		}
		if source.replace["content"] {
			result.Content = nil
		}
		result.DataDirs = append(result.DataDirs, source.data...)
		result.Content = append(result.Content, source.content...)
		if source.hasLocal {
			local = source.local
		}
		if source.encoding != "" {
			result.Encoding = source.encoding
		}
	}
	if local != "" {
		result.DataDirs = append(result.DataDirs, local)
	}
	if result.Encoding == "" {
		result.Encoding = "win1252"
	}
	return result, nil
}

func pluginBasename(name string) (string, error) {
	if name == "" || name == "." || strings.ContainsAny(name, `/\`) {
		return "", fmt.Errorf("content entry must be a plugin basename: %s", name)
	}
	extension := strings.ToLower(filepath.Ext(name))
	switch extension {
	case ".esm", ".esp", ".omwaddon", ".omwgame":
		return name, nil
	case ".omwscripts":
		return "", nil
	default:
		return "", fmt.Errorf("unsupported content format: %s", name)
	}
}

func resolvePlugins(cfg Configuration) ([]string, error) {
	// A map per data directory preserves OpenMW's later-directory priority and
	// catches two case variants on a case-sensitive filesystem, rather than guessing.
	indices := make([]map[string]string, 0, len(cfg.DataDirs))
	for _, directory := range cfg.DataDirs {
		entries, err := os.ReadDir(directory)
		if os.IsNotExist(err) {
			continue // OpenMW filters missing data directories as well.
		}
		if err != nil {
			return nil, fmt.Errorf("read data directory %s: %w", directory, err)
		}
		index := make(map[string]string)
		for _, entry := range entries {
			if entry.IsDir() {
				continue
			}
			extension := strings.ToLower(filepath.Ext(entry.Name()))
			if extension != ".esm" && extension != ".esp" && extension != ".omwaddon" && extension != ".omwgame" {
				continue
			}
			key := strings.ToLower(entry.Name())
			if previous, exists := index[key]; exists {
				return nil, fmt.Errorf("ambiguous plugin case in %s: %s and %s", directory, filepath.Base(previous), entry.Name())
			}
			index[key] = filepath.Join(directory, entry.Name())
		}
		indices = append(indices, index)
	}
	var plugins []string
	seen := make(map[string]bool)
	for _, content := range cfg.Content {
		name, err := pluginBasename(content)
		if err != nil {
			return nil, err
		}
		if name == "" {
			continue
		}
		key := strings.ToLower(name)
		if seen[key] {
			return nil, fmt.Errorf("duplicate content plugin: %s", name)
		}
		seen[key] = true
		path := ""
		for _, index := range indices {
			if candidate, exists := index[key]; exists {
				path = candidate
			}
		}
		if path == "" {
			return nil, fmt.Errorf("active plugin not found in configured data directories: %s", name)
		}
		plugins = append(plugins, path)
	}
	return plugins, nil
}
