# OpTermix Hub (M07 gateway, M08 Hub, renamed in M09): web app + Hub + its own herdr-core
# (container-owned terminals).
# Build from the repository root: docker build -f deployment/self-host/Dockerfile .
# Base images are version-pinned; the Linux core is fetched and SHA-256-checked.

FROM node:22.23.5-bookworm-slim@sha256:be979e5523c76fa4d5ca4ebd3099078f220aa47ec39c48ad5b5df9314debd6eb AS web
WORKDIR /src/web
COPY web/package.json web/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY web/ ./
RUN npx ng build --configuration production

FROM rust:1.95.0-slim-bookworm@sha256:d7482085ff5b415f84dba5647ae71606650bdef00db7aeb69f4b3d170c3e4082 AS gateway
RUN apt-get update && apt-get install -y --no-install-recommends gcc libc6-dev pkg-config && rm -rf /var/lib/apt/lists/*
WORKDIR /src
# The gateway embeds the desktop's registry, Files script and core minimum at build time.
COPY defaults/programs.json defaults/programs.json
COPY defaults/mods/files/ops.js defaults/mods/files/ops.js
COPY distribution/core-version distribution/core-version
COPY protocol/optermix-protocol/ protocol/optermix-protocol/
COPY gateway/ gateway/
RUN cd gateway && cargo build --release --locked

FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e AS core
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL --retry 3 -o /tmp/core.tar.gz https://releases.herdr.dev/core/0.1.23/herdr-core-linux-x86_64.tar.gz \
 && echo "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d  /tmp/core.tar.gz" | sha256sum -c \
 && mkdir /core && tar -xzf /tmp/core.tar.gz -C /core --no-same-owner \
 && echo "10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee  /core/herdr-core" | sha256sum -c

FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e
# What terminals and the Files/Git operations need inside the container; no compilers, no sudo.
# SEC-12 (#104): bookworm's security updates on top of the pinned base (a base image lags them);
# the image scan (scripts/image-scan) fails on any finding with a bookworm fix left in.
RUN apt-get update && apt-get -y upgrade && apt-get install -y --no-install-recommends bash git openssh-client ca-certificates procps less vim-tiny locales \
 && sed -i 's/^# *\(en_US.UTF-8\)/\1/' /etc/locale.gen && locale-gen && rm -rf /var/lib/apt/lists/*
ARG REA_UID=10001
RUN useradd --create-home --uid "${REA_UID}" --shell /bin/bash rea && install -d -o rea -g rea -m 0700 /data /workspace /run/rea
COPY --from=core /core/herdr-core /opt/optermix/core/herdr-core
COPY --from=core /core/LICENSE /core/THIRD-PARTY-NOTICES /opt/optermix/core/
RUN ln -s herdr-core /opt/optermix/core/hc
COPY --from=gateway /src/gateway/target/release/optermix-hub /opt/optermix/optermix-hub
COPY --from=web /src/web/dist/web/browser /opt/optermix/web
COPY LICENSE NOTICE.md /opt/optermix/
# 0.8.0 paths as links for one release (M09 M6): a backup.sh, runbook or override that still runs
# the 0.8.0 program path keeps working. Nothing else lives under the old folder.
RUN install -d /opt/herdr-rea/core \
 && ln -s /opt/optermix/optermix-hub /opt/herdr-rea/herdr-rea-gateway \
 && ln -s /opt/optermix/core/hc /opt/herdr-rea/core/hc \
 && ln -s /opt/optermix/core/herdr-core /opt/herdr-rea/core/herdr-core
LABEL org.opencontainers.image.title="OpTermix Hub"
# The shell a terminal starts (herdr-core reads SHELL; without it, /bin/sh is dash: no history,
# no Up arrow) and the one agents start in, as on a desktop: the user's login shell, bash.
ENV LANG=en_US.UTF-8 \
    SHELL=/bin/bash \
    PATH=/opt/optermix/core:/usr/local/bin:/usr/bin:/bin \
    XDG_RUNTIME_DIR=/run/rea \
    REA_GW_BIND=0.0.0.0:8787 \
    REA_GW_DATA=/data \
    REA_GW_WEB=/opt/optermix/web \
    REA_GW_HC=/opt/optermix/core/hc \
    REA_GW_ROOTS=/workspace
USER rea
WORKDIR /workspace
EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 CMD ["/opt/optermix/optermix-hub", "healthcheck"]
STOPSIGNAL SIGTERM
ENTRYPOINT ["/opt/optermix/optermix-hub"]
