# CSE363 – Azure Bonus (5 Marks)

**Mohamed Hany (23100836) & Malak Ibrahim (23101487)**

Live app: https://cloudnotes-zes25.denmarkeast.cloudapp.azure.com  (VM `vm-cloudnotes`, resource group `rg-cse363-azure-bonus`, Denmark East)

| File / folder | What it is |
|---|---|
| [`demo/Azure_Bonus_Demo.mp4`](demo/Azure_Bonus_Demo.mp4) | Demo video (6:57): the live app and the implemented services, tested from Azure Cloud Shell |
| [`demo/`](demo/) | The video plus screenshots of the data recovery (before, data lost, recovered) |
| `Azure_Bonus_Technical_Report.pdf` | Technical report (cover + 6 pages + screenshot appendix): implementation, AWS vs Azure comparison, cost, problems |
| `Azure_Bonus_Presentation.pdf` | 16-slide presentation for the demo / discussion |
| `Azure_Bonus_CLI_Commands.pdf` | All 77 commands in execution order: what each does, the command and its output (preparation steps are summarised and marked) |
| `Azure_Bonus_CloudShell_Tests.pdf` | 24 copy-paste tests for Azure Cloud Shell (what each proves, expected result, screenshot) |
| `scripts/cloudshell-tests.sh` | The same Cloud Shell tests as a plain script (best for copy-paste) |
| `diagram/` | Architecture diagram (SVG + PNG) |
| `screenshots/` | Portal & browser screenshots (A = networking, B = compute/app, C = disk/snapshot, D = blob/SAS, E = RBAC, F = cost) |
| `screenshots/cloudshell/` | Screenshots of the live tests in Azure Cloud Shell (20 Dec 2026) |
| `test screens/` | Earlier Cloud Shell screenshots (18 Dec 2026) |
| `app/` | Source code: Flask app, templates, Dockerfile, docker-compose.yml (Flask + Caddy), Caddyfile, requirements.txt |
| `scripts/all-commands.ps1` | Every command in order (reference) |
| `scripts/vm-setup.sh` | Runs on the VM: formats/mounts the data disk, installs Docker |
| `scripts/mi-test.sh` | Runs on the VM: managed-identity least-privilege test (read 200 / write 403 / delete 403) |
| `scripts/cleanup.ps1` | **Run after recording the demo video** – deletes everything (stops all charges) |
| `logs/commands.jsonl` | Log of the executed commands with timestamp and output (`prep_commands.json`: preparation steps, written up afterwards) |
| `docs/src/` | HTML sources of the three PDFs (editable) |

HTTPS: a Caddy container in front of Flask gets a free Let's Encrypt certificate automatically and redirects HTTP to HTTPS (NSG allows 80 and 443).

SSH into the VM (only works from the admin IP allowed in the NSG):

```
ssh -i ~/.ssh/cloudnotes_azure azureuser@cloudnotes-zes25.denmarkeast.cloudapp.azure.com
```

Estimated cost while everything is running: ~0.48 USD/day (~14.3 USD/month). Delete with `scripts/cleanup.ps1` when done.
