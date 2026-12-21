{{flutter_js}}
{{flutter_build_config}}

// 回退字体走站内自托管：Flutter 默认去 fonts.gstatic.com 拉 Roboto / Noto Sans SC，
// 国内网络会失败（常见 504），中文界面缺字或一直等。
_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}}
  },
  config: {
    fontFallbackBaseUrl: "/fonts/fallback/",
  },
});
