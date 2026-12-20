{
  config,
  lib,
  pkgs,
  ...
}:
let
  helium = config.dotfiles.webApps.heliumCommand;
  webApp =
    id: desktopName: url: icon:
    let
      desktop = pkgs.makeDesktopItem {
        name = id;
        inherit desktopName icon;
        exec = "${helium} --app=${url}";
        extraConfig.TryExec = helium;
        terminal = false;
        categories = [ "Network" ];
      };
    in
    lib.nameValuePair "applications/${id}.desktop" {
      source = "${desktop}/share/applications/${id}.desktop";
    };
in
{
  options.dotfiles.webApps.heliumCommand = lib.mkOption {
    type = lib.types.str;
    default = lib.getExe pkgs.helium;
    description = "Helium executable used to open web app windows.";
  };

  config.xdg.dataFile =
    builtins.listToAttrs [
      (webApp "chatgpt-web" "ChatGPT (Web)" "https://chatgpt.com" "chatgpt-web")
      (webApp "chatgpt-your-dot" "ChatGPT Your Dot" "https://chatgpt.com/dots" "chatgpt-web")
      (webApp "tldraw-web" "tldraw" "https://www.tldraw.com" "applications-graphics")
    ]
    // {
      "icons/hicolor/180x180/apps/chatgpt-web.png".source =
        ../../../../configs/xdg/.local/share/icons/hicolor/180x180/apps/chatgpt.png;
    };
}
