# Building DiskGlade

## Development

Use Xcode 26 or later with the macOS 26 SDK. The app targets macOS 26.0. Release 1.0.0 was built with Xcode 27.3 on Apple silicon. No developer account or third-party framework is needed for the default source build.

```sh
git clone https://github.com/dogaerdemir/DiskGlade.git
cd DiskGlade
./script/build_and_run.sh --verify
```

Open `DiskGlade.xcodeproj` to run the same scheme in Xcode. The script puts its products under `build/DerivedData`. Use `--build-only` to skip launch. The build leaves Applications untouched. Local source builds have no updater.

## Project layout

| Path | Responsibility |
| --- | --- |
| `DiskGlade/App` | SwiftUI scenes, application lifecycle and menu commands |
| `DiskGlade/Store` | Screen state, scan cancellation, duplicate selection and review progress |
| `DiskGlade/Models` | File tree, scan snapshots, categories, filters and formatting |
| `DiskGlade/Services` | Disk traversal, content comparison, installed apps, cleanup candidates and release updates |
| `DiskGlade/Services/Removal` | Removal plans, file identity checks, Trash operations and Xcode tools |
| `DiskGlade/Views` | SwiftUI screens, charts and review sheets |
| `DiskGlade/*.lproj` | English and Turkish UI and permission prompts |

## Disk images

The packaging script builds both arm64 and x86_64. Install dmgbuild in a virtual environment outside the source tree.

```sh
python3 -m venv ../diskglade-tools
source ../diskglade-tools/bin/activate
python3 -m pip install dmgbuild==1.6.5
./script/package.sh local
```

The local disk image uses ad hoc signing. For a release, use a Developer ID Application certificate with its private key, a notarytool Keychain profile and a Sparkle signing key. Keep the private keys and credentials out of the repository. The updater uses Sparkle 2.11.0 with a pinned archive checksum.

## Maintaining the release channel

Increase both the marketing version and the numeric build number in the project for each public release. Keep the bundle ID, signing identity and Sparkle key consistent. The official channel checks the public key while packaging. A fork should choose its own bundle ID, Keychain account and repository, then update the identifier checks and cask accordingly.

To create a new channel, set `DISKGLADE_REPOSITORY` to the fork’s owner and repository and `SPARKLE_ACCOUNT` to a unique account name. Run the following once for a new key. Existing maintainers should use the existing Keychain item.

```sh
sparkle="$(./script/sparkle.sh)"
"$sparkle/bin/generate_keys" --account "$SPARKLE_ACCOUNT"
```

Set `DEVELOPER_ID_APPLICATION` to the full certificate identity and `NOTARY_PROFILE` to the name of your stored notarytool profile. Use an empty output directory outside cloud-synced folders.

```sh
export DIST_DIR="$(mktemp -d)"
./script/package.sh release
image="$(find "$DIST_DIR" -maxdepth 1 -name 'DiskGlade-*.dmg' -print -quit)"
./script/finalize.sh --notarize "$image"
```

The release step signs the nested Sparkle components, app and DMG. Finalization submits the image to Apple, staples the ticket and verifies the signed appcast and disk image. The output includes a SHA-256 file and a Homebrew cask recipe. The recipe can be maintained in a separate tap.

Create a GitHub release tagged `vX.Y.Z` at the source commit. Attach the finalized DMG, its matching `.sha256` and `appcast.xml` before publishing as latest. Do not modify the signed files. The app reads [the latest signed feed](https://github.com/dogaerdemir/DiskGlade/releases/latest/download/appcast.xml). Verify the public download, Gatekeeper assessment and in-app update check after publication.

## Türkçe

Geliştirme için Xcode’da DiskGlade şemasını My Mac üzerinde çalıştır veya `./script/build_and_run.sh --verify` komutunu kullan. Yerel derleme güncelleme sunucusuna bağlanmaz. Dağıtım sürümü iki işlemci mimarisini ve Sparkle’ı içerir.

Yeni bir sürüm için sürüm ve derleme numaralarını artır. Developer ID sertifikasını, noter profilini ve mevcut Sparkle anahtarını Anahtar Zinciri’nde tut. Yukarıdaki paketleme ve onay komutlarından sonra DMG, SHA-256 ve imzalı güncelleme listesini birlikte yayımla. Özel anahtarları, noter kayıtlarını veya yerel hesap bilgilerini paylaşma.
