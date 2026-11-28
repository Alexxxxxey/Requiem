// Requiem's standalone TES3 compatibility compiler. Source plugins are read
// only. The installed Lua owners remain the sole balance/config authority.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"math"
	"os"
	"path/filepath"
	"strings"
)

const patchName = "Requiem_Reqtificator.omwaddon"
const version = "0.2.1"

type stringFlags []string

func (s *stringFlags) String() string         { return strings.Join(*s, ", ") }
func (s *stringFlags) Set(value string) error { *s = append(*s, value); return nil }

type options struct {
	Config, Root, Out, Language string
	Sources, IncludeMods        stringFlags
	DryRun, Check               bool
}

type sourceRecord struct {
	Record         Record
	Plugin, Origin string
}

type inputWorld struct {
	Consumables, OwnConsumables, ConsumableBaselines map[string]sourceRecord
	Items, Own, Originals, Baselines                 map[string]sourceRecord
	Hashes                                           map[string]string
	Paths                                            []string
	Enchantments                                     map[string]bool
	LoadOwners                                       map[string]bool
	Dependencies                                     dependencyIndex
}

func ownedPlugin(name string) bool {
	switch strings.ToLower(filepath.Base(name)) {
	case "requiem.omwaddon", "requiem_ru.omwaddon", "requiem_en.omwaddon":
		return true
	}
	return false
}

func readWorld(paths []string) (inputWorld, error) {
	w := inputWorld{Items: map[string]sourceRecord{}, Own: map[string]sourceRecord{},
		Originals: map[string]sourceRecord{}, Baselines: map[string]sourceRecord{}, Hashes: map[string]string{}, Enchantments: map[string]bool{}, Dependencies: newDependencyIndex()}
	loaded := map[string]bool{}
	for _, path := range paths {
		name := filepath.Base(path)
		if strings.EqualFold(name, patchName) {
			continue
		}
		if loaded[strings.ToLower(name)] {
			return w, fmt.Errorf("duplicate plugin: %s", name)
		}
		hash, err := fileHash(path)
		if err != nil {
			return w, err
		}
		w.Hashes[path] = hash
		w.Paths = append(w.Paths, path)
		first := true
		err = readRecords(path, func(r Record) error {
			if first {
				first = false
				if r.Kind != "TES3" {
					return fmt.Errorf("%s: missing TES3 header", name)
				}
				if err := validateHeader(r); err != nil {
					return err
				}
				for _, f := range r.Fields {
					if f.Tag == "MAST" && !loaded[strings.ToLower(ztext(f.Data))] {
						return fmt.Errorf("%s: missing or out-of-order master %s", name, ztext(f.Data))
					}
				}
				w.Dependencies.observe(name, r)
				return nil
			}
			if r.Kind == "TES3" {
				return fmt.Errorf("unexpected second TES3 header")
			}
			w.Dependencies.observe(name, r)
			if r.Kind == "ENCH" {
				w.Enchantments[r.ID()] = !r.Deleted()
				return nil
			}
			if r.Kind == "ALCH" || r.Kind == "BOOK" {
				return w.observeConsumable(name, r)
			}
			if r.Kind != "WEAP" && r.Kind != "ARMO" && r.Kind != "CLOT" {
				return nil
			}
			if err := validateEquipmentFields(r); err != nil {
				return err
			}
			id := r.ID()
			if id == "" {
				return fmt.Errorf("%s: equipment with empty ID", name)
			}
			if _, exists := w.Baselines[id]; !exists {
				w.Baselines[id] = sourceRecord{r, name, name}
			}
			if ownedPlugin(name) {
				w.Own[id] = sourceRecord{r, name, name}
				return nil
			}
			origin := name
			if old, exists := w.Items[id]; exists {
				origin = old.Origin
				if old.Record.Kind != r.Kind {
					return fmt.Errorf("record kind collision: %s", id)
				}
			}
			w.Items[id] = sourceRecord{r, name, origin}
			if strings.EqualFold(name, "Morrowind.esm") || strings.EqualFold(name, "Tribunal.esm") || strings.EqualFold(name, "Bloodmoon.esm") {
				w.Originals[id] = sourceRecord{r, name, origin}
			}
			return nil
		})
		if err != nil {
			return w, fmt.Errorf("read %s: %w", name, err)
		}
		if first {
			return w, fmt.Errorf("empty plugin: %s", name)
		}
		loaded[strings.ToLower(name)] = true
	}
	// Keep actual Requiem-only identities, while ignoring its stale whole-record
	// copies of original items as a source of replacer appearance.
	for id, row := range w.Own {
		if _, exists := w.Items[id]; !exists {
			w.Items[id] = row
		}
	}
	for id, row := range w.OwnConsumables {
		if _, exists := w.Consumables[id]; !exists {
			w.Consumables[id] = row
		}
	}
	return w, nil
}

func validateHeader(r Record) error {
	data, err := r.numericData("HEDR", 300)
	if err != nil {
		return err
	}
	bits := binary.LittleEndian.Uint32(data[:4])
	if bits != math.Float32bits(1.0) && bits != math.Float32bits(1.2) && bits != math.Float32bits(1.3) {
		return fmt.Errorf("unsupported TES3 version %g (expected 1.0, 1.2 or 1.3)", math.Float32frombits(bits))
	}
	return nil
}

func validateEquipmentFields(r Record) error {
	singular := map[string]bool{"NAME": true, "FNAM": true, "MODL": true, "ITEX": true, "SCRI": true, "ENAM": true, "WPDT": true, "AODT": true, "CTDT": true}
	seen := map[string]bool{}
	for _, f := range r.Fields {
		if singular[f.Tag] {
			if seen[f.Tag] {
				return fmt.Errorf("duplicate equipment field %s", f.Tag)
			}
			seen[f.Tag] = true
		}
	}
	if !seen["NAME"] {
		return fmt.Errorf("equipment has no NAME")
	}
	return nil
}

func ztext(data []byte) string { return string(bytes.TrimRight(data, "\x00")) }

func fileHash(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return "", err
	}
	return hex.EncodeToString(h.Sum(nil)), nil
}

func verifyInputs(w inputWorld) error {
	for _, path := range w.Paths {
		hash, err := fileHash(path)
		if err != nil {
			return err
		}
		if hash != w.Hashes[path] {
			return fmt.Errorf("input changed during generation: %s", path)
		}
	}
	return nil
}

func roots(start string) []string {
	var result []string
	for n := 0; n < 8 && start != ""; n++ {
		result = append(result, start)
		next := filepath.Dir(start)
		if next == start {
			break
		}
		start = next
	}
	return result
}

func findRoot(explicit string) (string, error) {
	var candidates []string
	if explicit != "" {
		candidates = []string{explicit}
	} else {
		cwd, _ := os.Getwd()
		exe, _ := os.Executable()
		candidates = append(roots(cwd), roots(filepath.Dir(exe))...)
	}
	for _, candidate := range candidates {
		if st, err := os.Stat(filepath.Join(candidate, "scripts", "Requiem", "balance_config.lua")); err == nil && !st.IsDir() {
			return filepath.Abs(candidate)
		}
	}
	return "", fmt.Errorf("Requiem directory not found; use --root pointing to its scripts directory's parent")
}

func buildHeader(paths []string, count int) (Record, error) {
	if len(paths) > 255 {
		return Record{}, fmt.Errorf("patch needs %d masters, TES3 limit is 255", len(paths))
	}
	header := make([]byte, 300)
	binary.LittleEndian.PutUint32(header, 0x3fa66666) // TES3 version 1.3.
	copy(header[8:40], "Requiem Reqtificator")
	copy(header[40:296], "Generated from the active load order and installed Requiem Lua policy. Load last; regenerate after mod changes.")
	binary.LittleEndian.PutUint32(header[296:], uint32(count))
	r := Record{Kind: "TES3", Fields: []Field{{Tag: "HEDR", Data: header}}}
	for _, path := range paths {
		st, err := os.Stat(path)
		if err != nil {
			return Record{}, err
		}
		data := make([]byte, 8)
		binary.LittleEndian.PutUint64(data, uint64(st.Size()))
		r.Fields = append(r.Fields, Field{Tag: "MAST", Data: append([]byte(filepath.Base(path)), 0)}, Field{Tag: "DATA", Data: data})
	}
	return r, nil
}

func allowedNew(row sourceRecord, includes map[string]bool) bool {
	return includes[strings.ToLower(row.Origin)]
}

func buildOutput(w inputWorld, policy map[string]any, includes map[string]bool) (map[string][]byte, map[string]any, error) {
	known, unknown, metadata := object(policy["known"]), object(policy["unknown"]), object(policy["items"])
	report := map[string]any{"schemaVersion": 1, "generatorVersion": version,
		"inputHashes": w.Hashes, "loadOrder": w.Paths,
		"policySourceHashes": policy["policySourceHashes"],
		"importedPlugins":    sortedKeys(includes),
		"materialPolicy":     "Exact authored IDs, explicit adapters or unambiguous model/type evidence. Unknown remains unknown; names do not assign material.",
		"preservedFields":    "Winning model, icon, body parts, scripts, record flags and all unmanaged bytes. Approved visual substitution uses its winning template.",
		"capacityPolicy":     "Lua only; no native capacity fields are written."}
	var patches []Record
	contributors := map[string]bool{}
	var unresolved, unmapped, skipped, changes []any
	generated := map[string]any{}
	for _, id := range sortedKeys(w.Items) {
		source := w.Items[id]
		if source.Record.Deleted() {
			skipped = append(skipped, map[string]any{"id": id, "reason": "deleted-winning-record", "plugin": source.Plugin})
			continue
		}
		row, isKnown := known[id]
		if !isKnown {
			if !allowedNew(source, includes) {
				continue
			}
			row = unknown[id]
		}
		plan := object(row)
		if len(plan) == 0 {
			continue
		}
		native, err := source.Record.Native()
		if err != nil {
			return nil, nil, err
		}
		if expected, exists := plan["expectedNativeType"]; exists && expected != native["nativeType"] {
			skipped = append(skipped, map[string]any{"id": id, "plugin": source.Plugin, "reason": "authored-subtype-changed", "expected": expected, "actual": native["nativeType"]})
			continue
		}
		if textValue(plan["kind"]) != textValue(native["kind"]) {
			return nil, nil, fmt.Errorf("policy kind mismatch for %s", id)
		}
		before := source.Record
		patched := before
		itemContributors := map[string]bool{source.Plugin: true}
		// A Requiem-only cursed clone retains its identity, but gets the current
		// ordinary source appearance rather than the old frozen native copy.
		if baseID := textValue(plan["sourceId"]); isKnown && baseID != "" && baseID != id {
			if base, ok := w.Items[baseID]; ok && !base.Record.Deleted() && base.Record.Kind == before.Kind {
				patched = base.Record.Set("NAME", append([]byte(id), 0)).Clear("ENAM").Clear("SCRI")
				itemContributors = map[string]bool{base.Plugin: true}
			}
		}
		if template := textValue(plan["visualTemplateId"]); template != "" {
			visual, ok := w.Items[template]
			if !ok || visual.Record.Deleted() {
				return nil, nil, fmt.Errorf("missing visual template %s for %s", template, id)
			}
			for _, tag := range []string{"MODL", "ITEX"} {
				if data := visual.Record.Value(tag); data != nil && !bytes.Equal(data, patched.Value(tag)) {
					patched = patched.Set(tag, data)
					itemContributors[visual.Plugin] = true
				}
			}
		}
		patched, err = applyNativeFields(patched, object(plan["nativeFields"]))
		if err != nil {
			return nil, nil, fmt.Errorf("%s: %w", id, err)
		}
		enchant := object(plan["enchantment"])
		if enchant["clear"] == true {
			patched = patched.Clear("ENAM")
		} else if target := textValue(enchant["id"]); target != "" {
			declaration := object(object(policy["loadOwnedEnchantments"])[asciiLower(target)])
			fromLoad := declaration["creates"] == true && w.LoadOwners[textValue(declaration["owner"])]
			if original := textValue(declaration["requiresNativeSource"]); original != "" && !w.Enchantments[asciiLower(original)] {
				fromLoad = false
			}
			if !w.Enchantments[asciiLower(target)] && !fromLoad {
				return nil, nil, fmt.Errorf("%s: required Requiem enchantment %s is missing from active plugins", id, target)
			}
			if fromLoad {
				w.Dependencies.addRecord(itemContributors, "ENCH", textValue(declaration["requiresNativeSource"]))
			}
			patched = patched.Set("ENAM", append([]byte(target), 0))
		} else if ztext(before.Value("ENAM")) != "" {
			unmapped = append(unmapped, map[string]any{"id": id, "plugin": source.Plugin, "enchantment": ztext(before.Value("ENAM")), "action": "preserved-unreviewed; needs an explicit Requiem profile"})
		}
		// Keep existing approved bilingual labels when they were actually
		// changed by Requiem; an external record's distinct label still wins.
		if own, ok := w.Own[id]; ok && isKnown {
			original, hasOriginal := w.Originals[id]
			if !hasOriginal {
				original, hasOriginal = w.Baselines[id]
			}
			winningName := before.Value("FNAM")
			ownName := own.Record.Value("FNAM")
			if ownName != nil && hasOriginal && bytes.Equal(winningName, original.Record.Value("FNAM")) && !bytes.Equal(ownName, patched.Value("FNAM")) {
				patched = patched.Set("FNAM", ownName)
				itemContributors[own.Plugin] = true
			}
		}
		if !isKnown {
			if entry, exists := metadata[id]; exists {
				generated[id] = entry
			}
			if textValue(plan["materialState"]) != "known" {
				unresolved = append(unresolved, map[string]any{"id": id, "plugin": source.Plugin, "originPlugin": source.Origin, "kind": native["kind"], "nativeType": native["nativeType"], "model": native["model"], "classification": plan["classification"], "fallback": plan["material"]})
			}
		}
		emitted := false
		if !bytes.Equal(patched.Raw(), before.Raw()) {
			patches = append(patches, patched)
			emitted = true
			changes = append(changes, map[string]any{"id": id, "kind": native["kind"], "plugin": source.Plugin, "nativeFields": plan["nativeFields"], "enchantment": enchant, "material": plan["material"], "materialState": plan["materialState"]})
		} else if own, exists := w.Own[id]; exists && !bytes.Equal(own.Record.Raw(), patched.Raw()) && isKnown {
			// Even a visually-only correction must override stale Requiem records.
			patches = append(patches, patched)
			emitted = true
			changes = append(changes, map[string]any{"id": id, "plugin": source.Plugin, "reason": "restore-winning-unmanaged-fields"})
		}
		if emitted {
			for name := range itemContributors {
				contributors[name] = true
			}
		}
	}
	consumablePatches, consumables, consumableRows, err := buildConsumables(w, object(policy["consumables"]), contributors)
	if err != nil {
		return nil, nil, err
	}
	patches = append(patches, consumablePatches...)
	masters, err := outputMasters(w, patches, contributors)
	if err != nil {
		return nil, nil, err
	}
	masterNames := []string{}
	for _, path := range masters {
		masterNames = append(masterNames, filepath.Base(path))
	}
	report["masters"] = masterNames
	header, err := buildHeader(masters, len(patches))
	if err != nil {
		return nil, nil, err
	}
	var data bytes.Buffer
	data.Write(header.Raw())
	for _, r := range patches {
		data.Write(r.Raw())
	}
	luaTable, err := luaData(map[string]any{"schemaVersion": 1, "items": generated, "consumables": consumables}, 0)
	if err != nil {
		return nil, nil, err
	}
	report["unresolvedMaterials"] = unresolved
	report["unmappedEnchantments"] = unmapped
	report["skipped"] = skipped
	report["changes"] = changes
	report["consumables"] = consumableRows
	report["counts"] = map[string]any{"patchedRecords": len(patches), "generatedItems": len(generated), "unresolvedMaterials": len(unresolved), "unmappedEnchantments": len(unmapped), "skipped": len(skipped)}
	object(report["counts"])["consumableRecords"] = len(consumableRows)
	files := map[string][]byte{patchName: data.Bytes(), "scripts/Requiem/reqtificator_generated.lua": []byte("-- Generated by Requiem Reqtificator; do not edit.\nreturn " + luaTable + "\n")}
	reportData, err := json.MarshalIndent(report, "", "  ")
	if err != nil {
		return nil, nil, err
	}
	files["report.json"] = append(reportData, '\n')
	return files, report, nil
}

func run(o options) error {
	root, err := findRoot(o.Root)
	if err != nil {
		return err
	}
	var paths []string
	configHashes := map[string]string{}
	var configuredScripts bool
	if len(o.Sources) > 0 {
		paths = []string(o.Sources)
	} else {
		if o.Config == "" {
			o.Config, err = defaultConfigPath()
			if err != nil {
				return err
			}
		}
		cfg, readErr := readConfiguration(o.Config)
		if readErr != nil {
			return readErr
		}
		content := cfg.Content[:0]
		for _, name := range cfg.Content {
			if strings.EqualFold(filepath.Base(name), "Requiem.omwscripts") {
				configuredScripts = true
			}
			if !strings.EqualFold(filepath.Base(name), patchName) {
				content = append(content, name)
			}
		}
		cfg.Content = content
		if !configuredScripts {
			return fmt.Errorf("Requiem.omwscripts is not active in the selected configuration")
		}
		configHashes = cfg.Hashes
		paths, err = resolvePlugins(cfg)
		if err != nil {
			return err
		}
	}
	if len(paths) == 0 {
		return fmt.Errorf("no active TES3 plugins")
	}
	if o.Out == "" {
		o.Out = filepath.Join(root, "generated", "Reqtificator")
	}
	o.Out, err = filepath.Abs(o.Out)
	if err != nil {
		return err
	}
	for i, path := range paths {
		paths[i], err = filepath.Abs(path)
		if err != nil {
			return err
		}
	}
	w, err := readWorld(paths)
	if err != nil {
		return err
	}
	loadOwners, ownerHashes, err := installedLoadOwners(root)
	if err != nil {
		return err
	}
	w.LoadOwners = loadOwners
	input := map[string]any{}
	for id, source := range w.Items {
		if source.Record.Deleted() {
			continue
		}
		row, decodeErr := source.Record.Native()
		if decodeErr != nil {
			return fmt.Errorf("%s/%s: %w", source.Plugin, id, decodeErr)
		}
		row["sourcePlugin"] = source.Plugin
		row["originPlugin"] = source.Origin
		input[id] = row
	}
	policy, err := evaluatePolicy(root, input)
	if err != nil {
		return err
	}
	for path, hash := range ownerHashes {
		object(policy["policySourceHashes"])[path] = hash
	}
	includes := map[string]bool{}
	for _, name := range o.IncludeMods {
		includes[strings.ToLower(filepath.Base(name))] = true
	}
	for name := range includes {
		found := false
		for _, path := range w.Paths {
			if strings.EqualFold(filepath.Base(path), name) {
				found = true
			}
		}
		if !found {
			return fmt.Errorf("included mod is not active: %s", name)
		}
	}
	files, report, err := buildOutput(w, policy, includes)
	if err != nil {
		return err
	}
	if len(configHashes) > 0 {
		report["configurationHashes"] = configHashes
		data, jsonErr := json.MarshalIndent(report, "", "  ")
		if jsonErr != nil {
			return jsonErr
		}
		files["report.json"] = append(data, '\n')
	}
	html, err := renderHTMLReport(report, o.Language)
	if err != nil {
		return err
	}
	files["report.html"] = html
	if err = verifyInputs(w); err != nil {
		return err
	}
	for path, expected := range object(policy["policySourceHashes"]) {
		actual, hashErr := fileHash(path)
		if hashErr != nil {
			return hashErr
		}
		if actual != textValue(expected) {
			return fmt.Errorf("Lua policy input changed during generation: %s", path)
		}
	}
	for path, expected := range configHashes {
		actual, hashErr := fileHash(path)
		if hashErr != nil {
			return hashErr
		}
		if actual != expected {
			return fmt.Errorf("configuration input changed during generation: %s", path)
		}
	}
	if !o.DryRun {
		if err = writeOutput(o.Out, files, o.Check); err != nil {
			return err
		}
	}
	if o.Language == "ru" {
		counts := object(report["counts"])
		fmt.Printf("Reqtificator %s: записей в патче — %v; новых предметов — %v; неизвестных материалов — %v; зачарований для проверки — %v.\n", version, counts["patchedRecords"], counts["generatedItems"], counts["unresolvedMaterials"], counts["unmappedEnchantments"])
		if o.DryRun {
			fmt.Println("Пробный запуск: файлы не записаны.")
		} else {
			fmt.Printf("Результат: %s\nДобавьте каталог результата в data и загрузите плагин последним:\n", o.Out)
		}
	} else {
		counts := object(report["counts"])
		fmt.Printf("Reqtificator %s: patched records — %v; new items — %v; unknown materials — %v; enchantments to review — %v.\n", version, counts["patchedRecords"], counts["generatedItems"], counts["unresolvedMaterials"], counts["unmappedEnchantments"])
		if o.DryRun {
			fmt.Println("Dry run: no files written.")
		} else {
			fmt.Printf("Output: %s\nAdd the output directory to data and load the plugin last:\n", o.Out)
		}
	}
	if !o.DryRun {
		fmt.Printf("data=%s\ncontent=%s\n", quoteConfigurationPath(o.Out), patchName)
	}
	return nil
}

func main() {
	var o options
	flag.StringVar(&o.Config, "config", "", "OpenMW configuration / конфигурация OpenMW")
	flag.StringVar(&o.Root, "root", "", "Requiem data directory / каталог Requiem")
	flag.StringVar(&o.Out, "out", "", "generated data directory / каталог результата")
	flag.StringVar(&o.Language, "language", "ru", "messages: ru or en / язык сообщений")
	flag.Var(&o.IncludeMods, "include-mod", "import new items from this active plugin (repeatable) / импорт новых предметов")
	flag.Var(&o.Sources, "source", "explicit TES3 input in load order (repeatable) / явный входной плагин")
	flag.BoolVar(&o.DryRun, "dry-run", false, "validate without writes / проверить без записи")
	flag.BoolVar(&o.Check, "check", false, "verify existing generated output / проверить актуальность результата")
	flag.Parse()
	if flag.NArg() != 0 || (o.Language != "ru" && o.Language != "en") || (o.DryRun && o.Check) {
		fmt.Fprintln(os.Stderr, "Invalid arguments; use --help / Неверные параметры; используйте --help")
		os.Exit(2)
	}
	if err := run(o); err != nil && !errors.Is(err, flag.ErrHelp) {
		if o.Language == "ru" {
			fmt.Fprintln(os.Stderr, "Ошибка Reqtificator:", err)
		} else {
			fmt.Fprintln(os.Stderr, "Reqtificator error:", err)
		}
		os.Exit(1)
	}
}
