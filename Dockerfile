# syntax=docker/dockerfile:1
#
# Evrmore Core (evrmored and evrmore-cli) from a published release.
#
# Unlike some other chains, Evrmore does not sign its releases. Each asset has a
# .sha256sum file beside it, served by the same host as the tarball, so checking
# the download against that file proves only that the transfer was not corrupted
# -- not that the release is authentic. The expected digest is therefore pinned
# here as a build argument and checked against the downloaded bytes. If upstream
# ever replaces a published artefact, this build fails instead of quietly
# producing a different node.
#
#   docker buildx build --platform linux/amd64 .
#
# The testnet pre-release ships one Linux tarball (x86_64). There is no arm64
# build, so this image cannot be made for a Raspberry Pi until upstream
# publishes one; the build stops with that message rather than guessing.

ARG DEBIAN_IMAGE=debian:bookworm-slim

FROM ${DEBIAN_IMAGE} AS fetch
ARG TARGETARCH
ARG EVRMORE_RELEASE_BASE=https://github.com/EvrmoreOrg/Evrmore/releases/download
# The release tag, the version inside the file name, and the commit the release
# was built from: all three appear in the asset name and none can be derived
# from the others (tag v2.0.0test holds files named 2.0.0test1).
ARG EVRMORE_TAG=v2.0.0test
ARG EVRMORE_VERSION=2.0.0test1
ARG EVRMORE_COMMIT=88fc8c74c
# Published digests, per architecture. An empty value means this release has no
# build for that architecture.
ARG EVRMORE_SHA256_AMD64=a71ffead53f3efb0b0f4ff889061f382b3d584d34b001e095c0e84239c548585
ARG EVRMORE_SHA256_ARM64=

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /fetch
RUN set -eu; \
    case "${TARGETARCH}" in \
        amd64) host=x86_64-linux-gnu; want="${EVRMORE_SHA256_AMD64}" ;; \
        arm64) host=aarch64-linux-gnu; want="${EVRMORE_SHA256_ARM64}" ;; \
        *) echo "No Evrmore release for ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    test -n "${want}" || { \
        echo "Evrmore ${EVRMORE_VERSION} has no ${TARGETARCH} build." >&2; \
        echo "Pass --build-arg EVRMORE_SHA256_$(echo "${TARGETARCH}" | tr a-z A-Z)=<digest> once upstream publishes one." >&2; \
        exit 1; }; \
    tarball="evrmore-${EVRMORE_VERSION}-${EVRMORE_COMMIT}-${host}.tar.gz"; \
    curl -fsSL -O "${EVRMORE_RELEASE_BASE}/${EVRMORE_TAG}/${tarball}"; \
    echo "${want}  ${tarball}" | sha256sum -c -; \
    tar -xzf "${tarball}"; \
    bin="$(dirname "$(find . -path '*/bin/evrmored' -type f | head -n1)")"; \
    test -n "${bin}" || { echo "No evrmored in ${tarball}" >&2; exit 1; }; \
    install -D -m 0755 "${bin}/evrmored" /out/usr/local/bin/evrmored; \
    install -D -m 0755 "${bin}/evrmore-cli" /out/usr/local/bin/evrmore-cli-bin

FROM ${DEBIAN_IMAGE}
ARG EVRMORE_VERSION
LABEL org.opencontainers.image.title="Evrmore Core" \
      org.opencontainers.image.version="${EVRMORE_VERSION}" \
      org.opencontainers.image.source="https://github.com/cdonnachie/evrmore-core-docker" \
      org.opencontainers.image.licenses="MIT"

RUN apt-get update \
 && apt-get install -y --no-install-recommends tini \
 && rm -rf /var/lib/apt/lists/*

COPY --from=fetch /out/ /
COPY --chmod=0755 entrypoint.sh /usr/local/bin/entrypoint.sh
# evrmore-cli is a wrapper that supplies -datadir; the real program is evrmore-cli-bin.
COPY --chmod=0755 evrmore-cli.sh /usr/local/bin/evrmore-cli

ENV EVRMORE_DATA=/data/evrmore \
    HOME=/data
# P2P and RPC, testnet then mainnet
EXPOSE 18820 18819 8820 8819
USER 1000:1000
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/entrypoint.sh"]
