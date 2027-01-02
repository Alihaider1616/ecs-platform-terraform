# ECS platform on AWS with Terraform

A three-tier AWS platform for a containerised web app: public load balancer, private Fargate tasks and an isolated PostgreSQL database. A small notes API is included to exercise it.

> **Status:** deployed to AWS in eu-central-1 twice: by hand on 30 December 2026, then through GitHub Actions on 1 January 2027. Destroyed after each test to stop the cost. See [Live deployment](#live-deployment) and [Pipeline results](#pipeline-results).

## Architecture

```mermaid
flowchart LR
  user([User]) --> waf[AWS WAF]
  waf --> alb[Load balancer<br/>public subnets]
  subgraph vpc[VPC across 2 or 3 zones]
    alb --> ecs[ECS Fargate tasks<br/>private subnets]
    ecs --> rds[(RDS PostgreSQL<br/>database subnets)]
    ecs --> nat[NAT gateway]
  end
  nat --> aws[ECR, Secrets Manager,<br/>CloudWatch Logs]
  alb -.metrics.-> cw[CloudWatch alarms]
  rds -.metrics.-> cw
  cw --> sns[SNS email]
```

## Design choices

| Choice | Why | Trade-off |
|---|---|---|
| Fargate, not EC2 | No hosts to patch or scale | Costs more than well-filled EC2 at steady load |
| One NAT gateway by default | Cheaper for a demo | If its zone fails, tasks lose outbound access. Set `nat_per_az = true` for production |
| RDS creates and rotates the password | It never appears in Terraform code or state | The app must read it at runtime, because a value injected at start-up goes stale |
| Health check skips the database | A database fault doesn't make ECS replace healthy tasks | Database faults show up through the 5xx alarm instead |
| Deployment circuit breaker | A release that never becomes healthy rolls back | Doesn't catch bugs that pass the health check |
| State in S3 with a lock file | No DynamoDB table needed | Needs Terraform 1.10 or later |

Security groups form a chain: internet to load balancer, load balancer to tasks, tasks to database. The database subnets have no route to the internet.

## Live deployment

On 30 December 2026, `terraform apply` created 53 resources in under 10 minutes, most of it waiting for the database.

| Check | Result |
|---|---|
| `GET /healthz` | 200 through the load balancer |
| `GET /notes` | 200, read from PostgreSQL with the password from Secrets Manager |
| `GET /notes?q=<script>alert(1)</script>` | 403, blocked by WAF |

**Two tasks running on Fargate**

![Two running ECS tasks](docs/screenshots/ecs-tasks.png)

**Both healthy behind the load balancer**

![Two healthy targets](docs/screenshots/healthy-targets.png)

**WAF blocking requests with the common rule set**

![WAF summary with blocked requests](docs/screenshots/waf-blocked.png)

**Network: public, private and database subnets in two zones**

![VPC resource map](docs/screenshots/vpc-resource-map.png)

**Alarms, including the two created by autoscaling**

![CloudWatch alarms](docs/screenshots/alarms.png)

## Cost

Roughly **USD 100 a month** if left running with the defaults. This is an estimate, not a bill: the NAT gateway, load balancer, tasks, database, WAF and public IPv4 addresses all charge while idle. Check the [AWS Pricing Calculator](https://calculator.aws/) for your region, and destroy the stack when you finish.

## Deploy

You need Terraform 1.10+, Docker and AWS credentials.

1. Create the state bucket and image repository:

   ```
   terraform -chdir=bootstrap init
   terraform -chdir=bootstrap apply
   ```

2. Build the image and push it, using the `repository_url` output:

   ```
   aws ecr get-login-password --region eu-central-1 | docker login --username AWS --password-stdin REGISTRY
   docker build --platform linux/amd64 -t REPOSITORY_URL:v1 app
   docker push REPOSITORY_URL:v1
   ```

   `REGISTRY` is the part of `REPOSITORY_URL` before the first `/`.

3. Copy `backend.hcl.example` to `backend.hcl` and `terraform.tfvars.example` to `terraform.tfvars`, and fill them in.

4. Deploy:

   ```
   terraform init -backend-config=backend.hcl
   terraform apply
   ```

5. Open the `url` output with `/healthz` or `/notes` on the end.

## Deploy from GitHub Actions

The workflows sign in to AWS with OpenID Connect (OIDC): GitHub issues a short-lived signed token for each job, and AWS swaps it for temporary credentials. No AWS access key is stored in GitHub.

```mermaid
flowchart LR
  pr[Pull request] -->|plan role| planonly[terraform plan<br/>read-only]
  run[Run deploy on main] -->|release role| build[Build image<br/>save plan in S3]
  build --> gate{Approval}
  gate -->|deploy role| apply[Apply that plan<br/>check the new version]
```

| Role | Who can use it | What it can do |
|---|---|---|
| `notes-github-plan` | Pull requests from this repository, not forks | Read settings and Terraform state |
| `notes-github-release` | Workflows on `main` | The same, plus push the image and save a plan |
| `notes-github-deploy` | Approved jobs in the `dev` environment, on `main` | Change the platform |

- **The approved plan is the one applied.** It waits in the private state bucket, because artifacts of a public repository are public. Terraform refuses it if the state has changed since.
- **The deploy role cannot raise its own access.** It can only create roles named `notes-dev-*` that carry a permissions boundary, and it cannot touch the pipeline's own roles.
- **The image tag is the Git hash of `app/`.** A change to Terraform alone does not rebuild or restart the app.
- **Actions are pinned to commit hashes**, so a moved tag cannot bring in new code.

### Pipeline results

| Run | Result |
|---|---|
| [Deploy, 1 January 2027](https://github.com/Alihaider1616/ecs-platform-terraform/actions/runs/53138379271) | 52 resources created after approval, then the new version checked through the load balancer |
| [Destroy, 2 January 2027](https://github.com/Alihaider1616/ecs-platform-terraform/actions/runs/53289186984) | All 52 resources removed after approval |

![Deploy run with the plan and apply jobs completed](docs/screenshots/pipeline-deploy.png)

### Set up the pipeline

Do steps 1 and 2 before opening a pull request, or its plan has no role to use.

1. Create the roles, after `bootstrap/`. Copy `pipeline/terraform.tfvars.example` to `pipeline/terraform.tfvars` and fill it in first:

   ```
   terraform -chdir=pipeline init -backend-config="bucket=STATE_BUCKET" -backend-config="key=ecs-platform/pipeline.tfstate" -backend-config="region=eu-central-1" -backend-config="use_lockfile=true"
   terraform -chdir=pipeline apply
   ```

2. In GitHub, add a repository secret `AWS_ACCOUNT_ID`. It is not a credential; as a secret, GitHub hides it in the public logs.
3. Create an environment called `dev`. Add yourself as a required reviewer and allow deployments from `main` only.
4. Protect `main` so that changes need a pull request and a passing `check`.
5. Run the **deploy** workflow from the Actions tab and choose `apply`. Choose `destroy` in the same place to remove everything.

## Tear down

Run `terraform destroy`. With `protect_data = true`, the database refuses deletion on purpose. The bootstrap bucket and image repository must be emptied before they can be destroyed.

## Test

```
terraform init -backend=false
terraform test
terraform -chdir=pipeline init -backend=false
terraform -chdir=pipeline test
```

The tests plan against a mocked AWS provider, so they need no account and cost nothing. The pipeline tests check which GitHub jobs each role trusts.

## Known limits

- Without `certificate_arn` the site is plain HTTP. Use that for a demo only.
- The notes API has no login. It is a test app, not a product.
- The app connects as the database's master user. A production app should have its own limited user.
- The app opens a new database connection per request. A busier app needs a pool.
- Load balancer access logs and VPC flow logs are not enabled.
- The deploy role has full use of the services it manages, such as EC2 and RDS, in one region. In production, give each environment its own AWS account.
- The image is rebuilt only when `app/` changes, so updates to the Python base image need a change there.
