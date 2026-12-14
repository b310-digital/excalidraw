FROM --platform=${BUILDPLATFORM} node:24.24.0@sha256:2eff7bfe375e165896a9398f15ec98647a1882909c9fb31fca16dd3e1dfe3624 AS build

WORKDIR /node/app

# pnpm is provided by corepack, at the version pinned by "packageManager" in
# package.json
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN corepack enable

# only the files pnpm install needs, so the install layer below stays cached
# until dependencies change. Collected automatically so that new workspace
# packages from upstream need no change here.
FROM build as manifests

COPY . .
RUN find . -type f ! -name package.json ! -name pnpm-lock.yaml \
    ! -name pnpm-workspace.yaml -delete \
    && find . -type d -empty -delete

FROM build as production_buildstage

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

FROM --platform=${TARGETPLATFORM} nginx/nginx-unprivileged:1.30.9-alpine3.24-slim@sha256:169b069632fc542f6cee7a4bc7df2c50c27364faa26df14a0fbff44ea2092607 as production

# The base image contains zlib and busybox versions with CVE-2026-4738 and
# CVE-2026-140044. Alpine 3.24 publishes the fixed packages, so upgrade only
# those. Remove a package from the list once the base image contains its fix.
# The image runs as user 101 (nginx).
USER root
RUN apk upgrade --no-cache zlib busybox busybox-binsh ssl_client
USER 101

COPY --from=production_buildstage /node/app/excalidraw-app/build /usr/share/nginx/html

HEALTHCHECK CMD wget -q -O /dev/null http://127.0.0.1:8080 || exit 1

FROM build as development

# run as the unprivileged node user, remapped to the host user (see USER_UID/USER_GID
# in .env.default), so files created in the mounted source tree belong to the host user
ARG USER_UID=1000
ARG USER_GID=1000
RUN groupmod -o -g ${USER_GID} node \
    && usermod -o -u ${USER_UID} -g ${USER_GID} node \
    && mkdir -p /node/app/node_modules \
    && chown -R node:node /node/app /home/node
USER node
