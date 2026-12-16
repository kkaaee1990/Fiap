# Terraform | SolidaryTech

A infraestrutura da Fase 5 reutiliza e adapta os módulos de `fiap-phase4/terraform`. O stack inclui VPC/sub-redes, EKS, três instâncias RDS PostgreSQL, Redis, SQS com DLQ, DynamoDB e repositórios ECR para `ngo-service`, `donation-service` e `volunteer-service`.

## Tags FinOps

O provider aplica tags padrão em todos os recursos AWS que aceitam tags:

- `Project = SolidaryTech`
- `Environment = Production`
- `CostCenter = NGO-Core`
- `ManagedBy = Terraform`

As mesmas tags são usadas na região de DR. Alguns objetos auxiliares da AWS, como associações de rotas, não aceitam tags pela API.

## Convenção das variáveis Terraform

As variáveis de entrada usam nomes em `snake_case`, com o serviço ou recurso no prefixo quando isso ajuda a identificar o escopo. Os parâmetros de rede e segurança usam termos completos, como `vpc_cidr_block`, `create_nat_gateway` e `security_group_private_ingress_rules`. Os arquivos `environment/dev.tfvars` e `environment/dr.tfvars` acompanham os nomes definidos em `variables.tf` e mantêm apenas configurações não sensíveis.

Os nomes cadastrados em **Settings → Secrets and variables → Actions** são consumidos diretamente pelo workflow e permanecem os mesmos. Em especial, os secrets `RDS_PASSWORD_*` continuam mapeados para as variáveis Terraform `rds_password_*`.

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
| `AWS_ACCESS_KEY_ID` | Access key da sessão AWS Academy ativa | Credencial temporária consumida pelo workflow |
| `AWS_SECRET_ACCESS_KEY` | Secret access key da mesma sessão | Credencial temporária consumida pelo workflow |
| `AWS_SESSION_TOKEN` | Session token da mesma sessão | Obrigatório para credenciais temporárias da Academy |
| `RDS_PASSWORD_AUTH_DB` | Senha forte exclusiva do PostgreSQL `ngo_db` | Mapeada a `TF_VAR_rds_password_auth_db` |
| `RDS_PASSWORD_FLAGS_DB` | Senha forte exclusiva do PostgreSQL `donations_db` | Mapeada a `TF_VAR_rds_password_flags_db` |
| `RDS_PASSWORD_TARGETING_DB` | Senha forte exclusiva do PostgreSQL `volunteers_db` | Mapeada a `TF_VAR_rds_password_targeting_db` |

Copie as três credenciais AWS do painel **AWS Details** do laboratório Academy. Elas expiram; atualize os três secrets AWS antes de cada PR/push que deva gerar plan ou execução manual. Não reutilize o token da sessão anterior. Plan automático de PR só recebe secrets quando o PR vem do mesmo repositório; PRs de forks não recebem essas credenciais. Para as senhas RDS, gere três valores independentes com pelo menos 8 caracteres; evite `/`, `@`, aspas e espaços, que podem ser rejeitados pelo PostgreSQL/AWS.

O workflow injeta as senhas como variáveis Terraform de ambiente (`TF_VAR_*`) durante o plano/aplicação. Elas não devem ser adicionadas a `.tfvars`, YAML, código ou logs. Se forem incluídos outros valores sensíveis (tokens de API, chaves ou senhas), cadastre-os também como **Actions Secrets** e passe-os ao workflow da mesma forma.

> O Terraform grava atributos sensíveis, inclusive senhas de RDS, no state para conseguir gerenciar os recursos. Por isso, proteja o bucket S3: state privado, criptografado, versionado e acessível somente às credenciais necessárias. A marcação `sensitive` oculta valores na saída do CLI; ela não os remove do state.

## Executar a esteira GitHub Actions

O arquivo único `.github/workflows/terraform-pipeline.yml` aparece no GitHub Actions como **Terraform Pipeline**. Em PR para `main` e push para `main`, executa checkout e configura o Terraform. Para validar, copia os arquivos Terraform e módulos para uma pasta temporária sem `backend.tf`, executa `init -backend=false` e `validate` nessa cópia. Em seguida, configura a AWS, inicializa o state S3 na configuração original e gera automaticamente um plan para `dev`. Remover o bloco backend apenas da cópia temporária evita que a validação exija `bucket` e `key`; a configuração usada para plan/apply continua com o backend S3. O plan automático precisa de credenciais Academy válidas e acesso ao bucket de state.

Para gerar apenas um plano, abra **Actions → Terraform Pipeline → Run workflow**, selecione o ambiente e escolha `plan`. Essa opção não aplica nenhuma alteração. Para provisionar, escolha `apply`: o workflow gera e salva o plano, então aguarda aprovação antes de executar a etapa de apply. Para remover recursos, escolha `destroy` e digite exatamente `DESTROY`; o plano de destruição também aguarda aprovação antes de ser aplicado.

Configure as aprovações em **Settings → Environments** criando `terraform-apply` e `terraform-destroy`, e defina os revisores obrigatórios em cada ambiente. Sem revisores obrigatórios, o GitHub pode liberar esses jobs automaticamente.

O workflow usa as Actions Variables e Secrets descritas acima. O bucket S3 e o state são preservados no `destroy`; os recursos associados ao ambiente selecionado são removidos.

## Disaster Recovery

`environment/dr.tfvars` descreve um stack modular espelho em `us-west-2`, com CIDR e nomes próprios e state separado. Pode ser acionado pelo mesmo workflow escolhendo `dr`. O espelho de infraestrutura não replica automaticamente dados de RDS/DynamoDB, mensagens SQS nem imagens ECR. Configure backup/replicação e teste a restauração para cumprir RPO/RTO antes de considerar o DR operacional. Confirme também que EKS e os tipos de instância estão disponíveis na conta Academy em `us-west-2`.

## Workflow

- `.github/workflows/terraform-pipeline.yml`: esteira única. Em PR/push para `main`, roda init, validate e plan para `dev`; plan/apply/destroy são selecionados manualmente e apply/destroy aguardam aprovação nos GitHub Environments correspondentes.
