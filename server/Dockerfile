FROM dart:stable

WORKDIR /app
COPY server/coop_server.dart /app/server/coop_server.dart

EXPOSE 8080
CMD ["dart", "run", "server/coop_server.dart"]
