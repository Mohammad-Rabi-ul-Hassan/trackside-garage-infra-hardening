FROM python:3.12-alpine

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN apk upgrade --no-cache \
    && addgroup -S -g 10001 f1sec \
    && adduser -S -u 10001 -G f1sec -H -s /sbin/nologin f1app

WORKDIR /app
COPY --chown=10001:10001 app.py /app/app.py
RUN chmod 0555 /app/app.py

USER 10001:10001
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health', timeout=2)" || exit 1

ENTRYPOINT ["python", "/app/app.py"]