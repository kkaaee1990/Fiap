# Variáveis para definir no CI/CD

AWS_ACCESS_KEY_ID_DEV
AWS_SECRET_ACCESS_KEY_DEV
AWS_SESSION_TOKEN_DEV
EKS_CLUSTER_NAME_DEV
GRAFANA_DB_HOST_DEV
GRAFANA_DB_PASSWORD_DEV
GRAFANA_DB_USER_DEV
NEW_RELIC_LICENSE_KEY_DEV
RDS_PASSWORD_DONATION_DB_DEV
RDS_PASSWORD_GRAFANA_DB_DEV
RDS_PASSWORD_NGO_DB_DEV

AWS_ACCESS_KEY_ID_PRD
AWS_SECRET_ACCESS_KEY_PRD
AWS_SESSION_TOKEN_PRD
EKS_CLUSTER_NAME_PRD
GRAFANA_DB_HOST_PRD
GRAFANA_DB_PASSWORD_PRD
GRAFANA_DB_USER_PRD
NEW_RELIC_LICENSE_KEY_PRD
RDS_PASSWORD_DONATION_DB_PRD
RDS_PASSWORD_GRAFANA_DB_PRD
RDS_PASSWORD_NGO_DB_PRD

# Criar bucket s3 para o terraform

[X] solidarytech-tfstate-ID_CONTA

# Etapas para validar:

[x] Gerar imagem dos microserviços
[ ] Provisionar recursos via terraform
[ ] Configurar self hosted
[ ] Criar usuários da base e rodar script init.sql
[ ] Configurar secrets para coleta da aws ao invés de base64
[ ] Instalar serviços no kubernetes
[ ] Configurar gitops
[ ] Configurar stack de monitoramento
[x] Configurar microserviços com OTEL
[ ] Configurar alertmanager
[ ] Configurar pagerduty
[ ] Configurar slack
[ ] Configurar github-webhook

# Melhorias

[ ] Criar auto version
[x] Definir um template para template-go e template-python

# Criar usuário base

* Instalado o psql 17 client https://dev.to/johndotowl/postgresql-17-installation-on-ubuntu-2404-5bfi

* Criado o usuário para cada base ngo_db / donation_db / grafana_db
    CREATE USER ngo_db WITH PASSWORD '<senha>';
    GRANT ALL PRIVILEGES ON DATABASE ngo_db TO ngo_service;
    ALTER DATABASE ngo_db OWNER TO ngo_service;
    ALTER SCHEMA public OWNER TO ngo_service;
    ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO ngo_service;
    ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO ngo_service;

* Executar script da base
    psql "host=$RDSHOST01 port=5432 dbname=ngo_db user=ngo_service" -f init.sql
    psql "host=$RDSHOST02 port=5432 dbname=donation_db user=donation_service" -f init.sql

# Instalar kubectl + awscli no EC2

* Executar script da base
    psql "host=$RDSHOST01 port=5432 dbname=auth_db user=auth_service" -f init.sql
    psql "host=$RDSHOST02 port=5432 dbname=flags_db user=flag_service" -f init.sql
    psql "host=$RDSHOST03 port=5432 dbname=targeting_db user=targeting_service" -f init.sql

* Instalar kubectl https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/

* Instalar awscli
    curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
    unzip awscliv2.zip
    sudo ./aws/install

* Copiar as credenciais aws -> ~/.aws/credentials

* Conectar no cluster: aws eks update-kubeconfig --region <region-code> --name <cluster-name>

* Instalar k9s https://dev.to/dm8ry/how-to-install-k9s-on-ubuntu-a-step-by-step-guide-2f98

# Configurar os microserviços:

* Configurar os serviços:
    * Atualizar no values.yaml de cada serviço
        * Url do ECR
        * Credenciais AWS
        * Url do SQS
        * Conexão com banco

# Configurar argocd

* Configurar ARGO CD
    * Acessar o argo cd pela url do load balancer/
        * A senha esta disponível: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
    * Configurar o repositório:
        argocd repo add https://github.com/rmvinicius/fiap-phase4.git \
        --username <your-github-username> \
        --password <your-github-token> \
        --upsert

        Method 2: Via ArgoCD UI
        Settings → Repositories → Connect Repo
        Type: Git
        Repository URL: https://github.com/rmvinicius/fiap-phase4.git
        Username: Your GitHub username
        Password: Personal Access Token (PAT) with repo scope
        Click Connect

    * Executar a pipeline Deploy Gitops

# Configurar stack monitoramento

* Criado conta/configurar o PagerDuty
    * Criar o service e gerar token
        https://cresol-teste.pagerduty.com/
    
* Criado conta/configurar slack

* Criado webhook.site para teste

* Criado o microserviço "github-webhook" para servir como middleware de integração entre o trigger do alert rules com github actions
    * Retirado sync do argocd na secret do github-webhook para não expor o TOKEN do github actions

* Criado workflow para reinicio dos serviços via dispatch

* Criado alerta no Grafana para taxa de erros 5xx do auth-service maior que 5%

    Acessar grafana > Alerting > Alert rules > New alert rule

    Nome: Go Applications (5xx Error) | Python Applications (5xx Error)
    Query: prometheus

    # Go applications
    sum by(app) (rate(http_requests_total{app!="",status=~"5.."}[5m])) / (sum by(app) (rate(http_requests_total[5m]) + 1))

    # Python applications
    sum by(app) (rate(flask_http_request_total{app!="",status=~"5.."}[5m])) / (sum by(app) (rate(flask_http_request_total[5m]) + 1))

    Condição: When Query is above → 0.05.

    Add folder and labels: HTTP Alerts / Labels empty
    Evaluation behavior: microservices
    Intervalo: 1m; For: 2m.

    Notificações: 
        Contact points → Integrations

    ** Necessário criar um contact point adicionando todas as integrações
        Alerting > Notification configuration > + New contacting point
            Name: integrations
                Webhook | Url: http://github-webhook-svc.monitoring.svc.cluster.local:8080/webhook
                Webhook | Url: https://webhook.site/e3c7c031-68f7-4a51-801a-d73cb50cd825
                PagerDuty | $Token
                Slack | Recipient: #incidents | Webhook Url: $webhook