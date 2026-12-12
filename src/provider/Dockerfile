FROM golang:1.22-alpine AS build
WORKDIR /src
COPY . .
RUN CGO_ENABLED=0 go build -o /out/server ./cmd/server

FROM alpine:3.20
COPY --from=build /out/server /usr/local/bin/server
ENV ADDR=:8080
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/server"]
