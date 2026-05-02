FROM prom/prometheus:v3.11.3 AS prom

FROM python:3.12-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl tini \
    && pip install --no-cache-dir bcrypt==4.2.0 \
    && rm -rf /var/lib/apt/lists/* /root/.cache

COPY --from=prom /bin/prometheus /usr/local/bin/prometheus
COPY --from=prom /bin/promtool /usr/local/bin/promtool
COPY --from=prom /usr/share/prometheus /usr/share/prometheus

RUN mkdir -p /etc/prometheus /prometheus

COPY entrypoint.sh /entrypoint.sh
COPY prometheus.default.yml /etc/prometheus/prometheus.default.yml
RUN chmod +x /entrypoint.sh

EXPOSE 9090

HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD curl -fsS -o /dev/null -w "%{http_code}" "http://127.0.0.1:${PORT:-9090}/-/healthy" \
        | grep -E "^(200|401)$" >/dev/null || exit 1

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/entrypoint.sh"]
