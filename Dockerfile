FROM nginx:alpine

# Copy built Flutter Web bundle (including bundled downloads/ipo-radar-monitor-latest.apk)
COPY build/web /usr/share/nginx/html

# Copy EPMOC-standard Nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

HEALTHCHECK --interval=15s --timeout=5s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:80/health || exit 1

CMD ["nginx", "-g", "daemon off;"]
