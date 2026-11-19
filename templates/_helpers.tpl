{{/*
The chart's name, or nameOverride.
*/}}
{{- define "gatling-ai-server.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
The name of every resource: fullnameOverride, or the release name followed by the chart's name, unless the release
name already contains it. Truncated to 63 characters, the longest DNS label.
*/}}
{{- define "gatling-ai-server.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
The chart's name and version, for the helm.sh/chart label.
*/}}
{{- define "gatling-ai-server.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
The labels of every resource. No app.kubernetes.io/version: the image tag, not appVersion, says which server runs.
*/}}
{{- define "gatling-ai-server.labels" -}}
helm.sh/chart: {{ include "gatling-ai-server.chart" . }}
{{ include "gatling-ai-server.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
The labels the Deployment and the Service select the pod by.
*/}}
{{- define "gatling-ai-server.selectorLabels" -}}
app.kubernetes.io/name: {{ include "gatling-ai-server.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
