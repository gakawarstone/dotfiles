{
  config,
  lib,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  checkout = "${home}/dotfiles";
  data = ".local/share";
  covers = {
    gta-vi = {
      url = "https://image.api.playstation.com/vulcan/ap/rnd/202606/1818/9f51f0ccdb65bd29c36a0907a738c2902a712f03e2fd6470.png";
      hash = "sha256-uAHELlDOG7OJ7SGLX8Z+mlksWIvFbZBTyn+4aYyn2Jw=";
    };
    fc-27 = {
      url = "https://image.api.playstation.com/vulcan/ap/rnd/202607/2321/c7c534e1e9b24ccf7ff11c429948f31494ccce402b452647.png";
      hash = "sha256-YBgwlop3Q1nVGdfmd0laXzUgl4fm54DG90sEhu4Z9vo=";
    };
    god-of-war-ragnarok = {
      url = "https://psnobj.prod.dl.playstation.net/psnobj/NPWR22392_00/e7fdc8c6-d6ee-4345-b174-3ccb46f617b0.png";
      hash = "sha256-a/2ojToUn5W/Ry6rhqSAu4TJMctxwETh9XADZ6bQxyY=";
    };
    astros-playroom = {
      url = "https://image.api.playstation.com/vulcan/ap/rnd/202502/1908/3d17c33239dab88c7e2f24af50140b3f6fa555e6030d5704.png";
      hash = "sha256-KZJGvpP67zBpUnYWwyJDLoAc/Dv4UBzLNOZY0csUQfQ=";
    };
  };
  icon = game: "${data}/icons/hicolor/512x512/apps/${game}-ps5.png";
  resize =
    game: cover:
    pkgs.runCommand "${game}-ps5.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
      magick ${pkgs.fetchurl cover} -resize 512x512 "png:$out"
    '';
  links = [
    ".local/bin/ps5-pro"
    ".local/bin/ps5-game"
    "${data}/applications/io.github.streetpea.Chiaki4deck.desktop"
    "${data}/applications/ps5-pro-hdmi.desktop"
    "${data}/applications/ps5-games.desktop"
    "${data}/icons/hicolor/scalable/apps/ps5-pro.svg"
    "${data}/gta-vi-ps5/launch.py"
    "${data}/gta-vi-ps5/cloud.py"
    "${data}/gta-vi-ps5/LICENSE"
  ]
  ++ map (game: "${data}/applications/${game}-ps5.desktop") (lib.attrNames covers);
  sourceOf =
    path:
    if lib.hasPrefix ".local/bin/" path then
      "${checkout}/bins/${baseNameOf path}"
    else
      "${checkout}/configs/ps5-pro/${path}";
in
{
  # Keep the installer-compatible resolved paths, including the editable launchers.
  home.file =
    lib.genAttrs links (path: {
      source = config.lib.file.mkOutOfStoreSymlink (sourceOf path);
    })
    // lib.mapAttrs' (
      game: cover: lib.nameValuePair (icon game) { source = resize game cover; }
    ) covers;

  # Covers are not links into the checkout, so an existing one belongs to someone else.
  dotfiles.protectedFiles = map icon (lib.attrNames covers);
  home.activation.checkPs5Ownership = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-ps5-targets.sh} ${lib.escapeShellArgs ([ home ] ++ links)}
  '';
}
