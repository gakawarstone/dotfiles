{ pkgs, ... }:

let
  stylusId = "clngdbkpkpeebahjckkjfobafhncgmne";
  stylusVersion = "2.4.18";
  stylus = pkgs.fetchurl {
    name = "stylus-${stylusVersion}.crx";
    url = "https://clients2.googleusercontent.com/crx/blobs/AVFY1MMW2eWqjp79te2yk7bBX7jPPd4YggFs863BkGrjtVY_ox9GVnwsAEop9OKf89xycX64a1Bw8Fuj38qQhZxqqpnSh8CZffjXXMqDocU3UAUNCVnRYw1sTNRECQ-KLYwAxlKa5VAfBmStHxMgFt9zGQYGISoz6Rdz/CLNGDBKPKPEEBAHJCKKJFOBAFHNCGMNE_2_4_18_0.crx";
    hash = "sha256-pBaQtsVl4Buy+gQMYNVMtXYxP+nkWcTTjkHnRwnOjeo=";
  };
  userstyles =
    pkgs.runCommand "catppuccin-userstyles-import.json"
      {
        nativeBuildInputs = [
          pkgs.gzip
          pkgs.jq
        ];
      }
      ''
        gzip -dc ${./catppuccin-userstyles/import.json.gz} |
          jq --rawfile css ${./catppuccin-userstyles/freebuff.css} '
            . + [{
              name: "freebuff.com — Catppuccin",
              enabled: true,
              sections: [{ domains: ["freebuff.com"], code: $css }]
            }]
          ' > "$out"
      '';
in
{
  xdg.configFile."net.imput.helium/External Extensions/${stylusId}.json".text = builtins.toJSON {
    external_crx = stylus.outPath;
    external_version = stylusVersion;
  };
  xdg.dataFile."catppuccin-userstyles/import.json".source = userstyles;
}
