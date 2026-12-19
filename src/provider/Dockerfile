# 运营云 provider：多阶段构建，数据不进镜像（反馈存 OSS，见 manifests/terraform/fc.tf）。

FROM golang:1.26-alpine AS build

RUN apk add --no-cache gcc musl-dev

WORKDIR /src

ARG GOPROXY=https://goproxy.cn,direct
ENV GOPROXY=${GOPROXY}

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/server ./cmd/server

FROM alpine:3.20

RUN addgroup -S app && adduser -S -G app app
COPY --from=build /out/server /usr/local/bin/server

USER app
ENV ADDR=:8080
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/server"]
