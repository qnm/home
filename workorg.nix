# The `workorg` command prints the GitHub org for work repos. The org is not in
# this repo: see workorg/workorg.sh for where it comes from.
{
  writeShellApplication,
  coreutils,
  fnox,
}:
writeShellApplication {
  name = "workorg";
  runtimeInputs = [
    coreutils
    fnox
  ];
  text = builtins.readFile ./workorg/workorg.sh;
}
