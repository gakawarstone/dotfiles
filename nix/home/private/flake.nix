{
  description = "Empty public default for the private Home Manager module";

  outputs = { self }: { homeManagerModules.default = { }; };
}
