FROM alpine:3.20 AS build
WORKDIR /src
COPY index.html app.js styles.css ./
RUN test -s index.html && test -s app.js && test -s styles.css

FROM nginxinc/nginx-unprivileged:1.27-alpine AS runtime
COPY --from=build /src/index.html /src/app.js /src/styles.css /usr/share/nginx/html/
COPY nginx/nginx.conf /etc/nginx/nginx.conf
USER nginx
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/health || exit 1
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
