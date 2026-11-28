{ pkgs, lizardSource }:

let
  inherit (pkgs) lib;
  llvm = pkgs.llvmPackages_23;
  inherit (llvm) stdenv;
  darwin = stdenv.hostPlatform.isDarwin;
  tools = [
    pkgs.cmake
    pkgs.ninja
    pkgs.python3
    (lib.getBin llvm.llvm)
    (lib.getBin llvm.lld)
  ];
  sdkInputs = lib.optional darwin pkgs.apple-sdk_26;
  lizard = pkgs.python3Packages.lizard.overridePythonAttrs (old: {
    version = "1.26.0";
    src = lizardSource;
    # The command-line package does not include the optional Flask website.
    disabledTestPaths = old.disabledTestPaths ++ [
      "test/test_website.py"
      "test/test_website_smoke.py"
    ];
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
  dependencies = pkgs.linkFarm "slang-mcp-dependencies" (
    lib.mapAttrsToList (name: path: { inherit name path; }) (
      if darwin then removeAttrs sources [ "mimalloc" ] else sources
    )
  );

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
      env.SLANG_MCP_DEPENDENCIES = "${dependencies}";
      cmakeBuildType = if sanitized then "Debug" else "Release";
      cmakeFlags = [ "-DBUILD_TESTING=ON" ] ++ lib.optional sanitized "-DSLANG_MCP_SANITIZERS=ON";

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
    SLANG_MCP_DEPENDENCIES = "${dependencies}";
  };
  checks = {
    inherit package;
  } // lib.optionalAttrs (!darwin) {
    sanitized = build { sanitized = true; };
  };
}
