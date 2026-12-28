#!/bin/bash
#
# Runs setup, a second setup and undo on this Mac. Meant for a disposable machine.
# Usage: bash macos.sh OUTPUT_FILE

set -euo pipefail

output="$1"
folder="$(cd "$(dirname "$0")/.." && pwd)"
setup="$folder/setup.sh"
export PATH="$folder/tests:$PATH"

fail() {
    echo "FAILED: $*" >&2
    exit 1
}
ssh_is_on() { launchctl print system/com.openssh.sshd >/dev/null 2>&1; }
qr_code() { grep '[▀▄█]' "$1" | tr -d '\r'; }

# Does what the owner does in System Settings, because a terminal without Full Disk Access can't.
owner_turns_off_ssh() {
    sudo launchctl bootout system/com.openssh.sshd
    sudo launchctl disable system/com.openssh.sshd
}

! ssh_is_on || owner_turns_off_ssh
! ssh_is_on || fail "the test needs Remote Login to start off"

SETUP="$setup" /usr/bin/expect >"$output" <<'EXPECT' || fail "setup stopped: $(cat "$output")"
set timeout 60
proc stuck {} { puts "\nThe test got no answer it knows."; exit 1 }
spawn /bin/bash $env(SETUP)
expect "Continue?" {} default stuck
send "y\r"
expect {
    "Turn on Remote Login" {
        expect "Press Return" {} default stuck
        exec sudo launchctl enable system/com.openssh.sshd
        exec sudo launchctl bootstrap system /System/Library/LaunchDaemons/ssh.plist
        send "\r"
        exp_continue
    }
    "Turn on Screen Sharing" {
        expect "Press Return" {} default stuck
        send "s\r"
        exp_continue
    }
    timeout stuck
    eof {}
}
exit [lindex [wait] 3]
EXPECT

ssh_is_on || fail "Remote Login is off"
! grep "SSH here" "$output" || fail "setup found a problem with SSH"
key="$(ssh-keyscan -t ed25519 127.0.0.1 2>/dev/null | ssh-keygen -lf - | awk '{ print $2 }')"
grep -qF "$key" "$output" || fail "the code has a different host key"

/bin/bash "$setup" --yes >"$output.second"
[ "$(qr_code "$output")" = "$(qr_code "$output.second")" ] || fail "a second run shows another code"

keys="$HOME/.ssh/authorized_keys"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
echo "ecdsa-sha2-nistp256 AAAA pluggedin-phone" >>"$keys"
/bin/bash "$setup" --lock --yes || fail "lock stopped"
settings="$(sudo sshd -T -C "user=$USER,host=client,addr=100.100.100.100")"
! grep -qi '^passwordauthentication yes' <<<"$settings" ||
    fail "SSH still accepts passwords after lock"
grep -q '^restrict,.*from="100.64.0.0/10,.* pluggedin-phone$' "$keys" || fail "lock didn't limit the key"
screen_rules() { sudo pfctl -a com.apple/pluggedin -s rules 2>/dev/null || true; }
grep -q '^block' <<<"$(screen_rules)" || fail "the screen is still open"

if /bin/bash "$setup" --undo --yes; then
    ! ssh_is_on || fail "undo said it was done with Remote Login still on"
else
    owner_turns_off_ssh
    /bin/bash "$setup" --undo --yes
fi
[ ! -e /etc/ssh/sshd_config.d/10-pluggedin.conf ] || fail "undo left the SSH rules"
! grep -q pluggedin- "$keys" || fail "undo left the phone's key"
[ -z "$(screen_rules)" ] || fail "undo left the firewall rule"
[ ! -e /Library/LaunchDaemons/dev.timblazic.pluggedin.screen-lock.plist ] || fail "undo left the firewall job"
[ ! -e /var/db/pluggedin-setup ] || fail "undo left its notes"
echo "Passed on macOS $(sw_vers -productVersion)"
