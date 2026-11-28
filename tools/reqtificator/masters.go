package main

import (
	"fmt"
	"path/filepath"
	"strings"
)

type recordIdentity struct{ Kind, ID string }
type recordProvider struct{ Origin, Plugin string }

// Keep dependency provenance separate from the equipment policy's independent
// winners. Own-language overrides and reference-only plugins also supply records.
type dependencyIndex struct {
	Masters map[string][]string
	Records map[recordIdentity]recordProvider
}

func newDependencyIndex() dependencyIndex {
	return dependencyIndex{Masters: map[string][]string{}, Records: map[recordIdentity]recordProvider{}}
}

func (index dependencyIndex) observe(plugin string, r Record) {
	if r.Kind == "TES3" {
		for _, f := range r.Fields {
			if f.Tag == "MAST" {
				key := strings.ToLower(plugin)
				index.Masters[key] = append(index.Masters[key], terminated(f.Data))
			}
		}
		return
	}
	var id string
	switch r.Kind {
	case "WEAP", "ARMO", "CLOT", "ALCH", "BOOK", "ENCH", "BODY":
		id = r.ID()
	case "SCPT":
		// Script names occupy the first 32 bytes of SCHD, not a NAME field.
		data := r.Value("SCHD")
		if len(data) > 32 {
			data = data[:32]
		}
		id = asciiLower(terminated(data))
	default:
		return
	}
	if id == "" {
		return
	}
	key := recordIdentity{r.Kind, id}
	origin := plugin
	if previous, ok := index.Records[key]; ok {
		origin = previous.Origin
	}
	index.Records[key] = recordProvider{Origin: origin, Plugin: plugin}
}

func (index dependencyIndex) addRecord(contributors map[string]bool, kind, id string) {
	if owner, ok := index.Records[recordIdentity{kind, asciiLower(id)}]; ok {
		contributors[owner.Origin], contributors[owner.Plugin] = true, true
	}
}

func outputMasters(w inputWorld, patches []Record, contributors map[string]bool) ([]string, error) {
	paths := map[string]string{}
	for _, path := range w.Paths {
		paths[strings.ToLower(filepath.Base(path))] = path
	}
	required := map[string]bool{}
	var require func(string) error
	require = func(name string) error {
		key := strings.ToLower(name)
		if required[key] {
			return nil
		}
		if _, ok := paths[key]; !ok {
			return fmt.Errorf("required output master is not active: %s", name)
		}
		required[key] = true
		for _, master := range w.Dependencies.Masters[key] {
			if err := require(master); err != nil {
				return err
			}
		}
		return nil
	}
	// No native records means no native dependencies, even if Lua metadata exists.
	roots := map[string]bool{}
	if len(patches) > 0 {
		for name, used := range contributors {
			if used {
				roots[name] = true
			}
		}
	}
	for _, r := range patches {
		w.Dependencies.addRecord(roots, r.Kind, r.ID())
		for _, field := range r.Fields {
			kind := ""
			switch field.Tag {
			case "ENAM":
				if r.Kind != "ALCH" {
					kind = "ENCH"
				}
			case "SCRI":
				kind = "SCPT"
			case "BNAM", "CNAM":
				if r.Kind == "ARMO" || r.Kind == "CLOT" {
					kind = "BODY"
				}
			}
			// Existing unresolved foreign links stay unchanged. Assigned Requiem
			// enchantments are validated by the policy/LOAD contract separately.
			if kind != "" {
				w.Dependencies.addRecord(roots, kind, terminated(field.Data))
			}
		}
	}
	for _, name := range sortedKeys(roots) {
		if err := require(name); err != nil {
			return nil, err
		}
	}
	masters := []string{}
	for _, path := range w.Paths {
		if required[strings.ToLower(filepath.Base(path))] {
			masters = append(masters, path)
		}
	}
	return masters, nil
}
