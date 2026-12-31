# docker-plexamp-tui

Container image for [treyturner/plexamp-tui](https://github.com/treyturner/plexamp-tui), a fork of @spiercey's terminal UI for controlling Plexamp headless players.
## Image highlights
- Build from upstream refs (tags or branches) via configurable build args (defaults to `v0.3.0`).
- Minimal Alpine runtime with a non-root user and bundled CA certificates.
- First-run authentication helper that automatically launches `plexamp-tui --auth` when no Plex token is present.
- Persistent configuration via `/home/app/.config/plexamp-tui` volume.

## Quick start
Pull a published release (replace `latest` with a version tag like `v0.3.0` as needed):

```bash
docker pull ghcr.io/treyturner/plexamp-tui:latest
# or: docker pull docker.io/treyturner/plexamp-tui:latest
```

Run the container interactively, persisting config in a named volume:

```bash
docker run --rm -it \
  -v plexamp-tui-config:/home/app/.config/plexamp-tui \
  ghcr.io/treyturner/plexamp-tui
```

or bind-mount a config directory from your host:

```bash
docker run --rm -it \
  -v "$(pwd)/config:/home/app/.config/plexamp-tui" \
  ghcr.io/treyturner/plexamp-tui
```

On the first run, the entrypoint detects a missing `plex_auth.json`, launches the authentication flow, and then starts the TUI. Subsequent runs reuse the saved credentials and go straight to the interface.

The container respects the standard `TZ` environment variable if you want to set the timezone explicitly:

```bash
docker run --rm -it \
  -e TZ=US/Central \
  -v plexamp-tui-config:/home/app/.config/plexamp-tui \
  ghcr.io/treyturner/plexamp-tui
```

You can also read-only mount your local timezone file (e.g., `/etc/localtime`) into the container if that's the intent:

```bash
docker run --rm -it \
  -v /etc/localtime:/etc/localtime:ro \
  -v "$(pwd)/config:/home/app/.config/plexamp-tui" \
  ghcr.io/treyturner/plexamp-tui
```

To pass additional flags (or more/alternate commands?), append them after the image reference:

```bash
docker run --rm ghcr.io/treyturner/plexamp-tui:v0.3.0 plexamp-tui --help
```

## Configuration reference
- config lives within `/home/app/.config/plexamp-tui` inside the container
- `plex_auth.json` stores the Plex token that is generated during authentication
- `config.json` holds runtime preferences; edit it on the host if you need to tweak options

### Runtime environment variables
- `PUID` (default `99`): container user ID used to run `plexamp-tui`. Set this to match your host user when bind-mounting.
- `PGID` (default `100`): primary group ID for the runtime user.
- `UMASK` (default `002`): file creation mask applied before launching the app.

The entrypoint recreates the runtime user/group on each start so you can override these values without rebuilding.

## Build the image locally
You can rebuild the container from source, optionally pointing at a different upstream ref or tarball:

```bash
# build with the default upstream ref (v0.3.0 at the moment)
docker build -t local/plexamp-tui .

# pin to a different upstream tag
docker build \
  --build-arg UPSTREAM_REF=v0.3.0 \
  -t local/plexamp-tui:v0.3.0 .

# build against an upstream feature branch
docker build \
  --build-arg UPSTREAM_REF=feature/my-branch \
  -t local/plexamp-tui:feature-my-branch .

# provide a custom tarball URL
docker build \
  --build-arg UPSTREAM_TARBALL=https://example.com/plexamp-tui.tar.gz \
  -t local/plexamp-tui:custom .
```

When you pass a value containing `/` (e.g., `feature/my-branch`), the build assumes it is an upstream branch and fetches `refs/heads/<value>` automatically. Prefix the ref explicitly (e.g., `refs/tags/...`) if you need to target another namespace.

The Go build enables CGO for SQLite support in the favorites database. For a
pinned build, pass `UPSTREAM_COMMIT` with the full commit SHA. The builder
fetches the archive by commit and checks the Git archive header. Custom
tarballs are for local builds and cannot be combined with a commit pin.

## Continuous integration & delivery

Pull requests, main pushes and manual builds use the Dockerfile's
`UPSTREAM_REF` unless a manual override is supplied. Use a bare tag such
as `v0.3.0`, an explicit branch like `refs/heads/main`, or a branch path
like `feature/my-branch`. CI resolves the exact upstream commit before
building one Linux amd64 image.

The [smoke test](.github/scripts/smoke.sh) checks help, launches the real
entrypoint with disposable settings, verifies the SQLite database, displays
a track from a loopback player and sends the pause key. It needs no Plex
account or outbound network. PRs and dispatches off main only run checks.

A separate job on main copies the tested index to GHCR, Docker Hub and
Forgejo. It stages `<ref>-dev-<run>.<attempt>`, verifies all three copies
and updates `<ref>-dev`. Branches keep their normalized names such as
`feature-my-branch-dev`. A branch cannot claim a release-shaped alias.

A stable GitHub release (`vX.Y.Z`) matching the tested commit automatically
refreshes its version tag with the same index. Only the newest stable
release can advance `latest`, after all three version tags agree. Manual
main builds follow the same policy. Branches and unreleased tags stop at
dev.

Rerun a failed delivery job to retry missing writes from the retained
image. If main, the upstream ref or the current candidate has changed,
use the newer run or start a fresh build.

## Troubleshooting
- Make sure your terminal is prepared for a full-screen TUI; use `docker run -it` so the container has an interactive TTY.
- If authentication fails, remove the existing `plex_auth.json` from your mounted config directory and rerun the container to trigger the login flow again.
- When bind-mounting configuration, ensure the host directory is writable by the configured UID/GID (defaults `99:100`). The entrypoint checks this and exits early with a helpful message if it cannot create files.

## Licensing
The upstream `plexamp-tui` project is licensed under MIT. Each container includes the upstream license at `/usr/share/licenses/plexamp-tui/LICENSE`; review it to understand the terms before redistributing the image.
