# Magnistra

An unofficial Instagram client for older iPhones, built to bring a usable social experience back to legacy iOS.

Magnistra is an independent, native application targeting **iOS 5.0 through iOS 10** on 32-bit devices. It includes Instagram browsing and messaging alongside an optional **Matrix** messaging integration.

> [!WARNING]
> **Alpha software — please use a secondary account.** Magnistra is experimental and may stop working when Instagram changes its services. Use of an unofficial client can result in account restrictions or a ban. Do not test with an account you cannot afford to lose.

## Features

- Home feed, Explore, profiles, posts, Reels and Stories
- Likes, comments, follows and saved posts
- Instagram Direct conversations and media attachments
- Matrix rooms and direct messages, with Olm/Megolm encryption support

Some features are still experimental, and availability may vary by device, iOS version and service changes.

## Supported devices

The ARMv7 release targets **iOS 5.0–10.3.3** on compatible iPhones; iOS 11 and later cannot run 32-bit iOS apps. Development and testing have primarily focused on **iPhone 4 and later**. iPhone 3GS is not a verified target; its memory constraints may require a separate build.

## Installation (jailbroken devices)

**Recommended installation methods (personally tested by the developer):**

- **iFunBox** — working; Magnistra retains the Instagram login after closing and reopening the app.
- **Filza + AppSync** — working; install the IPA on the jailbroken device with AppSync installed.

**Sideloadly and Impactor may not work correctly with this build.**
The exact signing/Keychain cause of the Sideloadly behavior has not been established.

## Signing in

Instagram authentication is handled by a companion on a modern device. The companion signs in using a modern browser environment and exports the session information required by Magnistra. Importing it on the legacy iPhone lets Magnistra connect directly to Instagram; the companion is not a permanent proxy.

A companion app and valid session are required for Instagram access. The companion is a separate project and is not included in this source archive.

Matrix uses its own account login and connection and does not depend on the Instagram session.

## Building with LegacyXcode

Magnistra can be built directly from its Xcode project using [LegacyXcode](https://github.com/zirk-a/LegacyXcode) and [LegacySwift](https://github.com/zirk-a/LegacySwift).

### Requirements

- Xcode 13.4.1 on a compatible Mac, with LegacyXcode installed.
- The LegacyXcode Core, LegacySwift ARMv7 iOS runtime and the Swift compiler package for your Mac's architecture. Use a LegacyXcode release that exposes **Swift 5.1.5 Interfaces** and the corresponding LegacySwift runtime package.
- Python 3, Xcode command-line tools and `ldid` available to the build environment.
- A compatible jailbroken iPhone or iPad to install and run the resulting IPA.

### Build

1. Download the required packages from the [LegacyXcode releases](https://github.com/zirk-a/LegacyXcode/releases) and [LegacySwift releases](https://github.com/zirk-a/LegacySwift/releases), then install them following the LegacyXcode installation guide.
2. Open `Magnistra.xcodeproj` in that installation of Xcode. The included build launcher discovers the installed backend for the active Xcode; it requires one matching installation. Select the **Magnistra** application target and open **Build Settings**.
3. The project includes the following configuration. Confirm these values if you change the target settings:

   | Setting | Value |
   | --- | --- |
   | iOS Deployment Target | 5.0 |
   | Architectures | armv7 |
   | Targeted Device Family | iPhone, iPad |
   | Build Backend | LegacySwift |
   | Linking Backend | Automatic |
   | Post-Linking Backend | Automatic |
   | Swift Compile Surface | Swift 5.1.5 Interfaces |
   | WebAssembly Runtime | Automatic |
   | Enable JIT | No |
   | Hide Expected Deployment Warnings | Yes (optional console filtering) |
   | Build Intermediates Directory | Default (empty), or a writable directory of your choice |
   | Build Products Directory | Default (empty) |

4. Select the shared **Legacy Build** scheme. Under **Product → Scheme → Edit Scheme → Run**, use the **Release** build configuration. Press **⌘B**.
5. LegacyXcode performs compilation, linking, post-linking and signing using the project's existing entitlements. With the default output settings, the IPA and build report are saved to Downloads.

The Swift compile surface is a compatibility setting, not a change to the iOS deployment target. The application remains an ARMv7 build with an iOS 5.0 minimum. No Go, Rust or WebAssembly toolchain is required to build this project with its included native libraries.

## Repository structure

| Directory | Contents |
| --- | --- |
| `Sources/` | Swift, C and Objective-C application code and bundled source dependencies |
| `Resources/` | App icons, interface artwork, configuration and CA certificates |
| `ThirdParty/` | Headers and libraries used by the build |
| `LICENSES/` | License texts for included open-source components |

`icode.plist` in the repository root defines the build inputs. For a tour of the code, see [ARCHITECTURE.md](ARCHITECTURE.md); for security notes, see [SECURITY.md](SECURITY.md).

## License

Magnistra is free software, licensed under the **GNU General Public License,
version 3 or (at your option) any later version** (GPL-3.0-or-later). See
[LICENSE](LICENSE).

Portions of the Matrix implementation are adapted from
[ElementOld](https://github.com/RousseAddict/elementold) (GPL-3.0-or-later).
Bundled third-party libraries keep their own licenses; see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md), [LICENSES/](LICENSES/) and
[ThirdParty/UPSTREAM_SOURCES.md](ThirdParty/UPSTREAM_SOURCES.md) for where each
prebuilt library comes from.

This program is distributed in the hope that it will be useful, but WITHOUT ANY
WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
PARTICULAR PURPOSE.

## Credits

See [CREDITS.md](CREDITS.md).

Magnistra is not affiliated with, sponsored by or endorsed by Meta, Instagram or the Matrix.org Foundation. Instagram and related names are trademarks of their respective owners.
