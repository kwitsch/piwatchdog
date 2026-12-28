# Runs a script in a temporary root with stub commands. Nothing outside $root is written and no real
# piwatcher, systemctl or user management is called.

setup_root() {
  root=$BATS_TEST_TMPDIR/root
  repo=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
  calls=$BATS_TEST_TMPDIR/calls
  mkdir -p "$root/bin"
  : > "$calls"
  PATH=$root/bin:$PATH
  export root repo calls
}

# stub <command> <body>: the stub records its call and then runs the body
stub() {
  # shellcheck disable=SC2016 # expanded by the stub
  printf '#!/bin/bash\necho "%s $*" >> "$calls"\n%s\n' "$1" "$2" > "$root/bin/$1"
  chmod +x "$root/bin/$1"
}
