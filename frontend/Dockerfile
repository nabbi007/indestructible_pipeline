# syntax=docker/dockerfile:1
# ---------- Stage 1: build ----------
FROM node:20-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --include=dev
COPY . .
ENV VITE_API_BASE=""
RUN npm run build

# ---------- Stage 2: serve ----------
FROM nginx:1.29-alpine AS runtime
# Patch OS packages so the Trivy scan gate passes (Alpine base images ship with
# known-fixed CVEs in openssl/libxml2/libpng/etc. until you upgrade them).
RUN apk upgrade --no-cache
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null 2>&1 || exit 1
