{
  description = "Agent Handoff Protocol conformance tests for Linux";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/d5cc6833999746cffdfe0598f7bc801a57b887a9";

  outputs =
    { self, nixpkgs }:
    let
      releases = {
        x86_64-linux = {
          arch = "x86_64";
          hash = "sha256-Y0cJpd89zqC2kirW1IxCbP6SmH8UV8ShPmeKtJFc8as=";
        };
        aarch64-linux = {
          arch = "arm64";
          hash = "sha256-23VckSod5UFSuhy3vrzAz3JmNWQW308p5lDfO66Wo4c=";
        };
      };
      systems = nixpkgs.lib.genAttrs (builtins.attrNames releases);
      toolchain =
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (releases.${system}) hash arch;
          blood = pkgs.stdenvNoCC.mkDerivation rec {
            pname = "blood";
            version = "0.0.30";
            src = pkgs.fetchurl {
              inherit hash;
              url = "https://github.com/anomalyco/blood/releases/download/v${version}/blood-${version}-linux-${arch}.tar.gz";
            };
            sourceRoot = ".";
            nativeBuildInputs = [ pkgs.autoPatchelfHook ];
            buildInputs = [ pkgs.stdenv.cc.cc.lib ];
            dontBuild = true;
            dontStrip = true;
            dontAutoPatchelf = true;
            installPhase = ''
              mkdir -p "$out/bin" "$out/libexec/blood"
              cp -r blood std-store share "$out/libexec/blood/"
              autoPatchelf "$out/libexec/blood/blood"
              ln -s ../libexec/blood/blood "$out/bin/blood"
            '';
          };
          cc = pkgs.symlinkJoin {
            name = "clang-lld";
            paths = [ pkgs.clang ];
            postBuild = ''
              ln -s "${pkgs.lld}/bin/ld.lld" "$out/bin/ld.lld-${pkgs.lib.versions.major pkgs.lld.version}"
            '';
          };
        in
        {
          nativeBuildInputs = [
            blood
            cc
            pkgs.gnumake
          ];
          env = {
            BLOOD_CC = "${cc}/bin/clang";
            BLOOD_STD_STORE = "${blood}/libexec/blood/std-store";
            BLOOD_TOOLCHAIN_AUTO = "0";
          };
        };
    in
    {
      devShells = systems (system: {
        default = nixpkgs.legacyPackages.${system}.mkShellNoCC (toolchain system);
      });
      packages = systems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          tools = toolchain system;
        in
        {
          default = pkgs.stdenvNoCC.mkDerivation {
            pname = "handoff-check";
            version = "0.1.1";
            src = self;
            inherit (tools) env;
            nativeBuildInputs = tools.nativeBuildInputs ++ [ pkgs.writableTmpDirAsHomeHook ];
            doCheck = true;
            nativeCheckInputs = [ pkgs.check-jsonschema ];
            postCheck = ''
              check-jsonschema --check-metaschema message.schema.json
              while IFS= read -r event; do
                printf '%s\n' "$event" > "$TMPDIR/event.json"
                check-jsonschema --schemafile message.schema.json "$TMPDIR/event.json"
              done < trace.jsonl
            '';
            installFlags = [ "PREFIX=$(out)" ];
            meta.mainProgram = "handoff-check";
          };
        }
      );
      checks = systems (system: {
        default = self.packages.${system}.default;
      });
    };
}
