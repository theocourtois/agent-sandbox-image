# agent-sandbox-image

Public Debian image for [agent-sandbox](https://github.com/kubernetes-sigs/agent-sandbox) sandboxes running under gVisor. Every tool is pinned in [`mise.toml`](mise.toml), which is installed as the system mise config (`/etc/mise/config.toml`).

The image contains no credentials.

```
ghcr.io/theocourtois/agent-sandbox-image:latest
```

## Contents

| Group | Tools |
| --- | --- |
| Coding agents (mise) | claude, codex, agy (Antigravity CLI), pi, dsh (DeepSeek Harness) |
| Dev toolchains (mise) | node, bun, deno, uv, python, go, rust (minimal + clippy, rustfmt) |
| Agent tools (mise) | gh, rg |
| Agent tools (apt) | bubblewrap, libatomic1, tmux, git, jq, fd-find, openssh-client, procps |
| Build (apt) | build-essential, pkg-config |
| Runtime | sandboxd v1.0.14 as entrypoint (REST 8080, gRPC 9090) |

Layout:

- `HOME=/workspace`; mount a volume there.
- Runs as user `agent`, uid 1000.
- Tools are reached through `/opt/mise/shims`, which is on `PATH`.
- `RUSTUP_HOME=/opt/rustup`, `CARGO_HOME=/opt/cargo`. These directories are writable by `agent`, so `cargo install` and `mise install` work at runtime.

## Credentials

Inject credentials at runtime only, for example from a Kubernetes Secret with `envFrom`:

| Variable | Used by |
| --- | --- |
| `ANTHROPIC_API_KEY` | claude |
| `OPENAI_API_KEY` | codex |
| `GEMINI_API_KEY` | agy |
| `DEEPSEEK_API_KEY` | dsh, pi |
| `GH_TOKEN` | gh, git over https |

## Running agents inside gVisor

The sandbox is the isolation boundary, so turn the agents' own sandboxes off:

```sh
claude -p "..." --output-format json --dangerously-skip-permissions
codex exec --sandbox danger-full-access "..."
```

`IS_SANDBOX=1` is set so that Claude Code accepts `--dangerously-skip-permissions` as a non-root user. `DISABLE_AUTOUPDATER=1` keeps the pinned version.

## Build

```sh
gh auth token > /tmp/gh_token
docker buildx build --platform linux/amd64 --secret id=github_token,src=/tmp/gh_token -t agent-sandbox-image:dev .
docker run --rm --entrypoint agent-smoke agent-sandbox-image:dev
```

The token is only used to avoid GitHub API rate limits while mise downloads tools. It is mounted as a build secret and never stored in a layer.

CI builds `linux/amd64` on every push to `main`, rebuilds weekly to pick up Debian updates, and pushes these tags: the commit sha, the date, and `latest`.

To upgrade a tool, bump its version in `mise.toml`.
