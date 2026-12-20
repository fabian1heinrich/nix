# mise before 2026.12.2 reaches Sigstore's TUF repository with macOS Secure
# Transport, which lacks TLS 1.3, so signature checks fail (jdx/mise#16409,
# fixed by jdx/mise#16410). Until nixpkgs ships a fixed version, macOS uses the
# signed upstream release binary; building from source takes too long.
# Linux builds are unaffected and keep the cached package.
final: prev: {
  mise =
    if !prev.stdenv.hostPlatform.isDarwin then
      prev.mise
    else
      final.stdenvNoCC.mkDerivation (finalAttrs: {
        pname = "mise";
        version = "2026.12.14";

        # Checksum from the release's SHASUMS256.txt.
        src = final.fetchurl {
          url = "https://github.com/jdx/mise/releases/download/v${finalAttrs.version}/mise-v${finalAttrs.version}-macos-arm64.tar.gz";
          hash = "sha256-V+5IuDRBtIzsq4S4gDfxFGIb76l+wLZ+ugXRCmMVVUg=";
        };

        installPhase = ''
          runHook preInstall
          install -Dm755 bin/mise $out/bin/mise
          install -Dm644 man/man1/mise.1 $out/share/man/man1/mise.1
          runHook postInstall
        '';

        # Keep Apple's code signature intact.
        dontFixup = true;

        meta = prev.mise.meta // {
          platforms = [ "aarch64-darwin" ];
          sourceProvenance = [ final.lib.sourceTypes.binaryNativeCode ];
        };
      });
}
