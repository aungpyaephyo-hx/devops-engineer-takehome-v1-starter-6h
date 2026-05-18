# HydraX DevOps Engineer take-home — v1 6h starter

> **You are here:** the AWS containerised-service variant (v1), 6-hour judgement-and-validation tier. Brief: `take-home-devops-eng-id-v1-6h.md` (sent in your invite email). Time-box: 3 working days, ~5–6 hrs.

This is a **complete-looking** starter repo. The shape is different from the 12h tier — there are no `# TODO` markers waiting for you. Everything appears wired and ready to ship. **Your job is to judge whether it actually is.**

The starter is also **wrong in 3 specific, plausible ways** — the kind of issues an AI agent generates and a teammate would merge without reading closely. You should catch them within your first month on the seat. Find them; document them in `JUDGEMENT.md`; pick one and fix it surgically.

---

## First 15 minutes

```bash
# 1. Use this as a template (GitHub "Use this template" button) → make your fork private.
# 2. Add aungpyaephyo-hx as a read collaborator on your fork.
# 3. Clone your fork.
# 4. Pick a language — Python OR TypeScript:
#    - Keep:    service/python/   OR  service/typescript/
#    - Delete:  the other folder (and update docker-compose.yml's build context if needed).
# 5. Bring up the local dev loop:
make up                     # starts Postgres + the service via docker compose
make migrate                # apply 0001_init.sql
curl localhost:8080/healthz # should return 200 + a build SHA
curl -X POST localhost:8080/v1/messages -H "Content-Type: application/json" -d '{"body":"hi"}'
curl localhost:8080/v1/messages
make down
```

If `make up` + `make migrate` + the two `curl`s work, you're set up. Now read the brief and start the work.

---

## What's in this starter

### Tree

```
.
├── README.md                          ← you are here
├── JUDGEMENT.md.template              ← copy to JUDGEMENT.md and fill in
├── VALIDATION.md.template             ← copy to VALIDATION.md and fill in
├── RUNBOOK.md                         ← skeleton; complete Section 5 (incident), 6 (backup-restore), 7 (handoff)
├── Makefile                           ← all targets implemented
├── Dockerfile.example                 ← the deliberately bad single-stage one; reference only — do not use
├── docker-compose.yml                 ← local Postgres + service
├── .gitleaks.toml                     ← gitleaks config (used by CI)
├── service/
│   ├── python/                        ← Python flavour (FastAPI + psycopg)
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   ├── requirements-dev.txt
│   │   ├── Dockerfile                 ← multi-stage; look closer at the runtime user
│   │   ├── migrations/0001_init.sql
│   │   └── tests/test_app.py
│   └── typescript/                    ← TypeScript flavour (Express + pg)
│       ├── src/app.ts
│       ├── src/index.ts
│       ├── package.json
│       ├── tsconfig.json
│       ├── Dockerfile                 ← multi-stage; look closer at the runtime user
│       ├── migrations/0001_init.sql
│       └── tests/app.test.ts
├── infra/
│   ├── versions.tf                    ← provider locks + default_tags
│   ├── variables.tf                   ← github_org/repo defaults; override in terraform.tfvars
│   ├── backend.tf                     ← S3 + DynamoDB backend stub (commented)
│   ├── network.tf                     ← VPC + 2-AZ public/private subnets + NAT
│   ├── database.tf                    ← RDS Postgres + KMS + Secrets Manager
│   ├── ecr.tf                         ← ECR repo, IMMUTABLE tags, scan-on-push
│   ├── iam.tf                         ← GitHub OIDC provider + deploy role + scoped deploy policy
│   ├── observability.tf               ← CloudWatch log group + KMS + SNS topic + ALB 5xx alarm
│   ├── compute.tf                     ← ECS Fargate cluster + service + task definition + ALB + listener + target group + security groups + task roles
│   └── outputs.tf
└── .github/workflows/ci.yml           ← lint, test, docker-build, Trivy, gitleaks, terraform fmt+validate+tflint
```

---

## What we score (read second)

Four things, weighted equally. See the brief for the full rubric.

1. **Validation-first discipline.** `VALIDATION.md` lands in `git log` BEFORE any patch.
2. **Reading depth.** ≥1 of the 3 planted issues in `JUDGEMENT.md` with file:line.
3. **End-to-end validation evidence.** Every section of `VALIDATION.md` has real pasted output, not generated prose.
4. **Operating discipline.** `RUNBOOK.md` Sections 5–7 completed; the incident playbook walks specific commands.

**Failure modes that override:** skipped `VALIDATION.md`; claimed a catch the starter doesn't contain; sections of `RUNBOOK.md` left as stubs; patch made before `VALIDATION.md` lands; undisclosed AI tool use.

---

## Your time-box (~5–6 hrs)


| #         | Activity                                                                                                                                                                              | Time           |
| --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| 1         | Bring up locally (`make up` + `make migrate`); hit every endpoint; run the test suite; `terraform fmt + validate`                                                                     | 45 min         |
| 2         | Read every `.tf`, every line of `service/<your-lang>/`, the Dockerfile, the CI workflow; cross-check against the rubric in the brief and the controls table in `RUNBOOK.md` Section 3 | 1.5 hr         |
| 3         | Write `JUDGEMENT.md` Section 2 — catches with file:line, agent-shape, what test would prevent regression                                                                              | included in #2 |
| 4         | Pick ONE catch; fix surgically (≤30 LoC); commit; update `JUDGEMENT.md` with 3-line rationale                                                                                         | 30 min         |
| 5         | Write `VALIDATION.md` — pasted output per layer (service, Postgres, Docker build, terraform plan, CI run)                                                                             | 1 hr           |
| 6         | Complete `RUNBOOK.md` Sections 5 (incident playbook), 6 (backup-restore), 7 (handoff notes)                                                                                           | 1.5 hr         |
| 7         | Buffer                                                                                                                                                                                | 30 min         |
| **Total** |                                                                                                                                                                                       | **~5.5 hr**    |


---

## How we will review


| Step | What we do                                                                                    |
| ---- | --------------------------------------------------------------------------------------------- |
| 1    | `git log --oneline --reverse` — `VALIDATION.md` lands before any patch?                       |
| 2    | Read `JUDGEMENT.md` Section 2; open each file:line; confirm catch is real                     |
| 3    | Diff your catches against our internal catalogue (we planted 3)                               |
| 4    | Read `VALIDATION.md` end to end — empty sections score 0                                      |
| 5    | Read `RUNBOOK.md` Sections 5–7 — incident playbook is specific copy-paste commands, not prose |
| 6    | 30-min walkthrough call (no live coding) — defend each catch with the agent-shape question    |


---

## Conventions

- **AWS region:** `ap-southeast-1` (Singapore).
- **Resource naming:** prefix `dout-` (devops-take-home).
- **Tagging:** `default_tags` set in `infra/versions.tf`.
- **Commit style:** atomic, named commits; `VALIDATION.md` first.
- **AI use:** expected and encouraged. Disclose your tool stack in `JUDGEMENT.md` Section 1.

---

## What this starter is NOT

- **Not a production reference.** Some choices are explicitly simplified for scope (single root Terraform config, placeholder ACM cert via `data` source, no live AWS apply needed at this tier).
- **Not your final shape.** You will fork it, add docs, surgically patch ≤30 LoC, and submit your fork.

---

## Submitting

1. Push everything to your private fork (with `VALIDATION.md` landing in `git log` before any other patch).
2. Confirm `aungpyaephyo-hx` is a read collaborator.
3. Reply to the invite email with the fork URL.
4. We schedule a 30-min walkthrough call within 5 working days.

Good luck.