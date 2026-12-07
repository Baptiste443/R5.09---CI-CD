# syntax=docker/dockerfile:1
# Frontend React — build Vite puis service par Nginx

# --- Étape 1 : build ---------------------------------------------------------
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json ./
# Cache BuildKit du cache npm -> installs plus rapides entre builds.
RUN --mount=type=cache,target=/root/.npm npm install --cache /root/.npm
COPY . .
RUN npm run build

# --- Étape 2 : service statique ---------------------------------------------
FROM nginx:1.27-alpine
COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
