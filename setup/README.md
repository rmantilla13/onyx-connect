# Set up a computer

Run one of these scripts on each computer you want to reach from the app. It turns on what's missing and shows a QR code to scan with the app. Install [Tailscale](https://tailscale.com/download) and sign in first.

The scripts install no Plugged In software, and nothing they do sends data to us or anyone else.

## Mac and Linux

Run it from the account you want to connect to, without `sudo`:

```bash
bash setup/setup.sh
```

macOS lets only you turn on Screen Sharing, so the script opens the right settings and waits. It does the same for Remote Login if macOS refuses the change. On Linux with GNOME, you turn on Remote Desktop in Settings.

For another Linux desktop, set up its VNC or RDP server first and pass its port, such as `--screen vnc:5900`.

## Windows

Open PowerShell as administrator:

```powershell
powershell -ExecutionPolicy Bypass -File setup\setup.ps1
```

- Windows Home has no Remote Desktop, so the script installs [TightVNC](https://www.tightvnc.com) with `winget` and shows a password for it. The app asks for that password when you first open the screen.
- When you pair, type the account's password, not its PIN.
- An account that isn't an administrator also needs to be in the "Remote Desktop Users" group to see the screen.

## What changes

| | Mac | Windows | Linux |
| --- | --- | --- | --- |
| SSH | Turns on Remote Login | Installs OpenSSH Server and starts it with Windows | Installs an SSH server and starts it with the computer |
| Who can reach SSH | Passwords work only over Tailscale | Only devices in your Tailscale network | Passwords work only over Tailscale |
| Screen | You turn on Screen Sharing | Turns on Remote Desktop, or installs TightVNC on Home | You turn on Remote Desktop |
| Also installed | | | `qrencode`, which draws the QR code |

- If SSH was already on, the scripts leave its settings alone, including who can reach it.
- TightVNC accepts connections only from the computer itself, so it can be reached only through SSH. The scripts don't open Windows Firewall for Remote Desktop for the same reason.
- TightVNC keeps its password where other accounts on that computer can read it. Only use it on a computer whose accounts you trust.
- On a Mac, the QR code also opens as a picture, because line spacing in a terminal can make it unreadable. The picture is in a temporary folder.
- The QR code holds no password. [Its format](../docs/pairing-code.md) is documented.

You can run a script again at any time to see the code again.

## Lock

After your phone is paired, turn off what only pairing needed. On a Mac or Linux:

```bash
bash setup/setup.sh --lock
```

- SSH accepts only keys, for every account and from every network. This also covers a computer where SSH was already on.
- The phone's key works only from Tailscale's addresses.
- On a Mac, the firewall closes screen sharing (ports 5900 to 5902) to every network, because macOS otherwise offers it to all of them. The app reaches the screen through SSH, so it keeps working. Another Mac's Screen Sharing app can no longer connect.

It refuses to run before a phone is paired. To pair another phone, run setup again, which allows passwords, and then lock again. `--undo` reverses the lock too. On a Mac, the packet filter then stays on without our rule until the next restart.

On Linux, close the port of your screen sharing to the network yourself. Windows has no lock yet, but setup lets only Tailscale reach SSH there if it turned SSH on itself.

## Undo

```bash
bash setup/setup.sh --undo
```

```powershell
powershell -ExecutionPolicy Bypass -File setup\setup.ps1 -Undo
```

This reverses only what the script changed, and removes the keys of paired phones from the account. You turn off screen sharing yourself where you turned it on yourself. Changes are noted in `/var/db/pluggedin-setup` on a Mac, `/var/lib/pluggedin-setup` on Linux, and the registry key `HKLM\SOFTWARE\PluggedInSetup` on Windows.

If you lose a phone, also remove it from Tailscale.

## Test the scripts

The tests change system settings, so run them only on a disposable machine. `tests/linux.sh` is the exception: it uses a container and needs only Docker.

```bash
bash setup/tests/linux.sh ubuntu:24.04 output.txt
```
