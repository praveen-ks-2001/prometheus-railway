FROM python:3.12-slim

ARG PROM_VERSION=3.11.3
ARG PROM_PLATFORM=linux-amd64

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl tini \
    && pip install --no-cache-dir bcrypt==4.2.0 \
    && rm -rf /var/lib/apt/lists/* /root/.cache

RUN curl -fL "https://github.com/prometheus/prometheus/releases/download/v${PROM_VERSION}/prometheus-${PROM_VERSION}.${PROM_PLATFORM}.tar.gz" \
        -o /tmp/prom.tar.gz \
    && tar xzf /tmp/prom.tar.gz -C /opt \
    && mv "/opt/prometheus-${PROM_VERSION}.${PROM_PLATFORM}" /opt/prometheus \
    && rm /tmp/prom.tar.gz \
    && mkdir -p /etc/prometheus /prometheus

COPY entrypoint.sh /entrypoint.sh
COPY prometheus.default.yml /etc/prometheus/prometheus.default.yml
RUN chmod +x /entrypoint.sh

EXPOSE 9090

HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD curl -fsS -o /dev/null -w "%{http_code}" "http://127.0.0.1:${PORT:-9090}/-/healthy" \
        | grep -E "^(200|401)$" >/dev/null || exit 1

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/entrypoint.sh"]
