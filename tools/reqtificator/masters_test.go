package main

import (
	"fmt"
	"path/filepath"
	"reflect"
	"testing"
)

func mastersNamedRecord(kind, id string) Record {
	return Record{Kind: kind, Fields: []Field{{Tag: "NAME", Data: append([]byte(id), 0)}}}
}

func mastersScriptRecord(id string) Record {
	header := make([]byte, 52)
	copy(header[:32], id)
	return Record{Kind: "SCPT", Fields: []Field{{Tag: "SCHD", Data: header}}}
}

func assertOutputMasters(t *testing.T, world inputWorld, patches []Record, contributors map[string]bool, want []string) {
	t.Helper()
	got, err := outputMasters(world, patches, contributors)
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(got, want) && !(len(got) == 0 && len(want) == 0) {
		t.Fatalf("wrong output masters:\n got: %v\nwant: %v", got, want)
	}
}

func TestOutputMastersTracksTypedReferencesAndTransitiveOwners(t *testing.T) {
	directory := t.TempDir()
	core := pipelinePlugin(t, directory, "Core.esm", nil, nil)
	middle := pipelinePlugin(t, directory, "Middle.esm", []string{"cOrE.EsM"}, nil)
	item := pipelineItem("managed_coat", "CLOT", 0).
		Set("ENAM", []byte("ShArEd_Id\x00")).
		Set("SCRI", []byte("PinnedScript\x00")).
		Set("BNAM", []byte("male_part\x00")).
		Set("CNAM", []byte("female_part\x00"))
	item.Fields = append(item.Fields,
		Field{Tag: "INDX", Data: []byte{9}}, Field{Tag: "BNAM", Data: []byte("second_male_part\x00")},
		Field{Tag: "CNAM", Data: []byte("second_female_part\x00")})
	origin := pipelinePlugin(t, directory, "Original Gear.esm", []string{"Core.esm"}, []Record{item})
	firstEnchant := pipelinePlugin(t, directory, "First Enchant.esp", nil, []Record{mastersNamedRecord("ENCH", "shared_id")})
	firstScript := pipelinePlugin(t, directory, "First Script.esp", nil, []Record{mastersScriptRecord("pinnedscript")})
	firstBody := pipelinePlugin(t, directory, "First Bodies.esp", nil, []Record{
		mastersNamedRecord("BODY", "male_part"), mastersNamedRecord("BODY", "female_part"),
	})
	secondMale := pipelinePlugin(t, directory, "Second Male.esp", nil, []Record{mastersNamedRecord("BODY", "second_male_part")})
	secondFemale := pipelinePlugin(t, directory, "Second Female.esp", nil, []Record{mastersNamedRecord("BODY", "second_female_part")})
	lastEnchant := pipelinePlugin(t, directory, "Latest Enchant.esp", nil, []Record{mastersNamedRecord("ENCH", "SHARED_ID")})
	lastScript := pipelinePlugin(t, directory, "Latest Script.esp", nil, []Record{mastersScriptRecord("PINNEDSCRIPT")})
	lastBody := pipelinePlugin(t, directory, "Latest Bodies.esp", nil, []Record{mastersNamedRecord("BODY", "MALE_PART")})
	winner := pipelinePlugin(t, directory, "Winning Gear.esp", nil, []Record{item.Set("FNAM", []byte("Winning coat\x00"))})
	contributor := pipelinePlugin(t, directory, "Extra Visual.esp", []string{"Middle.esm"}, nil)
	// Same ID in another record type must not replace the ENCH provider.
	orphanBody := pipelinePlugin(t, directory, "Unrelated Body.esp", nil, []Record{mastersNamedRecord("BODY", "shared_id")})
	ui := pipelinePlugin(t, directory, "UiModes.omwscripts.esp", nil, nil)
	paths := []string{core, middle, origin, firstEnchant, firstScript, firstBody,
		secondMale, secondFemale, lastEnchant, lastScript, lastBody, winner, contributor, orphanBody, ui}
	world, err := readWorld(paths)
	if err != nil {
		t.Fatal(err)
	}
	assertOutputMasters(t, world, []Record{item}, map[string]bool{"extra visual.esp": true},
		[]string{core, middle, origin, firstEnchant, firstScript, firstBody,
			secondMale, secondFemale, lastEnchant, lastScript, lastBody, winner, contributor})
}

func TestOutputMastersKeepsTrueOriginOfRequiemOnlyLocalizedItems(t *testing.T) {
	directory := t.TempDir()
	core := pipelinePlugin(t, directory, "Core.esm", nil, nil)
	item := pipelineItem("requiem_only_sword", "WEAP", 1).Clear("SCRI").Clear("ENAM")
	own := pipelinePlugin(t, directory, "Requiem.omwaddon", []string{"Core.esm"}, []Record{item})
	localized := pipelinePlugin(t, directory, "Requiem_RU.omwaddon", nil,
		[]Record{item.Set("FNAM", []byte("Localized sword\x00"))})
	world, err := readWorld([]string{core, own, localized})
	if err != nil {
		t.Fatal(err)
	}
	assertOutputMasters(t, world, []Record{item}, nil, []string{core, own, localized})
}

func TestOutputMastersIgnoresUnresolvedLinksAndWeaponBodyLookalikes(t *testing.T) {
	directory := t.TempDir()
	// These unresolved ENAM/SCRI strings already exist in the fixture. Master
	// pruning must preserve the previous acceptance of unrelated foreign data.
	item := pipelineItem("managed_sword", "WEAP", 1)
	gear := pipelinePlugin(t, directory, "Gear.esp", nil, []Record{item})
	bodies := pipelinePlugin(t, directory, "Unrelated Bodies.esp", nil,
		[]Record{mastersNamedRecord("BODY", "body_1"), mastersNamedRecord("BODY", "body_2")})
	world, err := readWorld([]string{gear, bodies})
	if err != nil {
		t.Fatal(err)
	}
	assertOutputMasters(t, world, []Record{item}, nil, []string{gear})
	assertOutputMasters(t, world, nil, nil, nil)
}

func TestOutputMastersLimitsSelectedMastersRatherThanAllInputs(t *testing.T) {
	directory := t.TempDir()
	var paths []string
	for i := 0; i < 256; i++ {
		paths = append(paths, pipelinePlugin(t, directory, fmt.Sprintf("Unrelated%03d.esp", i), nil, nil))
	}
	item := pipelineItem("managed_sword", "WEAP", 1).Clear("ENAM").Clear("SCRI")
	gear := pipelinePlugin(t, directory, "Gear.esp", nil, []Record{item})
	paths = append(paths, gear)
	world, err := readWorld(paths)
	if err != nil {
		t.Fatal(err)
	}
	masters, err := outputMasters(world, []Record{item}, nil)
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(masters, []string{gear}) {
		t.Fatalf("unrelated inputs became masters: %v", masters)
	}
	if _, err := buildHeader(masters, 1); err != nil {
		t.Fatalf("large input list rejected despite only one required master: %v", err)
	}
}

func TestBuildOutputMastersIncludeActualAppearanceContributors(t *testing.T) {
	directory := t.TempDir()
	core := pipelinePlugin(t, directory, "Core.esm", nil, nil)
	base := pipelineItem("ordinary_source", "WEAP", 1).Clear("ENAM").Clear("SCRI")
	source := pipelinePlugin(t, directory, "Source Appearance.esp", []string{"Core.esm"}, []Record{base})
	visual := pipelineItem("visual_template", "WEAP", 1).Clear("ENAM").Clear("SCRI").
		Set("MODL", []byte("visual_template.nif\x00"))
	template := pipelinePlugin(t, directory, "Visual Template.esp", []string{"Core.esm"}, []Record{visual})
	clone := pipelineItem("requiem_clone", "WEAP", 1).Clear("ENAM").Clear("SCRI").
		Set("FNAM", []byte("Clone label\x00"))
	own := pipelinePlugin(t, directory, "Requiem.omwaddon", []string{"Core.esm"}, []Record{clone})
	localized := pipelinePlugin(t, directory, "Requiem_RU.omwaddon", nil, []Record{clone})
	ui := pipelinePlugin(t, directory, "UiModes.omwscripts.esp", nil, nil)
	paths := []string{core, source, template, own, localized, ui}
	world, err := readWorld(paths)
	if err != nil {
		t.Fatal(err)
	}
	policy := map[string]any{"known": map[string]any{"requiem_clone": map[string]any{
		"kind": "weapon", "sourceId": "ordinary_source", "visualTemplateId": "visual_template",
		"nativeFields": map[string]any{"reach": 0.7},
	}}}
	files, report, err := buildOutput(world, policy, nil)
	if err != nil {
		t.Fatal(err)
	}
	header, rows := outputRecords(t, files[patchName])
	var got []string
	for _, field := range header.Fields {
		if field.Tag == "MAST" {
			got = append(got, ztext(field.Data))
		}
	}
	var want []string
	for _, path := range paths[:len(paths)-1] {
		want = append(want, filepath.Base(path))
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("actual source/template contributors lost or unrelated UI retained: got %v, want %v", got, want)
	}
	if len(rows) != 1 || ztext(rows["requiem_clone"].Value("MODL")) != "visual_template.nif" {
		t.Fatal("dependency pruning changed emitted item content")
	}
	if !reflect.DeepEqual(report["loadOrder"], paths) {
		t.Fatal("master pruning removed inputs from the audit report")
	}
}

func TestBuildOutputMastersExcludeUnusedLocalizedNameOwner(t *testing.T) {
	directory := t.TempDir()
	item := pipelineItem("managed_sword", "WEAP", 1).Clear("ENAM").Clear("SCRI")
	base := pipelinePlugin(t, directory, "Original.esm", nil, []Record{item})
	ownItem := item.Set("FNAM", []byte("Localized Requiem label\x00"))
	own := pipelinePlugin(t, directory, "Requiem.omwaddon", []string{"Original.esm"}, []Record{ownItem})
	localized := pipelinePlugin(t, directory, "Requiem_RU.omwaddon", []string{"Requiem.omwaddon"}, []Record{ownItem})
	winner := item.Set("FNAM", []byte("Independent author label\x00"))
	replacer := pipelinePlugin(t, directory, "Independent Rename.esp", []string{"Original.esm"}, []Record{winner})
	world, err := readWorld([]string{base, own, localized, replacer})
	if err != nil {
		t.Fatal(err)
	}
	policy := map[string]any{"known": map[string]any{item.ID(): map[string]any{
		"kind": "weapon", "nativeFields": map[string]any{"reach": 0.7},
	}}}
	files, _, err := buildOutput(world, policy, nil)
	if err != nil {
		t.Fatal(err)
	}
	header, rows := outputRecords(t, files[patchName])
	var got []string
	for _, field := range header.Fields {
		if field.Tag == "MAST" {
			got = append(got, ztext(field.Data))
		}
	}
	if want := []string{"Original.esm", "Independent Rename.esp"}; !reflect.DeepEqual(got, want) {
		t.Fatalf("unused localized name owner became a master: got %v, want %v", got, want)
	}
	if ztext(rows[item.ID()].Value("FNAM")) != "Independent author label" {
		t.Fatal("independent display name changed")
	}
}

func TestBuildOutputMastersKeepContributingLocalizedNameOwner(t *testing.T) {
	directory := t.TempDir()
	item := pipelineItem("managed_sword", "WEAP", 1).Clear("ENAM").Clear("SCRI")
	base := pipelinePlugin(t, directory, "Original.esm", nil, []Record{item})
	ownItem := item.Set("FNAM", []byte("Localized Requiem label\x00"))
	own := pipelinePlugin(t, directory, "Requiem.omwaddon", []string{"Original.esm"}, []Record{ownItem})
	localized := pipelinePlugin(t, directory, "Requiem_RU.omwaddon", []string{"Requiem.omwaddon"}, []Record{ownItem})
	winner := item.Set("MODL", []byte("independent_appearance.nif\x00"))
	replacer := pipelinePlugin(t, directory, "Independent Appearance.esp", []string{"Original.esm"}, []Record{winner})
	ui := pipelinePlugin(t, directory, "Unrelated UI.esp", nil, nil)
	world, err := readWorld([]string{base, own, localized, replacer, ui})
	if err != nil {
		t.Fatal(err)
	}
	policy := map[string]any{"known": map[string]any{item.ID(): map[string]any{
		"kind": "weapon", "nativeFields": map[string]any{"reach": 0.7},
	}}}
	files, _, err := buildOutput(world, policy, nil)
	if err != nil {
		t.Fatal(err)
	}
	header, rows := outputRecords(t, files[patchName])
	var got []string
	for _, field := range header.Fields {
		if field.Tag == "MAST" {
			got = append(got, ztext(field.Data))
		}
	}
	want := []string{"Original.esm", "Requiem.omwaddon", "Requiem_RU.omwaddon", "Independent Appearance.esp"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("contributing localized name owner lost: got %v, want %v", got, want)
	}
	row := rows[item.ID()]
	if ztext(row.Value("FNAM")) != "Localized Requiem label" || ztext(row.Value("MODL")) != "independent_appearance.nif" {
		t.Fatal("localized name and independent appearance were not both preserved")
	}
}

func TestBuildOutputMastersKeepNativeSourceForDynamicLoadEnchantment(t *testing.T) {
	directory := t.TempDir()
	item := pipelineItem("managed_sword", "WEAP", 1).Clear("ENAM").Clear("SCRI")
	gear := pipelinePlugin(t, directory, "Gear.esm", nil, []Record{item})
	nativeSource := pipelinePlugin(t, directory, "Native Enchantment Source.esp", nil,
		[]Record{mastersNamedRecord("ENCH", "original_native_en")})
	ui := pipelinePlugin(t, directory, "Unrelated UI.esp", nil, nil)
	world, err := readWorld([]string{gear, nativeSource, ui})
	if err != nil {
		t.Fatal(err)
	}
	target, owner := "requiem_dynamic_enchantment", "scripts/Requiem/content.lua"
	world.LoadOwners = map[string]bool{owner: true}
	policy := map[string]any{
		"known": map[string]any{item.ID(): map[string]any{
			"kind": "weapon", "enchantment": map[string]any{"id": target},
		}},
		"loadOwnedEnchantments": map[string]any{target: map[string]any{
			"owner": owner, "creates": true, "requiresNativeSource": "original_native_en",
		}},
	}
	files, _, err := buildOutput(world, policy, nil)
	if err != nil {
		t.Fatal(err)
	}
	header, rows := outputRecords(t, files[patchName])
	var got []string
	for _, field := range header.Fields {
		if field.Tag == "MAST" {
			got = append(got, ztext(field.Data))
		}
	}
	want := []string{"Gear.esm", "Native Enchantment Source.esp"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("LOAD enchantment's required native source lost: got %v, want %v", got, want)
	}
	if ztext(rows[item.ID()].Value("ENAM")) != target {
		t.Fatal("dynamic enchantment assignment changed")
	}
}
