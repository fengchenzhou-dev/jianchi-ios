# 坚持（个人面板套壳版）

WKWebView 加载 https://muse.ai/artifacts ，首次在 App 内登录自己的 Muse 账号，
cookie 持久化。加载的是同一个空间：宝宝更新后 App 里自动新版、数据同一份。
未签名 IPA，AltStore 侧载，免费账号 7 天重签，需联网。
打包：Codemagic workflow `ios-unsigned`（mac_mini_m2）或 GitHub Actions 同名 workflow。
