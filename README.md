# Azure Landing Zone Lab

A hands-on Azure infrastructure and monitoring lab built with Terraform and GitHub Actions. The project combines federated identity, scoped deployment permissions, network segmentation, Azure Policy, and practical monitoring across five log sources.

This is a single-subscription learning environment. It demonstrates landing zone building blocks; management group hierarchy, subscription vending, hub-and-spoke connectivity, and production availability are outside the current implementation.

## Architecture

```mermaid
flowchart TD
    GH[GitHub Actions] -->|OIDC: plan identity| PLAN[Terraform plan]
    PLAN --> ART[Saved plan artifact]
    ART --> REVIEW[GitHub environment: lab / reviewer approval]
    REVIEW -->|OIDC: apply identity| APPLY[Terraform apply]
    PLAN --> STATE[Azure Blob remote state]
    APPLY --> STATE
    APPLY --> RG[Platform resource group / West Europe]
    RG --> NET[VNet / app and data subnets / NSGs]
    RG --> POLICY[Allowed locations and required tag policies]
    RG --> BUDGET[Monthly budget / EUR 50 / email notifications]
    RG --> VM[Ubuntu VM / managed identity / AMA]
    RG --> BLOB[Workload Blob Storage]
    VM -->|AMA: Syslog, performance counters, Heartbeat| LAW[Log Analytics workspace]
    BLOB -->|Blob diagnostic setting| LAW
    SUB[Subscription Activity Log] -->|Administrative and Policy| LAW
    ENTRA[Entra ID audit events] -->|Tenant diagnostic setting / manual setup| LAW
    GH --> REVIEWAPP[GitHub environment: lab / app deployment approval]
    REVIEWAPP -->|OIDC: apply identity / source ZIP| WEB[Linux App Service / Python 3.14 / F1]
    RG --> WEB
    WEB -->|Flask / Microsoft OpenTelemetry| AI[Application Insights]
    APP[Optional local Flask application] -->|Microsoft OpenTelemetry| AI
    AI --> LAW
    LAW --> DASH[Portal dashboard / pinned KQL charts]
    LAW --> ALERT[Policy deny, low disk space, missing Heartbeat, HTTP 500 alerts]
    ALERT --> AG[Action group / email]
```

The public IP attached to the VM provides explicit outbound connectivity. The app subnet NSG blocks inbound connections, including SSH. Administration uses Azure Run Command. The Flask application runs separately in Linux App Service and can also be exercised locally. The F1 Web App has a public HTTPS endpoint and is not integrated with the lab subnets or their NSGs.

## Implemented components

| Area | Implementation |
|---|---|
| Deployment | Manual GitHub Actions workflow with separate plan and apply jobs |
| Authentication | GitHub OIDC federation; no Azure client secret in the workflow |
| Approval | Apply job uses the protected GitHub environment `lab` |
| State | Azure Blob backend with Entra authentication and state locking |
| Networking | `10.80.0.0/16` VNet, app and data subnets, subnet NSGs |
| Governance | Resource-group-scoped policies requiring West Europe and the `owner` and `environment` tags for applicable resources |
| Cost control | EUR 50 monthly resource group budget; direct email notifications at 80% and 100% |
| Storage | Standard LRS workload account, private container, Shared Key disabled |
| VM | Ubuntu 24.04, Standard B2s, 32 GB Standard SSD, system-assigned identity |
| OS collection | AMA with a Linux DCR for Syslog and CPU, memory, and disk counters; agent Heartbeat verification |
| VM dashboard | CPU/memory and root filesystem charts pinned manually in the Azure portal |
| Application hosting | Python 3.14 Linux Web App on a Free F1 App Service Plan; source deployment through GitHub Actions |
| Application collection | Flask application instrumented in code with Microsoft OpenTelemetry, using the existing Application Insights resource |
| Alerting | Policy-denial, low root disk space, missing agent Heartbeat, and HTTP 500 log alerts connected to an email action group |
| Identity audit | Entra `AuditLogs` export configured separately in the portal |

Private subnets have default outbound access disabled. The data subnet permits inbound PostgreSQL traffic on TCP 5432 from the app subnet, then denies other inbound traffic. The app subnet denies all inbound traffic. NSGs are stateful; these inbound rules do not block response traffic for permitted outbound connections.

## Repository layout

```text
.github/workflows/
  azure-oidc-check.yml         # OIDC, subscription, and state storage access checks
  terraform-plan.yml           # Saved plan, approval, and apply
  deploy-app.yml               # Approved OIDC deployment of the Flask source ZIP
bootstrap/roles/
  resource-group-bootstrap.json
  activity-log-export.json
  app-service-config-reader.json
infra/
  backend.tf                   # Existing remote state storage
  versions.tf                  # Terraform and provider requirements
  providers.tf
  variables.tf                 # Alert email and VM public SSH key
  main.tf                      # Platform resource group and tags
  network.tf                   # VNet and subnets
  security.tf                  # NSGs and subnet associations
  policy.tf                    # Allowed locations and required tag assignments
  budget.tf                    # Monthly budget and cost notification thresholds
  storage.tf                   # Workload storage, container, Blob diagnostics
  monitoring.tf                # Workspace, Activity Log export, action group
  alerts.tf                    # Policy deny, low root disk space, missing Heartbeat
  monitoring-vm.tf             # Public IP, NIC, and Linux VM
  monitoring-syslog.tf         # AMA, Syslog/performance DCR, and association
  application-insights.tf      # Workspace-based Application Insights
  app-service.tf               # Linux F1 plan, Python Web App, application settings
  app-alerts.tf                # HTTP 500 scheduled query alert
apps/monitoring-demo/
  app.py                       # Flask success and error routes; OpenTelemetry setup
  requirements.txt             # Flask, Gunicorn, Microsoft OpenTelemetry
```

## Prerequisites and bootstrap

- Azure subscription and permission to prepare the required resources and RBAC assignments.
- Terraform 1.17.2 for the current workflow; configuration permits `>= 1.17.2, < 2.0.0`.
- AzureRM provider pinned to `5.15.0` in the configuration and dependency lock file.
- Azure CLI for local authentication and troubleshooting.
- Python 3.10+ for the application exercise; the lab was exercised with Python 3.14.10.
- Two Entra app registrations/service principals for GitHub federation: plan and apply.
- An existing Azure Storage backend, prepared before Terraform initialization.

The existing backend uses account `stalztfstatedc01`, container `tfstate`, and blob key `landing-zone-lab.tfstate`. These bootstrap resources are separate from the workload resources in `infra/`. The workload account is `stalzworkloaddc01`, with container `monitoring-demo`.

When adapting the repository, replace the globally unique storage account and Web App names, backend configuration, scopes in bootstrap role definitions, and identity configuration. The provider disables automatic resource provider registration; an authorized subscription administrator must register any missing providers, including Microsoft.Web for App Service.

### Identity and access model

The lab uses the following separately configured assignments:

| Identity | Role | Scope |
|---|---|---|
| Plan identity | Reader | Subscription |
| Plan identity | Custom App Service Configuration Reader | Demo Web App only |
| Plan and apply identities | Storage Blob Data Contributor | Terraform state storage account |
| Apply identity | Contributor | Platform resource group |
| Apply identity | Resource Policy Contributor | Platform resource group |
| Apply identity | Custom Activity Log Export Operator | Subscription |
| Interactive user | Storage Blob Data Contributor | Workload demo container, for Blob exercises |

The plan identity needs state write permissions for locking. Azure resource ownership does not automatically grant Blob data access through Entra ID.

Terraform also reads protected App Service configuration during refresh. Reader alone does not include `Microsoft.Web/sites/config/list/action`. The custom role in `bootstrap/roles/app-service-config-reader.json` adds only this operation and is assigned to `app-alz-demo-dc01`. It permits reading sensitive app settings and connection strings; it does not permit configuration changes. The deployment workflow reuses the apply identity's existing resource-group Contributor assignment.

The resource group bootstrap custom role was used temporarily to create the platform resource group. Its assignment was removed after resource-group-scoped permissions were established. The Activity Log Export Operator role manages diagnostic settings at its assigned subscription scope and descendants; its permissions are not limited to one named setting.

Configure the plan identity's federated credential for the repository's `main` branch and the apply identity's credential for the GitHub environment `lab`. Use the exact subject emitted for the repository, including immutable owner/repository IDs where applicable. Issuer: `https://token.actions.githubusercontent.com`; audience: `api://AzureADTokenExchange`.

### GitHub configuration

Repository variables:

| Variable | Purpose |
|---|---|
| `AZURE_CLIENT_ID` | Plan identity client ID |
| `AZURE_TENANT_ID` | Entra tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Target subscription ID |
| `ALERT_EMAIL` | Notification email address |
| `VM_ADMIN_SSH_PUBLIC_KEY` | Administrator public SSH key; keep the private key local |

Create environment `lab` with variable `AZURE_APPLY_CLIENT_ID` for the apply identity. Configure a required reviewer and restrict deployment branches to `main`. In the solo lab, self-review is allowed and administrator bypass is disabled. Save and verify the reviewer setting: merely naming an environment does not enforce approval.

The Terraform workflow maps the email and public key to `TF_VAR_alert_email_address` and `TF_VAR_vm_admin_ssh_public_key`. Terraform uses OIDC environment variables directly. The OIDC check and application deployment workflows use `azure/login`; application deployment uses `AZURE_APPLY_CLIENT_ID` from environment `lab`.

## Deployment workflow

1. Make changes, then run `terraform -chdir=infra fmt` and `terraform -chdir=infra validate` locally after initialization.
2. Commit and push the intended files.
3. Open **Actions > Terraform plan and apply > Run workflow** on `main`.
4. Review the plan before approving deployment in environment `lab`.
5. The apply job downloads and applies the saved binary plan from the same run.

The plan job checks formatting, initializes the backend, validates the configuration, and generates `tfplan`. The artifact is retained for one day. The apply job initializes the same backend and applies that saved plan. Terraform and application deployment share a concurrency group, preventing those workflows from changing the lab simultaneously. Backend locking also coordinates access to the state. Saved plans may contain sensitive values and should be treated as sensitive artifacts.

The workflow uses pinned action commit SHAs and `terraform init -lockfile=readonly`. Keep `infra/.terraform.lock.hcl` committed. If adding provider checksums for both local Windows and the Linux runner, run from `infra/` and commit the updated lock file:

```powershell
terraform providers lock -platform=windows_amd64 -platform=linux_amd64
```

For local planning, sign in with Azure CLI, select the intended subscription, and supply both Terraform input variables. The GitHub variables are not automatically available in a local terminal.

### Checking repeatability

After applying a change, run the workflow again and check for `No changes` in the generated plan. The latest repeated workflow apply completed with `0 added, 0 changed, 0 destroyed`.

Two configuration differences were investigated during this check:

- **Blob diagnostics:** Azure returned a null `logAnalyticsDestinationType` while Terraform explicitly requested `Dedicated`. The optional `log_analytics_destination_type` argument was removed from the Blob diagnostic setting. Blob logs continue to use `StorageBlobLogs`, as verified in the lab.
- **VM patching:** the VM had `AutomaticByPlatform` patching with the user-schedule safety bypass enabled, while Terraform proposed disabling the bypass. The VM configuration now explicitly declares `patch_mode = "AutomaticByPlatform"` and `bypass_platform_safety_checks_on_user_schedule_enabled = false`.

These differences were addressed in the configuration without adding broad `ignore_changes` rules. Patching configuration is separate from AMA and the Syslog collection rule.

## Governance: required resource tags

The built-in **Require a tag on resources** definition is assigned twice using Terraform `for_each`:

| Assignment | Required tag |
|---|---|
| `require-owner-tag-lab` | `owner` |
| `require-environment-tag-lab` | `environment` |

Both assignments have Deny enforcement and are scoped to `rg-alz-platform-lab`. The built-in policy uses Indexed mode and does not apply to resource groups or unsupported resource types. It checks the existence of the tag key, not whether the value is non-empty or belongs to an approved list. It does not automatically add tags or repair existing resources.

The test below was denied because both tags were missing:

```powershell
az network nsg create --resource-group rg-alz-platform-lab --name nsg-tag-policy-test --location westeurope
```

The same creation succeeded with both tags present:

```powershell
az network nsg create --resource-group rg-alz-platform-lab --name nsg-tag-policy-test --location westeurope --tags owner=donaldcarol environment=lab
```

The temporary test NSG was then deleted:

```powershell
az network nsg delete --resource-group rg-alz-platform-lab --name nsg-tag-policy-test
```

Other applicable assignments remain in effect. Providing the required tags does not bypass the allowed-locations policy.

## Monitoring: five practical log sources

| Source | Collection mechanism | Workspace table | Verified exercise |
|---|---|---|---|
| Subscription management operations | Subscription diagnostic setting | `AzureActivity` | Policy denied an East US NSG deployment |
| Blob data operations | Diagnostic setting on `/blobServices/default` | `StorageBlobLogs` | Upload, download, and delete |
| Linux guest OS | AMA + DCR + association; agent Heartbeat | `Syslog`, `Perf`, `Heartbeat` | Syslog filtering, performance charts, disk and Heartbeat alert tests |
| Application | Microsoft OpenTelemetry + Application Insights | `AppRequests`, `AppExceptions` | Local and App Service HTTP 200/500 requests, exception correlation, and HTTP 500 alert email |
| Entra tenant audit | Tenant diagnostic setting, configured manually | `AuditLogs` | Test group created and deleted |

Subscription Activity Log export includes Administrative and Policy events across the subscription. Filtering by resource group in KQL limits query results, not ingestion. Entra export is tenant-wide. An existing export named `diagnostic new` to an older monitoring workspace was preserved.

Log delivery is asynchronous. Generate test events after enabling collection and allow time for ingestion. If data is missing, verify the source event, collection configuration, destination workspace, time range, and filters. An alert rule is separate from collecting logs.

### 1. Activity Log and Azure Policy

The lab policy assignment is scoped to `rg-alz-platform-lab`. The built-in policy applies its own resource-type exclusions, including global resources.

This deliberate test is expected to fail with `RequestDisallowedByPolicy`:

```powershell
az network nsg create --resource-group rg-alz-platform-lab --name nsg-policy-test-eastus --location eastus --tags owner=donaldcarol environment=lab
```

```kusto
AzureActivity
| where TimeGenerated > ago(24h)
| where ResourceGroup =~ "rg-alz-platform-lab"
| where CategoryValue =~ "Policy"
| where OperationNameValue =~ "Microsoft.Authorization/policies/deny/action"
| project TimeGenerated, OperationNameValue, ActivityStatusValue, Properties_d
| order by TimeGenerated desc
```

The scheduled query alert checks every five minutes over a fifteen-minute window. Any matching event triggers a severity 2 alert through the action group. Email delivery was tested both with an action group sample and an actual policy-denial alert. The rule is stateful; every new event does not necessarily produce a new email while the alert remains fired.

### 2. Blob resource logs

Upload `monitoring-test.txt` into `monitoring-demo`, download it, and delete it. Use Entra authentication with Storage Blob Data Contributor on the container. Diagnostic setting `diag-alz-workload-blob` exports StorageRead, StorageWrite, and StorageDelete into the resource-specific table.

```kusto
StorageBlobLogs
| where TimeGenerated > ago(2h)
| where AccountName == "stalzworkloaddc01"
| where Uri contains "monitoring-test.txt"
| where OperationName in ("PutBlob", "GetBlob", "DeleteBlob")
| project TimeGenerated, OperationName, StatusCode, StatusText, AuthenticationType
| order by TimeGenerated desc
```

The exercise observed `PutBlob` / 201, `GetBlob` / 200, and `DeleteBlob` / 202 with OAuth authentication. Browser preflight requests are separate events; `AnonymousPreflight` does not mean that anonymous access to the file is allowed.

### 3. Linux Syslog

The DCR collects the `user` facility at Warning, Error, Critical, Alert, and Emergency levels. It does not collect Info or Debug messages. In **VM > Run command > RunShellScript**, execute:

```bash
set -e
systemctl is-active azuremonitoragent
systemctl is-active rsyslog
logger -p user.info -t alz-lab "ALZ filter test: INFO should stay local"
logger -p user.warning -t alz-lab "ALZ filter test: WARNING should reach Azure"
journalctl -t alz-lab --since "5 minutes ago" --no-pager
```

Both messages should appear locally; only Warning should arrive through this DCR:

```kusto
Syslog
| where TimeGenerated > ago(1h)
| where SyslogMessage contains "ALZ filter test"
| project TimeGenerated, Computer, Facility, SeverityLevel, ProcessName, SyslogMessage
| order by TimeGenerated desc
```

AMA collects guest OS data according to a DCR. Azure platform metrics such as VM CPU are also available without AMA. The lab DCR now collects both Syslog and performance counters; see [VM monitoring, dashboard, and alert tests](#vm-monitoring-dashboard-and-alert-tests) for the performance configuration and exercises.

### 4. Application telemetry

The Flask application was first exercised locally, then published to Azure App Service on December 14, 2026. Both use the same code-level OpenTelemetry setup and workspace-based Application Insights resource. App Service publishing and the verified HTTP 500 alert are described in [App Service deployment and HTTP 500 alert](#app-service-deployment-and-http-500-alert).

From the repository root, prepare an isolated environment:

```powershell
python -m venv apps/monitoring-demo/.venv
.\apps\monitoring-demo\.venv\Scripts\python.exe -m pip install Flask microsoft-opentelemetry
```

Copy the Connection String from **appi-alz-demo-lab > Overview**, then set these variables and start the application in the same terminal:

```powershell
$env:APPLICATIONINSIGHTS_CONNECTION_STRING = "PASTE_CONNECTION_STRING_HERE"
$env:OTEL_SERVICE_NAME = "alz-monitoring-demo"
.\apps\monitoring-demo\.venv\Scripts\python.exe apps/monitoring-demo/app.py
```

Keep the connection string outside source code. The app binds to `127.0.0.1:5000` with debug and the reloader disabled. Live Metrics and performance counters are disabled in this exercise.

- Open `http://localhost:5000/`: HTTP 200 with a greeting.
- Open `http://localhost:5000/error`: intentional HTTP 500 caused by `RuntimeError`.
- A browser request for `/favicon.ico` can return 404 because that route is not implemented.
- Stop the local app with Ctrl+C when finished.

Run the following query from the **Log Analytics workspace** to correlate a failed request and its exception:

```kusto
AppRequests
| where TimeGenerated > ago(1h)
| where AppRoleName == "alz-monitoring-demo"
| where ResultCode == "500"
| join kind=inner (
    AppExceptions
    | where TimeGenerated > ago(1h)
    | where AppRoleName == "alz-monitoring-demo"
) on OperationId
| project TimeGenerated, Request = Name, ResultCode, ExceptionType, OuterMessage, OperationId
```

The shared `OperationId` links the request to its cause. Workspace table names are used here; the Application Insights query scope can expose aliases such as `requests` and `exceptions`.

The hosted test produced two exception records for each failed operation: the Flask error log and the instrumented exception. Multiple exception rows with the same `OperationId` do not mean multiple failed HTTP requests. The HTTP 500 alert counts `AppRequests`, not exception records.

### 5. Entra audit logs

This integration was created manually under **Entra ID > Monitoring & health > Diagnostic settings**:

- Setting: `diag-alz-entra-audit-lab`.
- Category: AuditLogs only.
- Destination: `law-alz-platform-lab`.

Configuring the export requires an appropriate Entra role, at least Security Administrator. Subscription Owner does not automatically grant tenant administration rights. These tenant permissions are separate from the Terraform workflow identities' Azure RBAC permissions.

The test created and deleted an empty Security group named `grp-alz-audit-demo`, using Assigned membership and no role assignments. The group has been removed; its audit records remain according to retention.

```kusto
AuditLogs
| where TimeGenerated > ago(2h)
| where tostring(TargetResources) contains "grp-alz-audit-demo"
| project TimeGenerated, ActivityDisplayName, Result, InitiatedBy, TargetResources
| order by TimeGenerated desc
```

The observed events were `Add group` and `Delete group`, both successful. This example does not configure sign-in log collection.

## VM monitoring, dashboard, and alert tests

The following exercises were completed on December 10, 2026 using `vm-alz-monitoring-lab`. The existing AMA installation, workspace, DCR, and VM association were reused.

### Data collection and interpretation

`infra/monitoring-syslog.tf` adds these counters to the existing Linux DCR with a 60-second sampling interval. Its data flow routes both `Microsoft-Syslog` and `Microsoft-Perf` to `platform-workspace`.

| Signal | Counter configured in the DCR | Workspace data |
|---|---|---|
| Guest CPU usage | `Processor(*)\% Processor Time` | `Perf`; per-CPU instances and aggregate instance `total` |
| Used memory percentage | `Memory(*)\% Used Memory` | `Perf`; instance `Memory` |
| Free filesystem space percentage | `Logical Disk(*)\% Free Space` | `Perf`; mount points including `/` |
| Agent heartbeat | Periodic AMA health signal | `Heartbeat` |

CPU, memory, and free space values are percentages. A sample count is the number of records, not a usage percentage. Mount points such as `/boot`, `/dev`, and `/run` do not each represent a separate Azure managed disk; some are special or temporary filesystems. The root filesystem exercise filters to `/`.

Average and peak CPU/memory over the last 30 minutes:

```kusto
Perf
| where TimeGenerated > ago(30m)
| where Computer =~ "vm-alz-monitoring-lab"
| where
    (ObjectName == "Processor"
        and CounterName == "% Processor Time"
        and InstanceName == "total")
    or
    (ObjectName == "Memory"
        and CounterName == "% Used Memory"
        and InstanceName == "Memory")
| extend Indicator = iff(ObjectName == "Processor", "CPU", "Memory")
| summarize
    AveragePercent = round(avg(CounterValue), 2),
    PeakPercent = round(max(CounterValue), 2),
    Samples = count()
    by Indicator
```

The peak is the maximum collected sample; short spikes between samples can be missed. These guest counters are stored in Log Analytics. They do not automatically appear in the VM's platform Metrics selector.

### Dashboard

The portal dashboard is named **Azure Landing Zone Lab**. It was configured manually and is not provisioned by this repository's Terraform configuration.

Run the following queries in **law-alz-platform-lab > Logs**, then use **Pin to dashboard**. Open the dashboard from the Azure portal menu. To rename a tile, use dashboard Edit mode and the tile's settings, override its title if required, apply the change, and save the dashboard.

**VM - CPU and memory usage**:

```kusto
Perf
| where TimeGenerated > ago(30m)
| where Computer =~ "vm-alz-monitoring-lab"
| where
    (ObjectName == "Processor"
        and CounterName == "% Processor Time"
        and InstanceName == "total")
    or
    (ObjectName == "Memory"
        and CounterName == "% Used Memory"
        and InstanceName == "Memory")
| extend Indicator = iff(ObjectName == "Processor", "CPU", "Memory")
| summarize UsagePercent = avg(CounterValue)
    by bin(TimeGenerated, 1m), Indicator
| render timechart
```

**VM - Root filesystem free space (%)**:

```kusto
Perf
| where TimeGenerated > ago(30m)
| where Computer =~ "vm-alz-monitoring-lab"
| where ObjectName == "Logical Disk"
| where CounterName == "% Free Space"
| where InstanceName == "/"
| summarize FreeSpacePercent = avg(CounterValue)
    by bin(TimeGenerated, 1m)
| render timechart
```

`bin(TimeGenerated, 1m)` groups samples into one-minute buckets. A free space value of 70 means 70% free and approximately 30% used. A nearly flat disk chart is expected when files are not being added or removed.

### Alert rules and verified tests

Both VM rules are Terraform-managed in `infra/alerts.tf`, use severity 2, and invoke the existing `ag-alz-platform-lab` action group. The query scope is the workspace; each query filters the specific VM by its `_ResourceId`.

| Rule | Condition | Evaluation / lookback | Test result |
|---|---|---|---|
| `alert-alz-root-disk-low` | Average root free space below 20% | Every 5 minutes / last 5 minutes | Temporarily raised threshold to 100%; Fired and email confirmed; restored threshold to 20% |
| `alert-alz-heartbeat-missing` | Heartbeat row count below 1 | Every 5 minutes / last 10 minutes | Stopped AMA while VM stayed running; Fired and notification confirmed; restarted AMA; Resolved and recovery email confirmed |

The disk test changed the threshold instead of filling the filesystem. Its normal threshold and display name were restored after the test. The latest repository configuration has the Heartbeat rule disabled (`enabled = false`) for planned lab downtime; re-enable it through Terraform when resuming the exercise. This describes the committed configuration, not a live check of Azure's current state.

`PT5M` and `PT10M` are ISO 8601 durations. `evaluation_frequency` controls how often a rule runs; `window_duration` controls how much recent data it examines. The alert service applies the time window even though the rule's KQL does not contain `ago(10m)`.

The Heartbeat query returns a row per signal. `time_aggregation_method = "Count"`, `operator = "LessThan"`, and `threshold = 1` mean that zero rows in the evaluation window satisfy the condition. Missing Heartbeat indicates a collection problem: VM shutdown, agent failure, connectivity, or ingestion delay can all be involved. It is not proof by itself that the VM is down.

### Stop and restart AMA for the Heartbeat test

Use **VM > Operations > Run command > RunShellScript**. Stop only the monitoring agent and verify the service state:

```bash
set -e
systemctl stop azuremonitoragent
systemctl show azuremonitoragent --property=ActiveState --property=SubState
date -u
```

Expected state: `ActiveState=inactive` and `SubState=dead`. Confirm that new Heartbeat records stop arriving, then allow the ten-minute lookback to expire and the next evaluation to run. Stopping AMA also pauses guest performance and Syslog collection. Run Command uses the separate Azure VM Agent and remains available.

After the test, restart AMA:

```bash
set -e
systemctl start azuremonitoragent
systemctl is-active azuremonitoragent
```

Expected state: `active`. Check the latest signal in the workspace:

```kusto
Heartbeat
| where TimeGenerated > ago(1h)
| where Computer =~ "vm-alz-monitoring-lab"
| summarize LastHeartbeat = max(TimeGenerated)
| extend MinutesSinceHeartbeat = datetime_diff("minute", now(), LastHeartbeat)
```

The test initially still showed ten signals in the last ten minutes. The stop was then confirmed explicitly before testing again. This illustrates why checking the actual data is necessary when an alert has not fired.

### Alert state and recovery

Use **Azure Monitor > Alerts** for fired/resolved instances; **Alert rules** shows configuration even when no incident is active. The Heartbeat alert is associated with the workspace, so a filter limited to the VM resource can hide it.

- `enabled` controls whether the rule evaluates data.
- `auto_mitigation_enabled = true` enables stateful automatic resolution after the condition clears. It does not restart the VM or agent, or repair the filesystem.
- For these five-minute log search alerts, automatic resolution requires the condition to remain clear for three frequency periods, approximately 15 minutes, plus processing timing.
- Remove the **Alert condition: Fired** filter to see resolved alerts; otherwise they disappear from that list when resolved.
- **User response: New** is separate from the system's Fired/Resolved condition and can remain New after recovery.

The lab confirmed both failure and recovery notifications for the Heartbeat test. For a production VM availability requirement, evaluate a platform availability metric alert separately; agent health and machine availability are different signals.

### Planned lab shutdown and startup

1. Before intentionally stopping the VM, set `enabled = false` only in the `heartbeat_missing` rule and apply through the workflow.
2. Stop the VM in the portal and verify **Stopped (deallocated)**. The disk and public IP remain allocated and billable.
3. On startup, start the VM and verify AMA is active and fresh Heartbeat records are arriving.
4. Set the Heartbeat rule back to `enabled = true` and apply through Terraform.

This procedure avoids treating planned lab shutdowns as incidents. Disabling the Heartbeat rule does not disable the other alert rules.

## App Service deployment and HTTP 500 alert

### Hosting and configuration

Terraform manages the hosting resources in `infra/app-service.tf`:

| Resource or setting | Configuration |
|---|---|
| App Service Plan | `asp-alz-demo-lab`, Linux, Free F1, West Europe |
| Web App | `app-alz-demo-dc01`, Python 3.14 |
| Public endpoint | `https://app-alz-demo-dc01.azurewebsites.net/` |
| Transport and publishing | HTTPS required; FTP disabled; FTP and WebDeploy basic authentication disabled |
| Always On | Disabled because F1 does not support it |
| Startup command | Explicitly empty; App Service detects `app.py` and starts Flask with Gunicorn |
| Tags | Inherited from the platform resource group |

The application settings are separate from the Python source:

| App setting | Purpose |
|---|---|
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Telemetry destination from the existing `azurerm_application_insights.demo` resource |
| `OTEL_SERVICE_NAME` | Identifies telemetry as `alz-monitoring-demo` |
| `SCM_DO_BUILD_DURING_DEPLOYMENT` | `true`: enables server-side build and dependency installation from `requirements.txt` |

The app calls `use_microsoft_opentelemetry` in `app.py`. It does not depend on the App Service-managed monitoring agent. The portal displayed a runtime-support warning for Python 3.14; code-level collection was nevertheless verified in `AppRequests` and `AppExceptions`. Do not enable a second instrumentation path without reviewing duplicate telemetry risks.

### Source deployment workflow

Infrastructure provisioning and code publishing are separate operations:

1. Run **Terraform plan and apply** to prepare or update the hosting resources.
2. Push application changes, then run **Deploy monitoring demo** on `main`.
3. Approve deployment to the protected GitHub environment `lab`.
4. The Ubuntu runner checks out the repository and creates a ZIP containing only `app.py` and `requirements.txt` at the archive root.
5. `unzip -t` checks archive integrity on the runner; it does not extract the application there.
6. `azure/login` authenticates using the apply identity through OIDC.
7. `az webapp deploy --type zip` sends the archive to App Service, which extracts the source, installs dependencies, and starts the app.

No local virtual environment, Terraform state, or developer credentials are included in the ZIP. Gunicorn runs the Flask application in App Service; the `app.run` block is only used for local execution.

The workflow uses `--track-status false`. A successful command confirms package acceptance, not application readiness or completion of all server-side build work. Allow for startup time. If needed, inspect **Web App > Deployment Center > Logs** or `az webapp log deployment show` to investigate build failures.

### Verified hosted application test

The following results were observed on December 14, 2026:

| Request | Expected and observed result |
|---|---|
| `GET /` | HTTP 200, `Success = true`, greeting returned; observed request duration 2 ms |
| `GET /error` | Intentional HTTP 500, `Success = false`; observed request duration 20 ms |
| Exception | `RuntimeError`: `Intentional error for the monitoring lab`, linked through `OperationId` |

Observed durations are individual samples, not performance guarantees. From the workspace, inspect hosted requests with:

```kusto
AppRequests
| where TimeGenerated > ago(30m)
| where AppRoleName == "alz-monitoring-demo"
| where tostring(parse_url(Url).Host) =~ "app-alz-demo-dc01.azurewebsites.net"
| project TimeGenerated, Name, ResultCode, Success, DurationMs, OperationId
| order by TimeGenerated desc
```

The host filter separates Web App traffic from the optional local application, which uses the same service name. The observed `Url` used HTTP behind the platform proxy even though the public endpoint requires HTTPS; filtering the parsed host works with either scheme.

### HTTP 500 alert configuration and test

`infra/app-alerts.tf` defines `azurerm_monitor_scheduled_query_rules_alert_v2.app_http_500`:

| Setting | Value |
|---|---|
| Rule name | `alert-alz-app-http-500` |
| Display name | `Monitoring demo returned HTTP 500` |
| Scope | Existing Log Analytics workspace |
| Query filters | Existing Application Insights resource ID, service name, Web App hostname, and `ResultCode == "500"` |
| Evaluation / lookback | Every 5 minutes / last 10 minutes |
| Condition | Matching request row count greater than 0 |
| Severity | 2 / Warning |
| Notification | Existing `ag-alz-platform-lab` email action group |
| Recovery | `auto_mitigation_enabled = true` |

The query returns request rows; Azure applies the evaluation window. It does not count exception records or aggregate all HTTP 5xx statuses. A single HTTP 500 is deliberately sufficient for this lab; production thresholds should reflect traffic volume and acceptable failure rates.

Test procedure:

1. Apply the rule through the Terraform workflow.
2. Visit `/error` once and confirm HTTP 500.
3. Allow for ingestion and the next five-minute evaluation.
4. Open **Monitor > Alerts** and find `Monitoring demo returned HTTP 500`.
5. Confirm the notification in the configured email inbox.
6. Stop generating errors and wait for stateful automatic resolution. Successful requests to `/` do not cancel earlier errors that are still inside the lookback window.

The test request was recorded at **07:53:54 Bucharest time on December 14, 2026**. Azure reported **Fired at 07:55:48**, and email delivery was confirmed. Automatic resolution was subsequently confirmed by the recovery email: the alert transitioned to Resolved after the condition cleared. Both failure and recovery notifications were verified for this HTTP 500 test.

### Troubleshooting encountered in the lab

- **F1 quota block:** before source deployment, the Web App entered `QuotaExceeded` and the publishing endpoint returned HTTP 403. The plan's `WPStopRequests` counter exceeded its reported limit of 15. An explicit Gunicorn startup command was cleared through Terraform before retrying. The next morning the app was `Running` with `usageState = Normal` and the counter at 0. The root cause of the repeated stops was not confirmed; recovery after quota reset does not prove that the startup change caused it. No paid plan upgrade was required for the successful test.
- **Plan identity authorization:** Terraform refresh failed on `Microsoft.Web/sites/config/list/action`. Assigning the supplemental configuration-reader role to the plan identity at the single Web App scope resolved that authorization failure.
- **Abandoned state lock:** a GitHub run cancelled during planning left the remote state locked. After confirming that no Terraform operation remained active, the matching lock was released with `terraform force-unlock`, and planning was retried. Never bypass locking or release a lock still owned by an active operation.

## Portal verification

| Component | Portal location |
|---|---|
| Policy assignment | Policy > Assignments; filter scope to the lab resource group |
| Monthly budget | Platform resource group > Cost Management > Budgets |
| Subscription export | Subscription > Activity log > Export Activity Logs |
| Blob export | Workload storage account > Monitoring > Diagnostic settings > Blob |
| AMA extension | VM > Settings > Extensions + applications |
| Syslog and performance rule | Azure Monitor > Data Collection Rules |
| VM dashboard | Azure portal > Dashboard > Azure Landing Zone Lab |
| App Service hosting | App Services > app-alz-demo-dc01; its App Service Plan is asp-alz-demo-lab |
| Application settings | Web App > Settings > Environment variables |
| F1 usage quotas | Web App > Quotas; internal counters can also be read through the plan usages API |
| Application telemetry | Application Insights > Performance / Failures, or workspace > Logs |
| Identity export | Entra ID > Monitoring & health > Diagnostic settings |
| Alerts | Azure Monitor > Alerts; Alert rules for configuration |

## Costs and lifecycle

The learning budget is EUR 50/month for the lab. Actual charges depend on runtime, ingestion, retention, alert evaluation, and other deployed resources.

### Configured monthly budget

Terraform manages budget `budget-alz-platform-lab` through `infra/budget.tf`:

| Setting | Value |
|---|---|
| Scope | `rg-alz-platform-lab` |
| Amount | EUR 50, with the scope's currency verified as EUR |
| Reset period | Monthly |
| Validity | December 1, 2026 through December 1, 2027 |
| First notification | Actual cost reaches or exceeds 80% / EUR 40 |
| Second notification | Actual cost reaches or exceeds 100% / EUR 50 |
| Recipient | `var.alert_email_address`, supplied by the GitHub variable `ALERT_EMAIL` |

The budget covers costs attributed to this resource group. Bootstrap state storage in `rg-alz-bootstrap` and resources in other groups are outside this budget. Notifications are sent directly through `contact_emails`, so the portal showing no action group for this budget is expected.

Budget notifications do not stop resources or impose a hard spending limit. Cost data and evaluation have delays; this is not a real-time cutoff.

### Resource estimates and pausing compute

Indicative public EUR rates checked on December 6, 2026 for West Europe:

| Component | Indicative rate |
|---|---|
| Standard B2s Linux VM | EUR 0.0438/hour of allocated runtime |
| Standard SSD E4 LRS, 32 GB | Approximately EUR 2.19/month, excluding operations |
| Standard IPv4 public IP | EUR 0.0046/hour, approximately EUR 3.36 per 730 hours |

Together these components are approximately EUR 38 per 730-hour month before telemetry, other lab services, operations, traffic, and taxes. These are reference estimates, not a budget guarantee. See the [Azure Retail Prices API](https://prices.azure.com/api/retail/prices) for current rates.

The workspace has 30-day retention and a configured daily quota of 0.1 GB. A daily cap is not a precise spending limit and can interrupt collection when reached.

The App Service Plan uses Free F1 shared compute with usage quotas and no production availability commitment. Application Insights ingestion, Log Analytics, alert evaluation, and other lab resources can still incur charges. A running Web App does not need the monitoring VM to be running. Review costs before changing the plan SKU; paid plan capacity can remain billable even when an app is stopped.

To pause VM compute charges, follow the [planned shutdown procedure](#planned-lab-shutdown-and-startup), use **Stop** in the Azure portal, and verify **Stopped (deallocated)**. Guest shutdown alone is insufficient. The disk and public IP remain billable. The lab retains them for future VM monitoring exercises. No guest log collection occurs while the VM is deallocated. Log alert rules can incur evaluation charges independently of VM runtime; disabling the Heartbeat rule does not disable other rules.

Manage Terraform-owned resources through Terraform. Review a new plan before removing resources. Bootstrap storage, Entra federation, manual role assignments, and the tenant diagnostic setting have separate lifecycles; do not delete the remote state storage while it is still needed to manage the lab. Preserve unrelated diagnostic settings and resources from other labs.

## Further exercises

- Write an application incident runbook using the verified HTTP 500 failure and recovery test.
- Extend VM monitoring with production availability checks and maintenance notification handling.
- Add application dashboard charts and evaluate production-oriented error-rate thresholds.
- Revisit custom policies, multiple assignments, and initiatives.
- Explore additional landing zone architecture patterns as separate changes.

## References

- [Terraform AzureRM backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)
- [GitHub OIDC with Microsoft Entra](https://learn.microsoft.com/en-us/entra/workload-id/workload-identity-federation-create-trust)
- [Azure Activity Log](https://learn.microsoft.com/en-us/azure/azure-monitor/fundamentals/activity-log)
- [Blob Storage monitoring](https://learn.microsoft.com/en-us/azure/storage/blobs/monitor-blob-storage)
- [Azure Monitor Agent](https://learn.microsoft.com/en-us/azure/azure-monitor/agents/azure-monitor-agent-manage)
- [Application Insights with OpenTelemetry](https://learn.microsoft.com/en-us/azure/azure-monitor/app/opentelemetry-enable?tabs=python)
- [Entra diagnostic settings](https://learn.microsoft.com/en-us/entra/identity/monitoring-health/howto-configure-diagnostic-settings)
- [Azure Cost Management budgets](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)
- [Built-in required tag policy](https://github.com/Azure/azure-policy/blob/master/built-in-policies/policyDefinitions/Tags/RequireTag_Deny.json)
- [Performance counter collection with AMA](https://learn.microsoft.com/en-us/azure/azure-monitor/vm/data-collection-performance)
- [Azure Monitor guest metric and legacy counter reference](https://learn.microsoft.com/en-us/azure/azure-monitor/vm/metrics-guest-reference)
- [Pin log query charts to dashboards](https://learn.microsoft.com/en-us/azure/azure-monitor/visualize/tutorial-logs-dashboards)
- [Stateful alert resolution](https://learn.microsoft.com/en-us/azure/azure-monitor/alerts/alerts-overview#stateful-alerts)
- [Configure Python on App Service](https://learn.microsoft.com/en-us/azure/app-service/configure-language-python)
- [Deploy ZIP packages to App Service](https://learn.microsoft.com/en-us/azure/app-service/deploy-zip)
- [Troubleshoot a stopped Web App and quota limits](https://learn.microsoft.com/en-us/troubleshoot/azure/app-service/error-403-web-app-stopped-message)
- [App Service configuration permissions](https://learn.microsoft.com/azure/role-based-access-control/permissions/web-and-mobile)
