# syntax=docker/dockerfile:1
# Auth-service — Node.js / Express
FROM node:22-alpine

WORKDIR /app

# Cache BuildKit du cache npm -> installs plus rapides entre builds.
COPY package.json ./
RUN --mount=type=cache,target=/root/.npm npm install --omit=dev --cache /root/.npm

# Code applicatif
COPY src ./src

ENV NODE_ENV=production
EXPOSE 4000

# Healthcheck simple pour le pipeline et docker-compose
HEALTHCHECK --interval=10s --timeout=3s --retries=10 \
  CMD node -e "fetch('http://localhost:4000/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "src/index.js"]
