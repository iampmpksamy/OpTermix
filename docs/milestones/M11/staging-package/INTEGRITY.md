# Integrity values and how to re-verify them

Values from the stage F checks (2026-12-10T19:17Z onward) and the final validation (2026-12-11,
recomputed 2026-12-10T21:41Z UTC with `sha256sum` over the same files):
[../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md](../evidence/stageF-core/CORE-0.1.23-VERIFICATION.md)
sections 3 and 5, and its "Final validation" section. `scripts/10-verify-integrity.sh` and
`scripts/20-verify-authenticode.sh` carry the same values.

**What these values prove.** That a file is byte-identical to what `releases.herdr.dev` served on
2026-12-10, and (0.1.22) to what OpTermix pinned. They do **not** prove who built the file or from
which source: the manifest and the archives come from the same server, and nothing on it is
signed (stage F section 5, section 8). The only origin evidence is the Authenticode signature on
the Windows `herdr-core.exe` (section 3 below), and only for Windows.

## 1. Archives and manifests

| File (release name) | URL | SHA-256 | Also pinned in |
|---|---|---|---|
| `0.1.23/manifest.json` | `https://releases.herdr.dev/core/0.1.23/manifest.json` | `01c2465db2f58efc7fe0d7c338c9865c7bfa097599cbe5b4112219ff53a14da3` | equals `core/latest.json` on 2026-12-10 |
| `0.1.23/herdr-core-linux-x86_64.tar.gz` | `…/core/0.1.23/herdr-core-linux-x86_64.tar.gz` | `c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d` | manifest; `design/upstream/UPSTREAM-INTEGRATION-PLAN.md:66-67` |
| `0.1.23/herdr-core-linux-aarch64.tar.gz` | `…/core/0.1.23/herdr-core-linux-aarch64.tar.gz` | `7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d` | manifest |
| `0.1.23/herdr-core-windows-x86_64.zip` | `…/core/0.1.23/herdr-core-windows-x86_64.zip` | `453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723` | manifest |
| `0.1.22/manifest.json` | `https://releases.herdr.dev/core/0.1.22/manifest.json` | `9779fcb2274e002151d525063136b3c7bb9dee2a094826ed4e57a1fca65b3a7b` | |
| `0.1.22/herdr-core-linux-x86_64.tar.gz` | `…/core/0.1.22/herdr-core-linux-x86_64.tar.gz` | `3054ec3992ce80c5715d721caa9dcefa6056721d15dc113f4750afce763ba5df` | manifest; `deployment/self-host/Dockerfile:27`; `.github/workflows/ci.yml:113` |
| `0.1.22/herdr-core-windows-x86_64.zip` | `…/core/0.1.22/herdr-core-windows-x86_64.zip` | `37cae9d6c522e205efcdb55a42d354285f41b8cbb4c6e60fb505b73b151966c9` | manifest; `.github/workflows/ci.yml:406`; `.github/workflows/release-windows.yml:49` |
| `src/herdr-core-v0.1.23.tar.gz` | `gh api repos/herdrdev/herdr-core/tarball/v0.1.23` | `b33962af7a7e76dfba22d2fdcc28f28ea775bee153e160e1df988ebd391eaabe` | names commit `d21484342a1431b018f41e753b328ad049983649` (`git get-tar-commit-id`) |

The 0.1.22 Windows archive was downloaded for the first time in the final validation
(2026-12-10T21:39:52Z UTC, HTTP 200, 3953341 bytes); it matched its manifest and both repository
pins.

## 2. Binaries inside the archives

Extract by streaming (`tar -xzOf`, `unzip -p`), never with an execute bit before the hash matches.

| File | Size | SHA-256 | Also pinned in |
|---|---|---|---|
| 0.1.23 Linux x86-64 `herdr-core` | 8598744 | `10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee` | GNU build ID `7c1a75c677717ddbef3c34fdc90e092a54fc3fa3` |
| 0.1.23 Linux aarch64 `herdr-core` | 7324336 | `87417ce9148f3d6fe9e9da0db11e8f43281d5b4e7ec499cb23a940b16d203054` | build ID `0e73951c0c510b167cc165c4e200eb887dd910e4` |
| 0.1.23 Windows `herdr-core.exe` | 9798944 | `8694237ae5e205e4c625aa1dbb8d3eb232f4d14e8b718ef7015f276c53d0a50a` | |
| 0.1.23 Windows `conpty/conpty.dll` | 109920 | `39fba2713e2495117b1591ae8c32a3b904bea7aa66069cf7815e2844c76d75d8` | same bytes in 0.1.22 |
| 0.1.23 Windows `conpty/x64/OpenConsole.exe` | 1066296 | `b7fd936c2668b87b9ecf7b3366dc6568afc1c6f981874cba3e955a1c35cf8160` | same bytes in 0.1.22 |
| 0.1.22 Linux x86-64 `herdr-core` | 8279256 | `b8a6ed378e1c8be04452aa23cf12ddec87f1479627d6b4f9ed7ab65abe8f619f` | `deployment/self-host/Dockerfile:29`; `.github/workflows/ci.yml:115` |
| 0.1.22 Windows `herdr-core.exe` | 9471264 | `9ad0b288251befa6ec6000fbc27e46073af5f9f19717be3bf762e9b876070f7b` | `.github/workflows/ci.yml:407` |

## 3. Authenticode facts (offline check, 2026-12-10T21:33-21:40Z UTC)

| File | Signer | Issuer chain | Signing time (RFC 3161, Microsoft TSA) | Signed PE digest (SHA-256) |
|---|---|---|---|---|
| 0.1.23 `herdr-core.exe` | `CN=herdr, O=herdr, L=Wilmington, ST=Delaware, C=US`, serial `33000BA5CB331479E265F294F60000000BA5CB`, valid 2026-11-30 13:27:30 to 2026-12-03 13:27:30 GMT | Microsoft ID Verified CS EOC CA 04 → Microsoft ID Verified Code Signing PCA 2021 → Microsoft Identity Verification Root Certificate Authority 2020 | 2026-12-01T16:04:27.188Z | `5913369367585d8496a62100c73889d4bd766b6d60cad9bc1780f94bca2d7c51` |
| 0.1.22 `herdr-core.exe` | same subject, serial `33000CD08950C8E46BB089BD840000000CD089`, valid 2026-11-21 13:24:20 to 2026-11-24 13:24:20 GMT | Microsoft ID Verified CS AOC CA 03 → same PCA 2021 → same root | 2026-11-22T20:13:38.629Z | `e2d2982463b1701a6cd7ed43c9016f8f7bc78fbfc5814a3295a8cfd650e37434` |
| `conpty.dll`, `OpenConsole.exe` | `CN=Microsoft Corporation` | Microsoft Code Signing PCA 2024 → Microsoft Root Certificate Authority 2011 | 2026-07-10T22:54:19Z | `336ccc3c…34898`, `c1af5f63…40ffb` |

Both `herdr` certificates carry the same identity-validation EKU
`1.3.6.1.4.1.311.97.95465678.184910713.716478513.759137813`, next to `1.3.6.1.4.1.311.97.1.0` and
Code Signing.

Trust anchors used, each fetched from Microsoft over HTTPS on 2026-12-10 and found, by SHA-256,
in the `mscerts 2026.11.17` bundle derived from Microsoft's trusted-root list:

| Root | SHA-256 of the DER certificate | Source URL |
|---|---|---|
| Microsoft Identity Verification Root Certificate Authority 2020 | `5367f20c7ade0e2bca790915056d086b720c33c1fa2a2661acf787e3292e1270` | `https://www.microsoft.com/pkiops/certs/Microsoft%20Identity%20Verification%20Root%20Certificate%20Authority%202020.crt` |
| Microsoft Root Certificate Authority 2011 | `847df6a78497943f27fc72eb93f9a637320a02b561d0a91b09e87a7807ed7c61` | `https://www.microsoft.com/pki/certs/MicRooCerAut2011_2011_03_22.crt` |
| Microsoft Root Certificate Authority 2010 | `df545bf919a2439c36983b54cdfc903dfa4f37d3996d8d84b4c31eec6f3c163e` | `https://www.microsoft.com/pki/certs/MicRooCerAut_2010-06-23.crt` |

## 4. How to re-verify

On the staging machine (FIXTURES.md lists what to bring):

1. `scripts/10-verify-integrity.sh`: section 1 and 2 values, member checks, streaming extraction.
2. `scripts/20-verify-authenticode.sh`: section 3 offline (Python standard library and OpenSSL;
   roots checked by fingerprint before use).
3. On Windows (TEST-PLAN.md W1-b): `Get-AuthenticodeSignature` and `signtool verify /pa /all /v`.
4. Independently of this package, for the archives: fetch each manifest twice from
   `releases.herdr.dev` and from a second network path, and compare with section 1. A changed
   value is a stop: record it, do not proceed, tell the owner.

By hand, without the scripts:

```sh
sha256sum -c <<'EOF'
c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d  0.1.23/herdr-core-linux-x86_64.tar.gz
7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d  0.1.23/herdr-core-linux-aarch64.tar.gz
453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723  0.1.23/herdr-core-windows-x86_64.zip
3054ec3992ce80c5715d721caa9dcefa6056721d15dc113f4750afce763ba5df  0.1.22/herdr-core-linux-x86_64.tar.gz
37cae9d6c522e205efcdb55a42d354285f41b8cbb4c6e60fb505b73b151966c9  0.1.22/herdr-core-windows-x86_64.zip
EOF
tar -xzOf 0.1.23/herdr-core-linux-x86_64.tar.gz herdr-core | sha256sum   # 10efdba0…eedbee
unzip -p 0.1.23/herdr-core-windows-x86_64.zip herdr-core.exe | sha256sum  # 8694237a…d0a50a
```

## 5. What stays unproven

- Who built the Linux binaries, and from which commit: no signature, attestation or provenance
  exists for them (stage F section 5). Only the reproducible build (TEST-PLAN.md R1) can link a
  binary to commit `d2148434…`.
- That the organization validated by Microsoft as "herdr" (Wilmington, Delaware) is the
  `herdrdev` GitHub organization that publishes the source: NOT CONFIRMED. The signer names
  `https://herdr.dev` in its own signed attributes, which is the signer's claim, not Microsoft's.
- Revocation was checked against Microsoft CRLs fetched on 2026-12-10, each with a valid issuer
  signature: no certificate of the two `herdr` chains (signer, issuing CAs, timestamp authority) is
  listed; for the ConPTY files only the intermediates were checked (the CRL of Microsoft Code
  Signing PCA 2024 and of Microsoft Time-Stamp PCA 2010 for the leaves was not fetched). OCSP was
  not queried.
