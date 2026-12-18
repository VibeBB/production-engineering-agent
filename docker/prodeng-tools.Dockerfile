ARG UV_VERSION=0.14.0
ARG UV_DIGEST=sha256:63f073253f2826c7776cfd6072c08003422c4ada0ed87c7edc734ad2358f2c7f
FROM ghcr.io/astral-sh/uv:${UV_VERSION}@${UV_DIGEST} AS uv

FROM debian:13-slim@sha256:a72b4433de1cf7d6bae0c4cee74d0547f58601a643b3375f070c51600d63b6b2

ARG UV_VERSION
ARG IMAGE_REVISION
LABEL org.opencontainers.image.revision=${IMAGE_REVISION}
ENV DEBIAN_FRONTEND=noninteractive \
    UV_LINK_MODE=copy \
    UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    UV_PROJECT_ENVIRONMENT=/app/.venv \
    HOME=/tmp \
    TMPDIR=/tmp

WORKDIR /app

# apt resilience: Acquire::Retries covers single fetches, not a mirror that
# is down for minutes (archive.ubuntu.com outage killed several builds).
# Retry the whole update+install round with bounded backoff.
# procps ships `ps` so the container-audit Lynis run executes its
# process/crypto/account checks instead of aborting 84 sub-tests.
RUN for attempt in 1 2 3 4 5; do \
        apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 update \
        && apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 install -y --no-install-recommends \
            ca-certificates \
            git \
            # Ships in the digest-pinned base image; listed so apt upgrades it to
            # the security build (CVE-2026-136270, fixed in 2.41-12+deb13u6).
            libc-bin \
            libc6 \
            procps \
        && rm -rf /var/lib/apt/lists/* \
        && break; \
        [ "$attempt" = 5 ] && exit 1; \
        echo "::warning::apt update+install attempt ${attempt} failed; retrying"; \
        sleep $((attempt * 30)); \
    done

# Apply every Debian security fix published after the pinned base digest
# inside the build so the publish Trivy gate cannot trip on fixable
# findings (apt always pulls the latest published fix).
RUN for attempt in 1 2 3 4 5; do \
        apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 update \
        && apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 upgrade -y --no-install-recommends \
        && rm -rf /var/lib/apt/lists/* \
        && break; \
        [ "$attempt" = 5 ] && exit 1; \
        echo "::warning::apt update+install attempt ${attempt} failed; retrying"; \
        sleep $((attempt * 30)); \
    done

# Tighten the login.defs umask to 027 (Lynis AUTH-9328): the image has no
# interactive users, so files created at runtime stay group-readable only.
RUN printf 'UMASK 027\n' >> /etc/login.defs

COPY --from=uv /uv /uvx /usr/local/bin/
COPY pyproject.toml uv.lock .python-version README.md LICENSE ./
COPY src/ ./src/
COPY scripts/e2e_authoring.py /opt/prodeng/scripts/e2e_authoring.py
COPY examples/smart-kettle/ /opt/prodeng/examples/smart-kettle/

# The uv-managed CPython bundles pip with vendored copies of urllib3,
# msgpack, and setuptools that nothing in the image invokes — dependencies
# install via uv and the shipped venv is pip-less — so strip the payload
# instead of shipping unused vulnerable vendored packages.
RUN mkdir -p /opt/prodeng/scripts \
    && uv python install 3.14 \
    && rm -rf /opt/uv/python/bin/pip* \
              /opt/uv/python/cpython-*/bin/pip* \
              /opt/uv/python/cpython-*/lib/python3.*/site-packages/pip \
              /opt/uv/python/cpython-*/lib/python3.*/site-packages/pip-*.dist-info \
              /opt/uv/python/cpython-*/lib/python3.*/ensurepip \
              /root/.cache/uv \
    && uv sync --locked --no-default-groups \
    && chmod -R a+rX /app /opt/uv/python


# Refresh apt security fixes after the heavy dependency layers. The publish
# workflow passes a per-run cache buster so this intentionally cheap layer
# cannot reuse a stale cached apt archive state.
ARG SECURITY_UPDATE_CACHE_BUSTER=local
RUN : "${SECURITY_UPDATE_CACHE_BUSTER}" \
    && for attempt in 1 2 3 4 5; do \
        apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 update \
        && apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 upgrade -y --no-install-recommends \
        && rm -rf /var/lib/apt/lists/* \
        && break; \
        [ "$attempt" = 5 ] && exit 1; \
        echo "::warning::apt security-refresh attempt ${attempt} failed; retrying"; \
        sleep $((attempt * 30)); \
    done

ENV PATH="/app/.venv/bin:${PATH}"
USER 10001:10001

# CIS Docker DS-0026: the image is a batch CLI, not a long-running service —
# mark the absence of a probe explicitly instead of leaving it undefined.
HEALTHCHECK NONE

CMD ["python", "-m", "prodeng"]
