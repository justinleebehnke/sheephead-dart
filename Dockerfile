# The Sheephead API server (api.sheephead.club), compiled to one native binary.
#
#   docker build -t sheephead-api .
#   docker run -p 8080:8080 sheephead-api
#
# Tables are kept in /data (a Fly volume in production) so a deploy or
# restart doesn't end games in progress.

FROM dart:stable AS build
WORKDIR /app
# The whole pub workspace: the server depends on its sibling packages.
COPY . .
RUN dart pub get --enforce-lockfile
# Which build this is, reported at GET /about:
#   fly deploy --build-arg BUILD=$(git rev-parse --short HEAD)
ARG BUILD=dev
RUN dart compile exe -DBUILD="$BUILD" packages/sheephead_server/bin/server.dart -o /app/server

# A minimal runtime: just the binary and the libraries Dart needs.
FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /app/server /app/server
EXPOSE 8080
# Never add --test-mode here: it allows stacked deals and fixed seeds.
CMD ["/app/server", "--host", "0.0.0.0", "--port", "8080", "--data-dir", "/data"]
