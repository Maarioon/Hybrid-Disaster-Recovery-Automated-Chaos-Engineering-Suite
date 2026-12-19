# Hybrid Disaster Recovery & Automated Chaos Engineering Suite

> **New here? Start with the [step-by-step guide](docs/STEP-BY-STEP.md)** and the **[hands-on walkthrough](docs/WALKTHROUGH.md).** The guide walks through prerequisites, setup, building each component, deploying, verifying, troubleshooting and adapting the project to your own.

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

Full detail, with Windows and macOS/Linux commands, expected output and troubleshooting, is in the [step-by-step guide](docs/STEP-BY-STEP.md). The short version:

1. Install Git and Python 3.11+ (add Docker Desktop and Terraform if the guide's prerequisites list them).
2. Clone and enter the repo: `git clone https://github.com/Maarioon/Hybrid-Disaster-Recovery-Automated-Chaos-Engineering-Suite.git` then `cd` into it.
3. Create and activate a virtual environment: `python -m venv .venv` then `.\.venv\Scripts\Activate.ps1` (Windows) or `source .venv/bin/activate` (macOS/Linux).
4. Install and test:

```bash
pip install -r requirements-dev.txt && python -m pytest
cd terraform && terraform init -backend=false && terraform validate
```

5. Continue with *Build and understand it, step by step* in the guide to run the stack, deploy and adapt it.

## How to prove it works

- `pytest` validates plans and scoring.
- `terraform validate`.
- Run an FIS experiment in a sandbox and feed the canary samples to `chaos.score`.

## Layout

Every tracked file and what it is for (the step-by-step guide explains each one in depth):

| Path | What it is |
|---|---|
| `.github/workflows/ci.yml` | GitHub Actions pipeline (lint, test, validate on every push and pull request) |
| `README.md` | Project overview |
| `chaos/plan.py` | Experiment plan validation: no chaos without a safety net. |
| `chaos/score.py` | Score an experiment from canary samples [(t, ok)] and replication lag samples. |
| `conftest.py` | pytest configuration so tests can import the project from the repo root |
| `docs/architecture.md` | Documentation |
| `requirements-dev.txt` | Python dependencies |
| `terraform/main.tf` | Terraform configuration (10 resources) |
| `terraform/versions.tf` | Terraform and provider version pins |
| `tests/test_core.py` | Unit tests (3 test functions) |

## License

MIT
