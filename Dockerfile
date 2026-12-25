FROM docker.io/lidofinance/dhi-node:22.24.0-alpine3.24-dev@sha256:c1b024de9ef15e3c694cb6b27033b97e068db507d0564feff125620197d7cc26 AS deps

WORKDIR /app
COPY package.json yarn.lock ./

FROM deps AS production-deps
RUN yarn install --production --frozen-lockfile --non-interactive --ignore-scripts

FROM deps AS building
RUN yarn install --frozen-lockfile --non-interactive --ignore-scripts

COPY ./tsconfig*.json ./
COPY ./src ./src

RUN yarn build

COPY ./build-info.json ./

# Set by lidofinance/actions k8s-build-push-harbor. Local builds leave them empty,
# so build-info.json stays as copied.
ARG BUILD_VERSION=
ARG BUILD_BRANCH=
ARG BUILD_COMMIT=

RUN if [ -n "$BUILD_VERSION" ]; then sed -i "s|REPLACE_WITH_VERSION|$BUILD_VERSION|" build-info.json; fi \
  && if [ -n "$BUILD_BRANCH" ]; then sed -i "s|REPLACE_WITH_BRANCH|$BUILD_BRANCH|" build-info.json; fi \
  && if [ -n "$BUILD_COMMIT" ]; then sed -i "s|REPLACE_WITH_COMMIT|$BUILD_COMMIT|" build-info.json; fi

FROM docker.io/lidofinance/dhi-node:22.24.0-alpine3.24@sha256:75c7d3a1b82101f7b9d7d69b1c654ff5d3cd3c8be48ac660eb406966bb736cd0

WORKDIR /app
COPY --from=production-deps /app/node_modules ./node_modules
COPY --from=building /app/dist ./dist
COPY --from=building /app/build-info.json ./
COPY ./package.json ./
COPY ./scripts/entrypoint-prod.mjs ./scripts/

USER 1000:1000
EXPOSE 3000

HEALTHCHECK --interval=60s --timeout=10s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:' + (process.env.PORT || 3000) + '/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]

CMD ["node", "scripts/entrypoint-prod.mjs"]
