############
# Build stage
############
FROM node:20-alpine AS build
WORKDIR /app

# Installing deps with caching
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci

# Compile TypeScript -> dist/
COPY tsconfig.json ./
COPY src ./src
RUN npm run build

##############
# Runtime stage
##############
FROM node:20-alpine AS runtime
WORKDIR /app

ENV NODE_ENV=production \
    PORT=4000

# Create a dedicated user and logs dir
RUN addgroup -g 1001 app \
 && adduser -D -G app -u 1001 app \
 && mkdir -p /app/logs

# Only production dependencies
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --omit=dev

# Bring in compiled artifacts
COPY --from=build /app/dist ./dist

# tini for proper signal handling, curl for healthcheck
RUN apk add --no-cache tini curl \
 && chown -R app:app /app

USER app

# Persist logs (host can bind-mount to this)
VOLUME ["/app/logs"]

# Expose the API port
EXPOSE 4000

# Run the compiled app (npm start runs `node dist/app.js`)
ENTRYPOINT ["/sbin/tini","--"]
CMD ["node","dist/app.js"]
