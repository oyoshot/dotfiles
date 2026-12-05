{
  lib,
  buildGoModule,
  src,
}:
let
  manifest = builtins.fromTOML (builtins.readFile (src + "/herdr-plugin.toml"));
in
buildGoModule {
  pname = "herdr-auto-title";
  version = "${manifest.version}-${builtins.substring 0 7 src.rev}";
  inherit src;
  vendorHash = "sha256-UfIpYaA2eIRl29fhi7ESEoHEsyiXmEZ4MO78T0Q6OCs=";
  subPackages = [ "cmd/herdr-auto-title" ];
  env.CGO_ENABLED = 0;

  postInstall = ''
    pluginDir="$out/share/herdr-auto-title"
    mkdir -p "$pluginDir"
    install -m 0444 "$src/herdr-plugin.toml" "$pluginDir/herdr-plugin.toml"
    ln -s "$out/bin/herdr-auto-title" "$pluginDir/herdr-auto-title"
  '';

  meta = {
    description = "Automatically generates contextual tab and pane titles for Herdr";
    homepage = "https://github.com/kryptamine/herdr-auto-title";
    license = lib.licenses.mit;
    mainProgram = "herdr-auto-title";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
}
