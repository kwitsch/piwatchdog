#!/usr/bin/env bats

raw=https://raw.githubusercontent.com/kwitsch/piwatchdog/main

setup() {
  # shellcheck source-path=SCRIPTDIR source=helpers.bash
  source "$BATS_TEST_DIRNAME/helpers.bash"
  setup_root
  mkdir -p "$root"/{boot,proc,etc/udev/rules.d,etc/systemd/system,usr/local/bin}
  printf 'Hardware\t: BCM2835\nRevision\t: a02082\n' > "$root/proc/cpuinfo"
  echo '# boot' > "$root/boot/config.txt"
  echo '# modules' > "$root/etc/modules"
  sed -E "s#(^|[ =])/(boot|etc|proc|usr/local)/#\1$root/\2/#g" "$repo/getwatchdog.sh" > "$root/getwatchdog.sh"

  # shellcheck disable=SC2016 # expanded by the stubs
  {
    # root, and the user piwatcher does not exist yet
    stub id '[ "$*" = "-u" ] && echo 0'
    # curl -fsSL -o <file> <url>
    stub curl 'echo "content of $4" > "$3"'
    # install -o <owner> -g <group> -m <mode> <source> <destination>
    stub install 'cp "$7" "$8" && chmod "$6" "$8"'
  }
  stub dpkg 'echo armhf'
  stub groupadd ''
  stub adduser ''
  stub systemctl ''
}

install_all() {
  run bash "$root/getwatchdog.sh"
}

@test "the installer is redirected to the temporary root" {
  run grep -nE '(^|[ =])/(boot|etc|proc|usr/local)/' "$root/getwatchdog.sh"
  [ "$status" -eq 1 ]
}

@test "needs root" {
  stub id 'echo 1000'
  install_all
  [ "$status" -eq 1 ]
  [ "$(cat "$calls")" = "id -u" ]
}

@test "installs the tool, the script and the service" {
  install_all
  [ "$status" -eq 0 ]
  grep -qx 'groupadd -f i2c' "$calls"
  grep -qx 'adduser --system --no-create-home --disabled-login --ingroup i2c --shell /sbin/nologin piwatcher' "$calls"
  bin=$root/usr/local/bin
  grep -qx "install -o piwatcher -g i2c -m 110 .* $bin/piwatcher" "$calls"
  grep -qx "install -o piwatcher -g root -m 500 .* $bin/piwatchdog.sh" "$calls"
  grep -qx "install -o root -g root -m 444 .* $root/etc/systemd/system/piwatchdog.service" "$calls"
  [ "$(cat "$bin/piwatchdog.sh")" = "content of $raw/piwatchdog.sh" ]
  [ "$(cat "$root/etc/systemd/system/piwatchdog.service")" = "content of $raw/piwatchdog.service" ]
  grep -q '^curl .* https://omzlo.com/downloads/piwatcher$' "$calls"
  [ "$(tail -n 1 "$calls")" = "systemctl enable piwatchdog" ]
}

@test "installs the 64-bit tool on a 64-bit system" {
  stub dpkg 'echo arm64'
  install_all
  [ "$status" -eq 0 ]
  # the installed file is not readable (mode 110)
  grep -q '^curl .* https://omzlo.com/downloads/aarch64/piwatcher$' "$calls"
}

@test "configures i2c" {
  install_all
  [ "$(cat "$root/boot/config.txt")" = "# boot
dtparam=i2c_arm=on,i2c_arm_baudrate=50000" ]
  [ "$(cat "$root/etc/modules")" = "# modules
i2c-dev" ]
  [ "$(cat "$root/etc/udev/rules.d/10-local_i2c_group.rules")" = 'KERNEL=="i2c-[0-9]*", GROUP="i2c"' ]
  [ ! -e "$root/etc/udev/rules.d/11-i2c-0_to_i2c-1_symlink.rules" ]
}

@test "uses the boot configuration of current systems" {
  mkdir "$root/boot/firmware"
  : > "$root/boot/firmware/config.txt"
  install_all
  [ "$(cat "$root/boot/firmware/config.txt")" = "dtparam=i2c_arm=on,i2c_arm_baudrate=50000" ]
  [ "$(cat "$root/boot/config.txt")" = "# boot" ]
}

@test "does not merge the setting into a last line without a line break" {
  printf 'arm_64bit=1' > "$root/boot/config.txt"
  install_all
  [ "$(cat "$root/boot/config.txt")" = "arm_64bit=1
dtparam=i2c_arm=on,i2c_arm_baudrate=50000" ]
}

@test "links the i2c bus on model B revision 1" {
  for revision in 0002 0003; do
    printf 'Revision\t: %s\n' "$revision" > "$root/proc/cpuinfo"
    rm -f "$root/etc/udev/rules.d/11-i2c-0_to_i2c-1_symlink.rules"
    install_all
    [ "$status" -eq 0 ]
    [ "$(cat "$root/etc/udev/rules.d/11-i2c-0_to_i2c-1_symlink.rules")" = 'KERNEL=="i2c-0", SYMLINK+="i2c-1"' ]
  done
}

@test "a second run changes nothing" {
  install_all
  cp "$root/boot/config.txt" "$root/config.before"
  cp "$root/etc/modules" "$root/modules.before"
  : > "$calls"
  stub id 'echo 0'
  install_all
  [ "$status" -eq 0 ]
  cmp "$root/config.before" "$root/boot/config.txt"
  cmp "$root/modules.before" "$root/etc/modules"
  [ "$(grep -cE '^(curl|install|adduser)' "$calls")" -eq 0 ]
}

@test "a failed download leaves no file and does not enable the service" {
  # shellcheck disable=SC2016 # expanded by the stub
  stub curl 'echo partial > "$3"; exit 18'
  install_all
  [ "$status" -ne 0 ]
  [ ! -e "$root/usr/local/bin/piwatcher" ]
  [ "$(grep -c '^systemctl' "$calls")" -eq 0 ]
}
