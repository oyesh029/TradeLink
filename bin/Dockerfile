FROM dart:stable AS build
WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN dart pub get --offline || dart pub get

COPY lib ./lib
COPY bin ./bin
RUN dart compile exe bin/tradelink_server.dart -o /app/tradelink_server

FROM debian:bookworm-slim
RUN groupadd -r tradelink && useradd -r -g tradelink tradelink
COPY --from=build /app/tradelink_server /usr/local/bin/tradelink_server
USER tradelink

EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD ["sh", "-c", "test -x /usr/local/bin/tradelink_server"]

ENTRYPOINT ["/usr/local/bin/tradelink_server"]
