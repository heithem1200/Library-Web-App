FROM node:22-alpine AS check
WORKDIR /site
COPY index.html app.js style.css ./
RUN node --check app.js

FROM nginx:1.29-alpine AS runtime
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=check /site/ /usr/share/nginx/html/
LABEL org.opencontainers.image.title="library-frontend"
EXPOSE 80
HEALTHCHECK --interval=5s --timeout=3s --start-period=5s --retries=12 \
  CMD wget -qO /dev/null http://127.0.0.1/ || exit 1
