<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="PluggedIn/Assets.xcassets/Logo.imageset/logo-dark.svg">
  <img src="PluggedIn/Assets.xcassets/Logo.imageset/logo-light.svg" width="96" alt="The Plugged In logo">
</picture>

# Plugged In

**All your computers, on your iPhone.**<br>
See and control the screen, use the terminal, move files and manage Macs, Windows PCs and Linux machines.

[Features](#features) · [Connect a computer](#connect-a-computer) · [Troubleshooting](#troubleshooting) · [Security](#security)

<table>
  <tr>
    <td align="center"><img src="docs/images/home.png" width="250" alt="Home with five computers, four of them on"><br><sub>All computers</sub></td>
    <td align="center"><img src="docs/images/computer.png" width="250" alt="A Mac mini with its health and buttons for screen, terminal, files and power"><br><sub>One computer</sub></td>
    <td align="center"><img src="docs/images/screen.png" width="250" alt="The screen of a MacBook Pro with controls below it"><br><sub>Live screen</sub></td>
  </tr>
</table>

</div>

Everything travels through one SSH connection inside your own [Tailscale](https://tailscale.com) network. There is no Plugged In server or account, and no app of ours to install on your computers.

> [!NOTE]
> **Early development.** Expect rough edges.

## Features

### Home

- **Every computer in one list**, with its picture and status: on, busy, asleep or out of reach. Laptops also show their battery.
- **Continue where you left off:** one button opens the screen of the computer you used last.
- **Wake** a sleeping computer through another one that is on in the same network.
- **Light and dark mode**, following your iPhone.

<table align="center">
  <tr>
    <td align="center"><img src="docs/images/opening.gif" width="250" alt="The logo turns and opens into Home"><br><sub>Opening the app</sub></td>
    <td align="center"><img src="docs/images/home-dark.png" width="250" alt="Home in dark mode"><br><sub>Dark mode</sub></td>
  </tr>
</table>

### Live screen

- **See and control the desktop.** Tap the picture to click, or use the empty space below it as a trackpad.
- **Gestures you know:** scroll with two fingers, pinch to zoom, and swipe with three fingers to change desktops or open Mission Control.
- **One tap** for Spotlight, Mission Control, the next desktop and switching apps. Windows and Linux get their own versions, such as the Start menu and Task View.
- **A full keyboard** with esc, ctrl, opt, cmd, tab, arrows and function keys, and shortcuts such as Ctrl+Alt+Delete.
- **Shared clipboard:** copy text from the computer or send it there.
- **Turn it sideways** for a larger picture.

<table align="center">
  <tr>
    <td align="center"><img src="docs/images/screen-dark.png" width="190" alt="The live screen in dark mode"><br><sub>Upright, with the trackpad below</sub></td>
    <td align="center"><img src="docs/images/screen-sideways.png" width="560" alt="The live screen turned sideways with a toolbar on the right"><br><sub>Sideways</sub></td>
  </tr>
</table>

<details>
<summary>All gestures</summary>

| Where | Gesture | What it does |
| --- | --- | --- |
| On the picture | Tap | Click |
| | Move one finger | Drag |
| Below the picture | Move one finger | Move the pointer |
| | Tap | Click |
| | Hold, then move | Drag |
| Everywhere | Tap with two fingers | Right click |
| | Move two fingers | Scroll |
| | Pinch | Zoom and move the picture |
| | Swipe left or right with three fingers | Next or previous desktop |
| | Swipe up with three fingers | Mission Control, Task View or Activities |
| | Swipe down with three fingers | The app's windows on a Mac, the desktop on Windows and Linux |

</details>

### Terminal

- **Commands as a conversation:** each command is a bubble, with its output below.
- **A full terminal** is one tap away, with a row for esc, tab, ctrl, alt, arrows and symbols.
- **Asks first** before it pastes several lines, opens a link or lets a program copy to your clipboard.

<table align="center">
  <tr>
    <td align="center"><img src="docs/images/terminal.png" width="250" alt="Commands as bubbles with their output below"><br><sub>Commands and their output</sub></td>
  </tr>
</table>

### Files

- **Browse, search, rename and delete** files and folders, with small pictures of photos, videos and documents.
- **Preview** images, PDFs, Office documents, video, audio, text and code. Pinch to zoom.
- **Upload** photos, videos and several files at once. If a name already exists, you choose to keep both, replace or skip.
- **Download** to your iPhone, then share or save.

<table align="center">
  <tr>
    <td align="center"><img src="docs/images/files.png" width="250" alt="A folder with small pictures of its files"><br><sub>Files</sub></td>
    <td align="center"><img src="docs/images/preview.png" width="250" alt="A photo opened in the app"><br><sub>Preview</sub></td>
    <td align="center"><img src="docs/images/upload.png" width="250" alt="Three files being uploaded, with progress"><br><sub>Upload</sub></td>
  </tr>
</table>

### Manage

- **Health:** processor, memory, storage, battery and how long the computer has been on.
- **Processes:** search, sort and quit what is slowing it down.
- **Power:** lock, sleep, restart or shut down. Each asks first.
- **Saved commands:** keep the scripts you run often and start them with one tap.

<table align="center">
  <tr>
    <td align="center"><img src="docs/images/power.png" width="250" alt="Lock, sleep, restart and shut down"><br><sub>Power</sub></td>
    <td align="center"><img src="docs/images/pictures.png" width="250" alt="The list of pictures for a computer"><br><sub>Choosing a picture</sub></td>
  </tr>
</table>

### A picture for every computer

The app recognizes most computers by itself, and you can choose another picture at any time.

<img src="docs/images/computers.webp" alt="MacBook, Mac mini, Mac Studio, iMac, Mac Pro, laptop, desktop PC, mini PC, Raspberry Pi, network storage and server">

## What works where

| | Mac | Windows Pro | Windows Home | Linux |
| --- | :---: | :---: | :---: | :---: |
| Terminal, files, health, processes, power | ✓ | ✓ | ✓ | ✓ |
| Live screen | ✓ Screen Sharing | ✓ Remote Desktop | ✓ TightVNC | ✓ GNOME, others by hand |

The app needs an iPhone with iOS 26. The setup script for Linux needs a system with systemd.

## Connect a computer

You do steps 1 and 2 once, and steps 3 and 4 for each computer.

### 1. Put the app on your iPhone

The app isn't in the App Store yet, so you build it on a Mac with Xcode 26.5 or later. For iPhone Duo, build with the [iOS 27.1 SDK or later](https://developer.apple.com/iphone-duo/prepare/) so the controls can move to the side and the layout can adapt to the fold.

```bash
git clone https://github.com/TimBlazic/PluggedIn.git
cd PluggedIn
cp Config/Local.example.xcconfig Config/Local.xcconfig
```

1. Fill in your team and a bundle identifier of your own in `Config/Local.xcconfig`.
2. **For the screen of Windows Pro or Linux with GNOME,** run `Packages/RDPEngine/Scripts/build-freerdp.sh` once. Without it, the app is built without Remote Desktop. A Mac or Windows Home doesn't need it.
3. Open `PluggedIn.xcodeproj`, choose your iPhone and run the `PluggedIn` scheme. If iOS asks for it, turn on Developer Mode in Settings > Privacy & Security.

The iPhone needs a passcode, because it protects your computers.

### 2. Turn on Tailscale on your iPhone

Install [Tailscale](https://tailscale.com/download) from the App Store, sign in and connect. It gives your devices a private network, so they find each other from anywhere without opening your router to the internet.

### 3. Prepare the computer

Install [Tailscale](https://tailscale.com/download) on the computer too, and sign in with **the same account** as on the iPhone. Then get this repository there, with `git clone` as above or with **Code > Download ZIP**, and open a terminal in its folder.

<details open>
<summary><b>Mac</b></summary>

```bash
bash setup/setup.sh
```

Run it without `sudo`, from the account you want to connect to. The script turns on what it can. macOS lets only you do the rest, so it opens **System Settings > General > Sharing** and waits while you turn on:

- **Screen Sharing**, to see the screen. Leave **Remote Management** off, because it can refuse your password.
- **Remote Login**, if the script asks for it.

</details>

<details>
<summary><b>Windows</b></summary>

Open PowerShell **as administrator**, go to the folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File setup\setup.ps1
```

- **Windows Pro:** the script turns on Remote Desktop.
- **Windows Home** has no Remote Desktop, so the script installs [TightVNC](https://www.tightvnc.com). Write down the **screen password** it shows. The app asks for it when you first open the screen.

</details>

<details>
<summary><b>Linux</b></summary>

```bash
bash setup/setup.sh
```

Run it without `sudo`, from the account you want to connect to. On GNOME, turn on Desktop Sharing and Remote Control in **Settings > System > Remote Desktop** when the script asks.

On another desktop, set up its VNC or RDP server first and pass its port:

```bash
bash setup/setup.sh --screen vnc:5900
```

For a server without a screen, use `--screen off`.

</details>

The script ends with a **QR code**. Leave it on the screen. [Everything the scripts change](setup/README.md#what-changes) is listed, and [`--undo`](setup/README.md#undo) reverses it.

### 4. Scan the code

<table align="center">
  <tr>
    <td align="center"><img src="docs/images/add-computer.png" width="250" alt="Start on the computer you want to add: three steps and a button that opens the camera"><br><sub>Adding a computer</sub></td>
  </tr>
</table>

1. In the app, tap **+**, then **Open the camera**.
2. Point the iPhone at the QR code on the computer.
3. Type the password you use to log in to that computer. On Windows, that is the account's password, not its PIN. The app uses it once to add its own key, then forgets it.

That's it. Tap **Screen** and enter the login for the screen once. You can save it on the iPhone.

**On a Mac or Linux, lock it down now.** This turns off SSH passwords, which only pairing needed, and closes the Mac's screen sharing to other computers. [What it does](setup/README.md#lock)

```bash
bash setup/setup.sh --lock
```

> [!TIP]
> No camera at hand? Choose **Type an address instead**, enter the computer's Tailscale name and your user name there, and compare the fingerprint the app shows with the one on the computer.

### Optional: wake a sleeping computer

A computer can't be reached through Tailscale while it sleeps, so another paired computer in the same network has to send the wake signal.

1. Turn on waking over the network in the settings of the sleeping computer.
2. In the app, open the computer, then **More > Edit > Wake when asleep**. The network card address is often already there.
3. Under **Woken by**, choose a computer that is usually on.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| "Can't reach the computer" | The computer is awake, and Tailscale is connected on **both** devices with the same account. |
| "The login didn't work" | Use the password of the account shown in the app, not a PIN. SSH on the computer must accept passwords while you pair. |
| "Screen sharing isn't available" | Screen Sharing on the Mac or Remote Desktop on the PC is on. In **More > Edit**, the screen port is right: 5900 for VNC, 3389 for RDP. |
| "This screen can't be shown" on Windows Pro or GNOME | The app was probably built without Remote Desktop. Run `build-freerdp.sh` from step 1, then build the app again. If nothing changes, Xcode still uses the [old package description](Packages/RDPEngine/README.md). |
| The Mac refuses the right screen password | Turn off **Remote Management** and turn on **Screen Sharing** in System Settings > General > Sharing. |
| The live screen is slow | Put the computer on a cable or on 5 GHz Wi-Fi. |
| "The computer's identity changed" | If you reinstalled the computer, run the setup script again and choose **More > Pair again**. If you didn't, don't connect. |
| The QR code doesn't fit | Make the terminal window taller, then run the script again. |
| The camera doesn't read the QR code | Line spacing in the terminal can leave stripes in it. On a Mac, scan the picture that opens next to it. Elsewhere, set the line spacing to normal or type the address. |

## Security

- **Private network:** the app reaches your computers through Tailscale, so nothing has to be open to the internet.
- **A key that never leaves the iPhone:** it is made in the Secure Enclave and used only after Face ID or your passcode.
- **The right computer:** the QR code carries the computer's fingerprint. If it ever changes, the app stops before it sends anything.
- **Encrypted all the way:** screen, terminal and files share one SSH connection. On a Mac, screen sharing is also open to the local network until you run `setup.sh --lock`.

Read [what the app doesn't protect against](SECURITY.md#what-the-app-does-not-protect-against) before you rely on it, and report a problem [privately](SECURITY.md).

## Development

To try the app without any computers, run it in a simulator and turn on the `-demo` launch argument in the scheme. It starts with sample computers that need no network.

| Package | Job |
| --- | --- |
| `PluggedInCore` | Shared types, the interfaces between packages, and fakes for tests and previews |
| `DesignSystem` | Colors, type and shared controls |
| `SecureStore` | Device key, passwords, pinned computer identities, Face ID |
| `SSHTransport` | Connections, commands, shells, tunnels and file transfer |
| `TerminalFeature` | The terminal |
| `ScreenFeature` | Seeing and controlling the screen, and the VNC engine |
| `RDPEngine` | The RDP engine |
| `ManageFeature` | Health, processes, files and power |

Start with [the architecture](docs/architecture.md). [The design](docs/design.md) describes how every screen looks. [CONTRIBUTING.md](CONTRIBUTING.md) covers tests and pull requests.

## License

[MIT](LICENSE). The app shows the licenses of the libraries it uses under "Licenses" on Home.
