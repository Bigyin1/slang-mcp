{ pkgs }:

let
  inherit (pkgs) lib;
  llvm = pkgs.llvmPackages_23;
  inherit (llvm) stdenv;
  darwin = stdenv.hostPlatform.isDarwin;
  tools = with pkgs; [
    cmake
    ninja
    python3
  ];
  sdkInputs = lib.optional darwin pkgs.apple-sdk_26;
  lizard = pkgs.python3Packages.lizard.overridePythonAttrs (old: rec {
    version = "1.26.0";
    src = pkgs.fetchPypi {
      pname = old.pname;
      inherit version;
      sha256 = "0e522a6d9ee0ecf205ceca867e3ace2cf3189a0226320d52e4dacb40e8ede180";
    };
  });
  qualityTools = [
    llvm.clang-tools
    lizard
  ];

  cmakeRoot = ../CMakeLists.txt;
  version = builtins.head (
    builtins.match ".*project\\(slang_mcp VERSION ([0-9.]+) LANGUAGES CXX\\).*" (
      builtins.readFile cmakeRoot
    )
  );
  manifest = builtins.fromJSON (builtins.readFile ../cmake/dependencies.json);
  sources = lib.mapAttrs (
    _: dependency:
    pkgs.fetchzip {
      url = dependency.url or "https://github.com/${dependency.repository}/archive/${dependency.revision}.tar.gz";
      hash = dependency.narHash;
    }
  ) manifest;
  sourceOverrides = lib.mapAttrsToList (
    name: source: ''set(FETCHCONTENT_SOURCE_DIR_${lib.toUpper name} "${source}" CACHE PATH "")''
  );
  linker = if darwin then "ld64.lld" else "ld.lld";
  toolchain = useMimalloc: pkgs.writeText "slang-mcp-toolchain.cmake" ''
    set(FETCHCONTENT_FULLY_DISCONNECTED ON CACHE BOOL "")
    set(SLANG_MCP_USE_XCRUN OFF CACHE BOOL "")
    set(SLANG_USE_MIMALLOC ${if useMimalloc then "ON" else "OFF"} CACHE BOOL "")
    set(CMAKE_AR "${lib.getBin llvm.llvm}/bin/llvm-ar" CACHE FILEPATH "")
    set(CMAKE_RANLIB "${lib.getBin llvm.llvm}/bin/llvm-ranlib" CACHE FILEPATH "")
    set(CMAKE_EXE_LINKER_FLAGS_INIT "-fuse-ld=${lib.getBin llvm.lld}/bin/${linker}")
    ${lib.concatStringsSep "\n" (sourceOverrides (if useMimalloc then sources else removeAttrs sources [ "mimalloc" ]))}
  '';
  nativeToolchain = toolchain (!darwin);

  build =
    { sanitized }:
    stdenv.mkDerivation {
      pname = if sanitized then "slang-mcp-sanitized" else "slang-mcp";
      inherit version;
      src = lib.fileset.toSource {
        root = ../.;
        fileset = lib.fileset.unions [
          cmakeRoot
          ../cmake
          ../src
          ../tests
          ../.clang-format
          ../.clang-tidy
        ];
      };
      strictDeps = true;
      nativeBuildInputs = tools;
      buildInputs = sdkInputs;
      cmakeBuildType = if sanitized then "Debug" else "Release";
      cmakeFlags = [
        "-DBUILD_TESTING=ON"
        "-DCMAKE_TOOLCHAIN_FILE=${if sanitized then toolchain false else nativeToolchain}"
      ] ++ lib.optional sanitized "-DSLANG_MCP_SANITIZERS=ON";

      doCheck = true;
      dontUseNinjaCheck = true;
      nativeCheckInputs = [ pkgs.ctestCheckHook ] ++ lib.optionals sanitized qualityTools;
      ctestFlags = [ "--no-tests=error" ];
      preCheck = lib.optionalString sanitized ''
        export ASAN_OPTIONS=detect_leaks=1:halt_on_error=1
        export UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1
      '';
      postCheck = lib.optionalString sanitized ''
        cmake --build . --target format-check lint complexity
      '';
      doInstallCheck = true;
      installCheckPhase = ''
        runHook preInstallCheck
        test "$("$out/bin/slang_mcp" --version)" = "slang_mcp ${version}"
        runHook postInstallCheck
      '';
      meta.mainProgram = "slang_mcp";
    };

  package = build { sanitized = false; };
in
{
  inherit package;
  devShell = (pkgs.mkShell.override { inherit stdenv; }) {
    packages = tools ++ qualityTools;
    buildInputs = sdkInputs;
    CMAKE_TOOLCHAIN_FILE = nativeToolchain;
  };
  checks = {
    inherit package;
  } // lib.optionalAttrs (!darwin) {
    sanitized = build { sanitized = true; };
  };
}
