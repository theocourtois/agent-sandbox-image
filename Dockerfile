FROM registry.k8s.io/agent-sandbox/sandboxd:v1.0.14 AS sandboxd

FROM debian:trixie-slim@sha256:ab3b3c8c5159eebfca4376430132d53c4d425f869c765ecbe47177a030da575d

ARG MISE_VERSION=v2026.12.9
ARG MISE_SHA256=36e459756b4bbd30597f8218d87accd675a1ce41fc3494d9e7bb751966cf0d03

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    MISE_DATA_DIR=/opt/mise \
    MISE_YES=1 \
    RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    DISABLE_AUTOUPDATER=1 \
    IS_SANDBOX=1 \
    HOME=/workspace \
    PATH=/opt/mise/shims:/opt/cargo/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bubblewrap build-essential ca-certificates curl fd-find file git jq less libatomic1 \
      openssh-client pkg-config procps tmux unzip xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL -o /usr/local/bin/mise "https://github.com/jdx/mise/releases/download/${MISE_VERSION}/mise-${MISE_VERSION}-linux-x64" \
 && echo "${MISE_SHA256}  /usr/local/bin/mise" | sha256sum -c - \
 && chmod 0755 /usr/local/bin/mise \
 && useradd --uid 1000 --user-group --home-dir /workspace --create-home --shell /bin/bash agent \
 && install -d -o agent -g agent /opt/mise /opt/rustup /opt/cargo \
 && printf 'export PATH=/opt/mise/shims:/opt/cargo/bin:$PATH\n' > /etc/profile.d/mise.sh

COPY mise.toml /etc/mise/config.toml
COPY --chmod=0755 bin/agent-smoke /usr/local/bin/agent-smoke
COPY --from=sandboxd /usr/local/bin/sandboxd /usr/local/bin/sandboxd

USER agent
WORKDIR /workspace

RUN --mount=type=secret,id=github_token,uid=1000 \
    export GITHUB_TOKEN="$(cat /run/secrets/github_token 2>/dev/null || true)" \
 && mise install node \
 && mise install \
 && mise reshim \
 && rm -rf /opt/mise/downloads /opt/mise/cache /opt/rustup/downloads /opt/rustup/tmp /opt/cargo/registry \
      /workspace/.cache /workspace/.npm /workspace/.local/state \
 && agent-smoke

EXPOSE 8080 9090
ENTRYPOINT ["/usr/local/bin/sandboxd", "--root-dir=/workspace", "--rest-port=8080", "--grpc-port=9090"]

LABEL org.opencontainers.image.source="https://github.com/theocourtois/agent-sandbox-image" \
      org.opencontainers.image.description="Debian sandbox image with coding agents and dev toolchains installed by mise, no credentials" \
      org.opencontainers.image.licenses="MIT"
