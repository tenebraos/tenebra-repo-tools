# TenebraOS Repo Signing

## Key
- ed25519 signing-only key, **no passphrase** (unattended `repo-add --sign` in CI/ISO builds).
- Identity: `TenebraOS Package Signing Key <packaging@tenebraos.org>`, expires 2y from generation.
- Private material lives ONLY in `TenebraRepo/signing/gnupg/` (mode 700). Never commit it;
  `signing/` must stay out of any public repo. Back it up offline.
- Public key: `signing/tenebra-repo.pub.asc`, also shipped at
  `tenebra-installer/default/pacman/tenebra-repo.pub.asc` and `/usr/share/tenebra/` in the ISO.

## Workflow
1. `round7-perf-hardening.sh` generates the key (once) and signs everything already in
   `/var/cache/aurutils/tenebra` (packages + `tenebra.db`).
2. `BuildTenebraRepo.sh` (SIGN=1) signs new packages as they are built/staged and runs
   `repo-add --sign` — every build/refresh keeps the repo fully signed.
3. `tenebra-iso-make` mounts `signing/` read-only into the build container;
   `build-iso.sh` signs the `[offline]` db, ships the pubkey in the ISO, and tightens
   the `[offline]` SigLevel to `Required DatabaseOptional`.
4. At install time `.automated_script.sh` imports + locally signs the key into the live
   and target keyrings; `tenebra-hardening.sh` does the same on the installed system so
   a future hosted `[tenebra]` repo (SigLevel `Required TrustedOnly`) verifies.

## Rotation
- Generate a new key before expiry, sign the repo with both during transition, ship the
  new pubkey in the installer, then retire the old one.

## Verifying
- `pacman-key --list-keys | grep -i tenebra` on an installed system.
- `ls /var/cache/aurutils/tenebra | grep -c .sig` should equal the package count + 2 (db/files).
