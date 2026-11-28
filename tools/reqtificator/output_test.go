package main

import (
	"bytes"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func outputFixture(version string) map[string][]byte {
	return map[string][]byte{
		patchName: []byte("patch:" + version),
		"scripts/Requiem/reqtificator_generated.lua": []byte("return {version=\"" + version + "\"}\n"),
		"report.json": []byte("{\"version\":\"" + version + "\"}\n"),
		"report.html": []byte("<p>" + version + "</p>\n"),
	}
}

func assertOutputSet(t *testing.T, directory string, files map[string][]byte) {
	t.Helper()
	for name, expected := range files {
		actual, err := os.ReadFile(filepath.Join(directory, filepath.FromSlash(name)))
		if err != nil || !bytes.Equal(actual, expected) {
			t.Fatalf("inconsistent generated set at %s: %v, %q != %q", name, err, actual, expected)
		}
	}
	marker, err := os.ReadFile(filepath.Join(directory, outputMarker))
	if err != nil || !bytes.Equal(marker, outputSignature) {
		t.Fatalf("output ownership marker missing/changed: %v", err)
	}
}

func assertOutsideSource(t *testing.T, path string) {
	t.Helper()
	actual, err := os.ReadFile(path)
	if err != nil || string(actual) != "untouched external mod source" {
		t.Fatalf("external source changed: %q (%v)", actual, err)
	}
}

func TestOutputWritesAndChecksConsistentDedicatedSet(t *testing.T) {
	parent := t.TempDir()
	source := filepath.Join(parent, "External Mod.esm")
	if err := os.WriteFile(source, []byte("untouched external mod source"), 0600); err != nil {
		t.Fatal(err)
	}
	out := filepath.Join(parent, "new output")
	first := outputFixture("one")
	if err := writeOutput(out, first, true); err == nil {
		t.Fatal("check accepted missing output")
	}
	if _, err := os.Stat(out); !os.IsNotExist(err) {
		t.Fatalf("check created an output directory: %v", err)
	}
	if err := writeOutput(out, first, false); err != nil {
		t.Fatal(err)
	}
	assertOutputSet(t, out, first)
	if err := writeOutput(out, first, true); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(out, "report.json"), []byte("manually changed"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := writeOutput(out, first, true); err == nil || !strings.Contains(err.Error(), "stale") {
		t.Fatalf("check accepted a tampered generated file: %v", err)
	}
	tampered, err := os.ReadFile(filepath.Join(out, "report.json"))
	if err != nil || string(tampered) != "manually changed" {
		t.Fatal("failed --check rewrote the tampered output")
	}
	second := outputFixture("two")
	if err := writeOutput(out, second, false); err != nil {
		t.Fatal(err)
	}
	assertOutputSet(t, out, second)
	if err := writeOutput(out, second, true); err != nil {
		t.Fatal(err)
	}
	entries, err := os.ReadDir(parent)
	if err != nil {
		t.Fatal(err)
	}
	for _, entry := range entries {
		if strings.HasPrefix(entry.Name(), ".reqtificator-stage-") || strings.HasPrefix(entry.Name(), ".reqtificator-previous-") || strings.HasSuffix(entry.Name(), ".reqtificator-lock") {
			t.Fatalf("successful replacement left temporary state: %s", entry.Name())
		}
	}
	assertOutsideSource(t, source)
}

func TestOutputRefusesArbitraryDirectoriesAndCustomContent(t *testing.T) {
	for _, marked := range []bool{false, true} {
		t.Run(map[bool]string{false: "ordinary mod directory", true: "custom file in owned output"}[marked], func(t *testing.T) {
			parent := t.TempDir()
			out := filepath.Join(parent, "existing")
			if marked {
				if err := writeOutput(out, outputFixture("original"), false); err != nil {
					t.Fatal(err)
				}
			} else if err := os.Mkdir(out, 0700); err != nil {
				t.Fatal(err)
			}
			custom := filepath.Join(out, "my-own-notes.txt")
			if err := os.WriteFile(custom, []byte("preserve my custom content"), 0600); err != nil {
				t.Fatal(err)
			}
			for _, check := range []bool{false, true} {
				if err := writeOutput(out, outputFixture("replacement"), check); err == nil {
					t.Fatal("arbitrary/custom output content was accepted")
				}
			}
			data, err := os.ReadFile(custom)
			if err != nil || string(data) != "preserve my custom content" {
				t.Fatal("refused output replacement lost custom data")
			}
			if marked {
				assertOutputSet(t, out, outputFixture("original"))
			}
		})
	}
	// An already-created empty dedicated destination is valid and receives its
	// ownership marker only after a successful generation.
	out := filepath.Join(t.TempDir(), "empty")
	if err := os.Mkdir(out, 0700); err != nil {
		t.Fatal(err)
	}
	if err := writeOutput(out, outputFixture("empty-start"), false); err != nil {
		t.Fatal(err)
	}
	assertOutputSet(t, out, outputFixture("empty-start"))
}

func TestOutputRejectsSymlinkDestinations(t *testing.T) {
	for _, kind := range []string{"whole directory", "generated file", "nested directory"} {
		t.Run(kind, func(t *testing.T) {
			parent := t.TempDir()
			source := filepath.Join(parent, "External Mod.esm")
			if err := os.WriteFile(source, []byte("untouched external mod source"), 0600); err != nil {
				t.Fatal(err)
			}
			out := filepath.Join(parent, "output")
			files := outputFixture("original")
			var link, target string
			if kind == "whole directory" {
				target = filepath.Join(parent, "unrelated existing directory")
				if err := os.Mkdir(target, 0700); err != nil {
					t.Fatal(err)
				}
				link = out
			} else {
				if err := writeOutput(out, files, false); err != nil {
					t.Fatal(err)
				}
				link, target = filepath.Join(out, patchName), source
				if kind == "nested directory" {
					link, target = filepath.Join(out, "scripts"), parent
				}
				if err := os.RemoveAll(link); err != nil {
					t.Fatal(err)
				}
			}
			if err := os.Symlink(target, link); err != nil {
				t.Skipf("platform does not allow test symlinks: %v", err)
			}
			for _, check := range []bool{false, true} {
				if err := writeOutput(out, files, check); err == nil {
					t.Fatal("symlink output destination accepted")
				}
			}
			if info, err := os.Lstat(link); err != nil || info.Mode()&os.ModeSymlink == 0 {
				t.Fatalf("rejected output modified the symlink: %v", err)
			}
			assertOutsideSource(t, source)
		})
	}
}

func TestOutputLockContentionPreservesCurrentGeneration(t *testing.T) {
	out := filepath.Join(t.TempDir(), "output")
	files := outputFixture("original")
	if err := writeOutput(out, files, false); err != nil {
		t.Fatal(err)
	}
	lock := out + ".reqtificator-lock"
	if err := os.Mkdir(lock, 0700); err != nil {
		t.Fatal(err)
	}
	if err := writeOutput(out, outputFixture("competing"), false); err == nil || !strings.Contains(err.Error(), "lock") {
		t.Fatalf("concurrent output generation was accepted: %v", err)
	}
	if _, err := os.Stat(lock); err != nil {
		t.Fatalf("competing generation removed another writer's lock: %v", err)
	}
	assertOutputSet(t, out, files)
}

func TestOutputRejectsTraversalAndPreservesStageFailures(t *testing.T) {
	parent := t.TempDir()
	out := filepath.Join(parent, "output")
	files := outputFixture("original")
	if err := writeOutput(out, files, false); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"../escape.esm", "nested/../../escape.esm", filepath.Join(parent, "absolute.esm"), outputMarker, "nested/../report.json"} {
		t.Run(name, func(t *testing.T) {
			bad := outputFixture("bad")
			bad[name] = []byte("do not write")
			if err := writeOutput(out, bad, false); err == nil {
				t.Fatalf("unsafe generated filename accepted: %q", name)
			}
			assertOutputSet(t, out, files)
		})
	}
	if _, err := os.Stat(filepath.Join(parent, "escape.esm")); !os.IsNotExist(err) {
		t.Fatal("path traversal escaped the staged output directory")
	}
	// A file/directory collision fails while writing the staging directory,
	// before the complete previous output is moved or replaced.
	bad := outputFixture("would-be-replacement")
	bad["collision"], bad["collision/child"] = []byte("file"), []byte("child")
	if err := writeOutput(out, bad, false); err == nil {
		t.Fatal("staging file/directory collision did not fail")
	}
	assertOutputSet(t, out, files)
	if _, err := os.Stat(out + ".reqtificator-lock"); !os.IsNotExist(err) {
		t.Fatal("failed staging retained the writer lock")
	}
	entries, err := os.ReadDir(parent)
	if err != nil {
		t.Fatal(err)
	}
	for _, entry := range entries {
		if strings.HasPrefix(entry.Name(), ".reqtificator-stage-") || strings.HasPrefix(entry.Name(), ".reqtificator-previous-") {
			t.Fatalf("failed staging left temporary directory %s", entry.Name())
		}
	}
}
