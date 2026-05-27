# VIP Authentication Hub — Observability via Argo CD (OpenShift)

GitOps manifests to deploy on **OpenShift GitOps** (Argo CD):

| Stack | Namespace | Components |
|-------|-----------|------------|
| Logging | `logging` | ECK operator, Elasticsearch, Kibana, Route |
| Monitoring | `monitoring` | kube-prometheus (Prometheus + Alertmanager), Grafana operator, datasource + dashboard |

## Prerequisites

- OpenShift GitOps (`openshift-gitops`) running (already on your cluster).
- Cluster admin or rights to create `AppProject`, namespaces, and SCC bindings.
- Git remote Argo CD can reach (Gitea/GitLab/GitHub) **or** apply manifests from this folder with `oc apply`.
- Replace **`DOMAIN`** everywhere: default in files is `ocp4.kit.lab.com` (from your node FQDNs).

## Quick start

### 1. Push this repo to Git

```bash
cd vipah-observability-gitops
git init
git add .
git commit -m "Add VIP AH observability GitOps"
git remote add origin <YOUR_GIT_URL>
git push -u origin main
```

### 2. Edit Git URL in Argo CD apps

Update `repoURL` in every file under `argocd/apps/` (search for `REPLACE_WITH_YOUR_GIT_REPO_URL`).

### 3. Bootstrap Argo CD

From **helper** (logged in as cluster admin):

```bash
export GIT_REPO=https://github.com/YOUR_ORG/vipah-observability-gitops.git
export DOMAIN=ocp4.kit.lab.com

# Project + child applications
sed "s|REPLACE_WITH_YOUR_GIT_REPO_URL|${GIT_REPO}|g" argocd/project-vipah.yaml | oc apply -f -
oc apply -f argocd/apps/

# OpenShift: SCC for Elasticsearch (required on many OCP clusters)
oc adm policy add-scc-to-user anyuid system:serviceaccount:logging:default
```

### 4. Sync in Argo CD UI

Open **OpenShift Console → GitOps → Applications** (or Argo CD UI) and sync in order:

1. `eck-operator` (installs CRDs)
2. `elastic-stack`
3. `prometheus-operator`
4. `grafana-operator`
5. `grafana-config`

Or sync the parent app `vipah-observability` if you applied `argocd/root-application.yaml`.

### 5. DNS / hosts

Get router hostname or IP:

```bash
oc get ingresscontroller default -n openshift-ingress-operator -o jsonpath='{.status.domain}'; echo
oc get route -n openshift-ingress
```

Point (or add to `/etc/hosts`):

- `kibana.${DOMAIN}`
- `grafana.${DOMAIN}`
- `alertmanager.${DOMAIN}`

### 6. Credentials

**Kibana / Elasticsearch** (default elastic user):

```bash
oc get secret -n logging elasticsearch-es-elastic-user -o jsonpath='{.data.elastic}' | base64 -d; echo
```

**Grafana** (from Helm values): user `admin`, password `prom-operator` (change in `monitoring/helm-values/grafana-operator-values.yaml`).

## OpenShift vs VIP docs

| VIP doc (non-OCP) | This repo (OpenShift) |
|-------------------|------------------------|
| `Ingress` + `ingressClassName: nginx` | `Route` with passthrough/reencrypt |
| `kubectl` / `helm` | Argo CD `Application` + Helm source |
| nginx TLS secret | Router default cert or `edge` termination |

## Production notes

- Non-HA sizing (`count: 1`) is for lab only; use **3** Elasticsearch nodes for production.
- You already have cluster monitoring in `openshift-monitoring`; this stack is **dedicated** for Authentication Hub metrics/logs per VIP guidance.
- Optional: create `kibana-user` secret (see `logging/optional/kibana-user-secret.yaml.example`) and uncomment `auth.fileRealm` in `logging/elasticsearch.yaml`.

## Troubleshooting

```bash
oc get applications -n openshift-gitops
oc get elasticsearch,kibana,prometheus -A
oc get pvc -n logging
oc get pvc -n monitoring
oc describe pod -n logging -l elasticsearch.k8s.elastic.co/cluster-name=elasticsearch
```
