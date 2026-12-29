{
  buildBloodPackage,
  fetchFromGitHub,
  lib,
  makeWrapper,
}:

buildBloodPackage {
  pname = "firecrawl-blood";
  version = "0.3.1";
  binName = "fcb";

  src = fetchFromGitHub {
    owner = "kllymx";
    repo = "firecrawl-blood";
    tag = "v0.3.1";
    hash = "sha256-cetCVzZVDDEIOD2mHZUeFhiitMC/0Xf4ibSu3v/4NqM=";
  };

  # Nix cannot read package.lock in a fetched source. Take the toolchain from the
  # tag that package.lock pins, and update depsHash with it.
  toolchain = "0.0.24";
  depsHash = "sha256-3rpG4Y6bSKJu44gZpIJ8Q0lh5LFW96AO7kqeEbom9Ms=";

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
