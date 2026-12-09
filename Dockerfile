FROM alpine:3.25

# Run as an unprivileged user. The web UI listens on :443 by default, so the
# binary carries CAP_NET_BIND_SERVICE instead of the container carrying root.
# The database and the generated PKI both live under /home, and the default log
# path is /var/log/rttys.log, so both trees belong to the runtime user.
RUN addgroup -g 65532 -S rttys \
 && adduser -u 65532 -S -G rttys -h /home -s /sbin/nologin rttys \
 && mkdir -p /home/database /var/log \
 && chown -R 65532:65532 /home /var/log

WORKDIR /home

ARG TARGETARCH
COPY ./dist/rttys-linux-${TARGETARCH} /usr/bin/rttys

# hadolint ignore=DL3018  # libcap is installed only to set the file capability
RUN apk add --no-cache libcap \
 && setcap cap_net_bind_service=+ep /usr/bin/rttys \
 && apk del libcap

USER 65532:65532

# The web UI is the only thing this container is for, and its port is
# configurable, so read the configured listener and fall back to the default.
# hadolint ignore=DL3025  # the probe needs a shell for the port lookup
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD port=$(sed -n 's/^addr-user:[[:space:]]*.*:\([0-9]\+\)$/\1/p' "${RTTYS_CONF:-/etc/rttys.conf}" 2>/dev/null | head -1); \
      wget -q --no-check-certificate -O /dev/null "https://127.0.0.1:${port:-443}/" || exit 1

ENTRYPOINT ["/usr/bin/rttys"]
