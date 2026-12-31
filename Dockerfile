# syntax=docker/dockerfile:1.7

ARG UPSTREAM_REF=v0.3.0
ARG UPSTREAM_TARBALL=""

## Builder
FROM golang:1.25.1-alpine AS builder

ARG UPSTREAM_REF
ARG UPSTREAM_TARBALL
ARG UPSTREAM_COMMIT
WORKDIR /src
RUN apk add --no-cache ca-certificates wget build-base git

# Fetch source
RUN set -eux; \
    tarball="${UPSTREAM_TARBALL}"; \
    ref_path="${UPSTREAM_REF}"; \
    if [ -n "${UPSTREAM_COMMIT}" ]; then \
      test -z "${tarball}"; \
      tarball="https://codeload.github.com/treyturner/plexamp-tui/tar.gz/${UPSTREAM_COMMIT}"; \
    elif [ -z "${tarball}" ]; then \
      case "${ref_path}" in \
        refs/*) : ;; \
        */*) ref_path="refs/heads/${ref_path}" ;; \
        *) ref_path="refs/tags/${ref_path}" ;; \
      esac; \
      tarball="https://codeload.github.com/treyturner/plexamp-tui/tar.gz/${ref_path}"; \
    fi; \
    wget -O src.tar.gz "${tarball}"; \
    if [ -n "${UPSTREAM_COMMIT}" ]; then \
      gzip -dc src.tar.gz | git get-tar-commit-id > /tmp/upstream-commit; \
      test "$(cat /tmp/upstream-commit)" = "${UPSTREAM_COMMIT}"; \
    else \
      echo unverified > /tmp/upstream-commit; \
    fi

# Extract into /src/app
RUN mkdir app && tar -xzf src.tar.gz -C app --strip-components=1
WORKDIR /src/app

# go-sqlite3 requires CGO for the favorites database.
ENV CGO_ENABLED=1
RUN go build -o plexamp-tui
RUN install -Dm755 plexamp-tui /out/plexamp-tui && \
    install -Dm644 LICENSE /out/LICENSE

## Runtime
FROM alpine:3.22

RUN apk add --no-cache ca-certificates tzdata su-exec
USER root
WORKDIR /home/app

# Config location: ~/.config/plexamp-tui/config.json
VOLUME ["/home/app/.config/plexamp-tui"]

COPY --from=builder /tmp/upstream-commit /usr/share/upstream-commit
COPY --from=builder /out/plexamp-tui /usr/local/bin/plexamp-tui
COPY --from=builder /out/LICENSE /usr/share/licenses/plexamp-tui/LICENSE
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

ARG UPSTREAM_REF
ENV PUID=99 \
    PGID=100 \
    UMASK=002
LABEL org.opencontainers.image.title="plexamp-tui" \
      org.opencontainers.image.description="Terminal controller for Plexamp headless" \
      org.opencontainers.image.source="https://github.com/treyturner/plexamp-tui" \
      org.opencontainers.image.version="${UPSTREAM_REF}" \
      org.opencontainers.image.licenses="MIT"

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
