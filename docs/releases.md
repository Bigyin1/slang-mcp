# Linux release artifacts

CI builds and tests the release executable in a digest-pinned
`manylinux_2_28_x86_64` container using Clang 23.1.5, LLD and GCC 14's C++ runtime.
Each Linux x86-64 archive contains `slang_mcp` and `slang-mcp.md` at the root
and has a separate SHA-256 checksum. The standard archive targets **glibc 2.28
or newer**. The archive ending in `-linux-x86_64-glibc2.17.tar.gz` supports
**glibc 2.17 or newer**, including 2.18. Both link libstdc++ and libgcc statically
and glibc dynamically.

Before packaging, CI runs all native tests in the glibc 2.28 container and checks
the ELF version requirements. Requirements above `GLIBC_2.28`, unsupported glibc
ABI names, or shared C++/sanitizer runtimes fail the release build. The separate
Ubuntu sanitizer job checks memory safety; its binary is not distributed.

The glibc 2.17 build uses the same Clang Release configuration with a glibc
2.17 target sysroot and a compatible GCC 14 static runtime. CI checks its ELF
symbol versions against 2.17 and runs an MCP initialization and RTL load with
the old loader and libraries.

To use the standard archive on an older host with a complete glibc 2.28
sysroot, launch via that sysroot's loader and libraries:

```sh
/opt/sysroot/lib64/ld-linux-x86-64.so.2 \\
  --library-path /opt/sysroot/lib64:/opt/sysroot/usr/lib64 \\
  /absolute/path/to/slang_mcp
```

Adjust loader/library paths for the sysroot layout. Configure the MCP client to
run this command, or place it in a launcher script. This uses the sysroot's glibc
without replacing the host's libc. The host kernel must still support that runtime.

The normal CI workflow retains both builds as Actions artifacts. Pushing a
`v*` tag starts the release workflow. It checks out the tagged commit, requires
the tag to match `v` plus the CMake project version, and publishes both archives
and checksums after both builds pass. Manual runs produce Actions artifacts.

To reproduce the release, use the container pinned in the workflow, install the
toolchain with `.github/actions/portable-linux-toolchain/action.yml`, and run
`scripts/linux-release.sh` inside it. For the glibc 2.17 archive, use the
action's `legacy` option or install the target with
`scripts/install-linux-glibc-2.17.sh` and set `SLANG_MCP_LEGACY_TOOLCHAIN` to its
installation directory. The archives are written to `dist/linux/` and
`dist/linux-glibc-2.17/`. Run `sha256sum -c` on the checksum file.
