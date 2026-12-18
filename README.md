# Hybrid Disaster Recovery & Automated Chaos Engineering Suite

Prove availability instead of claiming it: VPN-connected hybrid environment, cross-region backups, FIS fault injection and measured RTO/RPO.

![Architecture](docs/architecture.svg)

## Problem

High availability means nothing until it is tested under failure. This suite pairs a hybrid network with controlled fault injection and turns the results into pass/fail numbers.

## Architecture

- A simulated on-prem network connects through a Site-to-Site VPN; workloads run in Auto Scaling Groups and ECS Fargate.
- AWS Backup copies recovery points to a second region; restore drills verify them.
- AWS FIS experiments (AZ loss, CPU stress, network latency) run with a CloudWatch alarm as a stop condition; synthetic canaries record availability.
- A scorer converts canary and replication evidence into RTO/RPO and compares them with the SLA.

| Component | Role |
|---|---|
| `chaos/plan.py` | Validates experiment plans: stop condition, scope, blast radius |
| `chaos/score.py` | RTO/RPO from canary samples; SLA verdict |
| `terraform/` | Customer gateway + VPN, backup vault/plan with cross-region copy, FIS template |

## Operational challenges and how this design handles them

| Challenge | Approach |
|---|---|
| Experiments with no safety net | Plan validator rejects a plan without a stop condition or with scope over 50% |
| Untested backups | Backup plan includes a copy action; drills are part of the runbook |
| Vague SLAs | Score output is numeric and compared against explicit targets |

## Getting started

```bash
pip install -r requirements-dev.txt && python -m pytest
cd terraform && terraform init -backend=false && terraform validate
```

## How to prove it works

- `pytest` validates plans and scoring.
- `terraform validate`.
- Run an FIS experiment in a sandbox and feed the canary samples to `chaos.score`.

## Layout

```
src dirs   chaos
terraform/  infrastructure
tests/      unit tests
```

## License

MIT
