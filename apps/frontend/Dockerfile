FROM nginxinc/nginx-unprivileged:1.27-alpine AS runtime
COPY index.html app.js styles.css /usr/share/nginx/html/
COPY nginx/nginx.conf /etc/nginx/nginx.conf
USER nginx
EXPOSE 8080
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
