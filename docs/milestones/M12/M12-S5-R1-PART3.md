# M12-S5 (#100) R1 part 3: the G4 Hub drill, and E2E-25 (#234) as far as this tree goes

Branch `milestone/m12-supply-chain`. Not merged.

## G4 drill (`scripts/m10-upgrade-drill.sh`, new `REA_DRILL_ENV_STYLE`)

The drill now gives the new image its settings as `old` (`REA_GW_*` / `REA_HUB_*` only, the live
tile's state), `new` (`OPTERMIX_HUB_*` only) or `both` (each under both names, the same value). With
`both` it also starts the Hub once with `REA_HUB_NAME` and `OPTERMIX_HUB_NAME` set to different
values and checks that it refuses to start and names both. New check `upgrade-env-names`: the Hub
name in effect and the variable that set it (`hub_name_env`).

Images: old `optermix-hub:0.11.0-uid1000` (the 0.12.0 image is the same series as this tree, which
the drill's release check refuses), new `optermix-hub:0.12.1-m12dev-uid1000` built from `2b3b591c`
plus the drill change (`docs/evidence/m12/g4-drill/drill-build.json`, image
`sha256:94588b29…`). Run through `scripts/heavy.sh`, 127.0.0.1:18896 only, the live container
only inspected.

| Env style | Result | Evidence |
|---|---|---|
| old | 24 pass, 0 fail; name in effect from `REA_HUB_NAME` | `docs/evidence/m12/g4-drill-old/drill.json` |
| new | 24 pass, 0 fail; name in effect from `OPTERMIX_HUB_NAME` | `docs/evidence/m12/g4-drill-new/drill.json` |
| both | 25 pass, 0 fail; `OPTERMIX_HUB_NAME` wins when equal; different values: refused, both named | `docs/evidence/m12/g4-drill-both/drill.json` |

Every run: same `hub_id`, Hub key fingerprint and `hub.key` bytes, the old session valid, rollback to
0.11 and forward again, fixture and live container untouched.

## E2E-25 (#234): upgrade 0.8.0 installs to branded OpTermix

| Expected result | Proof on this tree | State |
|---|---|---|
| One installed product entry | CI `Windows upgrade` (0.8.0 MSI → this tree): "one ARP entry: OpTermix" | PASS |
| Same `hub_id`, `hub.key` bytes, owner session valid | CI `Linux upgrade` [13] 0.8.0 Hub → this tree, the session cookie still valid; the G4 drills above (0.11 → this tree, three env styles) | PASS |
| Paired desktop reconnects without re-pairing | CI `Linux upgrade` (93 / 0): same device_id and hub_id, the Hub device list unchanged, rollback with the same keys; CI `Windows upgrade` (27 / 0): the same | PASS |
| `.env` with only `REA_*` | G4 drill `old` | PASS |
| Paired phone reconnects | new `scripts/m12/phone-upgrade-drill.sh` with the device test `UpgradeReconnectTest` on the owner's Galaxy Tab A8 (Android 14): paired with a 0.11.0 Hub, then the image swapped on the same data to this tree, back to 0.11.0, and to this tree again; after each swap the app, started anew, is the same device with the same key, Connected with the pinned Hub key checked, listed online, no new pairing request. 15 pass, 0 fail (`docs/evidence/m12/e2e25-phone/drill.json`) | PASS |
| Old and new program names start the same build | the program rename (`optermix-desktop`) is R2; until then there is one name | **OPEN until R2** |

CI run on `2b3b591c`: job 151993314017 (`Linux upgrade`, 93 passed, 0 failed) and job
151993314258 (`Windows upgrade`, 27 passed, 0 failed).

E2E-25: five of its six results PASS on this tree. It is not marked done: the two program names
wait for R2 (the `optermix-desktop` rename), and the card asks for a re-run on the release tree.

The phone drill: the sandbox Hub on 127.0.0.1:18897, reached by the device through `adb reverse`
(nothing on the LAN); the debug app `com.optermix.app.debug` beside the owner's own app, removed at
the end (it was not installed before); the live container only inspected. Run it with
`scripts/heavy.sh 3600 scripts/m12/phone-upgrade-drill.sh build`, then `... run`.
