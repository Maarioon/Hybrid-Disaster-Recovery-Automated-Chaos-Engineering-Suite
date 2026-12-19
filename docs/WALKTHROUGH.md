# Hands-on walkthrough: prove your disaster recovery works by breaking things safely

A disaster recovery plan you have never tested is a hope, not a plan. **Chaos engineering** means breaking parts of a system on purpose, under control, and measuring whether it recovers within your targets. This project provides the safety rules and the scoring as tested code, plus the AWS pieces: a site-to-site VPN to a (simulated) on-premises network, backups copied to a second region, and an AWS Fault Injection Service (FIS) experiment guarded by an alarm.

Time: about 90 minutes. Python 3.11+ locally. Terraform 1.6+ and a lab AWS account for the cloud part; **never run the FIS experiment against anything you cannot afford to lose.**

---

## Key ideas

| Term | Meaning |
|---|---|
| **RTO** | Recovery Time Objective: the longest acceptable outage (here 60 s by default) |
| **RPO** | Recovery Point Objective: the most data you can lose (here 1 s of replication lag) |
| **Stop condition** | An alarm that **automatically aborts** the experiment if damage exceeds what you allowed |
| **Blast radius** | How much of the system the experiment may touch (here at most 50 %) |

---

## Step 1. Tests

```powershell
git clone https://github.com/Maarioon/Hybrid-Disaster-Recovery-Automated-Chaos-Engineering-Suite.git
cd Hybrid-Disaster-Recovery-Automated-Chaos-Engineering-Suite
python -m venv .venv; .\.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
pytest -q
```

## Step 2. Refuse unsafe experiments (`chaos/plan.py`)

`validate(plan)` returns a list of errors; an empty list means the experiment may run. Rules:

1. `action` must be one of `stop-tasks`, `terminate-instances`, `cpu-stress`, `network-latency`, `az-blackhole`.
2. A `stop_condition_alarm` is **required**: no chaos without a safety net.
3. `target_percent` must be above 0 and **at most 50** (the default when omitted is 100, which is rejected, so you must choose a number deliberately).
4. In `environment: prod`, an `approved_by` is required.

Real outputs:

```text
valid plan (stop-tasks, alarm, 25 %)        -> []
{"action":"rm-rf","target_percent":90}      -> ["unknown action 'rm-rf'",
                                                'stop_condition_alarm is required',
                                                'target_percent must be in (0, 50]']
cpu-stress with alarm, prod, no percent     -> ['target_percent must be in (0, 50]',
                                                'production experiments need approved_by']
```

Wire `validate` into the pipeline that launches experiments so an unsafe plan cannot even be submitted.

## Step 3. Score the result (`chaos/score.py`)

`score(fault_at, samples, lag_s, rto_target_s=60, rpo_target_s=1.0)` takes the canary readings `(timestamp, ok)` and replication-lag readings and reports:

- **RTO**: time from the **first failure** after the fault to the **first success after the last failure** (so a flapping service is not declared recovered on its first lucky success),
- **RPO**: the maximum replication lag,
- `passed` only if both are within target.

Real runs on samples `ok at 0,10; fail at 11,20; ok at 40,50`, fault at 10:

```text
lag [0.2, 0.5]                      -> {'rto_s': 29, 'rpo_s': 0.5, 'passed': True,  'reason': 'ok'}
lag [2.0]                           -> {'rto_s': 29, 'rpo_s': 2.0, 'passed': False, 'reason': 'ok'}   RPO too high
lag [0.1], rto target 10 s          -> {'rto_s': 29, 'rpo_s': 0.1, 'passed': False, 'reason': 'ok'}   RTO too high
fails at 11 and 20, never recovers  -> {'rto_s': None, 'passed': False, 'reason': 'no recovery observed'}
no failures at all                  -> {'rto_s': 0.0, 'passed': True}
```

A system that never recovers returns `rto_s: None` and `passed: False`, never a flattering number.

## Step 4. The infrastructure (`terraform/main.tf`)

| Part | What it is |
|---|---|
| Two providers | Primary `us-east-1`, DR `us-west-2` (alias `dr`) |
| `aws_customer_gateway` + `aws_vpn_gateway` + `aws_vpn_connection` | A site-to-site IPsec VPN representing the on-premises link. The customer gateway IP `203.0.113.12` is a documentation address (TEST-NET), a placeholder: replace it with your real router's public IP or the VPN will never come up |
| `aws_backup_vault` in both regions + `aws_backup_plan.daily` | Daily 05:00 UTC backups with a **copy action to the DR region's vault**, 35 days retention in both |
| `aws_cloudwatch_metric_alarm.stop` | **Stop condition**: more than 50 target 5xx in one minute |
| `aws_iam_role.fis` | Role FIS assumes to run the experiment (attach only the permissions the actions need) |
| `aws_fis_experiment_template.latency` | Terminates 25 % of EC2 instances tagged `chaos-eligible=true`; aborts when the alarm fires |

Reading note: the template is *named* `latency` and described as terminating instances; the action it runs is `aws:ec2:terminate-instances`. Rename it if you add a real latency action. The role has no policy attached in this file, so add the EC2 permissions (for example terminate on tagged instances) before an experiment can actually act.

```powershell
aws sso login
cd terraform
terraform init
terraform validate
terraform plan -out tfplan
```

The backup plan has no *selection* (which resources to back up) in this file; add an `aws_backup_selection` for your tagged resources.

## Step 5. Run a game day

1. Tag a disposable test fleet `chaos-eligible=true`; run a canary hitting its load balancer every 5 s and log `(timestamp, ok)`.
2. Write the plan and run `validate`. Fix any errors.
3. Start the FIS experiment from the console or `aws fis start-experiment`.
4. Watch the stop alarm; if 5xx exceed 50 per minute the experiment stops itself.
5. Feed canary samples and lag readings to `score`. Record the result and what you will fix.
6. Restore a backup into the DR region once per quarter and time that too: a backup that has never been restored is also a hope.

## Exercises

1. Add `rto_ok` and `rpo_ok` fields to the output for clearer reports.
2. Make `validate` reject experiments scheduled outside business hours in prod.
3. Add an `aws_backup_selection` by tag and a restore-test runbook.
4. Add a second experiment that adds network latency, with its own alarm.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| FIS "not authorized" | Role has no permissions for the action | Attach a scoped policy to `chaos-fis` |
| VPN tunnel down | Placeholder customer gateway IP | Use your real device IP and configure its side |
| Nothing terminated | No instances carry the tag | Tag test instances `chaos-eligible=true` |
| Backups not appearing | No backup selection | Add `aws_backup_selection` |

## Clean up

`terraform destroy` (the VPN connection bills hourly, so do not leave it up).
