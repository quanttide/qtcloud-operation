// Command server 是量潮产品运营云的服务端入口。
package main

import (
	"context"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"

	identity "github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/server"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/config"
	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/store"
	"github.com/quanttide/qtcloud-operation-provider/internal/version"
)

func main() {
	cfg := config.Load()

	st, err := corestorage.New(corestorage.Config{Driver: cfg.Driver, Path: cfg.DataDir})
	if err != nil {
		log.Fatalf("storage init: %v", err)
	}
	defer st.Close()

	var auth *identity.Client
	if !cfg.AuthOff {
		auth = identity.New(cfg.AuthBase())
	}

	fh := handler.NewFeedbackHandler(store.NewFeedbackStore(st), auth, cfg.AuthOff)

	app := server.New()
	cors := httpx.CORS{} // 来源为空时回显任意 Origin（lite 与服务不同源）
	app.Use(cors.Middleware)
	app.Healthz(func() map[string]any {
		return map[string]any{"status": "ok", "version": version.Version}
	})
	app.Handle("GET /", func(w http.ResponseWriter, _ *http.Request) {
		httpx.WriteJSON(w, http.StatusOK, map[string]string{
			"service": "qtcloud-operation-provider",
			"version": version.Version,
		})
	})
	fh.Register(app.Mux)

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	log.Printf("qtcloud-operation-provider %s listening on %s (storage=%s)", version.Version, cfg.ListenAddr, cfg.Driver)
	if err := app.Run(ctx, cfg.ListenAddr); err != nil {
		log.Fatal(err)
	}
}
