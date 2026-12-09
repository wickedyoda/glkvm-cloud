# Development

The platform is a Go service with an embedded Vue 3 UI, plus a coturn container that is not
built from this repository.

## Prerequisites

| Tool | Version | Note |
|---|---|---|
| Go | 1.26 | `go.mod` declares `go 1.26.0` |
| Node.js | 22 | The UI is Vue 3 + Ant Design Vue, built with yarn |
| Docker | any recent | Only for image builds |
| `golangci-lint` | see `GOLANGCI_LINT_VERSION` in the workflow | Lints new code only, against the upstream merge base |

## Build

```bash
make ui                     # npm/yarn build into ui/dist
make build-linux-amd64      # dist/rttys-linux-amd64
make build-linux-arm64      # dist/rttys-linux-arm64
make all                    # both
```

**The UI must be built first.** `ui/embed.go` declares `//go:embed all:dist`; without
`ui/dist` the Go build fails with:

```
ui/embed.go:5:12: pattern all:dist: no matching files found
```

That is the single most common first-build failure, and the reason CI builds the frontend
before it compiles anything.

## Run locally

```bash
./dist/rttys-linux-amd64
```

Configuration comes from `RTTYS_CONF` (a YAML file). Without it, defaults apply and the
binary tries to bind its default ports as the current user — which fails at `:443` unless you
have the privilege.

For development, run it with unprivileged ports:

```bash
RTTYS_CONF=/tmp/dev.conf ./dist/rttys-linux-amd64
```

with, at minimum:

```yaml
addr-user: :8443
addr-dev: :5912
addr-dev-mtls: :5915
addr-http-proxy: :10443
password: <set-one-for-local-development>
legacy-token-access: false
```

## Tests

```bash
go build ./...
go vet ./...
go test ./...
```

Caveat worth knowing before you assume a regression: `TestRttysStress` needs a rendered
configuration and fails at setup from a plain checkout (`open : no such file or directory`)
on the base commit as well. Exclude it for a normal run:

```bash
go test -skip TestRttysStress ./...
```

The packages this repository's security work touches have ordinary unit tests:
`internal/domain/notification` (header injection, address validation, escaping) and
`internal/server` (proxy port bounds).

## Lint

```bash
golangci-lint run --new-from-rev=$(git merge-base HEAD origin/main)   # new code only
cd ui && npx eslint "src/**/*.{js,vue}"
hadolint Dockerfile
actionlint .github/workflows/*.yml
```

The `--new-from-rev` form is deliberate: the upstream tree has pre-existing lint debt, and a
full run would drown a change in unrelated findings.

## Repository layout

| Path | Contents |
|---|---|
| `cmd/glkvm-cloud/` | Entry point; `server.RunFromEnv()` |
| `internal/server/` | HTTP and TLS listeners, device channels, handlers |
| `internal/http/handler/` | API handlers: auth, devices, users, groups |
| `internal/domain/` | Business logic (accounts, notifications, ...) |
| `internal/pkg/` | Integrations: LDAP, OIDC, mail, ... |
| `xconfig/` | Configuration: YAML parsing, environment overrides, defaults |
| `ui/` | Vue 3 frontend; `dist` is embedded into the binary |
| `docker-compose/` | Deployment bundle: compose file, `.env` templates, nginx example, entrypoint, schema |
| `examples/` | Minimal, self-contained compose bundle from this fork |
| `.github/workflows/` | `docker.yml` (gates + image), `sync-upstream.yml` (nightly sync) |

## Building an image

```bash
make docker-buildx GOARCH=amd64 IMAGE_TAG=dev
```

Or directly, which is what CI does:

```bash
docker buildx build --platform linux/amd64,linux/arm64 -t glkvm-cloud:dev .
```

The Dockerfile builds the UI in a node stage, compiles a static Go binary, then installs it
into an `alpine` runtime as uid 65532 with `CAP_NET_BIND_SERVICE` set on the file and a
`HEALTHCHECK` attached.

## Contributing upstream

Fixes worth having upstream belong in a PR against `gl-inet/glkvm-cloud`, not only in this
fork. Keep such a PR cut from `upstream/main` — a branch of the fork's `main` carries the
whole squashed history and makes the diff unreadable. Fork-only machinery (the sync
workflow, the publish pipeline, the lint configuration, the Trivy baseline) should stay out
of it.
