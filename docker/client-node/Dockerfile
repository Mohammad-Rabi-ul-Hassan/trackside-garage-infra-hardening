FROM alpine:3.21

RUN apk upgrade --no-cache \
    && apk add --no-cache curl netcat-openbsd \
    && addgroup -S -g 10002 f1client \
    && adduser -S -u 10002 -G f1client -H -s /sbin/nologin f1client

USER 10002:10002
ENTRYPOINT ["sleep", "infinity"]