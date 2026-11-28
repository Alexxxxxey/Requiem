package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"strings"
)

// Consumable balance/effects stay with the existing LOAD owners. The native
// overlay restores the independent winner and transports preservation policy.
func (w *inputWorld) observeConsumable(plugin string, r Record) error {
	if w.Consumables == nil {
		w.Consumables = map[string]sourceRecord{}
		w.OwnConsumables = map[string]sourceRecord{}
		w.ConsumableBaselines = map[string]sourceRecord{}
	}
	id := r.ID()
	if id == "" {
		return fmt.Errorf("%s: consumable without NAME", plugin)
	}
	if !r.Deleted() {
		tag, size := "ALDT", 12
		if r.Kind == "BOOK" {
			tag, size = "BKDT", 20
		}
		if _, err := r.numericData(tag, size); err != nil {
			return err
		}
		seen := map[string]bool{}
		for _, field := range r.Fields {
			singular := field.Tag == "NAME" || field.Tag == "FNAM" || field.Tag == "MODL" ||
				field.Tag == "TEXT" || field.Tag == "ITEX" || field.Tag == "SCRI" ||
				(r.Kind == "BOOK" && field.Tag == "ENAM")
			if singular && seen[field.Tag] {
				return fmt.Errorf("%s %s: duplicate %s", r.Kind, id, field.Tag)
			}
			if singular {
				seen[field.Tag] = true
			}
		}
	}
	if _, ok := w.ConsumableBaselines[id]; !ok || officialPlugin(plugin) {
		w.ConsumableBaselines[id] = sourceRecord{r, plugin, plugin}
	}
	if ownedPlugin(plugin) {
		w.OwnConsumables[id] = sourceRecord{r, plugin, plugin}
		return nil
	}
	origin := plugin
	if old, ok := w.Consumables[id]; ok {
		if old.Record.Kind != r.Kind {
			return fmt.Errorf("consumable record kind collision: %s", id)
		}
		origin = old.Origin
	}
	w.Consumables[id] = sourceRecord{r, plugin, origin}
	return nil
}

func officialPlugin(name string) bool {
	switch strings.ToLower(name) {
	case "morrowind.esm", "tribunal.esm", "bloodmoon.esm":
		return true
	}
	return false
}

func buildConsumables(w inputWorld, plans map[string]any, contributors map[string]bool) ([]Record, map[string]any, []any, error) {
	var patches []Record
	metadata := map[string]any{}
	rows := []any{}
	for _, id := range sortedKeys(plans) {
		source, present := w.Consumables[id]
		if !present {
			continue
		} // Optional/new LOAD identities are never invented here.
		plan := object(plans[id])
		kind, role := textValue(plan["kind"]), textValue(plan["role"])
		expected := "ALCH"
		if kind == "scroll" {
			expected = "BOOK"
		} else if kind != "potion" {
			return nil, nil, nil, fmt.Errorf("invalid consumable policy: %s", id)
		}
		if source.Record.Kind != expected {
			return nil, nil, nil, fmt.Errorf("consumable kind mismatch: %s", id)
		}
		preserve := map[string]any{"mwscript": true}
		entry := map[string]any{"kind": kind, "role": role, "preserve": preserve}
		reason := "managed"
		if role != "alias" && len(source.Record.Value("SCRI")) > 1 {
			reason = "scripted-managed"
		}
		if source.Record.Deleted() {
			entry["skip"] = true
			reason = "deleted-winning-record"
		} else if kind == "scroll" && binary.LittleEndian.Uint32(source.Record.Value("BKDT")[8:12]) == 0 {
			entry["skip"] = true
			reason = "no-longer-scroll"
		} else if kind == "potion" && role == "alias" && len(source.Record.Value("SCRI")) > 1 {
			entry["skip"], entry["keepSourceId"] = true, true
			reason = "scripted-potion-alias"
		}
		if kind == "potion" && role == "alias" {
			if target, ok := w.Consumables[textValue(plan["targetId"])]; ok {
				if target.Record.Deleted() {
					entry["skip"], entry["keepSourceId"] = true, true
					reason = "deleted-potion-target"
				} else if len(target.Record.Value("SCRI")) > 1 {
					entry["skip"], entry["keepSourceId"] = true, true
					reason = "scripted-potion-target"
				}
			}
		}
		baseline := w.ConsumableBaselines[id]
		managedName := entry["skip"] != true && role != "native"
		foreign := !ownedPlugin(source.Plugin) && !officialPlugin(source.Plugin)
		foreignOrigin := !ownedPlugin(source.Origin) && !officialPlugin(source.Origin)
		custom := false
		fields := map[string]string{"model": "MODL", "icon": "TEXT"}
		if !managedName {
			fields["name"] = "FNAM"
		}
		if kind == "scroll" {
			fields["icon"], fields["text"] = "ITEX", "TEXT"
		}
		for field, tag := range fields {
			if foreign && (foreignOrigin && field != "name" || !bytes.Equal(source.Record.Value(tag), baseline.Record.Value(tag))) {
				preserve[field] = true
				custom = true
			}
		}
		if kind == "potion" && role == "alias" && custom {
			entry["keepSourceId"] = true
		}
		metadata[id] = entry
		patched := source.Record
		if entry["skip"] != true {
			// Managed effects use authored names, never a replacer's old-effect
			// label. Scroll aliases may read this native name before LOAD writes.
			nameSource := baseline
			own, hasOwn := w.OwnConsumables[id]
			if managedName && hasOwn {
				nameSource = own
			} else if !managedName {
				nameSource = source
				if hasOwn && bytes.Equal(source.Record.Value("FNAM"), baseline.Record.Value("FNAM")) {
					nameSource = own
				}
			}
			if name := nameSource.Record.Value("FNAM"); name != nil && !bytes.Equal(name, patched.Value("FNAM")) {
				patched = patched.Set("FNAM", name)
				contributors[nameSource.Plugin] = true
			}
		}
		patches = append(patches, patched) // Includes a winner's deletion, flags and opaque fields.
		contributors[source.Plugin], contributors[source.Origin] = true, true
		effectsOwner := "Requiem LOAD"
		if entry["skip"] == true || role == "native" {
			effectsOwner = "Winning mod/native"
		}
		rows = append(rows, map[string]any{"id": id, "kind": kind, "plugin": source.Plugin, "role": role,
			"reason": reason, "preserve": preserve, "keepSourceId": entry["keepSourceId"],
			"script": ztext(source.Record.Value("SCRI")), "effectsOwner": effectsOwner})
	}
	return patches, metadata, rows, nil
}
