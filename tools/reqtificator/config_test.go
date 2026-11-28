package main

import (
	"crypto/sha256"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func writeTestConfig(t *testing.T, directory, text string) string {
	t.Helper()
	if err := os.MkdirAll(directory, 0o755); err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(directory, "openmw.cfg")
	if err := os.WriteFile(path, []byte(text), 0o644); err != nil {
		t.Fatal(err)
	}
	return path
}

func TestConfigurationChainUsesEnginePriority(t *testing.T) {
	base := t.TempDir()
	base, _ = filepath.EvalSymlinks(base)
	root := writeTestConfig(t, base, "data=root-data\ncontent=Base.esm\nconfig=first\nconfig=last\n")
	writeTestConfig(t, filepath.Join(base, "first"), "data=first-data\ncontent=First.esp\nconfig=deep\n")
	writeTestConfig(t, filepath.Join(base, "first", "deep"), "data=deep-data\ncontent=Deep.esp\nencoding=win1251\n")
	writeTestConfig(t, filepath.Join(base, "last"), "data=last-data\ncontent=Last.esp\ndata-local=overrides\n")
	before, _ := os.ReadFile(root)
	cfg, err := readConfiguration(root)
	if err != nil {
		t.Fatal(err)
	}
	wantContent := []string{"Base.esm", "First.esp", "Deep.esp", "Last.esp"}
	if !reflect.DeepEqual(cfg.Content, wantContent) {
		t.Fatalf("wrong engine merge order: %v", cfg.Content)
	}
	wantData := []string{
		filepath.Join(base, "root-data"), filepath.Join(base, "first", "first-data"),
		filepath.Join(base, "first", "deep", "deep-data"), filepath.Join(base, "last", "last-data"),
		filepath.Join(base, "last", "overrides"),
	}
	if !reflect.DeepEqual(cfg.DataDirs, wantData) || cfg.Encoding != "win1251" || len(cfg.Files) != 4 {
		t.Fatalf("incorrect configuration: %+v", cfg)
	}
	after, _ := os.ReadFile(root)
	if string(before) != string(after) {
		t.Fatal("reading configuration modified its source")
	}
	if len(cfg.Hashes) != 4 || cfg.Hashes[root] != fmt.Sprintf("%x", sha256.Sum256(before)) {
		t.Fatalf("configuration hashes do not match the parsed bytes: %+v", cfg.Hashes)
	}
}

func TestConfigurationReplaceAppliesToWholeSource(t *testing.T) {
	base := t.TempDir()
	base, _ = filepath.EvalSymlinks(base)
	root := writeTestConfig(t, base, "data=old-data\ncontent=Old.esm\nconfig=next\n")
	writeTestConfig(t, filepath.Join(base, "next"), "data=new-data\ncontent=New.esm\nreplace=data\nreplace=content\n")
	cfg, err := readConfiguration(root)
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(cfg.Content, []string{"New.esm"}) || !reflect.DeepEqual(cfg.DataDirs, []string{filepath.Join(base, "next", "new-data")}) {
		t.Fatalf("replace=data/content ignored: %+v", cfg)
	}
}

func TestConfigurationReplaceConfigKeepsInitialSource(t *testing.T) {
	base := t.TempDir()
	root := writeTestConfig(t, base, "content=Root.esm\nconfig=first\nconfig=last\n")
	writeTestConfig(t, filepath.Join(base, "first"), "content=Removed.esp\nconfig=deep\n")
	writeTestConfig(t, filepath.Join(base, "first", "deep"), "content=RemovedDeep.esp\n")
	writeTestConfig(t, filepath.Join(base, "last"), "replace=config\ncontent=Last.esp\n")
	cfg, err := readConfiguration(root)
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(cfg.Content, []string{"Root.esm", "Last.esp"}) || len(cfg.Files) != 2 {
		t.Fatalf("replace=config must retain only initial and current source: %+v", cfg)
	}
	if len(cfg.Hashes) != 4 {
		t.Fatalf("discarded sources still affect include traversal and must retain input hashes: %+v", cfg.Hashes)
	}
}

func TestConfigurationPathQuoting(t *testing.T) {
	cases := []struct{ value, want string }{
		{`"folder with spaces" # trailing comment`, "folder with spaces"},
		{`"a &" quote && ampersand" trailing ignored`, `a " quote & ampersand`},
		{`C:\Games\Data Files`, `C:\Games\Data Files`},
		{`  unquoted # literal  `, "unquoted # literal"},
		{`" Кириллица "`, " Кириллица "},
	}
	for _, test := range cases {
		got, err := configurationPathValue(test.value)
		if err != nil || got != test.want {
			t.Fatalf("parse %q: got %q, %v; want %q", test.value, got, err, test.want)
		}
	}
	if _, err := configurationPathValue(`"unterminated`); err == nil {
		t.Fatal("malformed path must fail")
	}
	for _, token := range []string{"?local?data", "?global?data", "?unknown?data"} {
		if _, err := resolveConfigurationPath(token, t.TempDir()); err == nil {
			t.Fatalf("unresolvable engine path must not be guessed: %s", token)
		}
	}
}

func TestConfigurationPathOutputRoundTrip(t *testing.T) {
	for _, path := range []string{
		`/Games/Requiem/generated`, `/Games & Mods/Кириллица/quoted "name"`,
		`C:\Games & Mods\OpenMW`, ` leading and trailing `,
	} {
		value, err := configurationPathValue(quoteConfigurationPath(path))
		if err != nil || value != path {
			t.Fatalf("output path does not round-trip through OpenMW syntax: %q -> %q, %v", path, value, err)
		}
	}
}

func TestConfigurationDuplicateAndCyclicIncludes(t *testing.T) {
	base := t.TempDir()
	root := writeTestConfig(t, base, "config=next\nconfig=next\ncontent=Root.esm\n")
	writeTestConfig(t, filepath.Join(base, "next"), "content=Once.esp\n")
	cfg, err := readConfiguration(root)
	if err != nil || !reflect.DeepEqual(cfg.Content, []string{"Root.esm", "Once.esp"}) {
		t.Fatalf("duplicate noncyclic include not deduplicated: %+v, %v", cfg, err)
	}
	writeTestConfig(t, filepath.Join(base, "next"), "config=..\n")
	if _, err := readConfiguration(root); err == nil || !strings.Contains(err.Error(), "cyclic") {
		t.Fatalf("cyclic config must fail clearly: %v", err)
	}
	writeTestConfig(t, filepath.Join(base, "next"), "config=missing\n")
	if _, err := readConfiguration(root); err == nil {
		t.Fatal("missing selected config include must fail rather than silently drop a source")
	}
}

func TestConfigurationSymlinkKeepsSelectedBaseDirectory(t *testing.T) {
	base := t.TempDir()
	source := writeTestConfig(t, filepath.Join(base, "source"), "data=assets\ncontent=Base.esm\n")
	selected := filepath.Join(base, "profile")
	if err := os.Mkdir(selected, 0o755); err != nil {
		t.Fatal(err)
	}
	link := filepath.Join(selected, "openmw.cfg")
	if err := os.Symlink(source, link); err != nil {
		t.Skipf("symlink creation unavailable: %v", err)
	}
	cfg, err := readConfiguration(link)
	if err != nil || !reflect.DeepEqual(cfg.DataDirs, []string{filepath.Join(selected, "assets")}) {
		t.Fatalf("relative path incorrectly moved to symlink target: %+v, %v", cfg, err)
	}
}

func TestPluginResolutionPriorityCaseAndScripts(t *testing.T) {
	base := t.TempDir()
	low, high, local := filepath.Join(base, "low"), filepath.Join(base, "high"), filepath.Join(base, "local")
	for _, directory := range []string{low, high, local} {
		if err := os.Mkdir(directory, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	for _, path := range []string{filepath.Join(low, "Base.esm"), filepath.Join(low, "Replacer.esp"), filepath.Join(high, "REPLACER.ESP"), filepath.Join(local, "replacer.esp")} {
		if err := os.WriteFile(path, []byte("fixture"), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	cfg := Configuration{
		DataDirs: []string{low, filepath.Join(base, "nonexistent"), high, local},
		Content:  []string{"base.esm", "Requiem.omwscripts", "Replacer.esp"},
	}
	got, err := resolvePlugins(cfg)
	want := []string{filepath.Join(low, "Base.esm"), filepath.Join(local, "replacer.esp")}
	if err != nil || !reflect.DeepEqual(got, want) {
		t.Fatalf("priority/case/script handling mismatch: %v, %v", got, err)
	}
	for _, content := range [][]string{{"Missing.esp"}, {"Base.esm", "BASE.ESM"}, {"../Base.esm"}} {
		cfg.Content = content
		if _, err := resolvePlugins(cfg); err == nil {
			t.Fatalf("invalid active input must fail: %v", content)
		}
	}
}

func TestAmbiguousPluginCaseFails(t *testing.T) {
	directory := t.TempDir()
	for _, name := range []string{"Duplicate.esp", "duplicate.esp"} {
		if err := os.WriteFile(filepath.Join(directory, name), []byte("fixture"), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	entries, _ := os.ReadDir(directory)
	if len(entries) != 2 {
		t.Skip("filesystem is case-insensitive; distinct case variants cannot coexist")
	}
	if _, err := resolvePlugins(Configuration{DataDirs: []string{directory}, Content: []string{"Duplicate.esp"}}); err == nil || !strings.Contains(err.Error(), "ambiguous") {
		t.Fatalf("ambiguous native filename case must fail: %v", err)
	}
}
