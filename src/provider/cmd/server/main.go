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
	_ "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage/oss"

	"github.com/quanttide/qtcloud-operation-provider/internal/config"
	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
	"github.com/quanttide/qtcloud-operation-provider/internal/version"
)

func main() {
	cfg := config.Load()
	if cfg.AuthOff {
		log.Printf("警告：账号系统已关闭（QTCLOUD_OPERATION_AUTH=off），写入面不鉴权，仅限本地联调")
	}

	driver := cfg.Driver
	path := cfg.DataDir
	if driver == "oss" {
		path = cfg.OSSBucket
	}
	st, err := corestorage.New(corestorage.Config{
		Driver:          driver,
		Path:            path,
		Endpoint:        cfg.OSSEndpoint,
		AccessKeyID:     cfg.OSSAccessKeyID,
		AccessKeySecret: cfg.OSSAccessKeySecret,
	})
	if err != nil {
		log.Fatalf("storage init: %v", err)
	}
	defer st.Close()

	var auth *identity.Client
	if !cfg.AuthOff {
		auth = identity.New(cfg.AuthBase())
	}

	ruleStorage := storage.NewRuleStorage(st)
	if n, err := ruleStorage.SeedDefaults(); err != nil {
		log.Printf("警告：写入默认质检规则失败：%v", err)
	} else if n > 0 {
		log.Printf("已写入 %d 条默认质检规则", n)
	}

	var judge quality.Judge
	if cfg.DeepSeekAPIKey != "" {
		judge = quality.NewDeepSeekJudge(cfg.DeepSeekAPIKey, quality.DefaultDeepSeekBaseURL, quality.DefaultDeepSeekModel)
		log.Printf("质检规则已启用：DeepSeek %s", quality.DefaultDeepSeekModel)
	} else {
		log.Printf("质检规则未启用：未配置 DEEPSEEK_API_KEY")
	}

	feedbackStore := storage.NewFeedbackStore(st)
	storyStore := storage.NewStoryStore(st)
	fh := handler.NewFeedbackHandler(feedbackStore, ruleStorage, judge, auth, cfg.AuthOff)
	sh := handler.NewStoryHandler(storyStore, ruleStorage, judge, auth, cfg.AuthOff)
	rh := handler.NewRelationHandler(storage.NewRelationStore(st), feedbackStore, storyStore, ruleStorage, judge, auth, cfg.AuthOff)
	mh := handler.NewMapHandler(storage.NewMapStore(st), storyStore, ruleStorage, judge, auth, cfg.AuthOff)
	rulesH := handler.NewRuleHandler(ruleStorage, auth, cfg.AuthOff)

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
	sh.Register(app.Mux)
	rh.Register(app.Mux)
	mh.Register(app.Mux)
	rulesH.Register(app.Mux)

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	log.Printf("qtcloud-operation-provider %s listening on %s (storage=%s)", version.Version, cfg.ListenAddr, cfg.Driver)
	if err := app.Run(ctx, cfg.ListenAddr); err != nil {
		log.Fatal(err)
	}
}
