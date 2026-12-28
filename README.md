# piwatchdog

A systemd service that keeps a Raspberry Pi running with the hardware watchdog [PiWatcher](https://www.omzlo.com/articles/the-piwatcher) by Omzlo. If the Pi hangs, the PiWatcher switches its power off and on again.

## How it works

The service configures the PiWatcher once when it starts and then reports that the Pi is alive:

| Command              | When             | Effect                                                              |
| -------------------- | ---------------- | ------------------------------------------------------------------- |
| `piwatcher wake 10`  | start            | the Pi is switched on again 10 seconds after a power-off            |
| `piwatcher watch 30` | start            | the power is switched off after 30 seconds without a status request |
| `piwatcher status`   | every 15 seconds | proves that the Pi is alive                                         |
| `piwatcher watch 0`  | stop             | switches the watchdog off                                           |

Because the watchdog is switched off when the service stops, stopping the service does not reset the Pi.

## Requirements

- A PiWatcher on the GPIO header.
- Raspberry Pi OS or another Debian with systemd, `curl` and `adduser`.

## Installation

```bash
curl -fsSL https://raw.githubusercontent.com/kwitsch/piwatchdog/main/getwatchdog.sh | sudo bash
sudo reboot
```

The installer

- creates the group `i2c` and the system user `piwatcher`,
- turns on the I2C bus with 50 kHz in `/boot/firmware/config.txt`, or in `/boot/config.txt` on older systems, and loads `i2c-dev` through `/etc/modules`,
- gives the group `i2c` access to the bus with rules in `/etc/udev/rules.d/`,
- downloads `piwatcher` from omzlo.com (the 32-bit or the 64-bit program, as the system needs) and `piwatchdog.sh` to `/usr/local/bin/`, and `piwatchdog.service` to `/etc/systemd/system/`,
- enables the service. It starts with the next boot.

It can run again at any time. Files that exist are kept, so delete a file first to update it.

## Status and log

```bash
systemctl status piwatchdog
journalctl -u piwatchdog
```

After the start the log shows `PiWatcher set to reboot: OK` and `PiWatcher watchdog enabled: OK`. Anything else than `OK` means that the PiWatcher did not accept the setting and does not guard the Pi. A failed status request is logged as `PiWatcher error`.

## Removal

```bash
sudo systemctl disable --now piwatchdog
sudo rm /etc/systemd/system/piwatchdog.service /usr/local/bin/piwatchdog.sh /usr/local/bin/piwatcher
```

## Development

```bash
npx --yes bats@1.13.0 test
```

`AGENTS.md` lists all commands and the rules for changes.
