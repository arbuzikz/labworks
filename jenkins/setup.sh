#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p data/jenkins_home data/agent-1 data/repo backups certs

if [ "$(stat -c %u data/jenkins_home)" != "1000" ]; then
    echo "Зміна власника data/ на UID 1000 (потрібен sudo)"
    sudo chown -R 1000:1000 data
fi

if [ ! -f .env ]; then
    cat > .env <<ENV
PROJECT_DIR=$(pwd)
DOCKER_GID=$(stat -c %g /var/run/docker.sock)
AGENT1_SECRET=
AGENT_LINT_SECRET=
SMTP_USER=
SMTP_PASSWORD=
NOTIFY_EMAIL=
ENV
    echo "Створено .env"
fi

if [ ! -f certs/jenkins.crt ]; then
    openssl req -x509 -nodes -days 365 \
        -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
        -keyout certs/jenkins.key -out certs/jenkins.crt \
        -subj "/CN=localhost" \
        -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
    echo "Створено самопідписаний сертифікат certs/jenkins.crt"
fi

echo "Готово. Далі: docker compose up -d --build jenkins-master nginx backup"
