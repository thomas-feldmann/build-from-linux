# Build from Linux

I work on Linux, and my programs still come out for Windows, macOS, Android and iPhone. This repository shows how, with the scripts I use for the hardest part: **macOS and iPhone builds, started from Linux and built on a Mac, real or virtual, over SSH.**

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/builds-dark.svg">
  <img src="images/builds-light.svg" width="940" alt="From my Linux computer, Linux and Android versions are built on the same computer and Windows versions on Windows. For macOS and iPhone, a script sends the commit to a Mac over SSH and brings the finished file back.">
</picture>

## What I build this way

| Project | Built for |
|---|---|
| [Ant Wars](https://github.com/thomas-feldmann/ant-wars), a shooter made with Unreal Engine 5.8 | Linux, Windows, macOS |
| [PDF-to-Job](https://github.com/thomas-feldmann/pdf-to-job), an app that rates job ads | Android, iPhone |

## Where each version is built

| Target | Built on | Tools |
|---|---|---|
| Linux | Linux | Unreal's `RunUAT`, `appimagetool`, `flatpak` |
| Android | Linux | Gradle. The release is signed on Linux, too. |
| Windows | Windows computer, or a virtual machine as a fallback | Unreal's `RunUAT`, Visual Studio 2022 Build Tools |
| macOS | Mac, real or virtual | Unreal's `RunUAT`, Xcode |
| iPhone | Mac, real or virtual | Xcode |

Linux and Android need nothing but Linux. Apple's tools only exist for macOS, so these two builds need a Mac. I start them from Linux and get the finished files back there.

## macOS and iPhone, step by step

[`build-on-mac.sh`](build-on-mac.sh) runs on Linux and does the whole round trip:

1. It waits until the Mac answers over SSH. If the Mac is a libvirt virtual machine (`MAC_VM`), it starts it first.
2. It sends the last commit. Files that are not in Git, such as keys, never leave the Linux computer.
3. It runs the build on the Mac.
4. It brings the finished file back and compares the checksums.

The Mac keeps running afterwards, ready for the next build.

### iPhone app

```sh
cp mac/build-ipa.sh ~/my-app/     # and commit it there
export MAC_HOST=me@my-mac
./build-on-mac.sh ~/my-app build/MyApp.ipa \
    ./build-ipa.sh MyApp.xcodeproj MyApp build/MyApp.ipa
```

The `.ipa` has no signature. To install it, sign it with your own Apple account, for example with Sideloadly or AltStore. For TestFlight, [`mac/upload-testflight.sh`](mac/upload-testflight.sh) signs and uploads the app with an App Store Connect API key.

### macOS game with Unreal Engine

```sh
export NEEDS_DESKTOP=1
./build-on-mac.sh ~/my-game build/MyGame-macOS.zip \
    ./build-unreal.sh /path/on/mac/UnrealEngine MyGame.uproject build/MyGame-macOS.zip arm64
```

`git archive` sends Git LFS files only if they are downloaded and `git lfs install` is set up on the Linux computer.

## The Mac

The scripts only need a Mac that answers over SSH with a key, has Xcode installed and enough free space. It can be a Mac mini, a rented Mac in the cloud or a virtual machine. With libvirt, `build-on-mac.sh` can start the virtual machine itself.

> [!IMPORTANT]
> Apple's software license allows macOS in a virtual machine only on Apple computers. This repository does not explain how to install macOS.

## What I learned

- **Unreal needs somebody signed in.** Without a user on the Mac's desktop, the cook simply stops, with no error message. That is what `NEEDS_DESKTOP=1` is for.
- **The build needs no graphics card.** `-nullrhi` tells Unreal not to look for one.
- **Archive first, sign later.** Signing the iPhone archive asks for a registered iPhone. Leaving it unsigned and signing during the export does not.
- **Each compiler finds different mistakes.** Code that builds on Linux can fail in Xcode or Visual Studio, so I do not leave the other systems for the last day.
- **Plan for a lot of space.** Xcode, Unreal and the build files of my projects take about 150 GB.

## Limits

- The macOS version of Ant Wars has not been tested in play yet and is not notarized by Apple, so macOS warns before the first start.
- The iPhone app was tested in the iPhone simulator, not on a real iPhone.
- The scripts here are generalised copies of the ones I use in my projects. `build-on-mac.sh` and `build-ipa.sh` were tested with PDF-to-Job: from the commit to the finished IPA file in about 40 seconds. `upload-testflight.sh` and `build-unreal.sh` have not been run in this generalised form yet.

## About

I plan and decide, and Claude Code helps me with the scripts. More about me: [feldmann-thomas.de](https://feldmann-thomas.de/?ref=github)

License: [MIT](LICENSE)
