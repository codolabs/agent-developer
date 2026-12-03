# Agent machine as a container (docs/container.md). System tools here; agy, Claude Code, logins, repos and caches live
# in the home volume (agy and claude self-update there).
FROM golang:1.27.4-bookworm AS go

FROM debian:bookworm-slim
ARG TARGETARCH
# Bootstrap version only (agy self-updates). Current one: see docs/setup.md "Agents".
ARG AGY_VERSION=1.5.16-5250855658717184
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git gnupg jq less procps python3 postgresql-client \
 && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /usr/share/keyrings/githubcli.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list \
 && curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
 && apt-get install -y --no-install-recommends gh nodejs \
 && corepack enable \
 && rm -rf /var/lib/apt/lists/*
COPY --from=go /usr/local/go /usr/local/go
COPY entrypoint.sh /usr/local/bin/agent-entrypoint

RUN useradd -m -s /bin/bash agent
USER agent
WORKDIR /home/agent
ENV PATH=/home/agent/.local/bin:/home/agent/go/bin:/usr/local/go/bin:$PATH \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN case "$TARGETARCH" in arm64) a=linux-arm/cli_linux_arm64 ;; *) a=linux-x64/cli_linux_x64 ;; esac \
 && mkdir -p ~/.local/bin ~/scratch ~/Projects \
 && curl -fsSL "https://storage.googleapis.com/antigravity-public/antigravity-cli/$AGY_VERSION/$a.tar.gz" \
      | tar -xz -C ~/.local/bin antigravity \
 && mv ~/.local/bin/antigravity ~/.local/bin/agy \
 && curl -fsSL https://claude.ai/install.sh | bash

ENTRYPOINT ["agent-entrypoint"]
CMD ["loop"]
