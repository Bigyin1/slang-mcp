#!/usr/bin/env bash
set -euo pipefail

binary=${1:?Expected the slang_mcp executable path}
prefix=${2:?Expected the glibc 2.17 toolchain path}
sysroot="$prefix/x86_64-conda-linux-gnu/sysroot"
loader="$sysroot/lib64/ld-2.17.so"
libraries="$sysroot/lib64:$sysroot/usr/lib64"
fixture=$(mktemp -d /tmp/slang-mcp-glibc217.XXXXXX)
trap 'rm -rf "$fixture"' EXIT
printf 'module legacy_probe; endmodule\n' > "$fixture/top.sv"

"$loader" --inhibit-cache --library-path "$libraries" --list "$binary"
mkfifo "$fixture/requests" "$fixture/responses"
"$loader" --inhibit-cache --library-path "$libraries" "$binary" \
  < "$fixture/requests" > "$fixture/responses" &
mcp_pid=$!
exec 3>"$fixture/requests" 4<"$fixture/responses"
printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"legacy-smoke","version":"1"}}}' >&3
IFS= read -r -t 15 response <&4
printf '%s\n' "$response"
[[ "$response" =~ \"serverInfo\"[[:space:]]*: && "$response" =~ \"slang-mcp\" ]]

printf '%s\n' '{"jsonrpc":"2.0","method":"notifications/initialized"}' >&3
printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"project_load","arguments":{"top_module":"legacy_probe","source_files":["%s/top.sv"]}}}\n' "$fixture" >&3
IFS= read -r -t 15 response <&4
printf '%s\n' "$response"
[[ "$response" =~ \"diagnostic_error_count\"[[:space:]]*:[[:space:]]*0 &&
   "$response" =~ \"top_modules\"[[:space:]]*:[[:space:]]*\[[[:space:]]*\"legacy_probe\" ]]
exec 3>&- 4<&-
wait "$mcp_pid"
