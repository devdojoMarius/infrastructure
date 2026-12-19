# DevDojo infrastructure

Terraform manages the application containers on a remote Docker host over SSH.
Run `terraform init -backend=false` and `terraform validate` in `terraform/`
to check the configuration without connecting to the remote state.

## Deployment settings

Configure these values in GitLab CI/CD variables. Protect deployment credentials,
mask secrets and limit pipeline visibility to project members.

| Variable | Value |
| --- | --- |
| `TF_ADDRESS` | Full URL of the existing GitLab Terraform state, without a trailing slash |
| `TF_USERNAME`, `TF_PASSWORD` | HTTP backend credentials |
| `TF_VAR_deploy_host` | DNS name used by SSH and Caddy |
| `TF_VAR_ssh_user` | SSH account with Docker access |
| `SSH_PRIVATE_KEY` | Base64-encoded private key |
| `SSH_KNOWN_HOSTS` | GitLab file variable containing the verified SSH host key entry |
| `TF_VAR_registry_host` | Registry hostname without a URL scheme |

Supply the other required inputs in [variables.tf](terraform/variables.tf) as
`TF_VAR_<name>` variables. Keep Terraform state, saved plans and generated
Redis configuration private. The custom Redis image includes that configuration.

## Database seeds

Fresh databases start with Java, JavaScript and Python. User accounts,
exercises, reference solutions and tests are excluded from the public seed.
If you have the private exercise seed, import `.private/seed_tasks.sql` once
after migration V2 in a fresh database. Keep it outside Docker build contexts.

If a database already ran an earlier V2, check its Flyway migration history
before deploying. The public V2 has a different checksum.

