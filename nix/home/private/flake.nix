{
  description = "Public no-op gkstack provider";
  outputs = { self }: {
    homeManagerModules.default = { lib, ... }: {
      options.programs.gkstack = {
        enable = lib.mkEnableOption "gkstack agent skills";
        skills = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
      };
    };
  };
}
