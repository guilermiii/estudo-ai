# syntax=docker/dockerfile:1

# Stage 1: Build static assets on native builder architecture
FROM --platform=$BUILDPLATFORM node:22-alpine AS builder

WORKDIR /app

# Install dependencies first for optimal layer caching
COPY package.json package-lock.json ./
RUN npm ci

# Copy source code and build production bundle
COPY . .
RUN npm run build

# Stage 2: Serve with hardened unprivileged Nginx Alpine (linux/amd64 & linux/arm64)
FROM nginxinc/nginx-unprivileged:1.27-alpine AS production

ENV TZ=America/Sao_Paulo

# Apply security updates on Alpine packages and clean default assets
USER root
RUN apk upgrade --no-cache \
  && rm -rf /usr/share/nginx/html/*

# Copy build artifacts and custom unprivileged Nginx config
COPY --from=builder --chown=101:101 /app/dist /usr/share/nginx/html
COPY --chown=101:101 nginx.conf /etc/nginx/conf.d/default.conf

# Enforce rootless execution (nginx user UID/GID 101)
USER 101:101

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:8080/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]
