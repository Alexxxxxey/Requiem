package main

import (
	"bufio"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"os"
	"sort"
)

// TES3 records and subrecords are retained as opaque bytes except for the
// explicitly managed numeric fields. Unknown tags, order and header bits survive.
type Field struct {
	Tag  string
	Data []byte
}

type Record struct {
	Kind    string
	Unknown uint32
	Flags   uint32
	Fields  []Field
}

const maxRecordBytes = 64 * 1024 * 1024

func asciiLower(value string) string {
	data := []byte(value)
	for i, b := range data {
		if b >= 'A' && b <= 'Z' {
			data[i] = b + ('a' - 'A')
		}
	}
	return string(data)
}

func terminated(data []byte) string {
	for i, b := range data {
		if b == 0 {
			return string(data[:i])
		}
	}
	return string(data)
}

// Value deliberately returns the first matching subrecord; callers treat its
// bytes as immutable. Set/Clear return a new field list rather than changing r.
func (r Record) Value(tag string) []byte {
	for _, field := range r.Fields {
		if field.Tag == tag {
			return field.Data
		}
	}
	return nil
}

func (r Record) ID() string { return asciiLower(terminated(r.Value("NAME"))) }

func (r Record) Deleted() bool {
	if r.Flags&0x20 != 0 {
		return true
	}
	for _, field := range r.Fields {
		if field.Tag == "DELE" {
			return true
		}
	}
	return false
}

func (r Record) Set(tag string, data []byte) Record {
	r.Fields = append([]Field(nil), r.Fields...)
	field := Field{Tag: tag, Data: append([]byte(nil), data...)}
	for i := range r.Fields {
		if r.Fields[i].Tag == tag {
			r.Fields[i] = field
			return r
		}
	}
	r.Fields = append(r.Fields, field)
	return r
}

func (r Record) Clear(tag string) Record {
	fields := make([]Field, 0, len(r.Fields))
	for _, field := range r.Fields {
		if field.Tag != tag {
			fields = append(fields, field)
		}
	}
	r.Fields = fields
	return r
}

func (r Record) Raw() []byte {
	size := 0
	for _, field := range r.Fields {
		size += 8 + len(field.Data)
	}
	data := make([]byte, 16+size)
	copy(data[:4], r.Kind)
	binary.LittleEndian.PutUint32(data[4:8], uint32(size))
	binary.LittleEndian.PutUint32(data[8:12], r.Unknown)
	binary.LittleEndian.PutUint32(data[12:16], r.Flags)
	offset := 16
	for _, field := range r.Fields {
		copy(data[offset:offset+4], field.Tag)
		binary.LittleEndian.PutUint32(data[offset+4:offset+8], uint32(len(field.Data)))
		copy(data[offset+8:], field.Data)
		offset += 8 + len(field.Data)
	}
	return data
}

func decodeRecord(header, payload []byte) (Record, error) {
	r := Record{Kind: string(header[:4]), Unknown: binary.LittleEndian.Uint32(header[8:12]),
		Flags: binary.LittleEndian.Uint32(header[12:16])}
	for offset := 0; offset < len(payload); {
		if len(payload)-offset < 8 {
			return Record{}, fmt.Errorf("%s has a truncated subrecord header at %d", r.Kind, offset)
		}
		size := uint64(binary.LittleEndian.Uint32(payload[offset+4 : offset+8]))
		remaining := len(payload) - offset - 8
		if size > uint64(remaining) {
			return Record{}, fmt.Errorf("%s.%s length %d exceeds remaining %d", r.Kind,
				string(payload[offset:offset+4]), size, remaining)
		}
		end := offset + 8 + int(size)
		r.Fields = append(r.Fields, Field{Tag: string(payload[offset : offset+4]),
			Data: payload[offset+8 : end]})
		offset = end
	}
	return r, nil
}

func readRecords(path string, visit func(Record) error) error {
	file, err := os.Open(path)
	if err != nil {
		return err
	}
	defer file.Close()
	reader := bufio.NewReader(file)
	var offset int64
	for {
		header := make([]byte, 16)
		n, err := io.ReadFull(reader, header)
		if err == io.EOF && n == 0 {
			return nil
		}
		if err != nil {
			return fmt.Errorf("%s at byte %d: truncated record header: %w", path, offset, err)
		}
		size := binary.LittleEndian.Uint32(header[4:8])
		if size > maxRecordBytes {
			return fmt.Errorf("%s at byte %d: record length %d exceeds %d-byte limit", path, offset, size, maxRecordBytes)
		}
		payload := make([]byte, int(size))
		if _, err = io.ReadFull(reader, payload); err != nil {
			return fmt.Errorf("%s at byte %d: truncated record body: %w", path, offset, err)
		}
		record, err := decodeRecord(header, payload)
		if err != nil {
			return fmt.Errorf("%s at byte %d: %w", path, offset, err)
		}
		if err = visit(record); err != nil {
			return fmt.Errorf("%s %s %q at byte %d: %w", path, record.Kind, record.ID(), offset, err)
		}
		offset += 16 + int64(size)
	}
}

func (r Record) numericData(tag string, size int) ([]byte, error) {
	var data []byte
	count := 0
	for _, field := range r.Fields {
		if field.Tag == tag {
			data = field.Data
			count++
		}
	}
	if count != 1 || len(data) != size {
		return nil, fmt.Errorf("%s %q requires one %s subrecord of %d bytes (count %d, length %d)",
			r.Kind, r.ID(), tag, size, count, len(data))
	}
	return data, nil
}

func finite(value float64) bool { return !math.IsNaN(value) && !math.IsInf(value, 0) }

// Native is a read-only transport snapshot. Raw subtype numbers belong to the
// TES3 file format, independent from Lua's named public API enum values.
func (r Record) Native() (map[string]any, error) {
	if r.Deleted() {
		return nil, nil
	}
	out := map[string]any{"id": r.ID(), "enchant": terminated(r.Value("ENAM")),
		"model": terminated(r.Value("MODL")), "icon": terminated(r.Value("ITEX"))}
	var data []byte
	var err error
	switch r.Kind {
	case "WEAP":
		data, err = r.numericData("WPDT", 32)
		if err != nil {
			return nil, err
		}
		out["kind"] = "weapon"
		out["nativeType"] = float64(binary.LittleEndian.Uint16(data[8:10]))
		out["weight"] = float64(math.Float32frombits(binary.LittleEndian.Uint32(data[0:4])))
		out["value"] = float64(int32(binary.LittleEndian.Uint32(data[4:8])))
		out["speed"] = float64(math.Float32frombits(binary.LittleEndian.Uint32(data[12:16])))
		out["reach"] = float64(math.Float32frombits(binary.LittleEndian.Uint32(data[16:20])))
		out["enchantCapacity"] = float64(binary.LittleEndian.Uint16(data[20:22])) / 10
		if out["nativeType"].(float64) > 13 {
			return nil, fmt.Errorf("unknown WEAP subtype %v", out["nativeType"])
		}
	case "ARMO":
		data, err = r.numericData("AODT", 24)
		if err != nil {
			return nil, err
		}
		out["kind"] = "armor"
		out["nativeType"] = float64(binary.LittleEndian.Uint32(data[0:4]))
		out["weight"] = float64(math.Float32frombits(binary.LittleEndian.Uint32(data[4:8])))
		out["value"] = float64(int32(binary.LittleEndian.Uint32(data[8:12])))
		out["baseArmor"] = float64(int32(binary.LittleEndian.Uint32(data[20:24])))
		out["enchantCapacity"] = float64(int32(binary.LittleEndian.Uint32(data[16:20]))) / 10
		if out["nativeType"].(float64) > 10 {
			return nil, fmt.Errorf("unknown ARMO subtype %v", out["nativeType"])
		}
	case "CLOT":
		data, err = r.numericData("CTDT", 12)
		if err != nil {
			return nil, err
		}
		out["kind"] = "clothing"
		out["nativeType"] = float64(binary.LittleEndian.Uint32(data[0:4]))
		out["weight"] = float64(math.Float32frombits(binary.LittleEndian.Uint32(data[4:8])))
		out["value"] = float64(binary.LittleEndian.Uint16(data[8:10]))
		out["enchantCapacity"] = float64(binary.LittleEndian.Uint16(data[10:12])) / 10
		if out["nativeType"].(float64) > 9 {
			return nil, fmt.Errorf("unknown CLOT subtype %v", out["nativeType"])
		}
	default:
		return nil, nil
	}
	out["type"] = out["nativeType"]
	for _, key := range []string{"weight", "speed", "reach"} {
		if value, ok := out[key].(float64); ok && !finite(value) {
			return nil, fmt.Errorf("%s %q has non-finite %s", r.Kind, r.ID(), key)
		}
	}
	return out, nil
}

func numericValue(value any) (float64, error) {
	var number float64
	switch v := value.(type) {
	case float64:
		number = v
	case float32:
		number = float64(v)
	case int:
		number = float64(v)
	case int32:
		number = float64(v)
	case int64:
		number = float64(v)
	case uint:
		number = float64(v)
	case uint16:
		number = float64(v)
	case uint32:
		number = float64(v)
	case uint64:
		number = float64(v)
	case json.Number:
		var err error
		number, err = v.Float64()
		if err != nil {
			return 0, err
		}
	default:
		return 0, fmt.Errorf("expected numeric value, got %T", value)
	}
	if !finite(number) {
		return 0, fmt.Errorf("non-finite number")
	}
	return number, nil
}

func putFloat(data []byte, offset int, number float64, positive bool) error {
	if number < 0 || (positive && number == 0) || math.Abs(number) > math.MaxFloat32 {
		return fmt.Errorf("number %v outside allowed float32 range", number)
	}
	converted := float32(number)
	if positive && converted == 0 {
		return fmt.Errorf("number %v underflows positive float32", number)
	}
	binary.LittleEndian.PutUint32(data[offset:offset+4], math.Float32bits(converted))
	return nil
}

func putInt(data []byte, offset int, number float64, unsignedShort bool) error {
	minimum, maximum := float64(math.MinInt32), float64(math.MaxInt32)
	if unsignedShort {
		minimum, maximum = 0, math.MaxUint16
	}
	if math.Trunc(number) != number || number < minimum || number > maximum {
		return fmt.Errorf("number %v outside allowed integer range [%v,%v]", number, minimum, maximum)
	}
	if unsignedShort {
		binary.LittleEndian.PutUint16(data[offset:offset+2], uint16(number))
	} else {
		binary.LittleEndian.PutUint32(data[offset:offset+4], uint32(int32(number)))
	}
	return nil
}

// The patcher may change only the explicit native transport fields. Capacity
// remains Lua-owned. Native damage, health, flags and payload bytes are retained.
func applyNativeFields(r Record, fields map[string]any) (Record, error) {
	if len(fields) == 0 {
		return r, nil
	}
	if r.Deleted() {
		return r, fmt.Errorf("cannot patch a deleted record")
	}
	tag, size := "", 0
	switch r.Kind {
	case "WEAP":
		tag, size = "WPDT", 32
	case "ARMO":
		tag, size = "AODT", 24
	case "CLOT":
		tag, size = "CTDT", 12
	default:
		return r, fmt.Errorf("unsupported numeric record kind %q", r.Kind)
	}
	data, err := r.numericData(tag, size)
	if err != nil {
		return r, err
	}
	data = append([]byte(nil), data...)
	keys := make([]string, 0, len(fields))
	for key := range fields {
		keys = append(keys, key)
	}
	sort.Strings(keys)
	for _, key := range keys {
		number, err := numericValue(fields[key])
		if err != nil {
			return r, fmt.Errorf("%s: %w", key, err)
		}
		switch key {
		case "speed", "reach":
			if r.Kind != "WEAP" {
				return r, fmt.Errorf("%s is weapon-only", key)
			}
			offset := 12
			if key == "reach" {
				offset = 16
			}
			err = putFloat(data, offset, number, true)
		case "weight":
			offset := 0
			if r.Kind != "WEAP" {
				offset = 4
			}
			err = putFloat(data, offset, number, false)
		case "value":
			offset := 4
			if r.Kind != "WEAP" {
				offset = 8
			}
			err = putInt(data, offset, number, r.Kind == "CLOT")
		case "baseArmor":
			if r.Kind != "ARMO" {
				return r, fmt.Errorf("baseArmor is armor-only")
			}
			if number < 0 {
				return r, fmt.Errorf("baseArmor cannot be negative")
			}
			err = putInt(data, 20, number, false)
		default:
			return r, fmt.Errorf("unmanaged native field %q (capacity is Lua-owned)", key)
		}
		if err != nil {
			return r, fmt.Errorf("%s: %w", key, err)
		}
	}
	return r.Set(tag, data), nil
}
