# OpTermix PostgreSQL (M13-S7, #112): the pinned pgvector image with bookworm's security updates, and age, which
# encrypts the backups. The services postgres and backup of compose.yaml both run it.
# Build from the repository root: docker build -f deployment/self-host/postgres/Dockerfile .

# age from its source: Debian's build of it uses a Go release with known defects. Go checks the module against its
# public checksum log; the sum is also written here.
FROM golang:1.27.5-bookworm@sha256:d545147393d9f53226bb60624f0f53a6173493c9d3eb456ec800e15b9152036e AS age
# x/crypto is newer than age 1.4.0 names, for its security fixes (the image scan finds an old one).
WORKDIR /src
RUN go mod init optermix.local/age-build && go get filippo.io/age/cmd/...@v1.4.0 golang.org/x/crypto@v0.62.0 \
 && grep -qxF "filippo.io/age v1.4.0 h1:1WiolPTPrUqRHJEnqIBkUs31omwmDJTLFwVln7MHorI=" go.sum \
 && CGO_ENABLED=0 go build -trimpath -o /out/ filippo.io/age/cmd/age filippo.io/age/cmd/age-keygen

FROM pgvector/pgvector:1.0.0-pg18-bookworm@sha256:a4ef0e037c156e06c65a59e5633ef42cb70bf7c4008a48b2d36ebad76aa34784
# PostgreSQL itself stays at the version of the pinned image: only Debian's own packages are updated.
# gosu (a program that changes the user) goes: the containers never start as root.
RUN rm -f /etc/apt/sources.list.d/pgdg.list /usr/local/bin/gosu \
 && apt-get update && apt-get -y upgrade && rm -rf /var/lib/apt/lists/* && install -d -m 0755 /etc/optermix
COPY --from=age /out/age /out/age-keygen /usr/local/bin/
COPY --chmod=0755 deployment/self-host/postgres/optermix-backup /usr/local/bin/
# compose.yaml mounts these two over themselves; the CasaOS tile has no folder to mount them from.
COPY --chmod=0644 deployment/self-host/postgres/pg_hba.conf /etc/optermix/pg_hba.conf
COPY --chmod=0644 deployment/self-host/postgres/init/10-optermix.sql /docker-entrypoint-initdb.d/10-optermix.sql
# The backup job runs as the Hub's uid (it reads hub.key) under the name of its database role: PostgreSQL knows it
# by that name on the local socket, so it needs no password.
ARG REA_UID=10001
RUN test "$REA_UID" != 999 && useradd --no-create-home --uid "$REA_UID" --shell /usr/sbin/nologin optermix_backup \
 && install -d -o optermix_backup -g optermix_backup -m 0750 /backups && install -d -o postgres -g postgres -m 2770 /wal
LABEL org.opencontainers.image.title="OpTermix PostgreSQL"
