# Development checks

Run the same checks as Linux CI with Nix:

```sh
nix flake check -L
```

Both supported systems build the Release package and run the CTest suite.
On Linux the flake also runs a Debug build with ASan, LSan and UBSan, followed
by clang-format, clang-tidy and Lizard. For an existing CMake environment with
Clang tools and Lizard available, use:

```sh
make check
```

This builds the C++ executable and Catch2 tests, checks formatting with
clang-format, runs clang-tidy with warnings as errors, and runs Lizard and CTest.
Limits include cyclomatic complexity 6, cognitive complexity 10, 5 local variables,
4 parameters, 6 branches, nesting depth 3, and 35 statements. Checks apply to
project code; dependency sources are excluded. `CLANG_FORMAT`, `CLANG_TIDY`, and
`LIZARD_EXECUTABLE` can be supplied as CMake cache variables when needed.

Linux CI also verifies both portable release variants against their glibc ABI
requirements. It tests the glibc 2.17 variant with the legacy runtime.
`ctest --preset sanitized` runs the same native suite locally.
