package main

import (
	"bytes"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func policyProjectRoot(t *testing.T) string {
	t.Helper()
	root, err := filepath.Abs(filepath.Join("..", ".."))
	if err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(filepath.Join(root, "scripts", "Requiem", "reqtificator_policy.lua")); err != nil {
		t.Fatal(err)
	}
	return root
}

func pipelineItem(id, kind string, subtype int) Record {
	r := testRecord(kind).Set("NAME", append([]byte(id), 0)).Set("FNAM", append([]byte(id), 0))
	tag := map[string]string{"WEAP": "WPDT", "ARMO": "AODT", "CLOT": "CTDT"}[kind]
	data := append([]byte(nil), r.Value(tag)...)
	if kind == "WEAP" {
		binary.LittleEndian.PutUint16(data[8:10], uint16(subtype))
	} else {
		binary.LittleEndian.PutUint32(data[:4], uint32(subtype))
	}
	return r.Set(tag, data)
}

func pipelinePlugin(t *testing.T, directory, name string, masters []string, rows []Record) string {
	t.Helper()
	hedr := make([]byte, 300)
	binary.LittleEndian.PutUint32(hedr[:4], math.Float32bits(1.3))
	binary.LittleEndian.PutUint32(hedr[296:], uint32(len(rows)))
	header := Record{Kind: "TES3", Fields: []Field{{Tag: "HEDR", Data: hedr}}}
	for _, master := range masters {
		header.Fields = append(header.Fields, Field{Tag: "MAST", Data: append([]byte(master), 0)}, Field{Tag: "DATA", Data: make([]byte, 8)})
	}
	var data bytes.Buffer
	data.Write(header.Raw())
	for _, row := range rows {
		data.Write(row.Raw())
	}
	path := filepath.Join(directory, name)
	if err := os.WriteFile(path, data.Bytes(), 0600); err != nil {
		t.Fatal(err)
	}
	return path
}

// These existing audit rows supply immutable native subtype facts only. Every
// price, material, class and handling expectation is calculated by the actual
// installed Lua policy, without a test copy of its formulas.
func armorNativeCohort(t *testing.T, root string) []Record {
	t.Helper()
	data, err := os.ReadFile(filepath.Join(root, "docs", "data", "morrowind_armor", "armor_balance_20261026.json"))
	if err != nil {
		t.Fatal(err)
	}
	var audit struct {
		Rows []struct {
			ID   string `json:"record_id"`
			Type int    `json:"armor_type"`
		} `json:"rows"`
	}
	if err := json.Unmarshal(data, &audit); err != nil {
		t.Fatal(err)
	}
	var result []Record
	for _, row := range audit.Rows {
		if !strings.HasPrefix(row.ID, "bound_") {
			result = append(result, pipelineItem(row.ID, "ARMO", row.Type).Clear("ENAM"))
		}
	}
	if len(result) != 410 {
		t.Fatalf("native armor fixture cohort changed: %d", len(result))
	}
	return result
}

func worldPolicy(t *testing.T, root string, world inputWorld) map[string]any {
	t.Helper()
	input := map[string]any{}
	for id, source := range world.Items {
		if source.Record.Deleted() {
			continue
		}
		row, err := source.Record.Native()
		if err != nil {
			t.Fatal(err)
		}
		row["sourcePlugin"], row["originPlugin"] = source.Plugin, source.Origin
		input[id] = row
	}
	policy, err := evaluatePolicy(root, input)
	if err != nil {
		t.Fatal(err)
	}
	_, ownerHashes, err := installedLoadOwners(root)
	if err != nil {
		t.Fatal(err)
	}
	for path, hash := range ownerHashes {
		object(policy["policySourceHashes"])[path] = hash
	}
	return policy
}

func outputRecords(t *testing.T, data []byte) (Record, map[string]Record) {
	t.Helper()
	path := filepath.Join(t.TempDir(), patchName)
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
	var header Record
	rows := map[string]Record{}
	if err := readRecords(path, func(row Record) error {
		if row.Kind == "TES3" {
			header = row
			return nil
		}
		if _, exists := rows[row.ID()]; exists {
			return fmt.Errorf("duplicate generated identity: %s", row.ID())
		}
		rows[row.ID()] = row
		return nil
	}); err != nil {
		t.Fatal(err)
	}
	return header, rows
}

func assertUnmanagedPreserved(t *testing.T, source, result Record, managed map[string]bool) {
	t.Helper()
	if source.Kind != result.Kind || source.Unknown != result.Unknown || source.Flags != result.Flags {
		t.Fatalf("record header/identity flags changed for %s", source.ID())
	}
	var a, b []Field
	for _, f := range source.Fields {
		if !managed[f.Tag] {
			a = append(a, f)
		}
	}
	for _, f := range result.Fields {
		if !managed[f.Tag] {
			b = append(b, f)
		}
	}
	if len(a) != len(b) {
		t.Fatalf("unmanaged field count changed for %s", source.ID())
	}
	for i := range a {
		if a[i].Tag != b[i].Tag || !bytes.Equal(a[i].Data, b[i].Data) {
			t.Fatalf("unmanaged %s changed for %s", a[i].Tag, source.ID())
		}
	}
	before, err := source.Native()
	if err != nil {
		t.Fatal(err)
	}
	after, err := result.Native()
	if err != nil {
		t.Fatal(err)
	}
	if before["enchantCapacity"] != after["enchantCapacity"] {
		t.Fatalf("native capacity changed for %s: %v -> %v", source.ID(), before["enchantCapacity"], after["enchantCapacity"])
	}
}

func TestPipelineRealPolicyPreservesWinningReplacers(t *testing.T) {
	root, directory := policyProjectRoot(t), t.TempDir()
	baseRows := armorNativeCohort(t, root)
	baseRows = append(baseRows, pipelineItem("iron dagger", "WEAP", 0).Clear("ENAM"),
		pipelineItem("iron flamesword", "WEAP", 0).Set("ENAM", []byte("flame_enu\x00")),
		pipelineItem("steel longsword", "WEAP", 1).Clear("ENAM"),
		pipelineItem("caius_shirt", "CLOT", 2).Set("ENAM", []byte("caius' subtlety\x00")),
		pipelineItem("restoration_shirt", "CLOT", 2).Set("ENAM", []byte("vigor_en\x00")))
	baseByID := map[string]Record{}
	for _, row := range baseRows {
		baseByID[row.ID()] = row
	}
	base := pipelinePlugin(t, directory, "Morrowind.esm", nil, baseRows)
	libraryID := "unselected_library_weapon"
	library := pipelinePlugin(t, directory, "OAAB_Data.esm", []string{"Morrowind.esm"},
		[]Record{pipelineItem(libraryID, "WEAP", 1)})
	stale := pipelineItem("iron dagger", "WEAP", 0).Set("MODL", []byte("frozen_requiem.nif\x00"))
	staleClothes := pipelineItem("caius_shirt", "CLOT", 2).Set("MODL", []byte("old_shirt.nif\x00"))
	initialWorld, err := readWorld([]string{base, library})
	if err != nil {
		t.Fatal(err)
	}
	initialPolicy := worldPolicy(t, root, initialWorld)
	ownRows := []Record{stale, staleClothes, pipelineItem("steel longsword", "WEAP", 1)}
	enchantments := map[string]bool{}
	for _, plan := range object(initialPolicy["known"]) {
		target := textValue(object(object(plan)["enchantment"])["id"])
		if target != "" && !enchantments[target] {
			ownRows = append(ownRows, Record{Kind: "ENCH", Fields: []Field{{Tag: "NAME", Data: append([]byte(target), 0)}, {Tag: "ENDT", Data: make([]byte, 16)}}})
			enchantments[target] = true
		}
	}
	own := pipelinePlugin(t, directory, "Requiem.omwaddon", []string{"Morrowind.esm"}, ownRows)
	replacer := map[string]Record{}
	for _, row := range []Record{baseByID["iron dagger"], baseByID["iron flamesword"], baseByID["caius_shirt"], baseRows[0]} {
		row = row.Set("MODL", []byte("latest_replacer/"+row.ID()+".nif\x00")).
			Set("ITEX", []byte("latest_replacer/"+row.ID()+".dds\x00")).
			Set("SCRI", []byte("winning_quest_script\x00")).
			Set("FNAM", []byte("Winning external label\x00"))
		row.Flags, row.Unknown = 0x1400, 0x76543210
		replacer[row.ID()] = row
	}
	deleted := Record{Kind: "WEAP", Flags: 0x20, Fields: []Field{{Tag: "NAME", Data: []byte("steel longsword\x00")}}}
	// A plugin that changes an authored recipient's actual slot must be
	// reported/skipped rather than receiving an unrelated former slot's policy.
	changedSlot := pipelineItem("restoration_shirt", "CLOT", 8)
	replacementRows := []Record{deleted, changedSlot}
	for _, id := range sortedKeys(replacer) {
		replacementRows = append(replacementRows, replacer[id])
	}
	replacement := pipelinePlugin(t, directory, "Visual Replacer.esp", []string{"Morrowind.esm"}, replacementRows)
	newItem := pipelineItem("test_unknown_sword", "WEAP", 1).Set("MODL", []byte("new_mod/unique.nif\x00"))
	matched := pipelineItem("test_matching_dagger", "WEAP", 0).Set("MODL", replacer["iron dagger"].Value("MODL"))
	// A selected mod overriding an unselected library item does not acquire
	// ownership of that library's entire content scope.
	libraryOverride := pipelineItem(libraryID, "WEAP", 1).Set("MODL", []byte("selected_mod/library_replacer.nif\x00"))
	newMod := pipelinePlugin(t, directory, "New Gear.esp", []string{"Morrowind.esm"}, []Record{newItem, matched, libraryOverride})
	paths := []string{base, library, own, replacement, newMod}
	world, err := readWorld(paths)
	if err != nil {
		t.Fatal(err)
	}
	policy := worldPolicy(t, root, world)
	// Never emit an ENAM reference to a missing native/owned ENCH definition.
	badPolicy := map[string]any{}
	for key, value := range policy {
		badPolicy[key] = value
	}
	badKnown := map[string]any{}
	for id, value := range object(policy["known"]) {
		badKnown[id] = value
	}
	badPlan := map[string]any{}
	for key, value := range object(badKnown["iron flamesword"]) {
		badPlan[key] = value
	}
	badPlan["enchantment"] = map[string]any{"id": "requiem_missing_private_enchantment"}
	badKnown["iron flamesword"], badPolicy["known"] = badPlan, badKnown
	if _, _, err := buildOutput(world, badPolicy, map[string]bool{"new gear.esp": true}); err == nil {
		t.Fatal("missing assigned private ENCH accepted")
	}
	files, report, err := buildOutput(world, policy, map[string]bool{"new gear.esp": true})
	if err != nil {
		t.Fatal(err)
	}
	header, rows := outputRecords(t, files[patchName])
	if len(rows) == 0 || header.Kind != "TES3" {
		t.Fatal("empty generated patch")
	}
	for id, source := range replacer {
		row, exists := rows[id]
		if !exists {
			t.Fatalf("winning replacer correction omitted for %s", id)
		}
		tag := map[string]string{"WEAP": "WPDT", "ARMO": "AODT", "CLOT": "CTDT"}[source.Kind]
		assertUnmanagedPreserved(t, source, row, map[string]bool{tag: true, "ENAM": true})
		if !bytes.Equal(row.Value("FNAM"), source.Value("FNAM")) {
			t.Fatalf("external display-name replacement overwritten for %s", id)
		}
	}
	if rows["caius_shirt"].Value("ENAM") != nil {
		t.Fatal("approved clothing enchantment removal not applied")
	}
	if got := ztext(rows["iron flamesword"].Value("ENAM")); got != "requiem_elem_iron_flamesword_en" {
		t.Fatalf("private Requiem enchantment not applied: %q", got)
	}
	dagger, _ := rows["iron dagger"].Native()
	if dagger["speed"] != float64(2.5) || math.Abs(dagger["reach"].(float64)-0.5) > 1e-6 {
		t.Fatalf("approved shared dagger handling not applied: %v", dagger)
	}
	if _, resurrected := rows["steel longsword"]; resurrected {
		t.Fatal("deleted winning item resurrected from stale Requiem record")
	}
	if _, patchedWrongSlot := rows["restoration_shirt"]; patchedWrongSlot {
		t.Fatal("authored clothing policy was applied after its native slot changed")
	}
	foundSlotReport := false
	for _, skip := range report["skipped"].([]any) {
		row := object(skip)
		if row["id"] == "restoration_shirt" && row["reason"] == "authored-subtype-changed" {
			foundSlotReport = true
		}
	}
	if !foundSlotReport {
		t.Fatal("changed authored slot was not identified in the report")
	}
	if _, leaked := rows[libraryID]; leaked {
		t.Fatal("selected replacer expanded scope into an unselected source library")
	}
	assertUnmanagedPreserved(t, newItem, rows[newItem.ID()], map[string]bool{"WPDT": true})
	if got := ztext(rows[newItem.ID()].Value("ENAM")); got != "Native_Enchant" {
		t.Fatalf("unmapped mod enchantment silently discarded: %q", got)
	}
	generated := files["scripts/Requiem/reqtificator_generated.lua"]
	if bytes.Contains(generated, []byte(libraryID)) {
		t.Fatal("unselected library received generated gameplay metadata")
	}
	for _, want := range []string{"test_unknown_sword", "test_matching_dagger", "unknown", "known", "exact-model", "craftable", "false"} {
		if !bytes.Contains(generated, []byte(want)) {
			t.Fatalf("missing generated metadata %q", want)
		}
	}
	unresolved, _ := report["unresolvedMaterials"].([]any)
	if len(unresolved) != 1 || object(unresolved[0])["id"] != newItem.ID() {
		t.Fatalf("unknown-material report lost evidence: %v", unresolved)
	}
	if err := verifyInputs(world); err != nil {
		t.Fatal(err)
	}
	firstOut := filepath.Join(directory, "first-output")
	if err := writeOutput(firstOut, files, false); err != nil {
		t.Fatal(err)
	}
	// Rerunning with the old patch active must produce byte-identical output and
	// exclude it as an input/master rather than accumulating generated records.
	withOldPatch := append(append([]string{}, paths...), filepath.Join(firstOut, patchName))
	secondWorld, err := readWorld(withOldPatch)
	if err != nil {
		t.Fatal(err)
	}
	secondFiles, _, err := buildOutput(secondWorld, worldPolicy(t, root, secondWorld), map[string]bool{"new gear.esp": true})
	if err != nil {
		t.Fatal(err)
	}
	for name, before := range files {
		if !bytes.Equal(before, secondFiles[name]) {
			t.Fatalf("rerun with previous patch changed %s", name)
		}
	}
	for _, field := range header.Fields {
		if field.Tag == "MAST" && strings.EqualFold(ztext(field.Data), patchName) {
			t.Fatal("generated patch depends on itself")
		}
	}
	if err := writeOutput(firstOut, files, true); err != nil {
		t.Fatal(err)
	}
	// Exercise the actual command pipeline as well as its separately observed
	// output. This must read the installed Lua, write only the selected output
	// directory and support subsequent --check without rewriting source plugins.
	commandOut := filepath.Join(directory, "command-output")
	var configuration strings.Builder
	fmt.Fprintf(&configuration, "data=\"%s\"\n", directory)
	for _, path := range paths {
		fmt.Fprintf(&configuration, "content=%s\n", filepath.Base(path))
	}
	// The previous patch is enabled in configuration but absent from the data
	// directory. Exclude it before plugin resolution, so a clean regeneration
	// does not require a missing output to exist in advance.
	fmt.Fprintf(&configuration, "content=%s\ncontent=Requiem.omwscripts\n", patchName)
	configPath := writeTestConfig(t, directory, configuration.String())
	o := options{Root: root, Out: commandOut, Config: configPath, Language: "en", IncludeMods: stringFlags{"New Gear.esp"}}
	if err := run(o); err != nil {
		t.Fatal(err)
	}
	for name, expected := range files {
		actual, err := os.ReadFile(filepath.Join(commandOut, filepath.FromSlash(name)))
		if name == "report.json" && err == nil {
			var gotReport, expectedReport map[string]any
			if err := json.Unmarshal(actual, &gotReport); err != nil {
				t.Fatal(err)
			}
			if err := json.Unmarshal(expected, &expectedReport); err != nil {
				t.Fatal(err)
			}
			configHash, err := fileHash(configPath)
			if err != nil || object(gotReport["configurationHashes"])[configPath] != configHash {
				t.Fatalf("actual command report omitted configuration hash: %v", err)
			}
			delete(gotReport, "configurationHashes")
			actual, _ = json.Marshal(gotReport)
			expected, _ = json.Marshal(expectedReport)
		}
		if err != nil || !bytes.Equal(actual, expected) {
			t.Fatalf("command pipeline output differs for %s: %v", name, err)
		}
	}
	o.Check = true
	if err := run(o); err != nil {
		t.Fatal(err)
	}
	if err := verifyInputs(world); err != nil {
		t.Fatal(err)
	}
}

func TestPipelineSourceMutationDetected(t *testing.T) {
	directory := t.TempDir()
	path := pipelinePlugin(t, directory, "Morrowind.esm", nil, []Record{pipelineItem("iron dagger", "WEAP", 0)})
	world, err := readWorld([]string{path})
	if err != nil {
		t.Fatal(err)
	}
	f, err := os.OpenFile(path, os.O_APPEND|os.O_WRONLY, 0600)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := f.Write([]byte("changed after snapshot")); err != nil {
		t.Fatal(err)
	}
	if err := f.Close(); err != nil {
		t.Fatal(err)
	}
	if err := verifyInputs(world); err == nil || !strings.Contains(err.Error(), "changed during generation") {
		t.Fatalf("source mutation not rejected: %v", err)
	}
}

func TestPipelineRejectsUnsupportedTES3Header(t *testing.T) {
	directory := t.TempDir()
	path := pipelinePlugin(t, directory, "Morrowind.esm", nil, nil)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	// HEDR starts after the 16-byte record and 8-byte subrecord headers.
	binary.LittleEndian.PutUint32(data[24:28], math.Float32bits(1.7))
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
	if _, err := readWorld([]string{path}); err == nil {
		t.Fatal("unsupported TES3 1.7 source accepted as 1.3")
	}
}

func TestPipelineRejectsAmbiguousNativeFields(t *testing.T) {
	for _, tag := range []string{"NAME", "MODL", "ENAM", "WPDT"} {
		t.Run(tag, func(t *testing.T) {
			row := pipelineItem("iron dagger", "WEAP", 0)
			row.Fields = append(row.Fields, Field{Tag: tag, Data: append([]byte(nil), row.Value(tag)...)})
			path := pipelinePlugin(t, t.TempDir(), "Morrowind.esm", nil, []Record{row})
			if _, err := readWorld([]string{path}); err == nil || !strings.Contains(err.Error(), "duplicate") {
				t.Fatalf("ambiguous singular %s accepted: %v", tag, err)
			}
		})
	}
	path := pipelinePlugin(t, t.TempDir(), "Morrowind.esm", nil, nil)
	var header Record
	if err := readRecords(path, func(row Record) error { header = row; return nil }); err != nil {
		t.Fatal(err)
	}
	header.Fields = append(header.Fields, Field{Tag: "HEDR", Data: append([]byte(nil), header.Value("HEDR")...)})
	if err := os.WriteFile(path, header.Raw(), 0600); err != nil {
		t.Fatal(err)
	}
	if _, err := readWorld([]string{path}); err == nil {
		t.Fatal("duplicate HEDR accepted")
	}
}

func TestPipelineKeepsIndependentCraftGapDisplayName(t *testing.T) {
	for _, externallyRenamed := range []bool{true, false} {
		t.Run(fmt.Sprint(externallyRenamed), func(t *testing.T) {
			directory := t.TempDir()
			id := "ab_w_glasskatana"
			baseline := pipelineItem(id, "WEAP", 1).Clear("ENAM").Set("FNAM", []byte("Original library label\x00"))
			library := pipelinePlugin(t, directory, "OAAB_Data.esm", nil, []Record{baseline})
			own := pipelinePlugin(t, directory, "Requiem.omwaddon", []string{"OAAB_Data.esm"},
				[]Record{baseline.Set("FNAM", []byte("Approved Requiem label\x00"))})
			winner := baseline.Set("MODL", []byte("replacer/new_katana.nif\x00"))
			if externallyRenamed {
				winner = winner.Set("FNAM", []byte("Independent author label\x00"))
			}
			replacer := pipelinePlugin(t, directory, "Katana Replacer.esp", []string{"OAAB_Data.esm"}, []Record{winner})
			world, err := readWorld([]string{library, own, replacer})
			if err != nil {
				t.Fatal(err)
			}
			// Exercise native transport independently of the numerical Lua owners.
			// In particular, the item has no official-master original to compare.
			policy := map[string]any{"known": map[string]any{id: map[string]any{
				"kind": "weapon", "nativeFields": map[string]any{"reach": 0.6}}}}
			files, _, err := buildOutput(world, policy, nil)
			if err != nil {
				t.Fatal(err)
			}
			_, rows := outputRecords(t, files[patchName])
			got := rows[id]
			want := "Approved Requiem label"
			if externallyRenamed {
				want = "Independent author label"
			}
			if ztext(got.Value("FNAM")) != want || !bytes.Equal(got.Value("MODL"), winner.Value("MODL")) {
				t.Fatalf("craft-gap independent appearance/name lost: %q", got.Value("FNAM"))
			}
		})
	}
}

func TestPipelineValidatesLoadOwnedEnchantmentAvailability(t *testing.T) {
	directory := t.TempDir()
	id, target, owner := "iron flamesword", "requiem_elem_iron_flamesword_en", "scripts/Requiem/content.lua"
	base := pipelinePlugin(t, directory, "Morrowind.esm", nil, []Record{pipelineItem(id, "WEAP", 0)})
	world, err := readWorld([]string{base})
	if err != nil {
		t.Fatal(err)
	}
	world.LoadOwners = map[string]bool{owner: true}
	declaration := map[string]any{"owner": owner, "creates": true}
	policy := map[string]any{
		"known":                 map[string]any{id: map[string]any{"kind": "weapon", "enchantment": map[string]any{"id": target}}},
		"loadOwnedEnchantments": map[string]any{target: declaration},
	}
	if _, _, err := buildOutput(world, policy, nil); err != nil {
		t.Fatalf("registered LOAD private ENCH rejected merely because no native ENCH exists: %v", err)
	}
	world.LoadOwners[owner] = false
	if _, _, err := buildOutput(world, policy, nil); err == nil {
		t.Fatal("unregistered LOAD owner promised a missing private ENCH")
	}
	world.LoadOwners[owner] = true
	declaration["creates"] = false
	if _, _, err := buildOutput(world, policy, nil); err == nil {
		t.Fatal("conditional native ENCH rewrite promised to create a missing record")
	}
	declaration["creates"] = true
	declaration["requiresNativeSource"] = "original_native_en"
	if _, _, err := buildOutput(world, policy, nil); err == nil {
		t.Fatal("LOAD profile promised availability despite missing required native source")
	}
	world.Enchantments["original_native_en"] = true
	if _, _, err := buildOutput(world, policy, nil); err != nil {
		t.Fatalf("LOAD profile with real required source rejected: %v", err)
	}
}
