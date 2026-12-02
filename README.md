# Kokk × FENIX

Private CS2 training pack for Windows x64. Launcher: [KokkLauncher](https://github.com/kokkas56/KokkLauncher).

## Release contract

Stable releases use tags `pack-X.Y.Z` with one uploaded asset named `Kokk_Fenix_Windows.zip`. The ZIP contains `manifest.json` (array of objects with path, size, sha256) and `payload/` files. The launcher checks GitHub's SHA-256 digest and individual file hashes before copying. Only changed files are written; currently the full archive is downloaded.

## Developer publishing

Use the existing portable builder on a tested Windows installation. Then run `publisher/Publish-Pack.ps1` with `-Zip <file> -Version <X.Y.Z>` to validate without publishing. After reviewing redistribution licenses, required sources and private data, add `-Publish -ReviewedLicenses` to create a draft via GitHub CLI (authenticate locally with gh auth login). Review the draft and publish it to make it visible to the launcher.

Do not publish game binaries, passwords, tokens, personal configs or components without distribution permission. Include required licenses and corresponding sources. No pack release exists yet. Multiplayer support is not yet verified.
