#!/usr/bin/env bash
# Calcula a versão semântica do serviço a partir de tags "<serviço>/vX.Y.Z" e Conventional Commits.
#   feat!: / BREAKING CHANGE  -> major
#   feat:                     -> minor
#   qualquer outro commit     -> patch
# Só considera commits que alteraram WORKING_DIR. Sem tag anterior, a versão inicial é 1.0.0.
# Se o HEAD já possui tag do serviço (reexecução), devolve essa mesma versão.
set -euo pipefail

: "${SERVICE:?defina SERVICE}"
: "${WORKING_DIR:?defina WORKING_DIR}"
prefix="${SERVICE}/v"

git fetch --tags --force --quiet 2>/dev/null || true

at_head=$(git tag --points-at HEAD --list "${prefix}*" | sort -V | tail -n1 || true)
if [ -n "$at_head" ]; then
  echo "${at_head#"$prefix"}"
  exit 0
fi

last=$(git tag --list "${prefix}*" --merged HEAD | sort -V | tail -n1 || true)
if [ -z "$last" ]; then
  echo "1.0.0"
  exit 0
fi

IFS=. read -r major minor patch <<<"${last#"$prefix"}"

breaking_re='^[a-z]+(\([^)]*\))?!:'
feat_re='^feat(\([^)]*\))?:'
bump=patch
while IFS= read -r -d '' message; do
  message=${message#$'\n'}   # git log separa os registros com uma quebra de linha
  subject=${message%%$'\n'*}
  if [[ $subject =~ $breaking_re ]] || grep -qE '^BREAKING[ -]CHANGE' <<<"$message"; then
    bump=major
    break
  elif [[ $subject =~ $feat_re ]]; then
    bump=minor
  fi
done < <(git log "${last}..HEAD" --format='%B%x00' -- "$WORKING_DIR")

case $bump in
  major) echo "$((major + 1)).0.0" ;;
  minor) echo "${major}.$((minor + 1)).0" ;;
  *)     echo "${major}.${minor}.$((patch + 1))" ;;
esac
