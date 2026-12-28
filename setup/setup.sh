#!/bin/bash
#
# Prepares a Mac or a Linux computer for Plugged In and shows its pairing code.
# README.md in this folder lists every change it makes.

set -euo pipefail

# The system's own programs come first, because some of them run with sudo.
PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
unset CDPATH

readonly RULES_FILE=/etc/ssh/sshd_config.d/10-pluggedin.conf
case "$(uname -s)" in
    Darwin)
        readonly SYSTEM=macos
        readonly CHANGES_DIR=/var/db/pluggedin-setup
        ;;
    Linux)
        readonly SYSTEM=linux
        readonly CHANGES_DIR=/var/lib/pluggedin-setup
        ;;
    *)
        echo "This script supports macOS and Linux. On Windows, run setup.ps1." >&2
        exit 1
        ;;
esac
readonly CHANGES_FILE="$CHANGES_DIR/changes"

# Tailscale's addresses, and the marks of a phone's key before and after --lock.
readonly TAILSCALE_RANGES='100.64.0.0/10,fd7a:115c:a1e0::/48'
readonly KEY_LIMITS="restrict,port-forwarding,pty,from=\"$TAILSCALE_RANGES\""
readonly PHONE_KEY='ecdsa-sha2-nistp256 [A-Za-z0-9+/=]* pluggedin-'

# macOS reads every rule set below "com.apple/", so its own firewall settings stay untouched.
readonly SCREEN_ANCHOR=com.apple/pluggedin
readonly SCREEN_RULES=/etc/pf.anchors/dev.timblazic.pluggedin
readonly SCREEN_DAEMON=/Library/LaunchDaemons/dev.timblazic.pluggedin.screen-lock.plist

assume_yes=false

usage() {
    cat <<'USAGE'
Usage:
  bash setup.sh [--yes] [--screen vnc:PORT | rdp:PORT | off]
  bash setup.sh --lock [--yes]
  bash setup.sh --undo [--yes]

  --screen  Use screen sharing you set up yourself, or leave it out with "off".
  --lock    After pairing: turn off SSH passwords, accept the phone's key only over Tailscale and,
            on a Mac, close screen sharing to the network. The app keeps working.
  --undo    Reverse the changes this script made.
  --yes     Don't ask questions. Steps that need you are skipped.
USAGE
}

say() { printf '%s\n' "$*"; }
warn() { printf 'Note: %s\n' "$*" >&2; }
die() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

confirm() {
    "$assume_yes" && return
    local answer
    read -r -p "$1 [y/N] " answer </dev/tty
    case "$answer" in
        y | Y | yes) ;;
        *) die "Stopped. Nothing was changed." ;;
    esac
}

# Changes are written down before they are made, so an interrupted run can still be undone.

remember() {
    made_change "$1" && return
    sudo mkdir -p "$CHANGES_DIR"
    printf '%s\n' "$1" | sudo tee -a "$CHANGES_FILE" >/dev/null
}

made_change() { sudo grep -qxF -- "$1" "$CHANGES_FILE" 2>/dev/null; }

forget() {
    local rest
    rest="$(sudo grep -vxF -- "$1" "$CHANGES_FILE" || true)"
    if [ -n "$rest" ]; then
        printf '%s\n' "$rest" | sudo tee "$CHANGES_FILE" >/dev/null
    else
        sudo rm -rf "$CHANGES_DIR"
    fi
}

port_is_open() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }

# Tailscale

find_address() {
    local cli=/Applications/Tailscale.app/Contents/MacOS/Tailscale
    cli="$(command -v tailscale || echo "$cli")"
    [ -x "$cli" ] || die "Install Tailscale and sign in, then run this again: https://tailscale.com/download"

    local status name
    status="$(TAILSCALE_BE_CLI=1 "$cli" status --json --peers=false 2>/dev/null || true)"
    grep -q '"BackendState": *"Running"' <<<"$status" ||
        die "Tailscale isn't connected. Open it, sign in, then run this again."

    name="$(sed -n 's/^.*"DNSName": *"\([^"]*\)".*$/\1/p' <<<"$status" | sed -n '1s/\.$//p')"
    if [ -n "$name" ] && grep -q '"MagicDNSEnabled": *true' <<<"$status"; then
        say "$name"
    else
        TAILSCALE_BE_CLI=1 "$cli" ip -4
    fi
}

# Packages (Linux)

install_package() {
    local package="$1"
    say "Installing $package"
    remember "package $package"
    if command -v apt-get >/dev/null; then
        sudo apt-get update -qq
        sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$package" >/dev/null
    elif command -v dnf >/dev/null; then
        sudo dnf install -y -q "$package" >/dev/null
    elif command -v zypper >/dev/null; then
        sudo zypper --non-interactive --quiet install "$package" >/dev/null
    elif command -v pacman >/dev/null; then
        sudo pacman -S --noconfirm --needed "$package" >/dev/null
    else
        forget "package $package"
        die "Install $package with your package manager, then run this again."
    fi || {
        forget "package $package"
        die "Couldn't install $package. Install it yourself, then run this again."
    }
}

remove_package() {
    local package="$1" yes=""
    say "Removing $package"
    if command -v apt-get >/dev/null; then
        "$assume_yes" && yes=-y
        sudo apt-get remove $yes "$package"
    elif command -v dnf >/dev/null; then
        "$assume_yes" && yes=-y
        sudo dnf remove $yes "$package"
    elif command -v zypper >/dev/null; then
        "$assume_yes" && yes=--non-interactive
        sudo zypper $yes remove "$package"
    elif command -v pacman >/dev/null; then
        "$assume_yes" && yes=--noconfirm
        sudo pacman -R $yes "$package"
    fi
}

# SSH

linux_ssh_unit() {
    if systemctl cat ssh.service >/dev/null 2>&1; then echo ssh; else echo sshd; fi
}

ssh_is_on() {
    if [ "$SYSTEM" = macos ]; then
        launchctl print system/com.openssh.sshd >/dev/null 2>&1
    else
        local unit
        unit="$(linux_ssh_unit)"
        systemctl is-active -q "$unit.service" || systemctl is-active -q "$unit.socket"
    fi
}

turn_on_ssh() {
    if [ "$SYSTEM" = macos ]; then
        sudo systemsetup -f -setremotelogin on >/dev/null 2>&1 || true
        # systemsetup reports success even when macOS refuses, which it does unless the terminal app
        # has Full Disk Access.
        ssh_is_on || wait_for_owner ssh_is_on \
            "Turn on Remote Login in System Settings > General > Sharing." ||
            die "Remote Login is off. Turn it on, then run this again."
    else
        local unit
        unit="$(linux_ssh_unit)"
        systemctl is-enabled -q "$unit.socket" 2>/dev/null || sudo systemctl enable -q "$unit.service"
        sudo systemctl restart "$unit.service"
    fi
}

turn_off_ssh() {
    if [ "$SYSTEM" = macos ]; then
        sudo systemsetup -f -setremotelogin off >/dev/null 2>&1 || true
        ! ssh_is_on || wait_for_owner "! ssh_is_on" \
            "Turn off Remote Login in System Settings > General > Sharing." ||
            die "Remote Login is still on. Turn it off, then run --undo again."
    else
        local unit suffix
        unit="$(linux_ssh_unit)"
        for suffix in socket service; do
            if systemctl cat "$unit.$suffix" >/dev/null 2>&1; then
                sudo systemctl disable -q --now "$unit.$suffix"
            fi
        done
    fi
}

write_ssh_rules() {
    sudo mkdir -p "$(dirname "$RULES_FILE")"
    sudo tee "$RULES_FILE" >/dev/null <<'RULES'
# Written by the Plugged In setup script. Passwords work only from Tailscale and this computer.
Match Address *,!100.64.0.0/10,!fd7a:115c:a1e0::/48,!127.0.0.0/8,!::1
    PasswordAuthentication no
    KbdInteractiveAuthentication no
RULES
    sudo chmod 644 "$RULES_FILE"
}

# Prints the settings SSH uses. Newer versions write the keywords in mixed case, so this lowers them.
ssh_settings() {
    sudo "$(command -v sshd)" -T "$@" | awk '{ $1 = tolower($1) } 1'
}

accepts_password_from() {
    local settings
    settings="$(ssh_settings -C "user=$USER,host=client,addr=$1")"
    grep -qx 'passwordauthentication yes' <<<"$settings"
}

prepare_ssh() {
    reopen_passwords
    if ! ssh_is_on; then
        say "Turning on SSH"
        remember ssh
        write_ssh_rules
        [ "$SYSTEM" = macos ] || command -v sshd >/dev/null || install_package "$(ssh_package)"
        turn_on_ssh
    elif ! made_change ssh; then
        say "SSH was already on, so who can reach it stays as it is."
    fi
    if [ "$SYSTEM" = macos ]; then
        # macOS creates host keys only when the first connection arrives.
        sudo ssh-keygen -A >/dev/null
        mac_allows_login ||
            die "Remote Login doesn't allow $USER. Add this account in System Settings > General > Sharing > Remote Login, then run this again."
    fi
    accepts_password_from 100.100.100.100 ||
        warn "SSH here doesn't accept passwords, so the app can't install its key when you pair."
    if made_change ssh && accepts_password_from 192.0.2.1; then
        warn "SSH here ignores $RULES_FILE, so it also accepts passwords from your local network."
    elif accepts_password_from 192.0.2.1; then
        warn "SSH here accepts passwords from any network that reaches this computer. Run --lock after pairing to stop that."
    fi
}

ssh_package() {
    if command -v pacman >/dev/null; then echo openssh; else echo openssh-server; fi
}

mac_allows_login() {
    ! dseditgroup -o read com.apple.access_ssh >/dev/null 2>&1 ||
        dseditgroup -o checkmember -m "$USER" com.apple.access_ssh >/dev/null 2>&1
}

ssh_port() {
    if [ "$SYSTEM" = macos ]; then
        echo 22
    else
        ssh_settings | awk '$1 == "port" && !port { port = $2 } END { print port }'
    fi
}

# The app supports Ed25519 and ECDSA host keys, not RSA.
host_fingerprints() {
    local key
    ssh_settings | awk '$1 == "hostkey" { print $2 }' | while read -r key; do
        sudo ssh-keygen -lf "$key" 2>/dev/null || true
    done | awk '$NF == "(ED25519)" || $NF == "(ECDSA)" { print $2 }'
}

remove_phone_keys() {
    local keys="$HOME/.ssh/authorized_keys"
    local pattern="^\\(restrict,[^ ]* \\)\\{0,1\\}$PHONE_KEY"
    if grep -q "$pattern" "$keys" 2>/dev/null; then
        say "Removing the keys of paired phones"
        local rest
        rest="$(grep -v "$pattern" "$keys" || true)"
        printf '%s' "${rest:+$rest
}" >"$keys"
    fi
}

# Lock

# Each connection reads the rules on a Mac. On Linux the service has to read them again.
reload_ssh() {
    [ "$SYSTEM" = macos ] || sudo systemctl reload-or-restart "$(linux_ssh_unit).service"
}

# Pairing needs a password once, so running setup again allows them the way they were before --lock.
reopen_passwords() {
    made_change ssh-lock || return 0
    say "Allowing SSH passwords again for pairing. Run --lock when you're done."
    restore_ssh_rules
}

restore_ssh_rules() {
    if made_change ssh; then write_ssh_rules; else sudo rm -f "$RULES_FILE"; fi
    reload_ssh
    forget ssh-lock
}

lock_ssh() {
    say "Turning off SSH passwords"
    remember ssh-lock
    sudo mkdir -p "$(dirname "$RULES_FILE")"
    sudo tee "$RULES_FILE" >/dev/null <<'RULES'
# Written by the Plugged In setup script with --lock. Only keys can log in.
PasswordAuthentication no
KbdInteractiveAuthentication no
RULES
    sudo chmod 644 "$RULES_FILE"
    local settings address
    for address in 100.100.100.100 192.0.2.1 127.0.0.1; do
        settings="$(ssh_settings -C "user=$USER,host=client,addr=$address")"
        if grep -qxE '(passwordauthentication|kbdinteractiveauthentication) yes' <<<"$settings"; then
            restore_ssh_rules
            die "SSH here ignores $RULES_FILE, so passwords still work. Turn them off in /etc/ssh/sshd_config yourself."
        fi
    done
    reload_ssh
}

# Pairing again adds the key without limits, so this also drops that second copy.
limit_phone_keys() {
    local keys="$HOME/.ssh/authorized_keys" limited
    say "Accepting the keys of paired phones only over Tailscale"
    limited="$(LIMITS="$KEY_LIMITS" awk '
        {
            key = $0
            sub(/^restrict,[^ ]* /, "", key)
            if (key !~ /^ecdsa-sha2-nistp256 [A-Za-z0-9+\/=]* pluggedin-/) { print; next }
            split(key, part, " ")
            if (!seen[part[2]]++) print ENVIRON["LIMITS"] " " key
        }' "$keys")"
    printf '%s\n' "$limited" >"$keys"
}

# The app reaches the screen through SSH, from the Mac itself, so nothing else has to.
lock_mac_screen() {
    say "Closing screen sharing to the network"
    remember screen-lock
    sudo mkdir -p "$(dirname "$SCREEN_RULES")"
    sudo tee "$SCREEN_RULES" >/dev/null <<'RULES'
# Written by the Plugged In setup script with --lock.
block return in quick on ! lo0 proto { tcp udp } from any to any port 5900:5902
RULES
    sudo tee "$SCREEN_DAEMON" >/dev/null <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$(basename "$SCREEN_DAEMON" .plist)</string>
    <key>ProgramArguments</key>
    <array>
        <string>/sbin/pfctl</string>
        <string>-E</string>
        <string>-a</string>
        <string>$SCREEN_ANCHOR</string>
        <string>-f</string>
        <string>$SCREEN_RULES</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
PLIST
    sudo chown root:wheel "$SCREEN_RULES" "$SCREEN_DAEMON"
    sudo chmod 644 "$SCREEN_RULES" "$SCREEN_DAEMON"
    sudo launchctl bootout "system/$(basename "$SCREEN_DAEMON" .plist)" 2>/dev/null || true
    sudo launchctl bootstrap system "$SCREEN_DAEMON"

    local attempt
    for attempt in 1 2 3 4 5; do
        ! screen_is_locked || return 0
        sleep "$attempt"
    done
    die "The firewall didn't accept the rule, so screen sharing is still open to the network."
}

screen_is_locked() {
    local rules status
    rules="$(sudo pfctl -a "$SCREEN_ANCHOR" -s rules 2>/dev/null || true)"
    status="$(sudo pfctl -s info 2>/dev/null || true)"
    grep -q '^block' <<<"$rules" && grep -q '^Status: Enabled' <<<"$status"
}

unlock_mac_screen() {
    sudo launchctl bootout "system/$(basename "$SCREEN_DAEMON" .plist)" 2>/dev/null || true
    sudo pfctl -a "$SCREEN_ANCHOR" -F rules 2>/dev/null || true
    sudo rm -f "$SCREEN_DAEMON" "$SCREEN_RULES"
    forget screen-lock
}

# Screen sharing

# Asks the owner to change a setting until the check passes. Fails if they skip it.
wait_for_owner() {
    local check="$1" answer
    "$assume_yes" && return 1
    say "$2"
    if [ "$SYSTEM" = macos ]; then
        open "x-apple.systempreferences:com.apple.Sharing-Settings.extension" || true
    fi
    until eval "$check"; do
        read -r -p "Press Return when that's done, or type s to skip: " answer </dev/tty
        [ "$answer" != s ] || return 1
    done
}

gnome_rdp_port() {
    grdctl status 2>/dev/null | awk '
        /^[^ \t]/ { in_rdp = /^RDP/ }
        in_rdp && $1 == "Status:" { enabled = $2 == "enabled" }
        in_rdp && $1 == "Port:" { port = $2 }
        END { if (enabled) print port ? port : 3389; else exit 1 }'
}

# It answers on the same port as Screen Sharing and replaces it.
remote_management_is_on() {
    grep -qs enabled "/Library/Application Support/Apple/Remote Desktop/RemoteManagement.launchd"
}

find_screen() {
    if [ "$SYSTEM" = macos ]; then
        if ! port_is_open 5900; then
            wait_for_owner "port_is_open 5900" \
                "Turn on Screen Sharing in System Settings > General > Sharing. macOS lets only you do this." >&2 ||
                return 0
            remember screen
        fi
        if remote_management_is_on; then
            warn "Remote Management is on. It refuses accounts without their own permissions there, even with the right password. If the app can't log in to the screen, turn it off and turn on Screen Sharing in System Settings > General > Sharing."
        fi
        echo vnc:5900
    elif command -v grdctl >/dev/null; then
        if ! gnome_rdp_port >/dev/null; then
            wait_for_owner "gnome_rdp_port >/dev/null" \
                "Turn on Desktop Sharing and Remote Control in Settings > System > Remote Desktop." >&2 ||
                return 0
            remember screen
        fi
        echo "rdp:$(gnome_rdp_port)"
    fi
}

# Pairing code

computer_name() {
    local name=""
    if [ "$SYSTEM" = macos ]; then
        name="$(scutil --get ComputerName 2>/dev/null || true)"
    else
        name="$(hostnamectl --pretty 2>/dev/null || true)"
    fi
    say "${name:-$(uname -n)}"
}

# Prints the MAC address only when the computer is set to wake over the network.
wake_address() {
    local interface
    if [ "$SYSTEM" = macos ]; then
        interface="$(route -n get default 2>/dev/null | awk '$1 == "interface:" { print $2 }')"
        case "$interface" in en*) ;; *) return 0 ;; esac
        pmset -g | awk '$1 == "womp" && $2 == 1 { found = 1 } END { exit !found }' || return 0
        ifconfig "$interface" | awk '$1 == "ether" { print $2 }'
    else
        interface="$(ip route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev" && !name) name = $(i + 1) } END { print name }')"
        [ "$(cat "/sys/class/net/$interface/device/power/wakeup" 2>/dev/null)" = enabled ] || return 0
        cat "/sys/class/net/$interface/address"
    fi
}

percent_encode() {
    local byte
    for byte in $(printf '%s' "$1" | od -An -v -tx1); do
        case "$byte" in
            2d | 2e | 5f | 7e | 3[0-9] | 4[1-9a-f] | 5[0-9a] | 6[1-9a-f] | 7[0-9a])
                printf '%b' "\\x$byte"
                ;;
            *) printf '%%%s' "$byte" ;;
        esac
    done
}

# The format is described in docs/pairing-code.md.
pairing_code() {
    local address="$1" screen="$2" port fingerprints fingerprint wake
    port="$(ssh_port)"
    fingerprints="$(host_fingerprints)"
    [ -n "$fingerprints" ] || die "SSH has no Ed25519 or ECDSA host key, which the app needs."
    wake="$(wake_address)"

    printf 'pluggedin://pair?v=1&name=%s&addr=%s&user=%s&os=%s' \
        "$(percent_encode "$(computer_name)")" "$(percent_encode "$address")" "$(percent_encode "$USER")" "$SYSTEM"
    [ "$port" = 22 ] || printf '&port=%s' "$port"
    [ -z "$screen" ] || printf '&screen=%s' "$screen"
    [ -z "$wake" ] || printf '&mac=%s' "$(percent_encode "$wake")"
    for fingerprint in $fingerprints; do
        printf '&fp=%s' "$(percent_encode "$fingerprint")"
    done
}

# Prints the QR code with block characters for the dark squares.
qr_blocks() {
    if [ "$SYSTEM" = linux ]; then
        printf '%s' "$1" | qrencode -t UTF8i -l L -m 2
        return
    fi
    osascript -l JavaScript - "$1" <<'JXA'
ObjC.import("AppKit");
ObjC.import("CoreImage");

function run([text]) {
    const filter = $.CIFilter.filterWithName("CIQRCodeGenerator");
    filter.setValueForKey($(text).dataUsingEncoding($.NSUTF8StringEncoding), "inputMessage");
    filter.setValueForKey("L", "inputCorrectionLevel");
    const image = $.NSBitmapImageRep.alloc.initWithCIImage(filter.outputImage);
    const size = image.pixelsWide;
    const isDark = (x, y) =>
        x >= 0 && y >= 0 && x < size && y < size && image.colorAtXY(x, y).redComponent < 0.5;

    const lines = [];
    for (let y = -1; y <= size; y += 2) {
        let line = "";
        for (let x = -1; x <= size; x++) {
            line += " ▀▄█"[(isDark(x, y) ? 1 : 0) + (isDark(x, y + 1) ? 2 : 0)];
        }
        lines.push(line);
    }
    return lines.join("\n");
}
JXA
}

# Sets the colors explicitly, because cameras need dark squares on white even in a dark terminal.
show_qr() {
    local line
    qr_blocks "$1" | while IFS= read -r line; do
        printf '\033[38;5;16;48;5;231m%s\033[0m\n' "$line"
    done
}

# Line spacing in a terminal can split the code into stripes that cameras can't read, so a Mac also shows it as
# a picture. The picture holds no secret and stays in a folder that macOS empties by itself.
open_qr_picture() {
    [ "$SYSTEM" = macos ] && ! "$assume_yes" || return 0
    local folder
    folder="$(mktemp -d)" || return 0
    if osascript -l JavaScript - "$1" "$folder/pairing-code.png" >/dev/null 2>&1 <<'JXA'
ObjC.import("AppKit");
ObjC.import("CoreImage");

function run([text, path]) {
    const filter = $.CIFilter.filterWithName("CIQRCodeGenerator");
    filter.setValueForKey($(text).dataUsingEncoding($.NSUTF8StringEncoding), "inputMessage");
    filter.setValueForKey("L", "inputCorrectionLevel");
    const large = filter.outputImage.imageByApplyingTransform($.CGAffineTransformMakeScale(12, 12));
    const image = $.NSBitmapImageRep.alloc.initWithCIImage(large);
    const png = image.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $({}));
    if (!png.writeToFileAtomically($(path), true)) throw new Error("not saved");
}
JXA
    then
        open "$folder/pairing-code.png" && say "The code also opened as a picture. Scan that one if this one doesn't work."
    fi
    return 0
}

# Commands

set_up() {
    local screen="$1" address code
    address="$(find_address)"

    say "This turns on SSH if it's off, helps you turn on screen sharing, and shows a pairing code."
    say "It asks for your password to change system settings."
    confirm "Continue?"
    sudo -v

    if [ "$SYSTEM" = linux ]; then
        command -v systemctl >/dev/null || die "This script needs a Linux system that uses systemd."
        command -v qrencode >/dev/null || install_package qrencode
    fi
    prepare_ssh
    case "$screen" in
        auto) screen="$(find_screen)" ;;
        off) screen="" ;;
        *) port_is_open "${screen#*:}" || warn "Nothing is listening on port ${screen#*:} yet." ;;
    esac
    [ -n "$screen" ] || warn "Screen sharing is off. Everything else in the app still works."

    code="$(pairing_code "$address" "$screen")"
    say ""
    show_qr "$code"
    say ""
    say "Scan this with the Plugged In app. If you can't see all of it, make this window taller."
    open_qr_picture "$code"
    say "Address:      $address"
    say "Account:      $USER"
    host_fingerprints | sed 's/^/Fingerprint:  /'
    say "After pairing, run this script with --lock to turn off SSH passwords."
}

lock() {
    grep -qE "(^| )$PHONE_KEY" "$HOME/.ssh/authorized_keys" 2>/dev/null ||
        die "No phone is paired with this account yet. Pair first, because this turns off passwords."

    say "This turns off SSH passwords for every account on this computer, so only keys can log in."
    say "Paired phones can then connect only over Tailscale."
    [ "$SYSTEM" != macos ] ||
        say "Other computers can no longer open this Mac's screen directly. The app still can."
    confirm "Continue?"
    sudo -v

    ssh_is_on || die "SSH is off. Run setup first."
    lock_ssh
    limit_phone_keys
    [ "$SYSTEM" != macos ] || lock_mac_screen
    say "Locked. Run setup again to pair another phone, or --undo to reverse everything."
}

undo() {
    confirm "Reverse the changes setup made and remove paired phones?"
    sudo -v
    remove_phone_keys

    if ! sudo test -f "$CHANGES_FILE"; then
        say "Setup changed nothing else on this computer."
        return
    fi
    if made_change screen; then
        say "Turn off screen sharing yourself, in the same settings where you turned it on."
        forget screen
    fi
    if made_change screen-lock; then
        say "Opening screen sharing to the network again"
        unlock_mac_screen
    fi
    if made_change ssh-lock; then
        say "Allowing SSH passwords as before"
        restore_ssh_rules
    fi
    if made_change ssh; then
        say "Turning off SSH"
        turn_off_ssh
        sudo rm -f "$RULES_FILE"
        forget ssh
    fi
    local package
    for package in "$(ssh_package)" qrencode; do
        if made_change "package $package"; then
            remove_package "$package"
            forget "package $package"
        fi
    done
    say "Done."
}

main() {
    local action=set_up screen=auto
    while [ $# -gt 0 ]; do
        case "$1" in
            --undo) action=undo ;;
            --lock) action=lock ;;
            --yes) assume_yes=true ;;
            --screen)
                screen="${2:-}"
                [[ "$screen" =~ ^(off|(vnc|rdp):[1-9][0-9]{0,4})$ ]] ||
                    die "--screen needs vnc:PORT, rdp:PORT or off."
                shift
                ;;
            -h | --help)
                usage
                return
                ;;
            *)
                usage >&2
                exit 2
                ;;
        esac
        shift
    done
    [ "$(id -u)" != 0 ] ||
        die "Run this without sudo, from the account you want to connect to."
    USER="$(id -un)"

    case "$action" in
        undo) undo ;;
        lock) lock ;;
        *) set_up "$screen" ;;
    esac
}

main "$@"
