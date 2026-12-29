# syntax=docker/dockerfile:1

FROM ghcr.io/linuxserver/baseimage-alpine:3.24

ARG BUILD_DATE
ARG VERSION
ARG MANYFOLD_VERSION
LABEL build_version="Linuxserver.io version:- ${VERSION} Build-date:- ${BUILD_DATE}"
LABEL maintainer="thespad"

ENV RAILS_ENV="production" \
    NODE_ENV="production" \
    RACK_ENV="production" \
    DOCKER_TAG=lscr.io/linuxserver/manyfold:${VERSION} \
    BUNDLE_SILENCE_ROOT_WARNING=true \
    PORT=3214 \
    RAILS_SERVE_STATIC_FILES=true \
    APP_VERSION=${MANYFOLD_VERSION} \
    HOME=/config

RUN \
  apk add --no-cache \
    alembic-libs \
    assimp-dev \
    file \
    gcompat \
    gmp \
    imagemagick \
    imagemagick-heic \
    imagemagick-jpeg \
    imagemagick-webp \
    imath \
    jemalloc \
    libarchive \
    libucontext \
    mariadb-connector-c \
    mesa-egl \
    opencascade \
    openexr-libopenexr \
    pciutils \
    postgresql16-client \
    vtk \
    yaml && \
  apk add --no-cache --virtual=build-dependencies \
    build-base \
    crane \
    git \
    grep \
    libffi-dev \
    mariadb-dev \
    nodejs \
    npm \
    postgresql-dev \
    yaml-dev && \
  apk add --no-cache --repository=http://dl-cdn.alpinelinux.org/alpine/edge/main --repository=http://dl-cdn.alpinelinux.org/alpine/edge/community --repository=http://dl-cdn.alpinelinux.org/alpine/edge/testing \
    draco \
    f3d \
    llvm23-libs && \
  echo "**** install manyfold ****" && \
  mkdir -p /app/www && \
  if [ -z ${MANYFOLD_VERSION+x} ]; then \
    MANYFOLD_VERSION=$(curl -sX GET "https://api.github.com/repos/manyfold3d/manyfold/releases/latest" \
    | jq -r '.tag_name'); \
  fi && \
  curl -sX GET "https://api.github.com/repos/manyfold3d/manyfold/git/matching-refs/tags/${MANYFOLD_VERSION}" \
    | jq -r '.[].object.sha' > /app/www/GIT_SHA && \
  curl -s -o \
    /tmp/manyfold.tar.gz -L \
    "https://github.com/manyfold3d/manyfold/archive/${MANYFOLD_VERSION}.tar.gz" && \
  tar xf \
    /tmp/manyfold.tar.gz -C \
    /app/www/ --strip-components=1 && \
  curl -sX GET "https://api.github.com/repos/manyfold3d/manyfold/releases" > /app/www/releases.json && \
  cd /app/www && \
  RUBY_VERSION=$(cat .ruby-version) && \
  ALPINE_VERSION=$(cat /etc/os-release | grep "PRETTY_NAME" | sed -E 's|.* v([0-9\.]*).*|\1|') && \
  crane export --platform linux/amd64 library/ruby:${RUBY_VERSION}-alpine${ALPINE_VERSION} - | tar -xv -C / usr/local/ && \
  npm install -g corepack && \
  corepack enable yarn && \
  yarn install && \
  gem install foreman bundler && \
  bundle config set --local deployment 'true' && \
  bundle config set --local without 'development test' && \
  bundle install && \
  touch db/schema.rb && \
  DATABASE_URL="nulldb://user:pass@localhost/db" \
  SECRET_KEY_BASE="placeholder" \
  APP_VERSION=${MANYFOLD_VERSION} \
  RAILS_ASSETS_PRECOMPILE=1 \
  bundle exec rake assets:precompile && \
  rm db/schema.rb && \
  printf "Linuxserver.io version: ${VERSION}\nBuild-date: ${BUILD_DATE}" > /build_version && \
  echo "**** cleanup ****" && \
  yarn cache clean && \
  apk del --purge \
    build-dependencies && \
  rm -rf \
    $HOME/.bundle/cache \
    $HOME/.cache \
    $HOME/.npm \
    $HOME/.yarn \
    /app/www/node_modules/ \
    /app/www/tmp/cache/ \
    /app/www/vendor/bundle/ruby/3.?.?/cache/* \
    /tmp/*

COPY root/ /

EXPOSE 3214
