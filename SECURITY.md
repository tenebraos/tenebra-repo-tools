# Security Policy — tenebra-repo-tools

## Reporting

Open a GitHub security advisory on this repository (preferred), or email
`packaging@tenebraos.org`. <!-- TODO: confirm contact address -->

## Key handling rules (maintainer policy, published for transparency)

- The private signing key exists in exactly two places: the build machine's
  gitignored `signing/` directory (mode 700) and an offline backup. It is
  never committed, never uploaded, never present in CI.
- The key is passphrase-less to allow unattended `repo-add --sign` during
  builds — which is exactly why directory permissions and the gitignore are
  load-bearing. Treat any suspected exposure as a full compromise.
- **Compromise procedure:** revoke the key (revocation certificate is stored
  with the offline backup), generate a replacement, re-sign the entire
  repository and current release, publish the new fingerprint on
  tenebraos.org and in this repo, and announce the rotation. Old signatures
  must be treated as void.
- Scheduled rotation: before the key's 2-year expiry, both keys sign during
  the transition window (see `SIGNING.md`).

## What signatures cover

| Artifact | Signed |
|---|---|
| every `*.pkg.tar.zst` in `[tenebra]` | yes (detached `.sig`) |
| repository database (`tenebra.db`, `.files`) | yes |
| `[offline]` mirror inside release ISOs | yes (built in-container) |
| release ISO file | yes (detached `.asc`) + SHA256 |

Current fingerprint:

```
12EB EDBE CF16 FEBA 7793  CF1D 6126 981E 362E 2446
```
