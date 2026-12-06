# 遨游中文浏览器包

自有浏览器包：中文外壳配置 + 官方 Chromium Headless Shell 内核 + Noto Sans CJK SC 中文字体
+ 自带运行共享库（libs/，含 libatk/libatk-bridge/libatspi/libXcomposite/libXdamage/
libnss3 等及传递依赖，服务器无需 apt 安装，启动时经 LD_LIBRARY_PATH 加载）。
由 GitHub Actions 打包，不从源码编译 Chromium。遨游面板优先下载本仓库 Release，
失败自动回退官方 Chrome for Testing。

## 包结构
- `chrome-headless-shell-<platform>/` 官方内核（含 locales/zh-CN.pak）
- `fonts/NotoSansCJKsc-Regular.otf` 中文字体（notofonts 固定版本，SHA256 校验）
- `libs/` 自带共享库（Ubuntu 22.04 对应架构 .deb 收集，不含 glibc/libstdc++ 系统核心库）
- `shell-config.json` 中文外壳默认配置（主页/搜索引擎/质量/字体缩放）
- `VERSION.json` 内核版本与来源
- `start.sh` 本地启动脚本（中文语言参数）

## 构建
Actions 手动触发或每周自动：下载官方 Stable chrome-headless-shell（linux64/linux-arm64）
与中文字体，打包为 `aoyou-browser-<platform>.zip` + `.sha256` 发布到 Release。
