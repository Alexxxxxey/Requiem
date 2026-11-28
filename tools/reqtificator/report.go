package main

import (
	"bytes"
	"fmt"
	"html/template"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

type htmlReportCopy struct {
	Language, Title, Intro, Version, Summary, Patched, Generated, Unresolved, Unmapped, Skipped  string
	UnknownHelp, EnchantHelp, SkippedHelp, LoadOrder, OrderHelp, Empty, NoInputs, Next, NextHelp string
	Item, Source, Type, Reason, Model, Enchantment, Action, Details, Original, Expected, Actual  string
	Masters, MastersHelp, NoMasters                                                              string
}

func reportCopy(language string) htmlReportCopy {
	if language == "ru" {
		return htmlReportCopy{
			Language: "ru", Title: "Отчёт Requiem Reqtificator", Version: "Версия", Summary: "Результат обработки",
			Intro:   "Совместимость внешнего вида из установленных модов с характеристиками Requiem.",
			Patched: "Записей в патче", Generated: "Добавлено в Lua-каталог", Unresolved: "Неизвестный материал",
			Unmapped: "Зачарования для проверки", Skipped: "Пропущено",
			UnknownHelp: "У этих предметов материал остался неизвестным. Им не назначается выдуманный материал; разрешения на крафт, улучшение и снятие зачарования автоматически не добавляются. Вместимость зачарования сохраняется исходной. Для оружия применяется общий профиль его типа; у брони сохраняются исходные показатели брони, веса и цены.",
			EnchantHelp: "Для этих зачарований ещё нет явного профиля Requiem. Исходные зачарования сохранены: их нужно разобрать отдельно.",
			SkippedHelp: "Эти записи не обработаны по указанным причинам. Удалённые модами предметы не восстанавливаются.",
			LoadOrder:   "Порядок загрузки входных плагинов", OrderHelp: "Здесь перечислены все обработанные плагины, включая те, которые не стали зависимостями патча. Более поздняя запись с тем же ID определяет исходное состояние предмета; прежний сгенерированный патч не участвует во входных данных.",
			Masters: "Зависимости патча", MastersHelp: "Плагины, указанные как обязательные зависимости в сгенерированном патче. Полный список обработанных плагинов приведён отдельно ниже.", NoMasters: "У патча нет зависимостей от плагинов.",
			Empty: "Нет предметов в этой категории.", NoInputs: "Плагины не указаны.",
			Next: "После генерации", NextHelp: "Подключите каталог результата в OpenMW и загрузите Requiem_Reqtificator.omwaddon последним. Повторяйте генерацию после изменения состава или порядка модов. Модели, иконки, части тела и другие неуправляемые поля берутся из итоговых записей установленных модов; вместимость применяется через Lua.",
			Item: "Предмет / ID", Source: "Итоговая запись из", Type: "Тип", Reason: "Причина", Model: "Модель",
			Enchantment: "Исходное зачарование", Action: "Что сделано", Details: "Подробности",
			Original: "Первоначальный мод", Expected: "Ожидалось", Actual: "Найдено",
		}
	}
	return htmlReportCopy{
		Language: "en", Title: "Requiem Reqtificator report", Version: "Version", Summary: "Processing results",
		Intro:   "Combines the appearance from installed mods with Requiem item rules.",
		Patched: "Records in patch", Generated: "Added to Lua catalog", Unresolved: "Unknown material",
		Unmapped: "Enchantments to review", Skipped: "Skipped",
		UnknownHelp: "These items keep an unknown material. No material is invented, and crafting, tempering or disenchanting permissions are not added automatically. Native enchantment capacity is retained. Weapons use a generic profile for their type; armor keeps its native armor rating, weight and value.",
		EnchantHelp: "These enchantments do not yet have an explicit Requiem profile. Their original enchantments are retained for a separate review.",
		SkippedHelp: "These records were not processed for the reasons shown. Items deleted by other mods are not restored.",
		LoadOrder:   "Load order of input plugins", OrderHelp: "All processed plugins are listed here, including those that are not patch dependencies. The last record with a given ID supplies the starting item state; a previous generated patch is excluded from the inputs.",
		Masters: "Patch dependencies", MastersHelp: "Plugins listed as required dependencies in the generated patch. The complete processing list appears separately below.", NoMasters: "The patch has no plugin dependencies.",
		Empty: "No items in this category.", NoInputs: "No input plugins listed.",
		Next: "After generation", NextHelp: "Add the output data directory to OpenMW and load Requiem_Reqtificator.omwaddon last. Regenerate after changing the mod list or load order. Models, icons, body parts and other unmanaged fields come from the winning installed records; enchantment capacity is applied through Lua.",
		Item: "Item / ID", Source: "Winning record from", Type: "Type", Reason: "Reason", Model: "Model",
		Enchantment: "Original enchantment", Action: "Action", Details: "Details",
		Original: "Originating mod", Expected: "Expected", Actual: "Found",
	}
}

type htmlReportMetric struct{ Label, Value string }
type htmlReportCell struct{ Text, Note string }
type htmlReportSection struct {
	ID, Title, Help string
	Headers         []string
	Rows            [][]htmlReportCell
}
type htmlReportPlugin struct{ Name, Path string }
type htmlReportView struct {
	Text     htmlReportCopy
	Version  string
	Metrics  []htmlReportMetric
	Sections []htmlReportSection
	Masters  []string
	Plugins  []htmlReportPlugin
}

func reportStrings(value any) []string {
	var result []string
	switch list := value.(type) {
	case []string:
		for _, item := range list {
			result = append(result, reportText(item))
		}
	case []any:
		for _, item := range list {
			result = append(result, reportText(item))
		}
	}
	return result
}

func reportRows(value any) []map[string]any {
	var rows []map[string]any
	switch list := value.(type) {
	case []map[string]any:
		rows = append(rows, list...)
	case []any:
		for _, value := range list {
			if row, ok := value.(map[string]any); ok {
				rows = append(rows, row)
			}
		}
	}
	sort.SliceStable(rows, func(i, j int) bool {
		for _, key := range []string{"id", "plugin", "sourcePlugin", "reason", "enchantment"} {
			a, b := reportText(rows[i][key]), reportText(rows[j][key])
			if a != b {
				return a < b
			}
		}
		return false
	})
	return rows
}

func reportText(value any) string {
	if value == nil {
		return ""
	}
	if text, ok := value.(string); ok {
		return strings.ToValidUTF8(text, "\uFFFD")
	}
	return strings.ToValidUTF8(fmt.Sprint(value), "\uFFFD")
}

func reportFirst(row map[string]any, keys ...string) string {
	for _, key := range keys {
		if text := reportText(row[key]); text != "" {
			return text
		}
	}
	return ""
}

func reportReason(reason, language string) string {
	labels := map[string][2]string{
		"managed":                          {"Механика Requiem, данные установленного мода", "Requiem mechanics with winning mod data"},
		"scripted-managed":                 {"Скрипт сохранён; проверить сочетание с механиками Requiem", "Script retained; review its interaction with Requiem mechanics"},
		"no-longer-scroll":                 {"Мод превратил свиток в обычную книгу", "Mod changed the scroll into an ordinary book"},
		"scripted-potion-alias":            {"Скриптовая бутылка сохранена без подмены", "Scripted bottle retained without conversion"},
		"scripted-potion-target":           {"Целевая бутылка имеет скрипт; подмена пропущена", "Target bottle has a script; conversion skipped"},
		"deleted-potion-target":            {"Целевая бутылка удалена; подмена пропущена", "Target bottle is deleted; conversion skipped"},
		"no-exact-model-reference":         {"Нет подходящего образца с той же моделью и типом", "No reference with the same model and type"},
		"missing-model":                    {"Не указана модель предмета", "Item has no model"},
		"ambiguous-reference-metadata":     {"Образцы с этой моделью имеют разные свойства", "References with this model have conflicting metadata"},
		"source-plugin-mismatch":           {"Правило относится к другому исходному моду", "Rule targets a different originating mod"},
		"record-type-mismatch":             {"Тип предмета не соответствует правилу", "Item type does not match its rule"},
		"unknown-material-policy":          {"Для указанного материала нет согласованных настроек", "No approved settings for the specified material"},
		"deleted-winning-record":           {"Предмет удалён итоговым модом", "Item is deleted by its winning mod"},
		"authored-subtype-changed":         {"Мод изменил ожидаемый подтип предмета", "Mod changed the expected item subtype"},
		"restore-winning-unmanaged-fields": {"Восстановлены поля итогового внешнего вида", "Restored winning unmanaged fields"},
		"preserved-unreviewed; needs an explicit Requiem profile": {"Исходное зачарование сохранено до отдельного решения", "Original enchantment retained pending an explicit Requiem profile"},
		"unresolved":             {"Материал не определён", "Material could not be determined"},
		"exact-model":            {"Проверка по совпадению модели и типа", "Same-model and same-type check"},
		"explicit-rule-rejected": {"Правило совместимости не подошло", "Compatibility rule did not match"},
	}
	if text, ok := labels[reason]; ok {
		if language == "ru" {
			return text[0]
		}
		return text[1]
	}
	return reason
}

func reportItemCell(row map[string]any) htmlReportCell {
	return htmlReportCell{Text: reportFirst(row, "name", "displayName", "label"), Note: reportText(row["id"])}
}

func reportSourceCell(row map[string]any, copy htmlReportCopy) htmlReportCell {
	plugin := reportFirst(row, "plugin", "sourcePlugin")
	origin := reportText(row["originPlugin"])
	note := ""
	if origin != "" && origin != plugin {
		note = copy.Original + ": " + origin
	}
	return htmlReportCell{Text: plugin, Note: note}
}

func reportCount(counts map[string]any, key string, fallback int) string {
	if value, ok := counts[key]; ok && value != nil {
		return reportText(value)
	}
	return strconv.Itoa(fallback)
}

func renderHTMLReport(report map[string]any, language string) ([]byte, error) {
	if language != "ru" && language != "en" {
		return nil, fmt.Errorf("unsupported report language %q", language)
	}
	copy := reportCopy(language)
	unresolved, unmapped, skipped := reportRows(report["unresolvedMaterials"]), reportRows(report["unmappedEnchantments"]), reportRows(report["skipped"])
	counts := object(report["counts"])
	view := htmlReportView{Text: copy, Version: reportText(report["generatorVersion"]), Metrics: []htmlReportMetric{
		{copy.Patched, reportCount(counts, "patchedRecords", len(reportRows(report["changes"])))},
		{copy.Generated, reportCount(counts, "generatedItems", 0)},
		{copy.Unresolved, reportCount(counts, "unresolvedMaterials", len(unresolved))},
		{copy.Unmapped, reportCount(counts, "unmappedEnchantments", len(unmapped))},
		{copy.Skipped, reportCount(counts, "skipped", len(skipped))},
	}}
	materialSection := htmlReportSection{ID: "materials", Title: copy.Unresolved, Help: copy.UnknownHelp, Headers: []string{copy.Item, copy.Source, copy.Type, copy.Reason, copy.Model}}
	for _, row := range unresolved {
		classification := object(row["classification"])
		reason := reportFirst(row, "reason")
		if reason == "" {
			reason = reportFirst(classification, "reason", "method")
		}
		kind := reportText(row["kind"])
		if language == "ru" {
			if localized, ok := map[string]string{"weapon": "Оружие", "armor": "Броня", "clothing": "Одежда"}[kind]; ok {
				kind = localized
			}
		}
		typeNote := ""
		if subtype, ok := row["nativeType"]; ok {
			typeNote = "type=" + reportText(subtype)
		}
		materialSection.Rows = append(materialSection.Rows, []htmlReportCell{
			reportItemCell(row), reportSourceCell(row, copy), {Text: kind, Note: typeNote},
			{Text: reportReason(reason, language), Note: reportFirst(row, "material", "fallback")}, {Text: reportText(row["model"])},
		})
	}
	enchantmentSection := htmlReportSection{ID: "enchantments", Title: copy.Unmapped, Help: copy.EnchantHelp, Headers: []string{copy.Item, copy.Source, copy.Enchantment, copy.Action}}
	for _, row := range unmapped {
		enchantmentSection.Rows = append(enchantmentSection.Rows, []htmlReportCell{
			reportItemCell(row), reportSourceCell(row, copy), {Text: reportText(row["enchantment"])}, {Text: reportReason(reportText(row["action"]), language)},
		})
	}
	skippedSection := htmlReportSection{ID: "skipped", Title: copy.Skipped, Help: copy.SkippedHelp, Headers: []string{copy.Item, copy.Source, copy.Reason, copy.Details}}
	for _, row := range skipped {
		var details []string
		if expected, ok := row["expected"]; ok {
			details = append(details, copy.Expected+": "+reportText(expected))
		}
		if actual, ok := row["actual"]; ok {
			details = append(details, copy.Actual+": "+reportText(actual))
		}
		skippedSection.Rows = append(skippedSection.Rows, []htmlReportCell{reportItemCell(row), reportSourceCell(row, copy),
			{Text: reportReason(reportText(row["reason"]), language)}, {Text: strings.Join(details, "; ")}})
	}
	view.Sections = []htmlReportSection{materialSection, enchantmentSection, skippedSection}
	consumableTitle, consumableHelp := "Potions and scrolls", "Winning presentation, scripts and record data are preserved; existing Requiem LOAD owners apply their mechanics. A changed alias keeps its inventory ID. Scripted aliases and deleted/retyped records remain with their provider."
	if language == "ru" {
		consumableTitle = "Зелья и свитки"
		consumableHelp = "Оформление, скрипты и данные сохраняются из итоговой записи; механики применяют существующие LOAD-владельцы Requiem. Изменённые варианты зелий сохраняют ID в рюкзаке. Скриптовые варианты и удалённые записи остаются у их мода."
	}
	section := htmlReportSection{ID: "consumables", Title: consumableTitle, Help: consumableHelp,
		Headers: []string{copy.Item, copy.Source, copy.Type, copy.Reason, copy.Details}}
	for _, row := range reportRows(report["consumables"]) {
		details := strings.Join(sortedKeys(object(row["preserve"])), ", ")
		if script := reportText(row["script"]); script != "" {
			details += "; SCRI: " + script
		}
		section.Rows = append(section.Rows, []htmlReportCell{reportItemCell(row), reportSourceCell(row, copy),
			{Text: reportText(row["kind"])}, {Text: reportReason(reportText(row["reason"]), language)}, {Text: details}})
	}
	view.Sections = append(view.Sections, section)
	view.Masters = reportStrings(report["masters"])
	for _, path := range reportStrings(report["loadOrder"]) {
		view.Plugins = append(view.Plugins, htmlReportPlugin{Name: filepath.Base(strings.ReplaceAll(path, "\\", "/")), Path: strings.ToValidUTF8(path, "\uFFFD")})
	}
	tmpl, err := template.New("report").Parse(htmlReportTemplate)
	if err != nil {
		return nil, err
	}
	var output bytes.Buffer
	if err = tmpl.Execute(&output, view); err != nil {
		return nil, err
	}
	return output.Bytes(), nil
}

const htmlReportTemplate = `<!doctype html>
<html lang="{{.Text.Language}}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{.Text.Title}}</title><style>
:root{color-scheme:light;--ink:#202a36;--muted:#586575;--line:#dbe2e9;--accent:#235378;--paper:#fff;--wash:#f1f5f8}
*{box-sizing:border-box}body{margin:0;background:var(--wash);color:var(--ink);font:16px/1.6 system-ui,-apple-system,"Segoe UI",sans-serif}
main{max-width:1240px;margin:0 auto;padding:36px 24px 64px}h1{margin:0;font-size:clamp(27px,4vw,38px);line-height:1.2}h2{font-size:22px;margin:0 0 12px}
p{margin:8px 0 16px}.muted,.note{color:var(--muted)}.version{font-size:13px;margin:10px 0}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:12px;margin:24px 0}
.metric,section{background:var(--paper);border:1px solid var(--line);border-radius:10px}.metric{padding:17px 18px}.metric strong{font-size:30px;display:block;line-height:1.2}.metric span{font-size:14px;color:var(--muted)}
section{padding:24px;margin:18px 0}.scroll{overflow:auto}table{width:100%;border-collapse:collapse;text-align:left;font-size:14px}th,td{padding:12px 14px;border-bottom:1px solid var(--line);vertical-align:top}th{font-size:13px;background:var(--wash);white-space:nowrap}tr:last-child td{border-bottom:0}td{overflow-wrap:anywhere;min-width:130px}.note{display:block;font:12px/1.5 ui-monospace,SFMono-Regular,Consolas,monospace;margin-top:3px}.empty{color:var(--muted);margin-bottom:0}.load-order{margin:0;padding-left:27px}.load-order li{padding:7px 0 7px 5px;border-bottom:1px solid var(--line)}.load-order li:last-child{border-bottom:0}.load-order strong{font-size:14px}.after{border-left:4px solid var(--accent)}
@media(max-width:600px){main{padding:24px 12px 40px}section{padding:18px 14px}.metrics{grid-template-columns:repeat(2,minmax(0,1fr))}.metric{padding:14px}td,th{padding:10px}}@media print{body{background:#fff}main{max-width:none;padding:0}section,.metric{break-inside:avoid}.scroll{overflow:visible}}
</style></head><body><main>
<header><h1>{{.Text.Title}}</h1><p class="muted">{{.Text.Intro}}</p>{{if .Version}}<p class="version muted">{{.Text.Version}} {{.Version}}</p>{{end}}</header>
<div class="metrics" aria-label="{{.Text.Summary}}">{{range .Metrics}}<div class="metric"><strong>{{.Value}}</strong><span>{{.Label}}</span></div>{{end}}</div>
{{range .Sections}}<section id="{{.ID}}"><h2>{{.Title}} · {{len .Rows}}</h2><p class="muted">{{.Help}}</p>{{if .Rows}}<div class="scroll"><table><thead><tr>{{range .Headers}}<th scope="col">{{.}}</th>{{end}}</tr></thead><tbody>{{range .Rows}}<tr>{{range .}}<td>{{.Text}}{{if .Note}}<span class="note">{{.Note}}</span>{{end}}</td>{{end}}</tr>{{end}}</tbody></table></div>{{else}}<p class="empty">{{$.Text.Empty}}</p>{{end}}</section>{{end}}
<section id="masters"><h2>{{.Text.Masters}} · {{len .Masters}}</h2><p class="muted">{{.Text.MastersHelp}}</p>{{if .Masters}}<ol class="load-order">{{range .Masters}}<li><strong>{{.}}</strong></li>{{end}}</ol>{{else}}<p class="empty">{{.Text.NoMasters}}</p>{{end}}</section>
<section id="load-order"><h2>{{.Text.LoadOrder}}</h2><p class="muted">{{.Text.OrderHelp}}</p>{{if .Plugins}}<ol class="load-order">{{range .Plugins}}<li><strong>{{.Name}}</strong><span class="note">{{.Path}}</span></li>{{end}}</ol>{{else}}<p class="empty">{{.Text.NoInputs}}</p>{{end}}</section>
<section class="after"><h2>{{.Text.Next}}</h2><p>{{.Text.NextHelp}}</p></section>
</main></body></html>
`
