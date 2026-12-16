# Terraform | SolidaryTech

A infraestrutura da Fase 5 reutiliza e adapta os módulos de `fiap-phase4/terraform`. O stack inclui VPC/sub-redes, EKS, três instâncias RDS PostgreSQL (`ngo_db`, `donations_db` e `grafana_db`), Redis (opcional), SQS com DLQ, a tabela DynamoDB `SolidaryTechVolunteers`, repositórios ECR para `ngo-service`, `donation-service` e `volunteer-service` e um **runner self-hosted do GitHub Actions** dentro da VPC.

## Tags FinOps

O provider aplica tags padrão em todos os recursos AWS que aceitam tags:

- `Project = SolidaryTech`
- `Environment = Production`
- `CostCenter = NGO-Core`
- `ManagedBy = Terraform`

As mesmas tags são usadas na região de DR. Alguns objetos auxiliares da AWS, como associações de rotas, não aceitam tags pela API.

## Convenção das variáveis Terraform

As variáveis de entrada usam nomes em `snake_case`, com o serviço ou recurso no prefixo quando isso ajuda a identificar o escopo. Os parâmetros de rede e segurança usam termos completos, como `vpc_cidr_block`, `create_nat_gateway` e `security_group_private_ingress_rules`. Os arquivos `environment/dev.tfvars` e `environment/dr.tfvars` acompanham os nomes definidos em `variables.tf` e mantêm apenas configurações não sensíveis.

Os secrets cadastrados em **Settings → Secrets and variables → Actions** são consumidos diretamente pelo workflow. Os secrets `RDS_PASSWORD_*` são mapeados para as variáveis Terraform `rds_password_*` (nomes por banco: `ngo`, `donation` e `grafana`).

## State remoto no S3

A configuração do backend está em [`backend.tf`](backend.tf): `backend "s3" {}`. O bucket não é criado pelo stack Terraform: ele precisa existir antes do `terraform init`, pois o próprio state deve estar disponível antes de o Terraform criar recursos. O workflow passa os parâmetros do backend no `terraform init`.

O state DEV e o state DR ficam no mesmo bucket, em chaves separadas:

- `solidarytech/dev/terraform.tfstate`
- `solidarytech/dr/terraform.tfstate`

Crie um bucket único na conta Academy, na região `us-east-1`, com versionamento, criptografia e bloqueio de acesso público. Exemplo PowerShell (troque o nome por um globalmente único):

```powershell
$tfStateBucket = "solidarytech-tfstate-SEU_ACCOUNT_ID-SEU_SUFIXO"
aws s3api create-bucket --bucket $tfStateBucket --region us-east-1
aws s3api put-bucket-versioning --bucket $tfStateBucket --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket $tfStateBucket --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket $tfStateBucket --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

Se já tiver um bucket, confirme que ele está privado, criptografado e com versionamento habilitado. Terraform 1.10 ou superior usa o lockfile do S3 (`use_lockfile=true`) para evitar duas execuções simultâneas sobre o mesmo state.

Para uso local, copie `bootstrap/remote/dev-backend.tfvars.example` para `dev-backend.tfvars` e `dr-backend.tfvars.example` para `dr-backend.tfvars`, substitua o bucket e rode `terraform init -backend-config=bootstrap/remote/dev-backend.tfvars` dentro de `terraform/`. Esses arquivos locais são ignorados pelo Git.

## GitHub Actions: cadastrar variáveis e secrets

No repositório do GitHub, abra **Settings → Secrets and variables → Actions**. Cadastre as credenciais e senhas em **Secrets** (criptografados), nunca em **Variables**. Os arquivos `environment/dev.tfvars` e `environment/dr.tfvars` já versionam os valores não sensíveis de infraestrutura; não é necessário duplicá-los nos settings do GitHub.

### Actions Variables

Crie estas duas variáveis em **Variables → New repository variable**:

| Nome | Valor | Para que serve |
|---|---|---|
| `TF_STATE_BUCKET` | Nome exato do bucket S3 que você criou, por exemplo `solidarytech-tfstate-123456789012-lab` | Bucket remoto do Terraform state |
| `TF_STATE_REGION` | `us-east-1` | Região onde está o bucket do state |

Não precisa criar uma variável GitHub para `key`: o workflow a define automaticamente como `solidarytech/dev/terraform.tfstate` para o plan automático e `solidarytech/<ambiente>/terraform.tfstate` nas operações manuais (`dev` ou `dr`).

### Actions Secrets

Crie estes secrets em **Secrets → New repository secret**:

| Nome | Valor a cadastrar | Origem/uso |
|---|---|---|
| `AWS_ACCESS_KEY_ID_PRD` | Access key da sessão AWS Academy ativa | Credencial temporária (os nomes sem `_PRD` ainda são aceitos pelo Terraform) |
| `AWS_SECRET_ACCESS_KEY_PRD` | Secret access key da mesma sessão | Credencial temporária |
| `AWS_SESSION_TOKEN_PRD` | Session token da mesma sessão | Obrigatório para credenciais temporárias da Academy |
| `RDS_PASSWORD_NGO_DB` | Senha forte exclusiva do PostgreSQL `ngo_db` | Mapeada a `TF_VAR_rds_password_ngo_db` |
| `RDS_PASSWORD_DONATION_DB` | Senha forte exclusiva do PostgreSQL `donations_db` | Mapeada a `TF_VAR_rds_password_donation_db` |
| `RDS_PASSWORD_GRAFANA_DB` | Senha forte exclusiva do PostgreSQL `grafana_db` | Mapeada a `TF_VAR_rds_password_grafana_db`; o workflow do Grafana reutiliza |
| `GH_RUNNER_PAT` | PAT fine-grained do GitHub (ver seção do runner) | Mapeado a `TF_VAR_github_runner_pat`; gravado no SSM como SecureString |

Copie as três credenciais AWS do painel **AWS Details** do laboratório Academy. Elas expiram; atualize os três secrets AWS antes de cada PR/push que deva gerar plan ou execução manual. Não reutilize o token da sessão anterior. Plan automático de PR só recebe secrets quando o PR vem do mesmo repositório; PRs de forks não recebem essas credenciais. Para as senhas RDS, gere três valores independentes com pelo menos 8 caracteres; evite `/`, `@`, aspas e espaços, que podem ser rejeitados pelo PostgreSQL/AWS.

O workflow injeta as senhas como variáveis Terraform de ambiente (`TF_VAR_*`) durante o plano/aplicação. Elas não devem ser adicionadas a `.tfvars`, YAML, código ou logs. Se forem incluídos outros valores sensíveis (tokens de API, chaves ou senhas), cadastre-os também como **Actions Secrets** e passe-os ao workflow da mesma forma.

> O Terraform grava atributos sensíveis, inclusive senhas de RDS, no state para conseguir gerenciar os recursos. Por isso, proteja o bucket S3: state privado, criptografado, versionado e acessível somente às credenciais necessárias. A marcação `sensitive` oculta valores na saída do CLI; ela não os remove do state.

## Executar a esteira GitHub Actions

O arquivo único `.github/workflows/terraform-pipeline.yml` aparece no GitHub Actions como **Terraform Pipeline**. Em PR para `main` e push para `main`, executa checkout e configura o Terraform. Para validar, copia os arquivos Terraform e módulos para uma pasta temporária sem `backend.tf`, executa `init -backend=false` e `validate` nessa cópia. Em seguida, configura a AWS, inicializa o state S3 na configuração original e gera automaticamente um plan para `dev`. Remover o bloco backend apenas da cópia temporária evita que a validação exija `bucket` e `key`; a configuração usada para plan/apply continua com o backend S3. O plan automático precisa de credenciais Academy válidas e acesso ao bucket de state.

Para gerar apenas um plano, abra **Actions → Terraform Pipeline → Run workflow**, selecione o ambiente e escolha `plan`. Essa opção não aplica nenhuma alteração. Para provisionar, escolha `apply`: o workflow gera e salva o plano, então aguarda aprovação antes de executar a etapa de apply. Para remover recursos, escolha `destroy` e digite exatamente `DESTROY`; o plano de destruição também aguarda aprovação antes de ser aplicado.

Configure as aprovações em **Settings → Environments** criando `terraform-apply` e `terraform-destroy`, e defina os revisores obrigatórios em cada ambiente. Sem revisores obrigatórios, o GitHub pode liberar esses jobs automaticamente.

O workflow usa as Actions Variables e Secrets descritas acima. O bucket S3 e o state são preservados no `destroy`; os recursos associados ao ambiente selecionado são removidos.

## Runner self-hosted do GitHub Actions

O endpoint da API do EKS é **privado** (`endpoint_public_access = false`). Por isso, os workflows que usam `kubectl`/`helm` (Argo CD, monitoring e New Relic) rodam em `runs-on: [self-hosted, eks, private]`, e o módulo `modules/github-runner` cria esse runner:

- EC2 `t3.small` Ubuntu 24.04 na sub-rede privada `snet-prod-pve-1a`, sem IP público (saída pelo NAT), IMDSv2 obrigatório e disco criptografado.
- No boot, lê o PAT do SSM Parameter Store, pede um token de registro de 1 hora à API do GitHub e se registra com os labels `eks,private` (`--replace` reaproveita o mesmo nome quando a máquina é recriada).
- Usa o `LabInstanceProfile` do Academy. O acesso ao cluster vem das credenciais `AWS_*_PRD` que os próprios workflows configuram (principal `voclabs`, já administrador do EKS).

**Criar o PAT:** GitHub → *Settings → Developer settings → Fine-grained tokens → Generate new token*, com acesso **somente** ao repositório `kkaaee1990/Fiap` e a permissão *Repository permissions → Administration: Read and write*. Cadastre o valor no secret `GH_RUNNER_PAT` e rode `apply` em `dev`. Em ~3 minutos o runner aparece como **Idle** em *Settings → Actions → Runners*. Log de instalação na EC2: `/var/log/github-runner-setup.log`.

Custo estimado: ~US$ 15/mês ligado 24×7. Como FinOps, dá para pará-lo fora das janelas de deploy, já que o Argo CD aplica as mudanças de dentro do cluster sem depender dele.

## Dados, backup e FinOps

- **RDS**: backups automáticos de 7 dias com point-in-time recovery (RPO ~5 min), storage gp3 criptografado, sem acesso público. Multi-AZ fica desligado (`rds_multi_az`) para não dobrar o custo; ligue para RTO menor.
- **DynamoDB** `SolidaryTechVolunteers`: chave `volunteer_id`, GSI `ngo_id-index` para consulta por ONG, modo on-demand (absorve picos sem capacidade ociosa) e PITR de 35 dias.
- **SQS**: fila e DLQ com criptografia gerenciada (SSE-SQS).
- **Redis**: nenhum microsserviço usa hoje. Ficou atrás de `create_redis` (padrão `true`); definir `false` remove o nó `cache.t4g.micro` e é uma recomendação direta de otimização.

## Disaster Recovery

`environment/dr.tfvars` descreve um stack modular espelho em `us-west-2`, com CIDR e nomes próprios e state separado. Pode ser acionado pelo mesmo workflow escolhendo `dr`. O espelho de infraestrutura não replica automaticamente dados de RDS/DynamoDB, mensagens SQS nem imagens ECR. Configure backup/replicação e teste a restauração para cumprir RPO/RTO antes de considerar o DR operacional. Confirme também que EKS e os tipos de instância estão disponíveis na conta Academy em `us-west-2`.

## Workflow

- `.github/workflows/terraform-pipeline.yml`: esteira única. Em PR/push para `main`, roda init, validate e plan para `dev`; plan/apply/destroy são selecionados manualmente e apply/destroy aguardam aprovação nos GitHub Environments correspondentes.
