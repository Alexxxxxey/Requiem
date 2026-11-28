#!/usr/bin/env python3
"""Explicit scoped Lua checks, using a LuaJIT CLI or OpenMW's LuaJIT library."""
import argparse
import ctypes
import ctypes.util
import os
from pathlib import Path
import shutil
import subprocess

from package_test import ROOT, check_registration, collect_files


def library_runner():
    configured = os.environ.get("REQUIEM_LUAJIT_LIBRARY")
    candidates = [configured] if configured else sorted(
        str(path) for path in Path("/Applications/OpenMW.app/Contents/Frameworks").glob("libluajit*.dylib")
    )
    if not candidates:
        candidates = [ctypes.util.find_library("luajit-5.1")]
    if not candidates or not candidates[0]:
        raise RuntimeError("Install/use LuaJIT or set REQUIEM_LUAJIT_LIBRARY to an existing LuaJIT library")
    lib = ctypes.CDLL(candidates[0])
    lib.luaL_newstate.restype = ctypes.c_void_p
    lib.luaL_openlibs.argtypes = [ctypes.c_void_p]
    lib.luaL_loadfile.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    lib.luaL_loadfile.restype = ctypes.c_int
    lib.lua_pcall.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int]
    lib.lua_pcall.restype = ctypes.c_int
    lib.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
    lib.lua_tolstring.restype = ctypes.c_char_p
    lib.lua_close.argtypes = [ctypes.c_void_p]

    def run(path, execute):
        state = lib.luaL_newstate()
        if not state:
            raise RuntimeError("Cannot allocate Lua state")
        try:
            lib.luaL_openlibs(state)
            status = lib.luaL_loadfile(state, os.fsencode(path))
            if not status and execute:
                status = lib.lua_pcall(state, 0, -1, 0)
            if status:
                message = lib.lua_tolstring(state, -1, None)
                raise RuntimeError(f"{path}: {message.decode(errors='replace') if message else 'Lua error'}")
        finally:
            lib.lua_close(state)
    return run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--syntax", nargs="+", default=[], metavar="FILE")
    parser.add_argument("--test", nargs="+", default=[], metavar="FILE")
    parser.add_argument("--registrations", action="store_true")
    parser.add_argument("--all", action="store_true", help="Explicit full Lua syntax/model suite (no game execution)")
    args = parser.parse_args()
    if not (args.syntax or args.test or args.registrations or args.all):
        parser.error("Select --syntax, --test, --registrations or --all")
    os.chdir(ROOT)
    syntax = sorted(str(p.relative_to(ROOT)) for p in ROOT.rglob("*.lua") if ".git" not in p.parts) if args.all else args.syntax
    tests = sorted(str(p.relative_to(ROOT)) for p in (ROOT / "tools").glob("test_*.lua")) if args.all else args.test
    if syntax or tests:
        executable = shutil.which("luajit")
        if executable:
            def run(path, execute):
                if not execute:
                    subprocess.run([executable, "-", path], input="assert(loadfile(arg[1]))\n", text=True, check=True)
                else:
                    subprocess.run([executable, path], check=True)
        else:
            run = library_runner()
        for path in syntax:
            run(path, False)
        for path in tests:
            run(path, True)
        print(f"PASS: {len(syntax)} Lua syntax checks; {len(tests)} Lua model tests")
    if args.registrations or args.all:
        print(f"PASS: {check_registration(collect_files())} registered paths included in package")


if __name__ == "__main__":
    main()
