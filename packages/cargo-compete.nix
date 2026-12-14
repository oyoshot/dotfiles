{
  lib,
  stdenv,
  rustPlatform,
  fetchCrate,
  pkg-config,
  openssl,
  zlib,
  libiconv,
}:

# Not packaged in the pinned nixpkgs. Replace with pkgs.cargo-compete when available.
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cargo-compete";
  version = "0.10.7";

  src = fetchCrate {
    inherit (finalAttrs) pname version;
    hash = "sha256-EbseENvy8vBn97aR2LlH8eVgHtC1DKECSo6Dw0X6Vo0=";
  };

  cargoHash = "sha256-lid1tyR8Y6lvjpeGJ4vGzqDTY6V2y/5rL9fGyjyF3yw=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    openssl
    zlib
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    libiconv
  ];

  # Tests include network/service integration checks.
  doCheck = false;

  meta = {
    description = "Cargo subcommand for competitive programming";
    homepage = "https://github.com/qryxip/cargo-compete";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "cargo-compete";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
})
