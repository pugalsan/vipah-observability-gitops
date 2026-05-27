#!/usr/bin/env bash
# Run on helper as cluster-admin after pushing git repo and setting GIT_REPO + DOMAIN.
set -euo pipefail

GIT_REPO="${GIT_REPO:?Set GIT_REPO to your git remote URL}"
DOMAIN="${DOMAIN:-ocp4.kit.lab.com}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Using GIT_REPO=${GIT_REPO} DOMAIN=${DOMAIN}"

# Substitute repo URL and domain in manifests
while IFS= read -r -d '' f; do
  dest="${TMP}/${f#${ROOT}/}"
  mkdir -p "$(dirname "$dest")"
  sed -e "s|REPLACE_WITH_YOUR_GIT_REPO_URL|${GIT_REPO}|g" \
      -e "s|ocp4\\.kit\\.lab\\.com|${DOMAIN}|g" \
      "$f" > "$dest"
done < <(find "$ROOT/argocd" "$ROOT/logging" "$ROOT/monitoring" -type f \( -name '*.yaml' -o -name '*.yml' \) -print0)

oc apply -f "${TMP}/argocd/project-vipah.yaml"
oc apply -f "${TMP}/argocd/apps/"

echo ""
echo "SCC (OpenShift — required for Elasticsearch):"
echo "  oc adm policy add-scc-to-user anyuid system:serviceaccount:logging:elastic-operator -n logging"
echo "  # After Elasticsearch CR creates pods:"
echo "  oc adm policy add-scc-to-user anyuid system:serviceaccount:logging:elasticsearch-es-default -n logging"
echo ""
echo "Open Argo CD and sync apps in wave order, or: oc patch application eck-operator -n openshift-gitops --type merge -p '{\"operation\":{\"initiatedBy\":{\"username\":\"admin\"},\"sync\":{}}}'"
echo "Routes: kibana.${DOMAIN} grafana.${DOMAIN} alertmanager.${DOMAIN}"
