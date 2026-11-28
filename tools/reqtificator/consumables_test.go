package main

import (
	"bytes"
	"encoding/binary"
	"os"
	"path/filepath"
	"testing"

	lua "github.com/yuin/gopher-lua"
)

func consumableRecord(id, kind string) Record {
	r := Record{Kind: kind, Unknown: 77, Flags: 0x400, Fields: []Field{
		{Tag: "NAME", Data: append([]byte(id), 0)}, {Tag: "FNAM", Data: []byte("Native name\x00")},
		{Tag: "MODL", Data: []byte("native.nif\x00")}, {Tag: "ZZZZ", Data: []byte{1, 2, 3}},
	}}
	if kind == "ALCH" {
		r = r.Set("TEXT", []byte("native.dds\x00")).Set("ALDT", make([]byte, 12))
		r.Fields = append(r.Fields, Field{Tag: "ENAM", Data: make([]byte, 24)}, Field{Tag: "ENAM", Data: make([]byte, 24)})
	} else {
		data := make([]byte, 20)
		binary.LittleEndian.PutUint32(data[8:12], 1)
		r = r.Set("BKDT", data).Set("ITEX", []byte("native.dds\x00")).Set("TEXT", []byte("Native text\x00")).Set("ENAM", []byte("native_enchantment\x00"))
	}
	return r
}

func TestNativeConsumableLocalizedDefaultsAndIndependentRename(t *testing.T) {
	var w inputWorld
	base := consumableRecord("sc_mark", "BOOK")
	own := base.Set("FNAM", []byte("Localized Requiem name\x00"))
	visual := base.Set("MODL", []byte("Foreign model.nif\x00"))
	for _, source := range []struct {
		plugin string
		row    Record
	}{{"Morrowind.esm", base}, {"Replacer.esp", visual}, {"Requiem_EN.omwaddon", own}} {
		if err := w.observeConsumable(source.plugin, source.row); err != nil {
			t.Fatal(err)
		}
	}
	plans := map[string]any{base.ID(): map[string]any{"kind": "scroll", "role": "native"}}
	contributors := map[string]bool{}
	patches, metadata, _, err := buildConsumables(w, plans, contributors)
	if err != nil {
		t.Fatal(err)
	}
	if ztext(patches[0].Value("FNAM")) != "Localized Requiem name" || !bytes.Equal(patches[0].Value("MODL"), visual.Value("MODL")) || !contributors["Requiem_EN.omwaddon"] {
		t.Fatal("native restore lost localization or winning model")
	}
	if object(object(metadata[base.ID()])["preserve"])["name"] == true {
		t.Fatal("baseline name was mistaken for a custom rename")
	}
	if err := w.observeConsumable("Renamer.esp", visual.Set("FNAM", []byte("Custom name\x00"))); err != nil {
		t.Fatal(err)
	}
	patches, metadata, _, err = buildConsumables(w, plans, map[string]bool{})
	if err != nil || ztext(patches[0].Value("FNAM")) != "Custom name" || object(object(metadata[base.ID()])["preserve"])["name"] != true {
		t.Fatal("explicit rename did not supersede localized default")
	}
}

func TestManagedConsumableNamesIgnoreIndependentRename(t *testing.T) {
	for _, kind := range []string{"ALCH", "BOOK"} {
		for _, locale := range []string{"RU", "EN"} {
			t.Run(kind+"/"+locale, func(t *testing.T) {
				var w inputWorld
				base := consumableRecord("managed", kind)
				foreign := base.Set("FNAM", []byte("Old effect from Renamer\x00")).Set("MODL", []byte("foreign.nif\x00"))
				for _, source := range []struct {
					plugin string
					row    Record
				}{{"Morrowind.esm", base}, {"Renamer.esp", foreign}} {
					if err := w.observeConsumable(source.plugin, source.row); err != nil {
						t.Fatal(err)
					}
				}
				consumableKind := "potion"
				if kind == "BOOK" {
					consumableKind = "scroll"
				}
				plans := map[string]any{base.ID(): map[string]any{"kind": consumableKind, "role": "catalog"}}
				patches, metadata, _, err := buildConsumables(w, plans, map[string]bool{})
				if err != nil || !bytes.Equal(patches[0].Value("FNAM"), base.Value("FNAM")) || object(object(metadata[base.ID()])["preserve"])["name"] == true {
					t.Fatal("foreign rename reached a managed LOAD template without a localized addon")
				}
				ownPlugin := "Requiem_" + locale + ".omwaddon"
				own := base.Set("FNAM", []byte("Authored "+locale+" name\x00"))
				if err := w.observeConsumable(ownPlugin, own); err != nil {
					t.Fatal(err)
				}
				contributors := map[string]bool{}
				patches, metadata, _, err = buildConsumables(w, plans, contributors)
				if err != nil || !bytes.Equal(patches[0].Value("FNAM"), own.Value("FNAM")) || !bytes.Equal(patches[0].Value("MODL"), foreign.Value("MODL")) || !contributors[ownPlugin] || object(object(metadata[base.ID()])["preserve"])["name"] == true {
					t.Fatal("managed localized name or foreign appearance policy lost")
				}
			})
		}
	}
}

func TestPotionRenameAloneDoesNotKeepAliasID(t *testing.T) {
	var w inputWorld
	base := consumableRecord("p_almsivi_intervention_s", "ALCH")
	if err := w.observeConsumable("Morrowind.esm", base); err != nil {
		t.Fatal(err)
	}
	if err := w.observeConsumable("Renamer.esp", base.Set("FNAM", []byte("Old effect label\x00"))); err != nil {
		t.Fatal(err)
	}
	plans := map[string]any{base.ID(): map[string]any{"kind": "potion", "role": "alias", "targetId": "p_swift_swim_s"}}
	patches, metadata, _, err := buildConsumables(w, plans, map[string]bool{})
	if err != nil || object(metadata[base.ID()])["keepSourceId"] == true || object(object(metadata[base.ID()])["preserve"])["name"] == true || !bytes.Equal(patches[0].Value("FNAM"), base.Value("FNAM")) {
		t.Fatal("a rejected rename must not retain the alias inventory ID")
	}
}

func TestConsumableLibraryNamesKeepAuthoredEffectMeaning(t *testing.T) {
	var w inputWorld
	item := consumableRecord("p_almsivi_intervention_s", "ALCH")
	if err := w.observeConsumable("Library.esm", item); err != nil {
		t.Fatal(err)
	}
	plans := map[string]any{item.ID(): map[string]any{"kind": "potion", "role": "alias", "targetId": "p_swift_swim_s"}}
	_, metadata, _, err := buildConsumables(w, plans, map[string]bool{})
	if err != nil {
		t.Fatal(err)
	}
	fields := object(object(metadata[item.ID()])["preserve"])
	if fields["model"] != true || fields["icon"] != true || fields["name"] == true {
		t.Fatal("library visuals must survive while its unchanged old-effect name uses the authored Requiem label")
	}
	if err := w.observeConsumable("Renamer.esp", item.Set("FNAM", []byte("Intentional new name\x00"))); err != nil {
		t.Fatal(err)
	}
	_, metadata, _, err = buildConsumables(w, plans, map[string]bool{})
	if err != nil || object(object(metadata[item.ID()])["preserve"])["name"] == true {
		t.Fatal("independent rename displaced the managed effect name")
	}
}

func TestConsumableWinnersReachLoadWithoutLosingSourceIdentity(t *testing.T) {
	dir, root := t.TempDir(), policyProjectRoot(t)
	canonical := consumableRecord("p_restore_health_s", "ALCH")
	alias := consumableRecord("p_almsivi_intervention_s", "ALCH")
	scripted := consumableRecord("p_dispel_s", "ALCH")
	deleted := consumableRecord("p_restore_health_b", "ALCH")
	scroll := consumableRecord("sc_ondusisunhinging", "BOOK")
	retyped := consumableRecord("sc_icarianflight", "BOOK")
	unrelated := consumableRecord("another_mods_potion", "ALCH")
	base := pipelinePlugin(t, dir, "Morrowind.esm", nil, []Record{canonical, alias, scripted, deleted, scroll, retyped, unrelated})
	foreignCanonical := canonical.Set("MODL", []byte("foreign_bottle.nif\x00")).Set("FNAM", []byte("Foreign potion\x00"))
	foreignAlias := alias.Set("MODL", []byte("foreign_alias.nif\x00")).Set("TEXT", []byte("foreign_alias.dds\x00"))
	foreignScripted := scripted.Set("SCRI", []byte("quest_consumption\x00"))
	foreignScroll := scroll.Set("ITEX", []byte("foreign_scroll.dds\x00")).Set("TEXT", []byte("Foreign text\x00")).Set("SCRI", []byte("quest_consumption\x00"))
	typeData := append([]byte(nil), retyped.Value("BKDT")...)
	binary.LittleEndian.PutUint32(typeData[8:12], 0)
	foreignRetyped := retyped.Set("BKDT", typeData)
	foreignDeleted := deleted.Set("DELE", make([]byte, 4))
	mod := pipelinePlugin(t, dir, "Replacer.esp", []string{"Morrowind.esm"}, []Record{foreignCanonical, foreignAlias, foreignScripted, foreignScroll, foreignRetyped, foreignDeleted})
	// A later old copy in Requiem must not become the appearance authority.
	own := pipelinePlugin(t, dir, "Requiem_RU.omwaddon", []string{"Morrowind.esm"}, []Record{canonical, alias, scroll, deleted})
	paths := []string{base, mod, own}
	before := map[string]string{}
	for _, p := range paths {
		before[p], _ = fileHash(p)
	}
	w, err := readWorld(paths)
	if err != nil {
		t.Fatal(err)
	}
	policy := worldPolicy(t, root, w)
	files, report, err := buildOutput(w, policy, map[string]bool{})
	if err != nil {
		t.Fatal(err)
	}
	l := lua.NewState()
	defer l.Close()
	if err := l.DoString(string(files["scripts/Requiem/reqtificator_generated.lua"])); err != nil {
		t.Fatal(err)
	}
	v, err := fromLua(l.Get(-1), 0)
	if err != nil {
		t.Fatal(err)
	}
	metadata := object(object(v)["consumables"])
	if len(metadata) != 6 {
		t.Fatalf("managed identities: %d", len(metadata))
	}
	if object(metadata[alias.ID()])["keepSourceId"] != true {
		t.Fatal("custom alias will lose its model during inventory normalization")
	}
	if object(metadata[scripted.ID()])["skip"] != true || object(metadata[deleted.ID()])["skip"] != true || object(metadata[retyped.ID()])["skip"] != true {
		t.Fatal("script/deletion/subtype protection missing")
	}
	if object(object(metadata[scroll.ID()])["preserve"])["text"] != true || object(object(metadata[canonical.ID()])["preserve"])["name"] == true {
		t.Fatal("foreign scroll text or managed name policy lost")
	}
	output := filepath.Join(dir, patchName)
	if err := os.WriteFile(output, files[patchName], 0600); err != nil {
		t.Fatal(err)
	}
	got := map[string]Record{}
	if err := readRecords(output, func(r Record) error {
		if r.Kind != "TES3" {
			got[r.ID()] = r
		}
		return nil
	}); err != nil {
		t.Fatal(err)
	}
	for _, expected := range []Record{foreignCanonical.Set("FNAM", canonical.Value("FNAM")), foreignAlias, foreignScripted, foreignDeleted, foreignScroll, foreignRetyped} {
		if !bytes.Equal(got[expected.ID()].Raw(), expected.Raw()) {
			t.Fatalf("winning native bytes changed: %s", expected.ID())
		}
	}
	if len(got) != 6 {
		t.Fatal("unrelated potion was imported")
	}
	if object(report["counts"])["consumableRecords"] != 6 {
		t.Fatal("missing consumable report count")
	}
	for _, p := range paths {
		after, _ := fileHash(p)
		if after != before[p] {
			t.Fatal("source plugin changed")
		}
	}
	// An old generated patch is excluded, and regeneration is byte-stable.
	w2, err := readWorld(append(paths, output))
	if err != nil {
		t.Fatal(err)
	}
	files2, _, err := buildOutput(w2, worldPolicy(t, root, w2), map[string]bool{})
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(files[patchName], files2[patchName]) || !bytes.Equal(files["scripts/Requiem/reqtificator_generated.lua"], files2["scripts/Requiem/reqtificator_generated.lua"]) {
		t.Fatal("consumable regeneration drifted")
	}
}
