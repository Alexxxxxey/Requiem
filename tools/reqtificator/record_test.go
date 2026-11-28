package main

import (
	"bytes"
	"encoding/binary"
	"errors"
	"math"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func testRecord(kind string) Record {
	r := Record{Kind: kind, Unknown: 0x12345678, Flags: 0xA1000400, Fields: []Field{
		{Tag: "NAME", Data: []byte("MiXeD_\xd0\x91_ID\x00tail")},
		{Tag: "MODL", Data: []byte("replacer\\\xc0_model.nif\x00")},
		{Tag: "ITEX", Data: []byte("replacer.dds\x00")},
		{Tag: "SCRI", Data: []byte("QuestScript\x00")},
		{Tag: "ZZZZ", Data: []byte{1, 2, 3}},
		{Tag: "INDX", Data: []byte{7}}, {Tag: "BNAM", Data: []byte("body_1\x00")},
		{Tag: "INDX", Data: []byte{8}}, {Tag: "CNAM", Data: []byte("body_2\x00")},
		{Tag: "ZZZZ", Data: []byte{4, 5}},
		{Tag: "ENAM", Data: []byte("Native_Enchant\x00")},
	}}
	var tag string
	var data []byte
	switch kind {
	case "WEAP":
		tag, data = "WPDT", make([]byte, 32)
		binary.LittleEndian.PutUint32(data[0:4], math.Float32bits(13.25))
		binary.LittleEndian.PutUint32(data[4:8], 77)
		binary.LittleEndian.PutUint16(data[8:10], 1)
		binary.LittleEndian.PutUint16(data[10:12], 975)
		binary.LittleEndian.PutUint32(data[12:16], math.Float32bits(1.25))
		binary.LittleEndian.PutUint32(data[16:20], math.Float32bits(2.5))
		binary.LittleEndian.PutUint16(data[20:22], 1234)
		copy(data[22:28], []byte{1, 10, 2, 11, 3, 12})
		binary.LittleEndian.PutUint32(data[28:32], 0x80000301)
	case "ARMO":
		tag, data = "AODT", make([]byte, 24)
		binary.LittleEndian.PutUint32(data[0:4], 1)
		binary.LittleEndian.PutUint32(data[4:8], math.Float32bits(31.5))
		binary.LittleEndian.PutUint32(data[8:12], 700)
		binary.LittleEndian.PutUint32(data[12:16], 900)
		binary.LittleEndian.PutUint32(data[16:20], 360)
		binary.LittleEndian.PutUint32(data[20:24], 77)
	case "CLOT":
		tag, data = "CTDT", make([]byte, 12)
		binary.LittleEndian.PutUint32(data[0:4], 8)
		binary.LittleEndian.PutUint32(data[4:8], math.Float32bits(0.25))
		binary.LittleEndian.PutUint16(data[8:10], 60000)
		binary.LittleEndian.PutUint16(data[10:12], 220)
	}
	if data != nil {
		r.Fields = append(r.Fields, Field{Tag: tag, Data: data})
	}
	return r
}

func temporaryPlugin(t *testing.T, data []byte) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), "Fixture.esp")
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
	return path
}

func TestRecordStreamingRoundTripAndOpaquePreservation(t *testing.T) {
	first, second := testRecord("WEAP"), testRecord("ARMO")
	all := append(first.Raw(), second.Raw()...)
	var seen []Record
	if err := readRecords(temporaryPlugin(t, all), func(r Record) error {
		seen = append(seen, r)
		return nil
	}); err != nil {
		t.Fatal(err)
	}
	if len(seen) != 2 || !bytes.Equal(seen[0].Raw(), first.Raw()) || !bytes.Equal(seen[1].Raw(), second.Raw()) {
		t.Fatal("streaming round trip changed record/header/opaque subrecord bytes")
	}
	if seen[0].ID() != "mixed_\xd0\x91_id" {
		t.Fatalf("ID ASCII folding changed non-ASCII bytes: %q", seen[0].ID())
	}
	if seen[0].Unknown != first.Unknown || seen[0].Flags != first.Flags {
		t.Fatal("unknown header flags lost")
	}
	if !bytes.Equal(seen[0].Value("ZZZZ"), []byte{1, 2, 3}) {
		t.Fatal("Value must return first duplicate")
	}
}

func TestRecordSetClearDoNotMutateSource(t *testing.T) {
	original := testRecord("CLOT")
	before := original.Raw()
	newValue := []byte{6, 7}
	changed := original.Set("ZZZZ", newValue)
	newValue[0] = 255
	if !bytes.Equal(changed.Value("ZZZZ"), []byte{6, 7}) {
		t.Fatal("Set retained caller's mutable data")
	}
	if len(changed.Fields) != len(original.Fields) || !bytes.Equal(changed.Fields[9].Data, []byte{4, 5}) {
		t.Fatal("Set must preserve later duplicates and order")
	}
	appended := original.Set("TEST", []byte{9})
	if appended.Fields[len(appended.Fields)-1].Tag != "TEST" {
		t.Fatal("new field was not appended")
	}
	duplicates := original.Set("TEST", []byte{1})
	duplicates.Fields = append(duplicates.Fields, Field{Tag: "TEST", Data: []byte{2}})
	cleared := duplicates.Clear("TEST")
	if cleared.Value("TEST") != nil || len(cleared.Fields) != len(original.Fields) {
		t.Fatal("Clear retained duplicate")
	}
	if !bytes.Equal(original.Raw(), before) {
		t.Fatal("Set/Clear mutated original")
	}
}

func TestNativeNumericOffsets(t *testing.T) {
	checks := []struct {
		kind string
		want map[string]any
	}{
		{"WEAP", map[string]any{"kind": "weapon", "nativeType": float64(1), "weight": 13.25, "value": float64(77), "speed": 1.25, "reach": 2.5, "enchantCapacity": 123.4}},
		{"ARMO", map[string]any{"kind": "armor", "nativeType": float64(1), "weight": 31.5, "value": float64(700), "baseArmor": float64(77), "enchantCapacity": float64(36)}},
		{"CLOT", map[string]any{"kind": "clothing", "nativeType": float64(8), "weight": 0.25, "value": float64(60000), "enchantCapacity": float64(22)}},
	}
	for _, check := range checks {
		t.Run(check.kind, func(t *testing.T) {
			r := testRecord(check.kind)
			before := r.Raw()
			got, err := r.Native()
			if err != nil {
				t.Fatal(err)
			}
			for key, want := range check.want {
				if got[key] != want {
					t.Errorf("%s=%v want %v", key, got[key], want)
				}
			}
			if got["model"] != "replacer\\\xc0_model.nif" || got["enchant"] != "Native_Enchant" {
				t.Fatal("resource/enchantment identity changed")
			}
			if !bytes.Equal(r.Raw(), before) {
				t.Fatal("Native mutated source")
			}
		})
	}
}

func TestMalformedRecordLengths(t *testing.T) {
	subHeader := make([]byte, 16)
	copy(subHeader, "WEAP")
	binary.LittleEndian.PutUint32(subHeader[4:8], 7)
	subLength := make([]byte, 24)
	copy(subLength, "WEAP")
	binary.LittleEndian.PutUint32(subLength[4:8], 8)
	copy(subLength[16:20], "NAME")
	binary.LittleEndian.PutUint32(subLength[20:24], 100)
	large := make([]byte, 16)
	copy(large, "WEAP")
	binary.LittleEndian.PutUint32(large[4:8], maxRecordBytes+1)
	for name, data := range map[string][]byte{
		"short header": {1, 2, 3}, "short payload": testRecord("WEAP").Raw()[:20],
		"short subheader": append(subHeader, make([]byte, 7)...), "oversize subrecord": subLength,
		"bounded allocation": large,
	} {
		t.Run(name, func(t *testing.T) {
			if err := readRecords(temporaryPlugin(t, data), func(Record) error { return nil }); err == nil {
				t.Fatal("malformed file accepted")
			}
		})
	}
	if err := readRecords(temporaryPlugin(t, nil), func(Record) error { t.Fatal("empty file callback"); return nil }); err != nil {
		t.Fatal(err)
	}
	sentinel := errors.New("visitor stopped")
	err := readRecords(temporaryPlugin(t, testRecord("WEAP").Raw()), func(Record) error { return sentinel })
	if !errors.Is(err, sentinel) {
		t.Fatalf("visitor error lost: %v", err)
	}
}

func TestNativeDeletionAndShapeValidation(t *testing.T) {
	r := Record{Kind: "WEAP", Flags: 0x20}
	if got, err := r.Native(); got != nil || err != nil {
		t.Fatal("deleted record decoded numeric data")
	}
	r.Flags = 0
	r.Fields = []Field{{Tag: "DELE", Data: nil}}
	if got, err := r.Native(); !r.Deleted() || got != nil || err != nil {
		t.Fatal("DELE subrecord ignored")
	}
	for name, r := range map[string]Record{
		"missing": {Kind: "WEAP"}, "short": testRecord("ARMO").Set("AODT", []byte{1}),
		"duplicate": func() Record {
			r := testRecord("WEAP")
			r.Fields = append(r.Fields, Field{Tag: "WPDT", Data: r.Value("WPDT")})
			return r
		}(),
		"bad subtype": func() Record {
			r := testRecord("CLOT")
			data := append([]byte(nil), r.Value("CTDT")...)
			binary.LittleEndian.PutUint32(data[:4], 99)
			return r.Set("CTDT", data)
		}(),
		"nan": func() Record {
			r := testRecord("WEAP")
			data := append([]byte(nil), r.Value("WPDT")...)
			binary.LittleEndian.PutUint32(data[:4], math.Float32bits(float32(math.NaN())))
			return r.Set("WPDT", data)
		}(),
	} {
		t.Run(name, func(t *testing.T) {
			if _, err := r.Native(); err == nil {
				t.Fatal("invalid numeric shape accepted")
			}
		})
	}
	if got, err := testRecord("MISC").Native(); got != nil || err != nil {
		t.Fatal("non-equipment should be skipped")
	}
}

func TestNativePatchesOnlyExplicitBytes(t *testing.T) {
	cases := []struct {
		kind, tag string
		fields    map[string]any
		ranges    [][2]int
	}{
		{"WEAP", "WPDT", map[string]any{"speed": 1.5, "reach": 0.625, "weight": 3.5, "value": 12345}, [][2]int{{0, 8}, {12, 20}}},
		{"ARMO", "AODT", map[string]any{"weight": 9.25, "value": 4321, "baseArmor": 123}, [][2]int{{4, 12}, {20, 24}}},
		{"CLOT", "CTDT", map[string]any{"weight": 0.5, "value": 65535}, [][2]int{{4, 10}}},
	}
	for _, check := range cases {
		t.Run(check.kind, func(t *testing.T) {
			original := testRecord(check.kind)
			before := original.Raw()
			changed, err := applyNativeFields(original, check.fields)
			if err != nil {
				t.Fatal(err)
			}
			if !bytes.Equal(original.Raw(), before) {
				t.Fatal("numeric patch mutated original")
			}
			if original.Flags != changed.Flags || original.Unknown != changed.Unknown || len(original.Fields) != len(changed.Fields) {
				t.Fatal("record metadata changed")
			}
			for index, field := range original.Fields {
				if field.Tag != check.tag {
					if field.Tag != changed.Fields[index].Tag || !bytes.Equal(field.Data, changed.Fields[index].Data) {
						t.Fatalf("unmanaged %s changed", field.Tag)
					}
					continue
				}
				for i, b := range field.Data {
					allowed := false
					for _, span := range check.ranges {
						if i >= span[0] && i < span[1] {
							allowed = true
						}
					}
					if !allowed && changed.Fields[index].Data[i] != b {
						t.Fatalf("unmanaged numeric byte %d changed", i)
					}
				}
			}
			a, _ := original.Native()
			b, _ := changed.Native()
			if a["enchantCapacity"] != b["enchantCapacity"] {
				t.Fatal("capacity changed")
			}
			for key, want := range check.fields {
				value, _ := numericValue(want)
				if b[key] != value {
					t.Fatalf("%s=%v want%v", key, b[key], value)
				}
			}
		})
	}
}

func TestNativePatchBoundsAndAtomicity(t *testing.T) {
	checks := []struct {
		kind   string
		fields map[string]any
	}{
		{"WEAP", map[string]any{"enchantCapacity": 80}}, {"WEAP", map[string]any{"nativeType": 1}},
		{"WEAP", map[string]any{"speed": math.NaN()}}, {"WEAP", map[string]any{"reach": math.Inf(1)}},
		{"WEAP", map[string]any{"speed": math.MaxFloat64}}, {"WEAP", map[string]any{"speed": 0}},
		{"WEAP", map[string]any{"speed": math.SmallestNonzeroFloat64}},
		{"WEAP", map[string]any{"weight": -1}}, {"WEAP", map[string]any{"value": float64(math.MaxInt32) + 1}},
		{"WEAP", map[string]any{"value": float64(math.MinInt32) - 1}}, {"WEAP", map[string]any{"value": 1.5}},
		{"CLOT", map[string]any{"value": 65536}}, {"CLOT", map[string]any{"value": -1}},
		{"ARMO", map[string]any{"speed": 1}}, {"CLOT", map[string]any{"reach": 1}},
		{"ARMO", map[string]any{"baseArmor": -1}}, {"WEAP", map[string]any{"baseArmor": 1}},
		{"WEAP", map[string]any{"weight": 4, "zzzUnknown": 1}},
	}
	for i, check := range checks {
		r := testRecord(check.kind)
		before := r.Raw()
		got, err := applyNativeFields(r, check.fields)
		if err == nil {
			t.Fatalf("case%d accepted invalid patch %v", i, check.fields)
		}
		if !bytes.Equal(r.Raw(), before) || !bytes.Equal(got.Raw(), before) {
			t.Fatalf("case%d failed patch was not atomic", i)
		}
	}
	r, err := applyNativeFields(testRecord("WEAP"), map[string]any{"weight": 0, "value": math.MinInt32})
	if err != nil {
		t.Fatal(err)
	}
	native, _ := r.Native()
	if native["value"] != float64(math.MinInt32) || native["weight"] != float64(0) {
		t.Fatal("signed int32 endpoint or zero weight was lost")
	}
	if _, err := applyNativeFields(testRecord("ARMO"), map[string]any{"baseArmor": math.MaxInt32}); err != nil {
		t.Fatal(err)
	}
	if _, err := applyNativeFields(Record{Kind: "WEAP", Flags: 0x20}, map[string]any{"speed": 1}); err == nil || !strings.Contains(err.Error(), "deleted") {
		t.Fatal("deleted patch accepted")
	}
}
