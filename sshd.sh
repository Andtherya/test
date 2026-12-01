
#!/usr/bin/env bash
#
# ============================================================
#  Go SSH Server + Cloudflare Tunnel 一键启动脚本
# ============================================================
#
# 【功能】
#   在无 root 权限、没有公网入站端口的 Linux 容器中运行 SSH 服务，
#   通过 Cloudflare Tunnel 将 SSH 流量转发到本地 127.0.0.1。
#
# 【运行条件】
#   1. Linux amd64 或 arm64。
#   2. 普通用户权限即可，不需要 root 或 sudo。
#   3. 容器可以访问外网下载文件，并允许建立出站连接。
#   4. 已在 Cloudflare Zero Trust 创建固定 Tunnel。
#
# 【必需环境变量】
#   TUNNEL_TOKEN  Cloudflare Tunnel Token
#   SSH_PASSWORD  SSH 登录密码
#
# 【可选环境变量】
#   SSH_PORT      SSH 本地监听端口，默认 2222
#
# 【Cloudflare 配置】
#   在 Zero Trust -> Networks -> Tunnels 中配置 Public Hostname：
#
#   Hostname: ssh.example.com
#   Service:  ssh://127.0.0.1:2222
#
#   将 ssh.example.com 替换为自己的域名。
#
# 【一键运行】
#   TUNNEL_TOKEN='你的TunnelToken' \
#   SSH_PASSWORD='你的SSH密码' \
#   bash -c "$(curl -fsSL https://你的脚本地址/install.sh)"
#
# 【SSH 登录】
#   SSH 用户名就是运行本脚本的 Linux 用户名。
#
#   通过 Cloudflare Access 客户端连接：
#   ssh -o ProxyCommand="cloudflared access ssh --hostname %h" \
#       用户名@ssh.example.com
#
# 【安全说明】
#   1. SSH 密码以 bcrypt hash 保存，不保存明文密码。
#   2. SSH 服务仅监听本地 127.0.0.1，不直接暴露公网。
#   3. 本脚本使用密码认证，不配置 SSH 公钥。
#   4. SSH 服务不支持 SFTP、SCP、端口转发等功能。
#   5. 请使用足够强的 SSH_PASSWORD，并妥善保管 Tunnel Token。
#
# ============================================================

set -Eeuo pipefail

: "${TUNNEL_TOKEN:?请设置 TUNNEL_TOKEN}"
: "${SSH_PASSWORD:?请设置 SSH_PASSWORD}"

SSH_PORT="${SSH_PORT:-2222}"

BASE="$HOME/.local/share/go-ssh-tunnel"
BIN="$BASE/bin"
CONF="$BASE/config"

mkdir -p "$BIN" "$CONF"
chmod 700 "$BASE" "$CONF"

ARCH="$(uname -m)"

case "$ARCH" in
  x86_64|amd64)
    SSH_URL="https://gitlab.com/rtwera-group/rtwera-project/-/raw/main/go-ssh-server-linux-amd64"
    CF_URL="https://gitlab.com/rtwera-group/rtwera-project/-/raw/main/cloudflared-amd64"
    ;;
  aarch64|arm64)
    SSH_URL="https://gitlab.com/rtwera-group/rtwera-project/-/raw/main/go-ssh-server-linux-arm64"
    CF_URL="https://gitlab.com/rtwera-group/rtwera-project/-/raw/main/cloudflared-arm64"
    ;;
  *)
    echo "不支持的系统架构: $ARCH" >&2
    exit 1
    ;;
esac

download() {
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 "$1" -o "$2"
  elif command -v wget >/dev/null 2>&1; then
    wget -O "$2" "$1"
  else
    echo "需要 curl 或 wget" >&2
    exit 1
  fi
}

echo "[1/4] 下载 SSH Server..."
download "$SSH_URL" "$BIN/go-ssh-server"

echo "[2/4] 下载 Cloudflared..."
download "$CF_URL" "$BIN/cloudflared"

chmod 700 "$BIN/go-ssh-server" "$BIN/cloudflared"

SSH="$BIN/go-ssh-server"
CF="$BIN/cloudflared"

echo "[3/4] 设置 SSH 密码..."
SSH_NEW_PASSWORD="$SSH_PASSWORD" "$SSH" -set-password
unset SSH_PASSWORD

echo "[4/4] 启动 SSH Server 和 Cloudflare Tunnel..."

# 使用不存在的 authorized_keys 路径，避免启用已有公钥认证
"$SSH" \
  -addr "127.0.0.1:$SSH_PORT" \
  -authorized-keys "$CONF/password-only-authorized-keys" \
  -password-auth &
SSH_PID=$!

cleanup() {
  echo "正在停止服务..."
  kill "$SSH_PID" 2>/dev/null || true
  wait "$SSH_PID" 2>/dev/null || true
}

trap cleanup EXIT INT TERM

"$CF" tunnel --no-autoupdate run --token "$TUNNEL_TOKEN" &
CF_PID=$!

unset TUNNEL_TOKEN

wait -n "$SSH_PID" "$CF_PID"
