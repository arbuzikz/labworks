#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

user=${1:?Вкажіть користувача Jenkins}
token=${2:?Вкажіть API-токен}

for pair in agent-1:AGENT1_SECRET agent-lint:AGENT_LINT_SECRET; do
    node=${pair%%:*}
    var=${pair#*:}
    secret=$(curl -fsS -u "$user:$token" "http://127.0.0.1:8080/computer/$node/jenkins-agent.jnlp" |
        grep -o '<argument>[0-9a-f]\{64\}</argument>' | head -n 1 | sed 's/<[^>]*>//g')
    sed -i "s/^$var=.*/$var=$secret/" .env
    echo "$node: секрет записано в $var"
done

echo "Запуск агентів: docker compose up -d jenkins-agent agent-lint"
