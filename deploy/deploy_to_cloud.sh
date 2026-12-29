#!/bin/bash
set -euo pipefail

# CharmKey 一键部署脚本 -> 云服务器 118.25.44.163
# 用法:
#   SSH_USER=root ./deploy/deploy_to_cloud.sh
#   SSH_USER=ubuntu SSH_KEY=~/.ssh/my_key ./deploy/deploy_to_cloud.sh

SERVER_HOST="${SERVER_HOST:-118.25.44.163}"
SSH_USER="${SSH_USER:-root}"
SSH_PORT="${SSH_PORT:-22}"
SSH_KEY="${SSH_KEY:-}"
REMOTE_DIR="/opt/charmkey"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

SSH_OPTS=(-p "$SSH_PORT" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10)
if [[ -n "$SSH_KEY" ]]; then
  SSH_OPTS+=(-i "$SSH_KEY")
fi

echo "🚀 部署 CharmKey 服务端至 ${SSH_USER}@${SERVER_HOST}:${REMOTE_DIR} ..."

ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SERVER_HOST}" "sudo mkdir -p ${REMOTE_DIR}/server/data ${REMOTE_DIR}/web-preview && sudo chown -R ${SSH_USER}:${SSH_USER} ${REMOTE_DIR}"

rsync -avz --delete \
  --exclude 'data/' \
  --exclude 'releases/' \
  --exclude '.env' \
  -e "ssh ${SSH_OPTS[*]}" \
  "${PROJECT_DIR}/server/" "${SSH_USER}@${SERVER_HOST}:${REMOTE_DIR}/server/"

rsync -avz --delete \
  -e "ssh ${SSH_OPTS[*]}" \
  "${PROJECT_DIR}/web-preview/" "${SSH_USER}@${SERVER_HOST}:${REMOTE_DIR}/web-preview/"

scp -P "$SSH_PORT" ${SSH_KEY:+-i "$SSH_KEY"} \
  "${SCRIPT_DIR}/charmkey.service" "${SSH_USER}@${SERVER_HOST}:/tmp/charmkey.service"

ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SERVER_HOST}" bash -s <<'REMOTE_EOF'
set -euo pipefail

if ! command -v node >/dev/null 2>&1; then
  echo "📦 安装 Node.js 22 LTS..."
  if command -v apt-get >/dev/null 2>&1; then
    curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
    sudo apt-get install -y nodejs
  elif command -v yum >/dev/null 2>&1 || command -v dnf >/dev/null 2>&1; then
    curl -fsSL https://rpm.nodesource.com/setup_22.x | sudo -E bash -
    sudo yum install -y nodejs || sudo dnf install -y nodejs
  fi
fi

if [[ ! -f /opt/charmkey/server/.env ]]; then
  cp /opt/charmkey/server/.env.example /opt/charmkey/server/.env
fi

sudo mv /tmp/charmkey.service /etc/systemd/system/charmkey.service
sudo systemctl daemon-reload
sudo systemctl enable charmkey
sudo systemctl restart charmkey

# 放行 8787 端口（如启用了 ufw / firewalld）
if command -v ufw >/dev/null 2>&1 && sudo ufw status | grep -q "Status: active"; then
  sudo ufw allow 8787/tcp || true
elif command -v firewall-cmd >/dev/null 2>&1 && sudo systemctl is-active --quiet firewalld; then
  sudo firewall-cmd --permanent --add-port=8787/tcp || true
  sudo firewall-cmd --reload || true
fi

sleep 1
curl -sS http://127.0.0.1:8787/api/v1/health
echo ""
REMOTE_EOF

echo ""
echo "✅ 云端部署完成！访问地址：http://${SERVER_HOST}:8787"
echo "⚠️  如使用腾讯云轻量/CVM，请确认控制台「防火墙/安全组」已放行 TCP 8787 端口。"
