# 清理 HAPI HTTPS 本地代理配置

这篇文档用于彻底移除下面这套配置：

- 本地 `127.0.0.1:13006` HTTPS 代理
- `HAPI_API_URL=http://127.0.0.1:13006`
- `HAPI_PUBLIC_URL=https://8.155.0.58.sslip.io`
- `hapi_https_up` / `hapi_https_down` / `hapi_healthcheck`
- `~/.hapi/bin/` 里的代理脚本

适用对象：

- 当前这台本机
- 已同步过同一套配置的另一台机器，例如 `yangjiarui@192.168.31.58`

## 1. 先决定清理级别

### 1.1 只想暂时停用

只做这几步就够：

```bash
hapi_https_down
unset HAPI_API_URL
unset HAPI_PUBLIC_URL
```

这不会删除文件，只是先停掉代理、取消当前 shell 里的环境变量。

### 1.2 想彻底卸载

继续按下面完整步骤做。

## 2. 停掉正在运行的代理

如果别名还在：

```bash
hapi_https_down
```

如果别名已经没了：

```bash
~/.hapi/bin/hapi-local-proxy-down.sh
```

兜底杀进程：

```bash
pkill -f 'hapi-local-proxy.mjs' || true
pkill -f 'hapi-local-proxy.py' || true
```

确认端口已经释放：

```bash
lsof -nP -iTCP:13006 -sTCP:LISTEN
```

期望：没有输出。

## 3. 从 `~/.zshrc` 里移除配置

删除这几行：

```bash
# HAPI HTTPS local proxy
export HAPI_API_URL="http://127.0.0.1:13006"
export HAPI_PUBLIC_URL="https://8.155.0.58.sslip.io"
export CLI_API_TOKEN="..."
alias hapi_https_up="..."
alias hapi_https_down="..."
alias hapi_healthcheck="..."
```

注意：

- 如果你的 `CLI_API_TOKEN` 还被别的 HAPI 用法复用，不要盲删这一行
- 只删“为了这套 HTTPS 本地代理加上的那一段”

删除后执行：

```bash
source ~/.zshrc
```

## 4. 删除本地脚本和状态文件

如果是仓库内脚本方案：

```bash
rm -f scripts/ops/hapi-local-proxy.mjs
rm -f scripts/ops/hapi-local-proxy-up.sh
rm -f scripts/ops/hapi-local-proxy-down.sh
rm -f scripts/ops/hapi-healthcheck.sh
```

如果是同步到用户目录的脚本方案：

```bash
rm -f ~/.hapi/bin/hapi-local-proxy.mjs
rm -f ~/.hapi/bin/hapi-local-proxy.py
rm -f ~/.hapi/bin/hapi-local-proxy-up.sh
rm -f ~/.hapi/bin/hapi-local-proxy-down.sh
rm -f ~/.hapi/bin/hapi-healthcheck.sh
```

删除运行痕迹：

```bash
rm -f ~/.hapi/local-https-proxy.pid
rm -f ~/.hapi/local-https-proxy.log
```

## 5. 恢复 HAPI 默认连接方式

### 5.1 恢复到本机本地 Hub

如果你想让 `hapi` 重新默认连本机 `3006`：

```bash
export HAPI_API_URL="http://127.0.0.1:3006"
```

并写回 `~/.zshrc`。

### 5.2 恢复到 SSH 隧道

如果你想回到以前的 SSH 隧道模式：

```bash
export HAPI_API_URL="http://127.0.0.1:13006"
ssh -fN -L 13006:127.0.0.1:3006 99-aliyun
```

### 5.3 恢复到公网直连

只有在你确认本机 Bun / Node / 网络环境都没问题时才建议：

```bash
export HAPI_API_URL="https://8.155.0.58.sslip.io"
```

如果你之前就是因为 TLS 兼容问题才上的本地代理，不建议直接切回这个模式。

## 6. 验证已经清干净

### 6.1 环境变量

```bash
printenv | grep -E '^HAPI_API_URL|^HAPI_PUBLIC_URL|^CLI_API_TOKEN'
```

看结果是否符合你的目标状态。

### 6.2 别名

```bash
alias | grep -E 'hapi_https_up|hapi_https_down|hapi_healthcheck'
```

期望：没有输出。

### 6.3 文件

```bash
ls -la ~/.hapi/bin
ls -la scripts/ops
```

确认代理脚本已经删除。

### 6.4 端口

```bash
lsof -nP -iTCP:13006 -sTCP:LISTEN
```

期望：没有输出。

## 7. 清理 `192.168.31.58` 这台已同步机器

如果你也想把 `yangjiarui@192.168.31.58` 上那套一起清掉：

```bash
ssh yangjiarui@192.168.31.58
source ~/.zshrc
~/.hapi/bin/hapi-local-proxy-down.sh || true
rm -f ~/.hapi/bin/hapi-local-proxy.mjs
rm -f ~/.hapi/bin/hapi-local-proxy.py
rm -f ~/.hapi/bin/hapi-local-proxy-up.sh
rm -f ~/.hapi/bin/hapi-local-proxy-down.sh
rm -f ~/.hapi/bin/hapi-healthcheck.sh
rm -f ~/.hapi/local-https-proxy.pid
rm -f ~/.hapi/local-https-proxy.log
```

然后编辑那台机器的 `~/.zshrc`，删掉：

```bash
# HAPI HTTPS local proxy
export HAPI_API_URL="http://127.0.0.1:13006"
export HAPI_PUBLIC_URL="https://8.155.0.58.sslip.io"
export CLI_API_TOKEN="..."
alias hapi_https_up="..."
alias hapi_https_down="..."
alias hapi_healthcheck="..."
```

再执行：

```bash
source ~/.zshrc
```

## 8. 最小风险做法

如果你担心以后想恢复，建议不要立刻删仓库内文档，只删运行态配置：

1. 停代理
2. 删 `~/.zshrc` 配置块
3. 删 `~/.hapi/bin/` 里的脚本
4. 保留仓库里的文档

这样以后要重新启用，只需要重新照文档配，不需要重新回忆每一步。
