# RDPEngine

Screen sharing for Windows Pro and Linux with GNOME, built on [FreeRDP](https://www.freerdp.com).

## Building

FreeRDP is a 17 MB library per platform, so it isn't in the repository. Without it the package builds and
`RDPEngineProvider` offers no engine, which keeps a fresh clone and CI working. To get RDP, run this once with
only Xcode installed:

```sh
Packages/RDPEngine/Scripts/build-freerdp.sh
```

It downloads pinned releases, checks their SHA-256, builds them for iPhone and the arm64 simulator, and writes
`Artifacts/FreeRDP.xcframework`. `Package.swift` picks it up from there. If Xcode still uses the package description
from before, choose File > Packages > Reset Package Caches. For `xcodebuild`, set an environment variable to a value it
hasn't seen, such as `FREERDP_BUILT=$(date +%s)`.

`JOBS` limits the processor cores and `FREERDP_BUILD_DIR` moves the build folder.

**A release of the app must be built after this script.** Otherwise it ships without RDP. Run `RDPEngineTests` first:
they fail if FreeRDP is built but Xcode left it out.

Once the project has public releases, the framework should be attached to one and `Package.swift` should use
`.binaryTarget(url:checksum:)`. Then every clone and CI get the same checked binary and the condition can go.

## Testing

Most tests need nothing else. `TestComputerTests` signs in to a made-up computer on this Mac, which listens only
on 127.0.0.1:

```sh
Packages/RDPEngine/Scripts/test-computer.sh 33890
TEST_RUNNER_RDP_TEST_PORT=33890 xcodebuild test -scheme PluggedIn -only-testing:RDPEngineTests \
    -destination 'platform=iOS Simulator,name=iPhone 17'
```

That computer is FreeRDP's own server, so these tests don't show how Windows or GNOME behave.

## Security

- **Login:** only network level authentication (CredSSP) over TLS 1.2 or later. A server that offers less is
  `ScreenError.unsupported`.
- **Certificate:** RDP servers sign their own certificates, and the engine accepts any. The connection runs inside
  SSH to a computer whose host key was checked, and CredSSP ties the login to the certificate's key. A server that
  doesn't know the password can't finish the login, and the password is sent only after the server has proved itself.
- **No local port:** FreeRDP gets one end of a pair of connected sockets (`SocketBridge`), so other apps on the phone
  can't reach the connection.
- **One connection:** the engine uses only the tunnel it was given. Redirection to another server and UDP are refused.
- **Channels:** only graphics and text clipboard are compiled in. Drives, printers, sound, cameras, smart cards and
  USB are left out of the library.
- **Updates:** FreeRDP parses data from the computer in C and gets security fixes often. Check its
  [advisories](https://github.com/FreeRDP/FreeRDP/security/advisories) before each release of the app.

## Limits

- GNOME's Remote Login needs redirection, so only its Desktop Sharing can work. xrdp without network level
  authentication doesn't work.
- The engine draws the computer's pointer into the picture.
- Clipboard text over 4 MB and screens over 8192 pixels on a side are refused.

## Licenses

| Library | Version | License |
| --- | --- | --- |
| FreeRDP and WinPR | 3.35.1 | Apache 2.0 |
| OpenSSL | 3.5.10 | Apache 2.0 |

The app has to show both; the script puts the texts next to the framework. CMake 4.3.7 (BSD 3-Clause) is only used to
build.
