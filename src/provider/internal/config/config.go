// Package config 提供集中化环境变量配置。
package config

import (
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	coreconfig "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/config"
)

// Config 是服务端全部配置。
type Config struct {
	ListenAddr string // 监听地址，默认 ":8080"
	Driver     string // 持久层驱动：file（默认）
	DataDir    string // file 驱动的数据目录
	APIBaseURL string // API 网关基址，派生写入面鉴权上游 qtcloud-auth
	AuthOff    bool   // 关闭账号系统（仅本地联调，QTCLOUD_OPERATION_AUTH=off）
}

// AuthBase 是身份云上游基址（qtcloud-auth，写入面鉴权用）。
func (c *Config) AuthBase() string { return identity.AuthBaseURL(c.APIBaseURL) }

// Load 从环境变量加载配置，缺失时使用默认值。
func Load() *Config {
	env := coreconfig.OS()
	return &Config{
		ListenAddr: env.String("LISTEN_ADDR", ":8080"),
		Driver:     env.String("QTCLOUD_OPERATION_STORAGE", "file"),
		DataDir:    env.String("QTCLOUD_OPERATION_DATA_DIR", "./data"),
		APIBaseURL: env.BaseURL("QTCLOUD_OPERATION_API_BASE_URL", "https://api.quanttide.com"),
		AuthOff:    env.String("QTCLOUD_OPERATION_AUTH", "on") == "off",
	}
}
