#!/usr/bin/env bats

setup() {
  # shellcheck source-path=SCRIPTDIR source=helpers.bash
  source "$BATS_TEST_DIRNAME/helpers.bash"
  setup_root
  stub piwatcher 'echo "OK"'
  # shellcheck disable=SC2016 # expanded by the stub
  # the third sleep ends the endless loop of the script
  stub sleep '[ "$(grep -c "^sleep" "$calls")" -lt 3 ] || kill "$PPID"'
}

@test "sets the timeouts once, then reads the status every 15 seconds" {
  run bash "$repo/piwatchdog.sh"
  [ "$status" -eq 143 ]
  [ "$(cat "$calls")" = "piwatcher wake 10
piwatcher watch 30
piwatcher status
sleep 15
piwatcher status
sleep 15
piwatcher status
sleep 15" ]
  [ "${lines[0]}" = "PiWatcher set to reboot: OK" ]
  [ "${lines[1]}" = "PiWatcher watchdog enabled: OK" ]
  [[ "$output" != *"PiWatcher error"* ]]
}

@test "accepts the details after the status" {
  stub piwatcher 'printf "OK\t0x40\ttimer_rebooted \n"'
  run bash "$repo/piwatchdog.sh"
  [[ "$output" != *"PiWatcher error"* ]]
}

@test "reports an error and keeps running" {
  stub piwatcher 'echo ERR; exit 1'
  run bash "$repo/piwatchdog.sh"
  [ "${lines[0]}" = "PiWatcher set to reboot: ERR" ]
  [ "${lines[1]}" = "PiWatcher watchdog enabled: ERR" ]
  [ "$(grep -c '^PiWatcher error: ERR$' <<< "$output")" -eq 3 ]
}
