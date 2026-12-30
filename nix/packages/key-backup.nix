{
  age,
  coreutils,
  gnupg,
  openssh,
  pass,
  pinentry-tty,
  python3,
  sops,
  writeShellApplication,
}:

writeShellApplication {
  name = "key-backup";
  runtimeInputs = [
    age
    coreutils
    gnupg
    openssh
    pass
    pinentry-tty
    sops
  ];
  text = ''
    export KEY_BACKUP_GUIDE=${../../docs/key-recovery.md}
    exec ${python3.interpreter} -I ${../../packages/key-backup/key-backup.py} "$@"
  '';
  meta.description = "Save the SOPS, GPG and SSH keys in an encrypted archive and check it";
}
