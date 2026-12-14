---
trigger: model_decision
description: "Boas práticas e padrões obrigatórios para geração, edição e revisão de manifestos Kubernetes (Deployments, Services NodePort, PodDisruptionBudgets, probes, labels padronizadas, recursos e segurança). Aplique sempre ao criar, editar ou revisar manifestos Kubernetes."
---

# Boas Práticas para Manifestos Kubernetes

Diretrizes obrigatórias para geração, edição e revisão de manifestos YAML de workloads no Kubernetes neste projeto.

---

## 1. Labels Padronizadas

1. Todos os recursos (`Deployment`, `Service`, `PodDisruptionBudget`, `ConfigMap`, etc.) e o `spec.template.metadata.labels` devem incluir as labels recomendadas do Kubernetes (`app.kubernetes.io/*`):
   - `app.kubernetes.io/name`: nome da aplicação (ex.: `orders-api`)
   - `app.kubernetes.io/instance`: instância única da aplicação (ex.: `orders-api-prod`)
   - `app.kubernetes.io/version`: versão semântica da aplicação (ex.: `1.4.2`)
   - `app.kubernetes.io/component`: papel arquitetural (ex.: `api`, `frontend`, `worker`)
   - `app.kubernetes.io/part-of`: sistema ou produto ao qual o workload pertence
   - `app.kubernetes.io/managed-by`: ferramenta de provisionamento (ex.: `kubectl`, `kustomize`, `helm`, `argocd`)
2. Em `spec.selector.matchLabels` (do `Deployment` e do `PodDisruptionBudget`) e `spec.selector` (do `Service`), utilize um subconjunto **imutável** e consistente de labels (no mínimo `app.kubernetes.io/name` e `app.kubernetes.io/instance`). Nunca inclua `app.kubernetes.io/version` em selectors.

---

## 2. Alta Disponibilidade e Réplicas (`Deployment`)

1. **Mínimo de 2 réplicas:** sempre defina `spec.replicas` explicitamente com valor **maior ou igual a `2`** (`replicas >= 2`). Nunca gere um `Deployment` com `replicas: 1` ou sem o campo `replicas`.
2. **Estratégia de atualização:** defina `spec.strategy.type: RollingUpdate` com `maxUnavailable: 0` (ou `25%`) e `maxSurge: 1` (ou `25%`), além de `revisionHistoryLimit: 5`.
3. **Distribuição entre nós:** sempre que aplicável, inclua `topologySpreadConstraints` (com `topologyKey: kubernetes.io/hostname` e `whenUnsatisfiable: ScheduleAnyway` ou `DoNotSchedule`) para evitar que todas as réplicas rodem no mesmo nó.

---

## 3. Service (`type: NodePort`) Obrigatório

1. **Sempre que criar um `Deployment`, crie também um `Service` correspondente com `spec.type: NodePort`.**
2. Nomeie as portas no container (`ports[].name`, ex.: `http`) e referencie o nome no `targetPort` do `Service`.
3. Utilize o mesmo seletor imutável (`app.kubernetes.io/name` e `app.kubernetes.io/instance`) do `Deployment`.

---

## 4. PodDisruptionBudget (`PDB`) Obrigatório

1. **Sempre que criar um `Deployment`, crie também um `PodDisruptionBudget` (`apiVersion: policy/v1`) correspondente.**
2. Defina `minAvailable` (ex.: `1` ou `50%`) ou `maxUnavailable` (ex.: `1`) de forma compatível com `spec.replicas` (com `replicas: 2`, use `minAvailable: 1` ou `maxUnavailable: 1`, nunca `minAvailable: 2`).
3. Garanta que `spec.selector.matchLabels` corresponda exatamente às labels do `Deployment`.

---

## 5. Health Checks (`readinessProbe` e `livenessProbe`)

1. **Obrigatório em todo container principal:** defina sempre **ambas** `readinessProbe` e `livenessProbe`.
2. Para aplicações com inicialização lenta, adicione também `startupProbe` para evitar reinícios prematuros pela `livenessProbe`.
3. Sempre configure explicitamente os tempos e limiares (`initialDelaySeconds`, `periodSeconds`, `timeoutSeconds`, `failureThreshold`), preferindo endpoints HTTP dedicados (ex.: `/healthz` e `/readyz`) ou checks TCP/exec quando o protocolo não for HTTP.

---

## 6. Recursos, Imagens e Segurança

1. **Requests e Limits:** sempre defina `resources.requests` e `resources.limits` (CPU e memória) em todos os containers.
2. **Imagens imutáveis:** nunca utilize a tag `:latest`. Fixe sempre uma versão específica (ex.: `1.4.2`) ou digest (`@sha256:...`) e defina `imagePullPolicy: IfNotPresent`.
3. **Hardening (`securityContext`) e Volumes:** aplique sempre o princípio do menor privilégio no pod e em todos os containers:
   - **Nunca executar como `root`:** defina `runAsNonRoot: true` e um UID/GID não-zero explícito (ex.: `runAsUser: 1000`, `runAsGroup: 1000`). Nunca utilize `runAsUser: 0`.
   - **Nunca permitir escalação de privilégios:** defina sempre `allowPrivilegeEscalation: false` e nunca utilize `privileged: true`.
   - **Sistema de arquivos e capabilities:** defina `readOnlyRootFilesystem: true`, `capabilities.drop: ["ALL"]` e `seccompProfile.type: RuntimeDefault`.
   - **Volumes somente leitura:** caso o container precise montar volumes (`volumeMounts`), configure sempre `readOnly: true`. Caso a aplicação precise escrever arquivos temporários, monte um `emptyDir` apenas para o caminho estritamente necessário.
4. **ServiceAccount:** defina `automountServiceAccountToken: false` no `PodSpec` sempre que o workload não precisar consumir a API do Kubernetes.
5. **Namespace explícito:** defina `metadata.namespace` quando o namespace do ambiente for conhecido, evitando deploys acidentais em `default`.

---

## 7. Organização dos Arquivos

- Utilize nomes de arquivos em `kebab-case`:
  - Separados por recurso: `deployment.yaml`, `service.yaml`, `pdb.yaml` (ou `<app>-deployment.yaml`, `<app>-service.yaml`, `<app>-pdb.yaml`).
  - Quando solicitado em um único arquivo, separe cada recurso com `---`.

---

## 8. Exemplo de Referência

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders-api
  namespace: production
  labels:
    app.kubernetes.io/name: orders-api
    app.kubernetes.io/instance: orders-api-prod
    app.kubernetes.io/version: "1.4.2"
    app.kubernetes.io/component: api
    app.kubernetes.io/part-of: ecommerce
    app.kubernetes.io/managed-by: kubectl
spec:
  replicas: 2
  revisionHistoryLimit: 5
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 0
      maxSurge: 1
  selector:
    matchLabels:
      app.kubernetes.io/name: orders-api
      app.kubernetes.io/instance: orders-api-prod
  template:
    metadata:
      labels:
        app.kubernetes.io/name: orders-api
        app.kubernetes.io/instance: orders-api-prod
        app.kubernetes.io/version: "1.4.2"
        app.kubernetes.io/component: api
        app.kubernetes.io/part-of: ecommerce
        app.kubernetes.io/managed-by: kubectl
    spec:
      automountServiceAccountToken: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        runAsGroup: 1000
        seccompProfile:
          type: RuntimeDefault
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: ScheduleAnyway
          labelSelector:
            matchLabels:
              app.kubernetes.io/name: orders-api
              app.kubernetes.io/instance: orders-api-prod
      containers:
        - name: orders-api
          image: ghcr.io/org/orders-api:1.4.2
          imagePullPolicy: IfNotPresent
          ports:
            - name: http
              containerPort: 8080
              protocol: TCP
          resources:
            requests:
              cpu: "100m"
              memory: "128Mi"
            limits:
              cpu: "500m"
              memory: "512Mi"
          securityContext:
            runAsNonRoot: true
            allowPrivilegeEscalation: false
            privileged: false
            readOnlyRootFilesystem: true
            capabilities:
              drop:
                - ALL
          volumeMounts:
            - name: app-config
              mountPath: /etc/app/config
              readOnly: true
          readinessProbe:
            httpGet:
              path: /readyz
              port: http
            initialDelaySeconds: 5
            periodSeconds: 10
            timeoutSeconds: 3
            failureThreshold: 3
          livenessProbe:
            httpGet:
              path: /healthz
              port: http
            initialDelaySeconds: 15
            periodSeconds: 20
            timeoutSeconds: 3
            failureThreshold: 3
      volumes:
        - name: app-config
          configMap:
            name: orders-api-config
---
apiVersion: v1
kind: Service
metadata:
  name: orders-api
  namespace: production
  labels:
    app.kubernetes.io/name: orders-api
    app.kubernetes.io/instance: orders-api-prod
    app.kubernetes.io/version: "1.4.2"
    app.kubernetes.io/component: api
    app.kubernetes.io/part-of: ecommerce
    app.kubernetes.io/managed-by: kubectl
spec:
  type: NodePort
  selector:
    app.kubernetes.io/name: orders-api
    app.kubernetes.io/instance: orders-api-prod
  ports:
    - name: http
      protocol: TCP
      port: 80
      targetPort: http
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: orders-api
  namespace: production
  labels:
    app.kubernetes.io/name: orders-api
    app.kubernetes.io/instance: orders-api-prod
    app.kubernetes.io/version: "1.4.2"
    app.kubernetes.io/component: api
    app.kubernetes.io/part-of: ecommerce
    app.kubernetes.io/managed-by: kubectl
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app.kubernetes.io/name: orders-api
      app.kubernetes.io/instance: orders-api-prod
```

---

## 9. Checklist de Validação

Antes de finalizar qualquer manifesto de workload Kubernetes, verifique:

- [ ] Labels `app.kubernetes.io/*` aplicadas de forma consistente em todos os recursos e no pod template.
- [ ] `Deployment` com `replicas >= 2` e estratégia `RollingUpdate`.
- [ ] `Service` do tipo `NodePort` criado para o `Deployment`.
- [ ] `PodDisruptionBudget` (`policy/v1`) criado com `minAvailable`/`maxUnavailable` compatível com o número de réplicas.
- [ ] `readinessProbe` e `livenessProbe` configuradas em todos os containers principais.
- [ ] `resources.requests` e `resources.limits` definidos.
- [ ] Imagem com versão fixa (sem `:latest`).
- [ ] Execução sem `root` (`runAsNonRoot: true`, UID não-zero), sem privilege escalation (`allowPrivilegeEscalation: false`, `privileged: false`) e `capabilities.drop: ["ALL"]`.
- [ ] Todos os `volumeMounts` configurados com `readOnly: true`.
