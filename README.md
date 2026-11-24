# Helm Chart for Gatling AI Server

[<picture><source media="(prefers-color-scheme: dark)" srcset="https://docs.gatling.io/images/logo-gatling.svg"><img src="https://docs.gatling.io/images/logo-gatling-noir.svg" alt="Gatling" width="50%"></picture>](https://gatling.io)

This Helm chart deploys Gatling AI Server to your Kubernetes cluster: the MCP server that converts JMeter test plans
into Gatling simulations, for the AI assistants your users already work in (Claude Code, VS Code, Cursor, and
others). Users sign in with their Gatling Enterprise account. The
[Gatling AI Server documentation](https://docs.gatling.io/ai/server/) explains the server, its settings and how to
connect an AI assistant.

![Your users' AI assistant reaches Gatling AI Server in your Kubernetes cluster through your TLS ingress controller or gateway, then the chart's ClusterIP Service on port 80; in the release namespace, the server runs as a one-pod Deployment, its data folder an emptyDir, under a ServiceAccount with no API token, reads the model API key at startup from the Secret you create, beside the optional Ingress whose rules your controller reads; it sends code snippets to your model endpoint and validates tokens against Gatling's sign-in service, where users sign in from their browser](docs/architecture.png)

## Prerequisites

- A running Kubernetes cluster. The chart's manifests are checked against the API schemas of Kubernetes 1.33 to 1.37.
- [kubectl](https://kubernetes.io/docs/tasks/tools/#kubectl) and [Helm](https://helm.sh/docs/intro/) 3.8 or later, or
  Helm 4.
- An ingress controller or a Gateway API implementation that serves a hostname over TLS, as
  [Expose the server](#expose-the-server) describes.
- A Gatling Enterprise account for each user. There is nothing to register with Gatling and no Gatling Enterprise
  API token to create.
- An API key for an OpenAI-compatible model endpoint: Anthropic, OpenAI, Azure OpenAI, or a gateway of your own.

## Installation

1. Add the Gatling Helm Repository:
```sh
helm repo add gatling "https://helm.gatling.io"
```

2. Update local Helm repositories:
```sh
helm repo update
```

3. Search for Gatling charts: (Tip: Include the `--versions` flag to list all chart versions.)
```sh
helm search repo gatling
```

4. Create the Secret that holds the model endpoint's API key and the request state key, in the namespace you install
   the chart in. The chart never holds a secret value: it reads both from this Secret.
```sh
kubectl create namespace gatling
kubectl --namespace gatling create secret generic gatling-ai-server \
  --from-literal=model-api-key=<your model endpoint API key> \
  --from-literal=request-state-key="$(openssl rand -base64 32)"
```

5. Install the Helm chart: (Tip: Include the `--version <chart-version>` flag to install a specific version, and run
   `helm show values gatling/gatling-ai-server` to see every value.)
```sh
helm install gatling-ai-server gatling/gatling-ai-server --namespace gatling \
  --set server.publicBaseUrl=https://gatling-ai.example.com \
  --set server.model.baseUrl=https://api.anthropic.com/v1/ \
  --set server.model.name=claude-haiku-5-5 \
  --set secret.name=gatling-ai-server \
  --set image.tag=<version>
```

> [!IMPORTANT]
> `server.publicBaseUrl` is the https URL your users reach, served by your ingress or gateway, not the Service's
> address: the server builds its upload and download URLs and its OAuth protected resource metadata from it.

> [!WARNING]
> Pin `image.tag` to a release version in production, and upgrade on purpose. Its default, `latest`, points to the
> version Gatling published last.

6. Expose the server at `server.publicBaseUrl`, as [Expose the server](#expose-the-server) describes, then check that
   it's ready and that the MCP endpoint asks for authentication:
```sh
kubectl --namespace gatling rollout status deployment/gatling-ai-server
curl -fsS https://gatling-ai.example.com/q/health/ready
curl -i https://gatling-ai.example.com/mcp
```
The MCP endpoint answers `401 Unauthorized`, with a `WWW-Authenticate` header whose `resource_metadata` URL starts
with `server.publicBaseUrl`: if it doesn't, fix that value.

7. [Connect your AI assistant](https://docs.gatling.io/ai/server/connect/) to `<server.publicBaseUrl>/mcp`. To try a
   first conversion, this repository holds a JMeter plan, `samples/EcommApp.zip`: from a clone of the repository, ask
   your assistant:
```text
Convert samples/EcommApp.zip to a Gatling simulation.
```
That plan has no code snippet, so its conversion never calls your model endpoint, which gets only the snippets the
server can't translate by itself, such as a JSR223 script that calls a Java API (a script that only sets variables is
ported by rule). To test your model API key, convert a plan that holds one, without asking for
[caller completion](https://docs.gatling.io/ai/server/convert/#choose-who-ports-the-code-snippets): with it, your
assistant's own model ports the snippets and the key isn't used.

> [!TIP]
> Any other server setting of the [configuration reference](https://docs.gatling.io/ai/server/configuration/), such
> as the limits or JSON logs, goes in `env` or `envFrom`:
> `--set 'env[0].name=QUARKUS_LOG_CONSOLE_JSON_ENABLED' --set-string 'env[0].value=true'`.

## Values

| Value | Default | Description |
|---|---|---|
| `server.publicBaseUrl` | `""` | Required. The https URL your users' MCP clients reach the server at (`GATLING_SERVER_PUBLIC_BASE_URL`). |
| `server.model.baseUrl` | `""` | Required. The root URL of the OpenAI-compatible model endpoint (`GATLING_MODEL_ENDPOINT_BASE_URL`). |
| `server.model.name` | `""` | Required. The model's name at the provider (`GATLING_MODEL_ENDPOINT_MODEL`). |
| `secret.name` | `""` | Required. The name of the Secret you created, in the release's namespace. |
| `secret.modelApiKeyKey` | `model-api-key` | The Secret's key that holds the model endpoint's API key (`GATLING_MODEL_ENDPOINT_API_KEY`). |
| `secret.requestStateKeyKey` | `request-state-key` | The Secret's key that holds the request state key (`GATLING_MCP_REQUEST_STATE_KEY`), 32 random bytes or more in base64. Optional: without it, stateless MCP clients are asked no question. |
| `env` | `[]` | Extra environment variables of the server, as `name`/`value` or `name`/`valueFrom` entries. |
| `envFrom` | `[]` | Extra environment variables of the server, from whole ConfigMaps or Secrets. |
| `image.repository` | `gatlingcorp/gatling-ai-server` | The server's image. |
| `image.tag` | `latest` | The image's tag: pin a release version in production. |
| `image.pullPolicy` | `Always` | How to pull the image. |
| `imagePullSecrets` | `[]` | Secrets to pull the image from a private registry. |
| `ingress.enabled` | `false` | Create an Ingress. |
| `ingress.className` | `""` | The IngressClass; empty uses the cluster's default. |
| `ingress.annotations` | `{}` | The ingress controller's annotations: the timeout, body limit and buffering of [Expose the server](#expose-the-server) and, for an ALB, its scheme, listener and certificate. |
| `ingress.hosts` | `gatling-ai.example.com`, path `/` | The Ingress's hosts and paths: the host of `server.publicBaseUrl`. |
| `ingress.tls` | `[]` | The Ingress's TLS: a Secret with each host's certificate. |
| `resources` | requests `cpu: 1`, `memory: 2Gi`; limits `memory: 2Gi` | The container's resources. The JVM's heap takes 75% of the memory limit. |
| `podAnnotations`, `podLabels` | `{}` | Annotations and labels added to the pod. |
| `nodeSelector`, `tolerations`, `affinity` | `{}`, `[]`, `{}` | Where the pod is scheduled. |
| `nameOverride`, `fullnameOverride` | `""` | Override the resource names, by default the release name. |

## What the chart creates

In the release's namespace, every resource named after the release (`gatling-ai-server` for the release above):

- A Deployment of one pod, never more, with the `Recreate` strategy: the server runs on a single node, and an upgrade
  stops the old pod before it starts the new one. The pod runs as user 1001 and group 0 with a read-only root
  filesystem, no Linux capability, no privilege escalation and the `RuntimeDefault` seccomp profile, which the
  restricted Pod Security Standard admits. Kubernetes sends it traffic once `/q/health/ready` answers; there is no
  liveness probe.
- A ClusterIP Service on port 80, which forwards to the server's plain HTTP port 8080.
- A ServiceAccount with no API token: the server calls no Kubernetes API.
- An Ingress, when `ingress.enabled` is `true`.

> [!NOTE]
> On OpenShift, the default `restricted-v2` SCC assigns user IDs from the project's range and refuses the pod's fixed
> user 1001 and group 0: grant the release's ServiceAccount an SCC that allows them, such as `nonroot-v2`. Its router
> also cuts a request after 30 seconds by default: set `haproxy.router.openshift.io/timeout: 630s` on the Route that
> serves the server.

## Expose the server

Serve `server.publicBaseUrl` over TLS with the chart's Ingress (`ingress.enabled`), or route your own Gateway API
HTTPRoute or load balancer to the Service, port 80. Whatever serves it must, from the client to the server:

- **Keep a request open for at least 630 seconds.** One tool call waits up to 9 minutes 30 seconds for its conversion
  (`GATLING_SERVER_SYNC_TIMEOUT`), and the response comes at the end: set every idle, read and request timeout on the
  path, a load balancer's, an ingress controller's and a gateway's, to 630 seconds or more. If you raise
  `GATLING_SERVER_SYNC_TIMEOUT`, keep them at least 60 seconds above it.
- **Accept request bodies of at least 10 MiB**, the largest upload (`GATLING_UPLOAD_MAX_BYTES`).
- **Not buffer responses**, so that the server's answers reach the client as it sends them.
- Forward every path, `/mcp`, `/uploads`, `/downloads` and `/.well-known/oauth-protected-resource`, and leave the
  `Authorization` header untouched.

Each controller sets these its own way. Examples of `ingress.annotations`:

| Controller | Annotations |
|---|---|
| [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/) | `alb.ingress.kubernetes.io/scheme: internet-facing`, `alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS": 443}]'`, `alb.ingress.kubernetes.io/certificate-arn: <ARN of an ACM certificate for the host>`, `alb.ingress.kubernetes.io/ssl-policy: ELBSecurityPolicy-TLS13-1-2-2021-06`, `alb.ingress.kubernetes.io/target-type: ip` (the chart's Service is a ClusterIP), `alb.ingress.kubernetes.io/load-balancer-attributes: idle_timeout.timeout_seconds=630`, `alb.ingress.kubernetes.io/healthcheck-path: /q/health/ready` |
| [Ingress NGINX](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/) (retired in March 2026) | `nginx.ingress.kubernetes.io/proxy-read-timeout: "630"`, `nginx.ingress.kubernetes.io/proxy-send-timeout: "630"`, `nginx.ingress.kubernetes.io/proxy-body-size: 10m`, `nginx.ingress.kubernetes.io/proxy-buffering: "off"` |

With the AWS Load Balancer Controller, set `ingress.className` to the controller's IngressClass, usually `alb`. These
annotations give an internet-facing ALB with an HTTPS listener on port 443: without `scheme`, `listen-ports` and
`certificate-arn`, the ALB is internal, serving only clients with access to your VPC, and listens on plain HTTP.
`ssl-policy` accepts TLS 1.3 and 1.2 only, where the controller's default policy also accepts TLS 1.0 and 1.1. The
controller never reads the Secret that `ingress.tls` names: the ALB ends TLS with the ACM certificate that
`certificate-arn` names, in the cluster's region, so leave `ingress.tls` out. `target-type: ip` sends requests straight
to the pod, since the chart's Service is a ClusterIP. Once the controller has created the ALB, point the host's DNS
record at the ADDRESS that `kubectl --namespace gatling get ingress` shows.

Other controllers keep these settings outside the Ingress: Traefik in its entry points' configuration, GKE in a
BackendConfig or, behind a GKE Gateway, a GCPBackendPolicy, whose backend timeout is 30 seconds by default. The
[network requirements](https://docs.gatling.io/ai/server/network/) list everything the server needs from the network.

## Data and restarts

Each new pod starts the server empty. The chart mounts no persistent volume: the server's data folder,
`/deployments/data`, is an emptyDir, and the rest of its state is in memory. An upgrade, a `kubectl rollout restart`
or a new pod starts the server empty: the conversions in progress, the uploads, the download links and the day's
model token count are lost.

- The server reads the Secret at startup: after changing a key, run
  `kubectl --namespace gatling rollout restart deployment/gatling-ai-server`.
- An upgrade stops the old pod, then gives the new one up to 5 minutes to become ready (its startup probe). With
  `--wait`, give it the time: `helm upgrade --wait --timeout 10m`.

## Uninstallation

1. Remove the release:
```sh
helm uninstall gatling-ai-server -n gatling
```

2. Remove the Secret you created (optional):
```sh
kubectl --namespace gatling delete secret gatling-ai-server
```

3. Remove the Gatling Helm repository (optional):
```sh
helm repo remove gatling
```

## License

[Apache License 2.0](LICENSE)
