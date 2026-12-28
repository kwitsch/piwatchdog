#!/bin/bash
# Installs the PiWatcher tool and the piwatchdog service. Existing files are kept.
set -euo pipefail

source_url=https://raw.githubusercontent.com/kwitsch/piwatchdog/main

# append_line <line> <file>: adds the line unless the file already has it
append_line() {
    if grep -qxF -- "$1" "$2" 2>/dev/null; then
        return
    fi
    # a last line without a line break would be merged with the new one
    if [ -s "$2" ] && [ -n "$(tail -c 1 "$2")" ]; then
        echo >> "$2"
    fi
    echo "$1" >> "$2"
}

# download <url> <destination> <owner> <group> <mode>
# The destination only appears after a complete download, a later run would keep a partial file.
download() {
    if [ -f "$2" ]; then
        return
    fi
    echo "Download: ${2##*/}"
    curl -fsSL -o "$tmp/download" "$1"
    install -o "$3" -g "$4" -m "$5" "$tmp/download" "$2"
}

# A function, so that an interrupted 'curl | bash' runs nothing.
main() {
    # test for root privilege
    if [ "$(id -u)" -ne 0 ]; then
        echo 'The installation process requires root privileges' >&2
        exit 1
    fi

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    # add group i2c and user piwatcher
    echo 'Create group: i2c'
    groupadd -f i2c
    echo 'Create user: piwatcher'
    id -u piwatcher &>/dev/null || adduser --system --no-create-home --disabled-login --ingroup i2c --shell /sbin/nologin piwatcher

    # configure i2c devices
    echo 'Setup i2c interface'
    # since Raspberry Pi OS 12 the firmware reads /boot/firmware/config.txt
    local boot_config=/boot/config.txt
    if [ -f /boot/firmware/config.txt ]; then
        boot_config=/boot/firmware/config.txt
    fi
    append_line 'dtparam=i2c_arm=on,i2c_arm_baudrate=50000' "$boot_config"
    append_line 'i2c-dev' /etc/modules
    echo 'KERNEL=="i2c-[0-9]*", GROUP="i2c"' > /etc/udev/rules.d/10-local_i2c_group.rules

    # link i2c-0 to i2c-1 on models 0002 and 0003
    local revision
    revision=$(awk '/^Revision/ {print $3}' /proc/cpuinfo)
    if [ "$revision" = '0002' ] || [ "$revision" = '0003' ]; then
        echo 'Applying patch for model B v1'
        echo 'KERNEL=="i2c-0", SYMLINK+="i2c-1"' > /etc/udev/rules.d/11-i2c-0_to_i2c-1_symlink.rules
    fi

    # the architecture of the system, not of the kernel: a 64-bit kernel can run a 32-bit system
    local piwatcher_url=https://omzlo.com/downloads/piwatcher
    if [ "$(dpkg --print-architecture)" = 'arm64' ]; then
        piwatcher_url=https://omzlo.com/downloads/aarch64/piwatcher
    fi
    download "$piwatcher_url" /usr/local/bin/piwatcher piwatcher i2c 110
    download "$source_url/piwatchdog.sh" /usr/local/bin/piwatchdog.sh piwatcher root 500
    download "$source_url/piwatchdog.service" /etc/systemd/system/piwatchdog.service root root 444

    # enable piwatchdog service
    echo 'Enabling service: piwatchdog'
    systemctl enable piwatchdog

    echo '----------------------------------------------'
    echo '| Reboot system to complete the installation |'
    echo '----------------------------------------------'
}

main
