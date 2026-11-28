package main

import (
	"bytes"
	"strings"
	"testing"
	"unicode/utf8"
)

func htmlReportFixture() map[string]any {
	return map[string]any{
		"generatorVersion": "0.1-test",
		"counts":           map[string]any{"patchedRecords": 1302, "generatedItems": 3, "unresolvedMaterials": 2, "unmappedEnchantments": 1, "skipped": 1},
		"masters":          []string{"Morrowind.esm"},
		"loadOrder":        []string{"/mods/Morrowind.esm", `C:\Games\Mods\Selected.esp`},
		"unresolvedMaterials": []any{
			map[string]any{"id": "z_sword", "name": "A mod sword", "plugin": "Selected.esp", "originPlugin": "First.esp", "kind": "weapon", "nativeType": 1, "model": `w\mod.nif`, "fallback": "basic", "classification": map[string]any{"method": "unresolved", "reason": "no-exact-model-reference"}},
			map[string]any{"id": "a_armor", "plugin": "Selected.esp", "kind": "armor", "nativeType": 1, "model": "", "fallback": "basic", "classification": map[string]any{"method": "unresolved", "reason": "missing-model"}},
		},
		"unmappedEnchantments": []map[string]any{{"id": "legacy_ring", "plugin": "Selected.esp", "enchantment": "legacy_charm", "action": "preserved-unreviewed; needs an explicit Requiem profile"}},
		"skipped":              []any{map[string]any{"id": "different_subtype", "plugin": "Replacer.esp", "reason": "authored-subtype-changed", "expected": 1, "actual": 2}},
	}
}

func TestHTMLReportSeparatesPatchMastersFromProcessedInputs(t *testing.T) {
	for _, language := range []string{"ru", "en"} {
		t.Run(language, func(t *testing.T) {
			report := htmlReportFixture()
			masters := []string{"Morrowind.esm", "Required<item>.esp"}
			if language == "ru" {
				report["masters"] = masters
			} else {
				report["masters"] = []any{masters[0], masters[1]}
			}
			report["loadOrder"] = []string{"/mods/Morrowind.esm", "/mods/UiModes.omwscripts.esp", "/mods/Required<item>.esp"}
			data, err := renderHTMLReport(report, language)
			if err != nil {
				t.Fatal(err)
			}
			text := string(data)
			start, end := strings.Index(text, `<section id="masters">`), strings.Index(text, `<section id="load-order">`)
			if start < 0 || end <= start {
				t.Fatal("patch dependencies and processed input order do not have separate sections")
			}
			dependencies, inputs := text[start:end], text[end:]
			if strings.Contains(dependencies, "UiModes.omwscripts.esp") || strings.Contains(dependencies, "/mods/") {
				t.Fatal("patch dependencies contain an unrelated input or an input path")
			}
			for _, wanted := range []string{"Morrowind.esm", "Required&lt;item&gt;.esp"} {
				if !strings.Contains(dependencies, wanted) {
					t.Errorf("missing escaped dependency %q", wanted)
				}
			}
			if strings.Index(dependencies, "Morrowind.esm") > strings.Index(dependencies, "Required&lt;item&gt;.esp") {
				t.Fatal("patch dependency order changed")
			}
			if !strings.Contains(inputs, "/mods/UiModes.omwscripts.esp") || strings.Contains(text, "Required<item>.esp") {
				t.Fatal("full input list was lost or a plugin name was not escaped")
			}
			copy := reportCopy(language)
			if !strings.Contains(dependencies, copy.Masters) || !strings.Contains(dependencies, copy.MastersHelp) || !strings.Contains(inputs, copy.OrderHelp) {
				t.Fatal("dependency and processing explanations are not localized")
			}
		})
	}
}

func TestHTMLReportLocalesAndRows(t *testing.T) {
	for _, language := range []string{"ru", "en"} {
		t.Run(language, func(t *testing.T) {
			data, err := renderHTMLReport(htmlReportFixture(), language)
			if err != nil {
				t.Fatal(err)
			}
			text := string(data)
			for _, wanted := range []string{`<!doctype html>`, `<html lang="` + language + `">`, `<meta charset="utf-8">`, "1302", "z_sword", "A mod sword", "a_armor", "legacy_ring", "legacy_charm", "different_subtype", "Selected.esp", "First.esp", "Replacer.esp", "0.1-test"} {
				if !strings.Contains(text, wanted) {
					t.Errorf("missing %q", wanted)
				}
			}
			if strings.Index(text, "a_armor") > strings.Index(text, "z_sword") {
				t.Fatal("issue rows are not stably sorted by ID")
			}
			if strings.Index(text, "Morrowind.esm") > strings.LastIndex(text, "Selected.esp") {
				t.Fatal("load order changed")
			}
			if strings.Contains(text, "https://") || strings.Contains(text, "http://") || strings.Contains(text, "<script") || strings.Contains(text, `<link`) {
				t.Fatal("report must not load external assets or scripts")
			}
			if language == "ru" {
				for _, wanted := range []string{"Отчёт Requiem Reqtificator", "Неизвестный материал", "Порядок загрузки", "Нет подходящего образца", "Мод изменил ожидаемый подтип", "Исходное зачарование сохранено", "автоматически не добавляются"} {
					if !strings.Contains(text, wanted) {
						t.Errorf("missing Russian copy %q", wanted)
					}
				}
			} else {
				for _, wanted := range []string{"Requiem Reqtificator report", "Unknown material", "Load order", "No reference with the same model", "Mod changed the expected item subtype", "Original enchantment retained", "not added automatically"} {
					if !strings.Contains(text, wanted) {
						t.Errorf("missing English copy %q", wanted)
					}
				}
			}
		})
	}
}

func TestHTMLReportEscapesUntrustedRecordAndPluginText(t *testing.T) {
	report := htmlReportFixture()
	report["generatorVersion"] = `<script>alert("version")</script>`
	report["loadOrder"] = []any{`C:\mods\<img src=x onerror="load()">.esp`}
	report["unresolvedMaterials"] = []map[string]any{{
		"id": `<script>alert("id")</script>`, "name": `<img src=x onerror="name()">`,
		"plugin": `evil" onmouseover="plugin()`, "model": `</td><script>model()</script>`,
		"classification": map[string]any{"reason": `<svg onload="reason()">`},
	}}
	report["unmappedEnchantments"] = []any{map[string]any{"id": "safe", "enchantment": `<iframe src="evil">`, "action": `<b>action</b>`}}
	data, err := renderHTMLReport(report, "en")
	if err != nil {
		t.Fatal(err)
	}
	text := string(data)
	for _, raw := range []string{"<script", "<img", "<svg", "<iframe", "<b>action</b>", `</td><script>`} {
		if strings.Contains(text, raw) {
			t.Errorf("unescaped injected HTML %q", raw)
		}
	}
	for _, escaped := range []string{"&lt;script&gt;", "&lt;img src=x", "&lt;svg onload=", "&lt;iframe src=", "&lt;b&gt;action&lt;/b&gt;", "&#34; onmouseover=&#34;"} {
		if !strings.Contains(text, escaped) {
			t.Errorf("missing escaped source %q", escaped)
		}
	}
}

func TestHTMLReportDeterministicAndNonmutating(t *testing.T) {
	first := htmlReportFixture()
	second := htmlReportFixture()
	list := second["unresolvedMaterials"].([]any)
	list[0], list[1] = list[1], list[0]
	second["counts"] = map[string]any{"skipped": 1, "unmappedEnchantments": 1, "generatedItems": 3, "patchedRecords": 1302, "unresolvedMaterials": 2}
	a, err := renderHTMLReport(first, "en")
	if err != nil {
		t.Fatal(err)
	}
	b, err := renderHTMLReport(second, "en")
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(a, b) {
		t.Fatal("equivalent report maps/list order changed generated HTML")
	}
	if first["unresolvedMaterials"].([]any)[0].(map[string]any)["id"] != "z_sword" {
		t.Fatal("renderer reordered input list")
	}
	c, err := renderHTMLReport(first, "en")
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(a, c) {
		t.Fatal("repeated render was not deterministic")
	}
}

func TestHTMLReportEmptyAndJSONDecodedInput(t *testing.T) {
	data, err := renderHTMLReport(map[string]any{"loadOrder": []any{}, "unresolvedMaterials": []any{nil, 42}}, "ru")
	if err != nil {
		t.Fatal(err)
	}
	if strings.Count(string(data), "Нет предметов в этой категории.") != 4 || !strings.Contains(string(data), "Плагины не указаны.") || !strings.Contains(string(data), "У патча нет зависимостей от плагинов.") {
		t.Fatal("empty report lacks clear empty states")
	}
	data, err = renderHTMLReport(map[string]any{
		"loadOrder":           []any{"first.esm", "second.esp"},
		"unresolvedMaterials": []any{map[string]any{"id": "bad_\xff_name", "kind": "weapon"}},
	}, "en")
	if err != nil {
		t.Fatal(err)
	}
	if !utf8.Valid(data) {
		t.Fatal("report contains invalid UTF-8")
	}
	if strings.Index(string(data), "first.esm") > strings.Index(string(data), "second.esp") {
		t.Fatal("JSON input load order changed")
	}
	if _, err = renderHTMLReport(nil, "de"); err == nil {
		t.Fatal("unsupported report language silently accepted")
	}
}
