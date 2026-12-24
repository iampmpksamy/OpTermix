# PostgreSQL backups: keys, copies, restore

For a Hub that keeps its data in PostgreSQL (optional, from 0.16.0). A Hub on SQLite, the default, is backed up with `backup.sh`
([SELF-HOST-DEPLOYMENT.md](SELF-HOST-DEPLOYMENT.md)). The services `postgres` and `backup` are off by default; how to move is in
[SELF-HOST-DEPLOYMENT.md](SELF-HOST-DEPLOYMENT.md#postgresql-optional).

## What is backed up

| | When | Encrypted to |
|---|---|---|
| The whole database cluster | every day at `OPTERMIX_BACKUP_HOUR` (UTC), kept 14 days, never fewer than two | backup key |
| Every change after it (WAL) | about once a minute while there are changes | backup key |
| `hub.key`, the Hub's identity | with each daily backup | recovery key |

Not included: the Hub's `workspace` and `home` volumes.

## The two keys

Make them once, on a computer that is **not** the Hub's:

```bash
docker run --rm --network none --entrypoint optermix-backup optermix-postgres:<version>-uid<uid> keygen
```

Any `age-keygen` from [age](https://age-encryption.org) 1.3 or newer makes the same kind of key.

- Keep both **private** keys in a password manager, and one more copy elsewhere. **Without them no backup can be read, by anyone.**
- Put both **public** keys into `.env` on the Hub, with `COMPOSE_PROFILES=postgres,backup`, then run `./install.sh`.

The Hub's host never needs a private key, except during a restore, and then only in memory.

## Copy the backups off the host

The volume `backups` is on the same host as the database, so on its own it does not protect against a lost disk or host.
Copy it elsewhere regularly. File names, times and sizes can be read in the copy; contents cannot.

`docker inspect -f '{{.State.Health.Status}}' <project>-backup-1` says `unhealthy` when the last daily backup is more
than 27 hours old, when changes wait for more than 10 minutes, or when PostgreSQL cannot archive.

## Restore

Always into a new volume; the running database is not changed.

```bash
./restore-postgres.sh latest optermix_pg_restored < backup-key-file                                          # everything
./restore-postgres.sh latest optermix_pg_restored --until "2026-12-23 14:30:00+05:30" < backup-key-file      # up to a moment
./restore-postgres.sh latest optermix_pg_restored --from /path/to/copy < backup-key-file                     # from a copy
./restore-postgres.sh --hub-key latest ./hub.key < recovery-key-file                                         # the Hub's identity
```

For `--until`, choose a set made **before** that moment instead of `latest`. The restore checks the set's checksums, the
database's own manifest and the audit chains. Then set `OPTERMIX_PGDATA_VOLUME` in `.env` to the new volume and run
`./install.sh --no-build`. Compose warns that it did not create that volume; that is expected.

**A restore also undoes security changes** made after the restored moment: a device revoked since is valid again, so is a browser that
was signed out, and the earlier password. After the switch, check My devices and Signed-in browsers in Settings, revoke again what must not be
there, and change the password if it was changed for a reason.

Delete key files after use. A backup made after a restore starts a new history, so keep the older sets until you are sure.
