# /// script
# requires-python = ">=3.9"
# dependencies = ["lupa>=2.0"]
# ///
"""Run a Lua file with Lua 5.1 (the WoW version) when no Lua is installed.

    uv run tests/lua.py tests/run.lua
"""

import sys

import lupa.lua51 as lupa


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: uv run tests/lua.py <file.lua> [args...]", file=sys.stderr)
        return 2
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    script = sys.argv[1]
    # Same `arg` table the standalone interpreter provides.
    arg = lua.table_from({i: a for i, a in enumerate(sys.argv[1:])})
    lua.globals().arg = arg
    with open(script, "rb") as f:
        code = f.read()
    lua.execute(code)  # the script calls os.exit(1) on failure
    return 0


if __name__ == "__main__":
    sys.exit(main())
