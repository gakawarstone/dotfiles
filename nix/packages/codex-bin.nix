{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  installShellFiles,
  gnutar,
  gzip,
  bubblewrap,
  installShellCompletions ? stdenv.buildPlatform.canExecute stdenv.hostPlatform,
  # Use the upstream release package until nixpkgs catches up.
  version ? "0.180.0",
  hash ? "sha256-LLi8w5KrfVoY52e71zUPvYjUma2iXWunuq8z3BC3DLI=",
}:

assert
  stdenv.hostPlatform.system == "x86_64-linux"
  || throw "codex-bin currently supports only x86_64-linux";

stdenv.mkDerivation (finalAttrs: {
  pname = "codex";
  inherit version;

  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${finalAttrs.version}/codex-package-x86_64-unknown-linux-musl.tar.gz";
    inherit hash;
  };

  dontUnpack = true;
  dontConfigure = true;
  dontPatchELF = true;
  dontStrip = true;
  doCheck = false;

  nativeBuildInputs = [
    gnutar
    gzip
    makeWrapper
  ]
  ++ lib.optionals installShellCompletions [ installShellFiles ];

  buildPhase = ''
    runHook preBuild
    mkdir -p build
    tar -xzf "$src" -C build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/lib/codex"
    cp -R build/. "$out/lib/codex/"
    ln -s "$out/lib/codex/bin/codex-code-mode-host" "$out/bin/codex-code-mode-host"
    makeWrapper "$out/lib/codex/bin/codex" "$out/bin/codex" \
      --set DISABLE_AUTOUPDATER 1 \
      --prefix PATH : "${lib.makeBinPath [ bubblewrap ]}"
    runHook postInstall
  '';

  postInstall = lib.optionalString installShellCompletions ''
    installShellCompletion --cmd codex \
      --bash <("$out/bin/codex" completion bash) \
      --fish <("$out/bin/codex" completion fish) \
      --zsh <("$out/bin/codex" completion zsh)
  '';

  meta = {
    description = "OpenAI Codex CLI coding agent";
    homepage = "https://github.com/openai/codex";
    license = lib.licenses.asl20;
    mainProgram = "codex";
    platforms = [ "x86_64-linux" ];
  };
})
