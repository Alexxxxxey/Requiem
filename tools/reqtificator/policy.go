package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"

	lua "github.com/yuin/gopher-lua"
)

// Evaluate the installed canonical Lua owners, rather than duplicating their
// balance formulas or shipping a frozen copy inside the executable.
func evaluatePolicy(root string, records map[string]any) (map[string]any, error) {
	l := lua.NewState()
	defer l.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()
	l.SetContext(ctx)
	// Policy files are trusted Requiem source, but need no process, network or
	// file-write access. The module loader alone reads their installed sources.
	l.SetGlobal("os", lua.LNil)
	l.SetGlobal("io", lua.LNil)
	l.SetGlobal("debug", lua.LNil)
	l.SetGlobal("print", l.NewFunction(func(*lua.LState) int { return 0 }))
	pkg := l.GetGlobal("package").(*lua.LTable)
	path := filepath.ToSlash(filepath.Join(root, "?.lua"))
	l.SetField(pkg, "path", lua.LString(path))
	l.SetField(pkg, "cpath", lua.LString(""))
	// Observe exactly the sources the installed Lua policy loads. This also
	// keeps native libraries and unrelated Lua search paths out of the compiler.
	hashes := map[string]any{}
	// require retains this table in the interpreter registry: mutate it in place.
	loaders := l.GetField(pkg, "loaders").(*lua.LTable)
	for i := loaders.Len(); i > 0; i-- {
		loaders.RawSetInt(i, lua.LNil)
	}
	loaders.Append(l.NewFunction(func(l *lua.LState) int {
		name := l.CheckString(1)
		for _, component := range strings.Split(name, ".") {
			if component == "" || strings.ContainsAny(component, "/\\:") {
				l.Push(lua.LString("invalid Requiem module name: " + name))
				return 1
			}
		}
		file := filepath.Join(root, filepath.FromSlash(strings.ReplaceAll(name, ".", "/"))+".lua")
		data, err := os.ReadFile(file)
		if err != nil {
			l.Push(lua.LString(err.Error()))
			return 1
		}
		h := sha256.Sum256(data)
		hashes[file] = hex.EncodeToString(h[:])
		fn, err := l.Load(bytes.NewReader(data), "@"+file)
		if err != nil {
			l.RaiseError("%v", err)
			return 0
		}
		l.Push(fn)
		return 1
	}))
	l.SetField(pkg, "loaders", loaders)
	if err := l.DoString("return require('scripts.Requiem.reqtificator_policy')"); err != nil {
		return nil, fmt.Errorf("load Requiem Lua policy: %w", err)
	}
	module, ok := l.Get(-1).(*lua.LTable)
	if !ok {
		return nil, fmt.Errorf("Lua policy did not return a module")
	}
	fn := l.GetField(module, "build")
	if err := l.CallByParam(lua.P{Fn: fn, NRet: 1, Protect: true}, toLua(l, records)); err != nil {
		return nil, fmt.Errorf("calculate Requiem Lua policy: %w", err)
	}
	result, err := fromLua(l.Get(-1), 0)
	if err != nil {
		return nil, err
	}
	object, ok := result.(map[string]any)
	if !ok {
		return nil, fmt.Errorf("Lua policy returned a non-object")
	}
	object["policySourceHashes"] = hashes
	return object, nil
}

func toLua(l *lua.LState, value any) lua.LValue {
	switch v := value.(type) {
	case nil:
		return lua.LNil
	case string:
		return lua.LString(v)
	case bool:
		return lua.LBool(v)
	case int:
		return lua.LNumber(v)
	case uint32:
		return lua.LNumber(v)
	case float64:
		return lua.LNumber(v)
	case map[string]any:
		t := l.NewTable()
		for _, key := range sortedKeys(v) {
			t.RawSetString(key, toLua(l, v[key]))
		}
		return t
	case []any:
		t := l.NewTable()
		for _, item := range v {
			t.Append(toLua(l, item))
		}
		return t
	default:
		panic(fmt.Sprintf("unsupported policy input %T", value))
	}
}

func fromLua(value lua.LValue, depth int) (any, error) {
	if depth > 30 {
		return nil, fmt.Errorf("Lua policy output is nested too deeply")
	}
	switch v := value.(type) {
	case *lua.LNilType:
		return nil, nil
	case lua.LString:
		return string(v), nil
	case lua.LNumber:
		if !finite(float64(v)) {
			return nil, fmt.Errorf("non-finite value in Lua policy output")
		}
		return float64(v), nil
	case lua.LBool:
		return bool(v), nil
	case *lua.LTable:
		result := map[string]any{}
		var problem error
		v.ForEach(func(key, item lua.LValue) {
			if problem != nil {
				return
			}
			name := key.String()
			result[name], problem = fromLua(item, depth+1)
		})
		return result, problem
	default:
		return nil, fmt.Errorf("non-data value in Lua policy output: %s", value.Type())
	}
}

func sortedKeys[T any](m map[string]T) []string {
	keys := make([]string, 0, len(m))
	for key := range m {
		keys = append(keys, key)
	}
	sort.Strings(keys)
	return keys
}

func object(value any) map[string]any {
	v, _ := value.(map[string]any)
	if v == nil {
		return map[string]any{}
	}
	return v
}

func textValue(value any) string {
	v, _ := value.(string)
	return v
}

func luaData(value any, depth int) (string, error) {
	if depth > 25 {
		return "", fmt.Errorf("generated metadata is nested too deeply")
	}
	switch v := value.(type) {
	case nil:
		return "nil", nil
	case bool:
		if v {
			return "true", nil
		}
		return "false", nil
	case string:
		return luaQuote(v), nil
	case float64:
		if !finite(v) {
			return "", fmt.Errorf("non-finite generated metadata")
		}
		return fmt.Sprintf("%.17g", v), nil
	case int:
		return fmt.Sprint(v), nil
	case map[string]any:
		var b strings.Builder
		b.WriteString("{\n")
		for _, key := range sortedKeys(v) {
			encoded, err := luaData(v[key], depth+1)
			if err != nil {
				return "", err
			}
			fmt.Fprintf(&b, "%s[%s]=%s,\n", strings.Repeat("  ", depth+1), luaQuote(key), encoded)
		}
		b.WriteString(strings.Repeat("  ", depth) + "}")
		return b.String(), nil
	default:
		return "", fmt.Errorf("unsupported generated metadata %T", value)
	}
}

// Lua 5.1 decimal byte escapes are portable, including non-ASCII record IDs.
func luaQuote(value string) string {
	var b strings.Builder
	b.WriteByte('"')
	for _, c := range []byte(value) {
		switch {
		case c == '"' || c == '\\':
			b.WriteByte('\\')
			b.WriteByte(c)
		case c < 32 || c >= 127:
			fmt.Fprintf(&b, "\\%03d", c)
		default:
			b.WriteByte(c)
		}
	}
	b.WriteByte('"')
	return b.String()
}
