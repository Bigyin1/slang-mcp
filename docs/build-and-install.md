# Build and install

## Nix

With Nix flakes enabled on `aarch64-darwin` or `x86_64-linux`, run:

```sh
nix build
nix run . -- --version
```

The server is installed at `result/bin/slang_mcp`. Use its absolute path in
`opencode.json` to connect OpenCode over stdio:

```json
{
  "mcp": {
    "slang": {
      "type": "local",
      "command": ["/absolute/path/to/slang-mcp/result/bin/slang_mcp"],
      "enabled": true
    }
  }
}
```

The package uses the Nix Store at runtime. For a Linux x86-64 machine without
Nix, use the appropriate [portable release archive](releases.md).

## Development with Nix

```sh
nix develop
cmake --preset nix-dev
cmake --build --preset nix-dev
ctest --preset nix-dev
```

The preset puts editable builds and `compile_commands.json` in `build/nix-dev`.
Nix resolves tools and source archives before configuration. CMake then builds
from the pinned source trees in the store.

To upgrade the toolchain, change the Nixpkgs revision in `flake.nix`, refresh
`flake.lock` with `nix flake update nixpkgs` and run `nix flake check`. To upgrade
a C++ dependency, edit `cmake/dependencies.json`. For a GitHub repository, the
archive URL is `https://github.com/<repository>/archive/<revision>.tar.gz`.
Use `nix store prefetch-file --unpack --json --name source <url>` to obtain the
new `narHash`. The nlohmann/json release archive also needs its raw `sha256`
for non-Nix CMake builds. When updating Slang, check its enabled dependencies
for new or changed source pins.

## CMake without Nix

Use CMake 3.28 or newer and a C++26 compiler. The implementation is tested with
LLVM/Clang 23.1.5. Slang's build uses Python to generate its parser and diagnostic
sources; Python is not required to run the resulting executable.

```sh
CXX=/path/to/llvm/bin/clang++ cmake --preset dev
cmake --build --preset dev --parallel 6
build/cpp/slang_mcp
```

CMake fetches pinned versions of Slang, the MCP C++ SDK, nlohmann/json, and Catch2.
Upstream tools, Python bindings, and upstream tests are excluded. On macOS, all
targets use the system SDK's libc++ headers and runtime consistently.
Slang's mimalloc integration defaults to off on macOS because it can abort during
process shutdown; `SLANG_USE_MIMALLOC` remains available as a CMake option.
Release builds with upstream LLVM on macOS also use matching `llvm-ar`,
`llvm-ranlib`, and `ld64.lld` tools for the MCP SDK's ThinLTO archives.

For a release build, use the `release` configure and build presets. To install:

```sh
cmake --install build/release --prefix /your/install/prefix
```

Configure the MCP client to launch the executable over stdio:

```json
{
  "mcpServers": {
    "slang": {
      "command": "/absolute/path/to/slang-mcp/build/cpp/slang_mcp",
      "args": []
    }
  }
}
```

## Sanitizer build

```sh
cmake --preset sanitized
cmake --build --preset sanitized --parallel 2
ctest --preset sanitized
```

This Debug configuration instruments project code and fetched C++ dependencies
with AddressSanitizer and UndefinedBehaviorSanitizer. On Linux, ASan also checks
for leaks. It disables Slang's alternative allocator, keeps frame pointers and
stops on sanitizer errors. Use a compiler installation with sanitizer runtimes.
If LeakSanitizer is unavailable on macOS, run:

```sh
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 \
  ctest --test-dir build/sanitized --output-on-failure
```

The MCP SDK is pinned to
`jesspig/modelcontextprotocol-cpp-sdk`, with support for MCP `2026-07-28`.
