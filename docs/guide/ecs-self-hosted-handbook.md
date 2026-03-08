# HAPI 自建服务器运维手册（ECS 版）

更新时间：2026-03-06  
适用环境：阿里云 ECS + Caddy + HAPI Hub + 手机 Web/PWA + 本机 CLI

## 1. 推荐拓扑

- 云服务器：`8.155.0.58`
- Hub：`hapi hub --no-relay`
- Hub 监听：`127.0.0.1:3006`
- 公网入口：Caddy `https://8.155.0.58.sslip.io`
- 本机 CLI：连本地代理 `http://127.0.0.1:13006`

数据流：

1. 手机 / PWA -> `https://8.155.0.58.sslip.io` -> Caddy -> Hub
2. 本机 CLI / runner -> `http://127.0.0.1:13006` -> 本地 Node 代理 -> `https://8.155.0.58.sslip.io` -> Caddy -> Hub

这样做的意义：

- ECS 安全组只需要放 `80/443`
- 不依赖 `22` 对动态公网 IP 放行
- 互联网链路仍然是 HTTPS
- 避开本机 Bun 直连公网 HTTPS 时的 TLS 兼容问题

## 2. 当前已确认现象

本机 macOS 上：

- `openssl` 验证公网证书正常
- `Node` 访问 `https://8.155.0.58.sslip.io/health` 正常
- `Bun v1.3.9` 直连该地址可能报：
  - `unknown certificate verification error`

结论：

- ECS 的 HTTPS 入口本身是可用的
- 问题点在本机 Bun TLS 栈
- 当前最稳方案是：本地起一个 Node 代理，让 HAPI 连本地 `http://127.0.0.1:13006`

## 3. 仓库内置脚本

已落地脚本：

- `scripts/ops/hapi-local-proxy.mjs`
- `scripts/ops/hapi-local-proxy-up.sh`
- `scripts/ops/hapi-local-proxy-down.sh`
- `scripts/ops/hapi-healthcheck.sh`

如果以后想彻底移除这套配置，见 [清理 HAPI HTTPS 本地代理配置](./cleanup-hapi-https-proxy.md)。

## 4. 首次配置

### 4.1 本机环境变量

建议写进 `~/.zshrc`：

```bash
export HAPI_API_URL="http://127.0.0.1:13006"
export HAPI_PUBLIC_URL="https://8.155.0.58.sslip.io"
export CLI_API_TOKEN="your-token-here"

alias hapi_https_up="$HOME/Projects/hapi/scripts/ops/hapi-local-proxy-up.sh"
alias hapi_https_down="$HOME/Projects/hapi/scripts/ops/hapi-local-proxy-down.sh"
alias hapi_healthcheck="$HOME/Projects/hapi/scripts/ops/hapi-healthcheck.sh"
```

然后执行：

```bash
source ~/.zshrc
```

### 4.2 启动本地代理

在仓库根目录执行：

```bash
scripts/ops/hapi-local-proxy-up.sh
```

成功后应看到：

```text
local https proxy started
set HAPI_API_URL=http://127.0.0.1:13006
```

### 4.3 启动 HAPI

```bash
hapi runner status
hapi
```

## 5. 日常使用

开工：

```bash
source ~/.zshrc
hapi_https_up
hapi
```

如果需要远程新建会话：

```bash
source ~/.zshrc
hapi_https_up
hapi runner start
```

停止本地代理：

```bash
hapi_https_down
```

## 6. Shadowrocket / 代理环境注意事项

如果启用代理，至少保证：

1. `8.155.0.58.sslip.io` 走 `DIRECT`
2. `*.sslip.io` 不走 `fake-ip`
3. 不对这个域名做 HTTPS 解密 / MITM
4. DNS 解析结果仍然是 `8.155.0.58`

排查命令：

```bash
dscacheutil -q host -a name 8.155.0.58.sslip.io
```

期望输出：

```text
ip_address: 8.155.0.58
```

## 7. 一键健康检查

执行：

```bash
source ~/.zshrc
hapi_healthcheck
```

这个脚本会检查：

1. 本地 DNS
2. 本地代理 PID
3. 本地代理 `/health`
4. 公网 `/health`（通过 Node，不走 Bun）
5. 公网 `/api/auth`
6. 服务端证书摘要

## 8. ECS 侧配置基线

建议长期保持：

1. Hub 仅监听 `127.0.0.1:3006`
2. 公网入口统一走 Caddy `80/443`
3. 安全组只放 `80/443`
4. 不放行 `3006`
5. 如果不需要 SSH，`22` 可以单独按运维策略收紧

## 9. 故障排查

### 9.1 本地代理起不来

先看日志：

```bash
tail -n 80 ~/.hapi/local-https-proxy.log
```

常见原因：

- 本机没有 `node`
- `13006` 端口被占用
- `HAPI_PROXY_UPSTREAM_URL` 填错

### 9.2 `hapi` 还是连不上

检查本机当前环境：

```bash
printenv HAPI_API_URL CLI_API_TOKEN HAPI_PUBLIC_URL
```

期望：

```text
HAPI_API_URL=http://127.0.0.1:13006
HAPI_PUBLIC_URL=https://8.155.0.58.sslip.io
```

再执行：

```bash
hapi_healthcheck
```

### 9.3 手机能开，CLI 不行

通常说明：

- 公网 HTTPS 没问题
- 本地代理没启动，或 `HAPI_API_URL` 还指向别的地址

### 9.4 Bun 直连公网 HTTPS 报证书错误

这是当前已知兼容性问题。不要让本机 HAPI 直接连公网 `https://8.155.0.58.sslip.io`，改用本地代理。

## 10. 兜底方案

如果本地代理方案临时不可用，再退回 SSH 隧道：

```bash
ssh -fN -L 13006:127.0.0.1:3006 99-aliyun
export HAPI_API_URL="http://127.0.0.1:13006"
```

但默认推荐仍然是：

- 手机 / Web：公网 HTTPS
- 本机 CLI：本地 Node 代理 -> 公网 HTTPS
