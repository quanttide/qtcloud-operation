# 回退字体

Flutter Web 在画布渲染缺字时会到 `fonts.gstatic.com/s/` 拉回退字体；国内网络直连会失败（常见 504），中文界面缺字或一直等。这里按 Flutter 3.44.9 引擎内置的回退清单自托管所需文件，`web/flutter_bootstrap.js` 把 `fontFallbackBaseUrl` 指到 `/fonts/fallback/`，浏览器只按实际用到的字形拉对应分片。

- `notosanssc/v37/`：Noto Sans SC 分片，SIL Open Font License 1.1（见 `NOTO_SANS_SC_LICENSE.txt`）。
- `roboto/v32/`：Roboto 默认字体，Apache License 2.0（见 `ROBOTO_LICENSE.txt`）。

升级 Flutter 后引擎里的分片路径会变，要按 `$FLUTTER_ROOT/bin/cache/flutter_web_sdk/lib/_engine/engine/font_fallback_data.dart` 重新对齐；同时 `flutter build web` 要带 `--no-web-resources-cdn`，CanvasKit 也走站内 `canvaskit/`，不连 `www.gstatic.com`。
