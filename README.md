# tenebra-repo-tools

Build tooling for the **`[tenebra]` package repository** — the signed package
source behind TenebraOS. *Darkness, compiled.*

## What's in here

- `BuildTenebraRepo.sh` — builds the AUR set in clean chroots (aurutils),
  stages the official-package dependency closure for offline install, prunes
  superseded versions (`paccache -rk1`), signs every package and the database,
  and indexes it all at `/var/cache/aurutils/tenebra`
- `SIGNING.md` — the signing workflow: key generation, what signs what, where
  trust is established (build container → live ISO → install chroot →
  installed system), and rotation

## Usage

```sh
./BuildTenebraRepo.sh setup     # one-time: repo + chroot config
./BuildTenebraRepo.sh build     # build the AUR set + stage offline closure
./BuildTenebraRepo.sh refresh   # rebuild anything out-of-date vs upstream
```

Requires: aurutils, devtools, base-devel, pacman-contrib, and the signing
material (see below).

## Signing material — read this

The **private signing key is not in this repository** and never will be. It
lives only in the maintainer's local `signing/` directory (gitignored, mode
700, offline backup). Every package, the repo database, and release ISOs are
signed with:

```
ed25519 — TenebraOS Package Signing Key <packaging@tenebraos.org>
Fingerprint: 12EB EDBE CF16 FEBA 7793  CF1D 6126 981E 362E 2446
```

The public key ships in `tenebra-installer` and on installed systems at
`/usr/share/tenebra/`.

## License

MIT — © 2026 Ameona. See `LICENSE`.

---

*Transparency: AI (Claude — Opus & Fable) was utilized as a tool in the
development of this distribution and its website.*
