# M0Rf30 Flatpak repository

Signed Flatpak repository for apps by M0Rf30, served from GitHub Pages at
<https://m0rf30.github.io/flatpak/>. Runtimes come from Flathub.

| App | Id |
|---|---|
| [Ardia](https://github.com/ardia-browser/ardia) | `dev.ardia.Ardia` |
| [aulos](https://github.com/M0Rf30/aulos) | `io.github.m0rf30.aulos` |
| [BoltTorrent](https://github.com/Piwqust/BoltTorrent) | `io.github.piwqust.BoltTorrent` |
| [emporio](https://github.com/M0Rf30/emporio) | `io.github.m0rf30.emporio` |
| [Kitab](https://github.com/t21dev/kitab) | `dev.t21.kitab` |
| [kuizer](https://github.com/remcostoeten/kuizer) | `com.remcostoeten.kuizer` |
| [OpenCIE](https://github.com/M0Rf30/opencie) | `io.github.m0rf30.opencie` |
| [orf](https://github.com/M0Rf30/orf) | `io.github.m0rf30.orf` |
| [Quill](https://github.com/shinycake/quill) | `io.github.shinycake.Quill` |
| [sonda](https://github.com/M0Rf30/sonda) | `io.github.m0rf30.sonda` |
| [Sonora](https://github.com/sonorahq/sonora) | `io.github.nolight132.sonora` |

## Install

```sh
flatpak remote-add --user --if-not-exists m0rf30 https://m0rf30.github.io/flatpak/m0rf30.flatpakrepo
flatpak install --user m0rf30 io.github.m0rf30.opencie
```

Or install one app directly, which adds the remote too:

```sh
flatpak install --user https://m0rf30.github.io/flatpak/io.github.m0rf30.opencie.flatpakref
```

## How it works

`scripts/build-repo.sh` rebuilds the whole repository on every run: for each app in
`apps.json` it downloads the `.flatpak` bundles of the app's latest GitHub release (one
per architecture), imports them into a fresh OSTree repo, signs everything with the
repository key, generates static deltas and the appstream branch, and writes
`m0rf30.flatpakrepo`, one `.flatpakref` per app and an index page into `site/`.
The repo keeps only the latest commit of each app.

`.github/workflows/publish.yml` runs it daily, on push, manually, and on a
`repository_dispatch` of type `app-released`, then deploys `site/` to Pages.

## Adding an app

1. Make the app's release workflow attach `<name>-<version>-x86_64.flatpak` and
   `<name>-<version>-aarch64.flatpak` bundles (built with `flatpak build-bundle
   --runtime-repo=https://flathub.org/repo/flathub.flatpakrepo`).
2. Add an entry to `apps.json`; `asset` is a glob where `{arch}` is replaced by the
   architecture.
3. Optionally, at the end of the release job, trigger a rebuild:
   `gh api repos/M0Rf30/flatpak/dispatches -f event_type=app-released` (needs a token
   with access to this repo).

## Signing key

The private key lives in the `GPG_PRIVATE_KEY` secret; its public half is embedded in the
`.flatpakrepo` and `.flatpakref` files. Clients pin the key at `remote-add`, so rotating it
means users must re-add the remote: keep the key.
