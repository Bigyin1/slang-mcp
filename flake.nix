{
  description = "slang-mcp SystemVerilog analysis server";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/94c3211b0ee8ba969a3f12eb4aff8ba0f72971dd";

  inputs.slang = {
    url = "github:MikePopoloski/slang/42710c788ce76cd08ce2080773e0b8286c428a05";
    flake = false;
  };
  inputs.mcp_sdk = {
    url = "github:jesspig/modelcontextprotocol-cpp-sdk/93e18ef8bf9766754a5320b167389e094c28cca7";
    flake = false;
  };
  inputs.json = {
    url = "github:nlohmann/json/v3.12.0";
    flake = false;
  };
  inputs.catch2 = {
    url = "github:catchorg/Catch2/v3.16.1";
    flake = false;
  };
  inputs.fmt = {
    url = "github:fmtlib/fmt/12.2.0";
    flake = false;
  };
  inputs.boost_regex = {
    url = "github:MikePopoloski/regex/boost-1.91.0";
    flake = false;
  };
  inputs.tomlplusplus = {
    url = "github:marzer/tomlplusplus/v3.4.0";
    flake = false;
  };
  inputs.mimalloc = {
    url = "github:microsoft/mimalloc/v3.5.3";
    flake = false;
  };

  outputs =
    inputs@{ nixpkgs, ... }:
    let
      forSystems = nixpkgs.lib.genAttrs [ "aarch64-darwin" "x86_64-linux" ];
      builds = forSystems (
        system:
        import ./nix/build.nix {
          pkgs = import nixpkgs { inherit system; };
          sources = removeAttrs inputs [ "self" "nixpkgs" ];
        }
      );
    in
    {
      packages = forSystems (system: {
        default = builds.${system}.package;
      });
      devShells = forSystems (system: {
        default = builds.${system}.devShell;
      });
      checks = forSystems (system: builds.${system}.checks);
    };
}
