# macOS mpv 使用说明

本目录适用于支持 Lua 的独立版 mpv。安装后直接打开视频，或从终端执行 `mpv --idle=yes --force-window=yes` 打开空白窗口。IINA 使用独立配置。

- 右键或点击底部菜单，选择「粘贴链接并播放」。网络请求默认使用 `pan.baidu.com` 作为 User-Agent。
- 「网络加速」显示实时下载速度、缓存、解码方式和连接数。首次打开等待一秒看速度。选 4、8、16 或 32 个连接后保存并重新加载可定位的视频，恢复原位置。默认 8，遇到限流可降低并发或关闭加速。缓存已满时下载速度和活跃连接可降至零。
- 将影片和同名字幕放在一起，例如 电影.mkv 和 电影.zh.srt。也可拖入字幕，或选择「字幕 → 加载外挂字幕」。字幕目录支持 sub、subs、subtitles。
- 「播放信息」查看实际解码与性能。「视频 → 切换硬件解码」用于排查兼容问题。使用菜单退出可记忆播放位置。
- uosc 5.13.0 提供中文菜单与控制栏。thumbfast 仅预览本地视频，避免网络预览争用带宽。

## 加速边界

Lua 在打开 HTTP(S) 直链时启动本地辅助进程，探测单字节 Range。返回有效 206 后，以独立连接（自动协商 HTTP/1.1 或 HTTP/2）并行读取 4 MiB 分片，按顺序交给 mpv。默认最多排队 32 MiB，32 连接时最多 128 MiB，另计 mpv 缓存及运行开销。辅助进程只监听本机临时端口，退出播放后停止。无需常驻服务或 Go 运行环境。

不支持 Range、探测失败或打开失败时尝试直连。常见 m3u8、mpd 链接跳过代理。播放中遇到签名过期、来源限制多 IP、依赖浏览器 Cookie 或持续断流时，关闭加速并重新获取链接。跨主机重定向不转发认证头。程序不控制路由器选线，实际速度取决于服务器和多拨策略。10 MB/s 约等于 80 Mbps，需给音频及码率波动留余量。

## 维护

界面来自 https://github.com/tomasklaen/uosc ，缩略图来自 https://github.com/po5/thumbfast 。如移除 uosc，请同时恢复 mpv.conf 的 osc=yes 并移除 input.conf 的右键绑定。

在本目录重建加速器（仅开发时需要 Go）：

    cd src/accelerator
    go test -v
    go build -o ../../scripts/stream-accelerator/bin/accelerator .

测试使用本机模拟 HTTP 服务，不访问真实网盘。

## 缓冲与日志

视频缓冲使用内存。启动脚本加载后，warnings.lua 将警告、错误和致命错误追加到 ~/Library/Logs/mpv.log。应用内置的详细文件日志已停用。播放进度 watch_later/ 不纳入版本管理。
