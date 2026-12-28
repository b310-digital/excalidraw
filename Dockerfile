FROM --platform=${BUILDPLATFORM} node:24.24.0@sha256:2eff7bfe375e165896a9398f15ec98647a1882909c9fb31fca16dd3e1dfe3624 AS build

WORKDIR /node/app

# pnpm is provided by corepack, at the version pinned by "packageManager" in
# package.json
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN corepack enable

# only the files pnpm install needs, so the install layer below stays cached
# until dependencies change. Collected automatically so that new workspace
# packages from upstream need no change here.
FROM build AS manifests

COPY . .
RUN find . -type f ! -name package.json ! -name pnpm-lock.yaml \
    ! -name pnpm-workspace.yaml -delete \
    && find . -type d -empty -delete

FROM build AS production_buildstage

COPY --from=manifests /node/app ./

# do not ignore optional dependencies:
# Error: Cannot find module @rollup/rollup-linux-x64-gnu
#
# the pnpm store lives in a cache mount, so packages are copied (not linked)
# into node_modules
RUN --mount=type=cache,id=pnpm-store,target=/pnpm/store \
    npm_config_target_arch=${TARGETARCH} pnpm install --frozen-lockfile \
    --store-dir /pnpm/store --package-import-method copy \
    --config.fetch-timeout=600000

COPY . .


ARG NODE_ENV=production
ARG VITE_APP_STORAGE_PORT=5011
ARG VITE_APP_ROOM_PORT=5012

RUN npm_config_target_arch=${TARGETARCH} pnpm build:app:docker

# The app is deployed as a bundle, so the image contains no package.json of its
# packages and the SBOM scanner misses them. pnpm sbom writes the app and its
# runtime dependencies to a CycloneDX file, which the scanner reads from the
# image.
# excalidraw-app depends on the packages under packages/ as workspace:*
# dependencies, and pnpm sbom does not follow them for a single package. The
# filter excalidraw-app... selects the app and every workspace package it
# depends on, so their dependencies appear in the SBOM too. The examples/
# workspaces are not part of the image.
# pnpm sbom reads the licenses from the store, so the command mounts the same
# store cache as pnpm install. strip-emails.jq removes the email addresses
# from the package metadata, and fails the build if one remains.
RUN --mount=type=cache,id=pnpm-store,target=/pnpm/store \
    apt-get update \
 && apt-get install -y --no-install-recommends jq \
 && rm -rf /var/lib/apt/lists/* \
 && pnpm --filter "excalidraw-app..." sbom \
  --store-dir /pnpm/store \
  --prod \
  --sbom-format cyclonedx --sbom-spec-version 1.6 --sbom-type application \
  --out /tmp/excalidraw-app.cdx.json \
 && jq -f .github/scripts/sbom/strip-emails.jq /tmp/excalidraw-app.cdx.json \
  > /node/app/excalidraw-app.cdx.json

FROM nginx/nginx-unprivileged:1.30.9-alpine3.24-slim@sha256:68069c02fe0c6c463c156022a2f082488504adef547c2423e94e01e1d92646fd AS production

# Alpine 3.24 publishes security fixes for zlib and busybox before the base
# image contains them, so upgrade only those packages. A build cache reuses
# this layer until the base image digest changes: update the digest above to
# install a newer fix. Remove a package from the list once the base image
# contains its fix.
# The image runs as user 101 (nginx).
USER root
RUN apk upgrade --no-cache zlib busybox busybox-binsh ssl_client
USER 101

# nginx listens on NGINX_PORT (rendered from the template at container start).
# Defaults to 8080, the port of the unprivileged nginx image.
ENV NGINX_PORT=8080

# The template falls back to index.html for unknown paths, because
# react-router-dom resolves the kits routes, such as /app, in the browser.
COPY docker/default.conf.template /etc/nginx/templates/default.conf.template
COPY --from=production_buildstage /node/app/excalidraw-app/build /usr/share/nginx/html
COPY --from=production_buildstage /node/app/excalidraw-app.cdx.json /usr/share/excalidraw/

HEALTHCHECK CMD wget -q -O /dev/null http://127.0.0.1:${NGINX_PORT} || exit 1

FROM build AS development

# run as the unprivileged node user, remapped to the host user (see USER_UID/USER_GID
# in .env.default), so files created in the mounted source tree belong to the host user
ARG USER_UID=1000
ARG USER_GID=1000
RUN groupmod -o -g ${USER_GID} node \
    && usermod -o -u ${USER_UID} -g ${USER_GID} node \
    && mkdir -p /node/app/node_modules \
    && chown -R node:node /node/app /home/node
USER node
