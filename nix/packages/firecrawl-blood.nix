{
  buildBloodPackage,
  fetchFromGitHub,
  lib,
  makeWrapper,
}:

buildBloodPackage {
  pname = "firecrawl-blood";
  version = "0.3.0";
  binName = "fcb";

  src = fetchFromGitHub {
    owner = "kllymx";
    repo = "firecrawl-blood";
    tag = "v0.3.0";
    hash = "sha256-6X3Klb3cOSDnMTrw9/Z/7HIHQrwujY7QWNXaulr+RnI=";
  };

  # Nix cannot read package.lock in a fetched source. Take the toolchain from the
  # tag that package.lock pins, and update depsHash with it.
  toolchain = "0.0.20";
  depsHash = "sha256-fZxfDGygwkC0Yvmb44/f9q/fLZ7qbWINZE2H3cYqLk8=";

  nativeBuildInputs = [ makeWrapper ];

  # Upstream retries failed pages through Firecrawl Cloud unless this is set.
  postInstall = ''
    wrapProgram "$out/bin/fcb" --set-default FIRECRAWL_CLOUD off
  '';

  meta = {
    description = "Local Firecrawl scrape, crawl and map commands written in Blood";
    homepage = "https://github.com/kllymx/firecrawl-blood";
    license = lib.licenses.agpl3Only;
    mainProgram = "fcb";
    platforms = lib.platforms.linux;
  };
}
