{{/*
Expand the name of the chart.
*/}}
{{- define "phc.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "phc.fullname" -}}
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
Create chart name and version as used by the chart label.
*/}}
{{- define "phc.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "phc.labels" -}}
helm.sh/chart: {{ include "phc.chart" . }}
{{ include "phc.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "phc.selectorLabels" -}}
app.kubernetes.io/name: {{ include "phc.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "phc.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "phc.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the configuration variables
*/}}
{{- define "phc.global.configuration" -}}
{{- range $service, $config := .Values.global.configuration }}
- name: {{ $service | upper }}_HOST
  value: {{ $config.host | quote }}
- name: {{ $service | upper }}_API_PORT
  value: {{ $config.api | default "80" | quote }}
{{- end }}
{{- end }}

{{/*
Create the secrets variable
*/}}
{{- define "phc.global.secrets" -}}
# **********************
# Application Secrets
# **********************
- name: AES_KEY
  valueFrom:
    secretKeyRef:
      name: phc-secrets
      key: AES_KEY
# **********************
# Captcha Services
# **********************
# Altcha
- name: ALTCHA_HMAC_KEY
  valueFrom:
    secretKeyRef:
      name: phc-secrets
      key: HMAC_KEY
{{- end }}

{{/*
Shahkar (Farabom) credentials for the services deployment.
*/}}
{{- define "phc.shahkar.secrets" -}}
{{- with .Values.global.secrets.shahkar }}
# **********************
# Shahkar Inquiry
# **********************
{{- range $key, $value := dict "SHAHKAR_APP_KEY" .appKey "SHAHKAR_APP_SECRET" .appSecret "SHAHKAR_DEVICE_ID" .deviceId "SHAHKAR_TOKEN_ID" .tokenId "SHAHKAR_HASH_KEY" .hashKey }}
- name: {{ $key }}
  value: {{ $value | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Firebase Cloud Messaging service account for the services deployment.
*/}}
{{- define "phc.fcm.secrets" -}}
{{- if (.Values.global.secrets.fcm).serviceAccount }}
# **********************
# Firebase Cloud Messaging
# **********************
- name: FCM_SERVICE_ACCOUNT
  valueFrom:
    secretKeyRef:
      name: phc-secrets
      key: FCM_SERVICE_ACCOUNT
{{- end }}
{{- end }}

{{/*
Database of the AI chatbot's document library (PostgreSQL + pgvector), services deployment only.
Values: global.environments.rag and global.secrets.rag (see values.yaml). Renders nothing while rag.host is empty.
*/}}
{{- define "phc.rag.environments" -}}
{{- $rag := .Values.global.environments.rag | default dict }}
{{- if $rag.host }}
- name: RAG_POSTGRES_HOST
  value: {{ $rag.host | quote }}
- name: RAG_POSTGRES_PORT
  value: {{ $rag.port | default "5432" | quote }}
- name: RAG_POSTGRES_DB
  value: {{ $rag.db | default "rag" | quote }}
- name: RAG_POSTGRES_USER
  value: {{ $rag.user | default "rag" | quote }}
- name: RAG_POSTGRES_SSL
  value: {{ $rag.ssl | default false | quote }}
- name: RAG_POSTGRES_PASSWORD
  {{- with (.Values.global.secrets.rag | default dict).existingSecret }}
  valueFrom:
    secretKeyRef:
      name: {{ . | quote }}
      key: password
      optional: true
  {{- else }}
  value: ""
  {{- end }}
- name: AI_KB_ENABLED
  value: {{ $rag.kbEnabled | default false | quote }}
- name: AI_KB_INCLUDE_INACTIVE
  value: {{ $rag.kbIncludeInactive | default false | quote }}
- name: AI_KB_TOP_K
  value: {{ $rag.kbTopK | default "4" | quote }}
{{- end }}
{{- end }}

{{/*
Behdasht SSO configuration for the services deployment.
*/}}
{{- define "phc.behdashtSso.environments" -}}
{{- $config := .Values.global.environments.behdashtSso }}
{{- $secretName := .Values.global.secrets.behdashtSso.existingSecret }}
- name: BEHDASHT_SSO_BASE_URL
  value: {{ $config.baseUrl | quote }}
- name: BEHDASHT_SSO_CLIENT_ID
  value: {{ $config.clientId | quote }}
- name: BEHDASHT_SSO_REDIRECT_URI
  value: {{ $config.redirectUri | quote }}
- name: BEHDASHT_SSO_LEGAL_CLIENT_ID
  value: {{ $config.legalClientId | quote }}
- name: BEHDASHT_SSO_LEGAL_REDIRECT_URI
  value: {{ $config.legalRedirectUri | quote }}
- name: BEHDASHT_SSO_MOCK
  value: {{ $config.mock | quote }}
{{- range $key := list "BEHDASHT_SSO_CLIENT_SECRET" "BEHDASHT_SSO_LEGAL_CLIENT_SECRET" }}
- name: {{ $key }}
  {{- if $secretName }}
  valueFrom:
    secretKeyRef:
      name: {{ $secretName | quote }}
      key: {{ $key }}
      optional: true
  {{- else }}
  value: ""
  {{- end }}
{{- end }}
{{- end }}

{{/*
Create the environments variable
*/}}
{{- define "phc.global.environments" -}}
- name: APP_VERSION
  value: {{ .Values.global.image.tag | quote }}
# **********************
# Global Configuration
# **********************
- name: NODE_ENV
  value: {{ .Values.global.environments.nodeEnv | default "develop" | quote }}
- name: DEBUG
  value: {{ .Values.global.environments.debug | default "clt:*" | quote }}
- name: TIMEOUT
  value: {{ .Values.global.environments.timeout | default "90000" | quote }}
- name: GRAPHQL_MUTATION_SUPPORT
  value: {{ .Values.global.environments.graphqlMutationSupport | quote }}
{{- with .Values.global.environments.livekit }}
- name: LIVEKIT_URL
  value: {{ .url | quote }}
- name: LIVEKIT_API_KEY
  value: {{ .apiKey | quote }}
- name: LIVEKIT_API_SECRET
  value: {{ .apiSecret | quote }}
{{- end }}
# **********************
# Internationalization
# **********************
- name: LOCALE
  value: {{ .Values.global.environments.locale | default "fa" | quote }}
- name: REGION
  value: {{ .Values.global.environments.region | default "IR" | quote }}
- name: TZ
  value: {{ .Values.global.environments.tz | default "Asia/Tehran" | quote }}
# *****************************
# Messaging Config
# *****************************
# Kavenegar
- name: KAVENEGAR_SENDERS
  value: {{ .Values.global.environments.kavenegar.senders | quote }}
- name: KAVENEGAR_API_KEY
  value: {{ .Values.global.environments.kavenegar.apiKey | quote }}
# Melipayamak
- name: MELIPAYAMAK_USER
  value: {{ .Values.global.environments.melipayamak.user | quote }}
- name: MELIPAYAMAK_PASS
  value: {{ .Values.global.environments.melipayamak.pass | quote }}
- name: MELIPAYAMAK_FROM
  value: {{ .Values.global.environments.melipayamak.from | quote }}
{{- if .Values.global.environments.ai }}
# **********************
# AI Config
# **********************
- name: RAHSA_BASE_URL
  value: {{ .Values.global.environments.ai.baseUrl | default "https://rahsa.ifsh-kmu.ir" | quote }}
{{- end }}
{{- if .Values.global.environments.hai }}
# **********************
# HAI API
# **********************
- name: HAI_API_BASE_URL
  value: {{ .Values.global.environments.hai.apiBaseUrl | default "http://10.16.0.110:11434" | quote }}
- name: HAI_API_TOKEN
  value: {{ .Values.global.environments.hai.token | quote }}
- name: HAI_CID
  value: {{ .Values.global.environments.hai.cid | quote }}
- name: HAI_DOMAIN
  value: {{ .Values.global.environments.hai.domain | quote }}
- name: HAI_PROVIDER
  value: {{ .Values.global.environments.hai.provider | quote }}
- name: HAI_MODEL
  value: {{ .Values.global.environments.hai.model | quote }}
- name: HAI_EMBEDDING_MODEL
  value: {{ .Values.global.environments.hai.embeddingModel | quote }}
{{- end }}
{{- if .Values.global.environments.sib }}
# **********************
# SIB API
# **********************
- name: SIB_BASE_URL
  value: {{ .Values.global.environments.sib.baseUrl | quote }}
- name: SIB_API_KEY
  value: {{ .Values.global.environments.sib.apiKey | quote }}
- name: SIB_TIMEOUT
  value: {{ .Values.global.environments.sib.timeout | default "90000" | quote }}
{{- end }}
{{- /*
The IHIO, Shahkar and MLH blocks below emit a line only for a key that is set: an empty key would
render `value: ""`, which *overrides* the backend's own fallback (charts.md → Learned facts). Integers
go through `int64`, because a values-file number arrives as float64 and `quote` prints 1800000 as 1.8e+06.
*/}}
{{- with .Values.global.environments.ihio }}
{{- /* IHIO API (e-prescription) */}}
{{- with .baseUrl }}
- name: IHIO_BASE_URL
  value: {{ . | quote }}
{{- end }}
{{- with .terminalId }}
- name: IHIO_TERMINAL_ID
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .username }}
- name: IHIO_USERNAME
  value: {{ . | quote }}
{{- end }}
{{- with .password }}
- name: IHIO_PASSWORD
  value: {{ . | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.shahkar }}
{{- /* Shahkar API (identity match) */}}
{{- with .baseUrl }}
- name: SHAHKAR_BASE_URL
  value: {{ . | quote }}
{{- end }}
{{- with .timeout }}
- name: SHAHKAR_TIMEOUT
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .inquiryPath }}
- name: SHAHKAR_INQUIRY_PATH
  value: {{ . | quote }}
{{- end }}
{{- with .resultValidityDays }}
- name: SHAHKAR_RESULT_VALIDITY_DAYS
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .rateLimitWindow }}
- name: SHAHKAR_RATE_LIMIT_WINDOW
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .attemptLimit }}
{{- with .ip }}
- name: SHAHKAR_ATTEMPT_LIMIT_IP
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .nationalCode }}
- name: SHAHKAR_ATTEMPT_LIMIT_NATIONAL_CODE
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .user }}
- name: SHAHKAR_ATTEMPT_LIMIT_USER
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- with .rateLimit }}
{{- with .nationalCode }}
- name: SHAHKAR_RATE_LIMIT_NATIONAL_CODE
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .user }}
- name: SHAHKAR_RATE_LIMIT_USER
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- /* A true-default flag: `with` and `default` both swallow `false`, so it renders bare, and only when set. */}}
{{- if and (hasKey . "mock") (not (kindIs "invalid" .mock)) }}
- name: SHAHKAR_MOCK
  value: {{ .mock | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.mlh }}
{{- /* MLH API (DICOM predictions) */}}
{{- with .baseUrl }}
- name: MLH_BASE_URL
  value: {{ . | quote }}
{{- end }}
{{- with .apiKey }}
- name: MLH_API_KEY
  value: {{ . | quote }}
{{- end }}
{{- with .aiService }}
- name: MLH_AI_SERVICE
  value: {{ . | quote }}
{{- end }}
{{- with .timeout }}
- name: MLH_TIMEOUT
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .uploadTimeout }}
- name: MLH_UPLOAD_TIMEOUT
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .maxUploadSize }}
- name: MLH_MAX_UPLOAD_SIZE
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- if .Values.global.environments.zarinpal }}
# **********************
# IPG Config
# **********************
- name: ZARINPAL_URL
  value: {{ .Values.global.environments.zarinpal.url | default "https://payment.zarinpal.com/pg/v4" | quote }}
- name: ZARINPAL_MERCHANT_ID
  value: {{ .Values.global.environments.zarinpal.merchantId | quote }}
- name: ZARINPAL_CALLBACK_URL
  value: {{ .Values.global.environments.zarinpal.callbackUrl | quote }}
- name: ZARINPAL_REDIRECT_URL
  value: {{ .Values.global.environments.zarinpal.redirectUrl | default "https://payment.zarinpal.com/pg/StartPay/{}" | quote }}
{{- with .Values.global.environments.zarinpal.minWage }}
- name: ZARINPAL_MIN_WAGE
  value: {{ . | int64 | quote }}
{{- end }}
{{- with .Values.global.environments.zarinpal.maxWages }}
- name: ZARINPAL_MAX_WAGES
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
# *****************************
# Client Config
# *****************************
- name: STRICT_TOKEN
  value: {{ .Values.global.environments.strictToken | default "true" | quote }}
- name: UID
  value: {{ .Values.global.environments.uid | quote }}
- name: CID
  value: {{ .Values.global.environments.cid | quote }}
- name: APP_ID
  value: {{ .Values.global.environments.appId | quote }}
- name: CLIENT_ID
  value: {{ .Values.global.environments.clientId | quote }}
- name: CLIENT_SECRET
  value: {{ .Values.global.environments.clientSecret | quote }}
- name: ROOT_DOMAIN
  value: {{ .Values.global.environments.root.domain | default "phc.w3x.app" | quote }}
- name: ROOT_SUBJECT
  value: {{ .Values.global.environments.root.subject | default "root@phc.w3x.app" | quote }}
- name: PLATFORM_URL
  value: {{ .Values.global.environments.platformUrl | default "http://platform-gateway.wenex-platform.svc.cluster.local" | quote }}
# Backend
- name: CLIENT_AUTHORIZATION_CQRS
  value: {{ .Values.global.environments.backend.authorizationCqrs | quote }}
- name: API_KEY
  value: {{ .Values.global.environments.apiKey | quote }}
# Frontend
- name: CLIENT_BASE_URL
  value: {{ .Values.global.environments.frontend.baseUrl | default "https://phc.w3x.app" | quote }}
- name: CLIENT_ASSETS_URL
  value: {{ .Values.global.environments.frontend.assetsUrl | default "https://assets.phc.w3x.app" | quote }}
{{- /* Settings the backend defaults well by itself: each emits a line only once it is set. */}}
{{- with .Values.global.environments.altcha }}
{{- with .maxNumber }}
- name: ALTCHA_MAX_NUMBER
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.auth }}
{{- with .otpCooldownTtl }}
- name: AUTH_OTP_COOLDOWN_TTL
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.sms }}
{{- with .cooldownTtl }}
- name: SMS_COOLDOWN_TTL
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.mail }}
{{- with .noReply }}
- name: NO_REPLY_MAIL
  value: {{ . | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.family }}
{{- with .maxConcurrentCaregivers }}
- name: MAX_CONCURRENT_CAREGIVERS
  value: {{ . | int64 | quote }}
{{- end }}
{{- end }}
{{- with .Values.global.environments.vapid }}
{{- with .publicKey }}
- name: VAPID_PUBLIC_KEY
  value: {{ . | quote }}
{{- end }}
{{- with .privateKey }}
- name: VAPID_PRIVATE_KEY
  value: {{ . | quote }}
{{- end }}
{{- end }}
# **********************
# Logging Services
# **********************
# Sentry
- name: SENTRY_DSN
  value: {{ .Values.global.environments.sentry.dsn | quote }}
- name: SENTRY_MAX_BREADCRUMBS
  value: {{ .Values.global.environments.sentry.maxBreadcrumbs | default "100" | quote }}
- name: SENTRY_TRACES_SAMPLE_RATE
  value: {{ .Values.global.environments.sentry.tracesSampleRate | default "0.8" | quote }}
# **********************
# Storage Services
# **********************
# Redis
- name: REDIS_HOST
  value: {{ .Values.global.environments.redis.host | quote }}
- name: REDIS_PORT
  value: {{ .Values.global.environments.redis.port | default "6379" | quote }}
- name: REDIS_PREFIX
  value: {{ .Values.global.environments.redis.prefix | default "phc" | quote }}
- name: REDIS_PASSWORD
  value: {{ .Values.global.environments.redis.password | quote }}
# Mongo
- name: MONGO_HOST
  value: {{ .Values.global.environments.mongo.host | quote }}
- name: MONGO_DB
  value: {{ .Values.global.environments.mongo.db | default "w3x" | quote }}
- name: MONGO_PREFIX
  value: {{ .Values.global.environments.mongo.prefix | default "phc" | quote }}
- name: MONGO_USER
  value: {{ .Values.global.environments.mongo.user | quote }}
- name: MONGO_PASS
  value: {{ .Values.global.environments.mongo.pass | quote }}
- name: MONGO_QUERY
  value: {{ .Values.global.environments.mongo.query | default "replicaSet=rs0&authSource=admin" | quote }}
# **********************
# Broker Services
# **********************
# Nats
- name: NATS_USER
  value: {{ .Values.global.environments.nats.user | default "phc" | quote }}
- name: NATS_PASS
  value: {{ .Values.global.environments.nats.pass | default "phc" | quote }}
- name: NATS_TIMEOUT
  value: {{ .Values.global.environments.nats.timeout | default "90000" | quote }}
- name: NATS_SERVERS
  value: {{ .Values.global.environments.nats.servers | default "nats://nats.nats.svc.cluster.local:4222" | quote }}
# *****************************
# OAuth Information
# *****************************
# Google
- name: GOOGLE_CLIENT_ID
  value: {{ .Values.global.environments.google.client.id | quote }}
- name: GOOGLE_CLIENT_SECRET
  value: {{ .Values.global.environments.google.client.secret | quote }}
- name: GOOGLE_REDIRECT_URI
  value: {{ .Values.global.environments.google.client.redirectUri | default "https://phc.w3x.app/oauth" | quote }}
# **********************
# Telemetry Services
# **********************
# OpenTelemetry
- name: OTLP_PORT
  value: {{ .Values.global.environments.otlp.port | default "4318" | quote }}
- name: OTLP_HOST
  value: {{ .Values.global.environments.otlp.host | default "jaeger-instance-collector.opentelemetry.svc.cluster.local" | quote }}
# **********************
# APM Service
# **********************
# Elastic APM
- name: ELASTIC_APM_SERVER_URL
  value: {{ .Values.global.environments.apm.serverUrl | quote }}
- name: ELASTIC_APM_SECRET_TOKEN
  value: {{ .Values.global.environments.apm.secretToken | quote }}
- name: ELASTIC_APM_VERIFY_SERVER_CERT
  value: {{ .Values.global.environments.apm.verifyServerCert | default "false" | quote }}
# **********************
# Wenex Coworkers
# **********************
- name: COWORKERS
  value: {{ join "," .Values.global.environments.coworkers | quote }}
{{- end }}
