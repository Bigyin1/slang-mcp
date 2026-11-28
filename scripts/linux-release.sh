#!/usr/bin/env bash
set -euo pipefail

# Run in the pinned manylinux_2_28 container with portable-linux-toolchain.
test "$(uname -m)" = x86_64
test "$(getconf GNU_LIBC_VERSION)" = 'glibc 2.28'
export CI=true CC=clang CXX=clang++
build_dir=build/linux-release
output_dir=dist/linux
glibc=2.28
suffix=
toolchain=()
linker_flags='-fuse-ld=lld -static-libstdc++ -static-libgcc'
if [[ -n "${SLANG_MCP_LEGACY_TOOLCHAIN:-}" ]]; then
  build_dir=build/linux-glibc-2.17
  output_dir=dist/linux-glibc-2.17
  glibc=2.17
  suffix=glibc2.17
  toolchain=(-DCMAKE_TOOLCHAIN_FILE="$PWD/cmake/LinuxGlibc217.cmake")
  # The GCC archives include DWARF sections even in a Release link.
  linker_flags+=' -Wl,--strip-debug'
fi
cmake -S . -B "$build_dir" -G Ninja "${toolchain[@]}" \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON \
  -DPython_EXECUTABLE=/opt/python/cp310-cp310/bin/python3 \
  -DCMAKE_EXE_LINKER_FLAGS="$linker_flags"
cmake --build "$build_dir" --parallel 2
ctest --test-dir "$build_dir" --output-on-failure --no-tests=error

binary="$build_dir/slang_mcp"
ldd "$binary" | tee "$build_dir/ldd.txt"
if grep -q 'not found' "$build_dir/ldd.txt"; then exit 1; fi
scripts/check-linux-abi.sh "$binary" "$glibc"
if [[ "$glibc" == 2.17 ]]; then
  bash scripts/smoke-linux-glibc-2.17.sh "$binary" "$SLANG_MCP_LEGACY_TOOLCHAIN"
fi
scripts/package-linux.sh "$build_dir" "$output_dir" "$suffix"
