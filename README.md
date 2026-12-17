# Azure Monitor workbooks for an Enterprise Scale platform team

Azure Monitor workbooks (and Grafana dashboards) for the team that runs the shared platform of an
Enterprise Scale (Azure Landing Zone) deployment. They are built for a **Virtual WAN** based landing zone.

There are two kinds of workbook:

- **Dashboards** show the state of the whole estate, for routine checks. These are *Platform health*,
  *Backup & Recovery*, *Azure VMware Solution*, *Microsoft Sentinel operations*, *Privileged access*, *Microsoft 365 licensing* and
  *Expiry and renewals*, *Internet exposure*, *FinOps hubs*, *Azure Policy compliance*, *Public IP addresses*, *Azure Bastion*, *Azure Firewall*, *DNS*,
  *Cloud Center of Excellence* and *Well-Architected Framework*. The *Monthly availability report* is a dashboard laid out to print, for service reviews.
- **Troubleshooters** each answer one question. You type in what you know (an IP, a name, a user, a correlation
  id) and they work out the rest. They are for tickets and incidents.

## The workbooks

Each workbook has a reference page in [docs/](docs/README.md) listing every tab and panel, what it reports, where its data comes from and what its columns mean.

| Workbook | Kind | Use it to answer | Main users |
|---|---|---|---|
| [Platform health](workbook/alz-platform-health.workbook.json) | Dashboard | Is the platform healthy, and where are the problems? Covers health, capacity, throughput, governance, security and monitoring coverage across 19 tabs | Whole platform team; the daily check |
| [Backup & Recovery](workbook/backup-recovery.workbook.json) | Dashboard | Is everything that should be protected backed up or replicated, and could it be restored? | Platform operations, BC/DR owners |
| [Azure VMware Solution](workbook/avs.workbook.json) | Dashboard | Are the private clouds healthy, do they have room to grow, are they connected and monitored, and what are vCenter, ESXi and NSX reporting? | VMware / AVS team, platform operations |
| [Microsoft Sentinel operations](workbook/sentinel.workbook.json) | Dashboard | Is Sentinel collecting what it should, are its detections and automation running, is the incident queue being worked, what does it cost, and is Purview data arriving? | The team that runs Sentinel, SOC leads |
| [Privileged access](workbook/privileged-access.workbook.json) | Dashboard | Who is using privileged access, were the activations properly approved, what was granted outside PIM, and do admins sign in safely? | Identity and security owners, auditors |
| [Microsoft 365 licensing](workbook/m365-licensing.workbook.json) | Dashboard | How have user licences moved: what was assigned and removed by product, how far each rose and fell, who moved between suites (E3, E5, E7), and who gained or lost Copilot and Power Platform licences? With the [licence position script](scripts/m365-licensing/README.md), the 12-month high-water mark of every user licence for a renegotiation | Licensing and procurement, identity owners |
| [Expiry and renewals](workbook/expiry.workbook.json) | Dashboard | What expires or retires in the next 90 days: certificates, Key Vault objects, storage keys, AVD registration tokens, policy exemptions, service retirements, planned maintenance, reservations and savings plans? | Platform operations, FinOps |
| [Internet exposure: CVE-2026-142748](workbook/internet-exposure.workbook.json) | Dashboard | Which Application Gateways, Front Doors and API Management instances face the internet, does each WAF have the CVE-2026-142748 custom rule in Prevention mode, what else has a public IP address, and has anyone tried the attack? | Security owners, network team, incident response |
| [FinOps hubs](workbook/finops-hubs.workbook.json) | Dashboard | Are the FinOps hubs (FinOps toolkit v15) healthy and up to date, are the Cost Management exports landing, are the Data Factory pipelines and triggers running, and is Azure Data Explorer ingesting and holding current data? | FinOps team, platform operations |
| [Azure Policy compliance](workbook/policy-compliance.workbook.json) | Dashboard | How compliant is the estate with Azure Policy, what is exposed to the internet, which exemptions are expiring, how do we score against our regulatory initiatives, and what can be remediated automatically? | Governance and security owners, auditors |
| [Public IP addresses](workbook/public-ip.workbook.json) | Dashboard | What uses each public IP and prefix, which are paid for but unused, on the retired Basic SKU or pinned to one zone, are they covered by DDoS Protection, what traffic do they carry, who changed them, and whose is this address? | Network team, security owners, FinOps |
| [Azure Firewall](workbook/firewall.workbook.json) | Dashboard | How is each Azure Firewall built and how does it reach the internet, is it healthy and keeping up, why is it running short of SNAT ports and who is taking them, and what does it deny or flag? | Network team, platform operations |
| [Azure Bastion](workbook/bastion.workbook.json) | Dashboard | Are the Bastion hosts and their subnets built right, which VMs can they reach, which NSG rules let RDP and SSH round them, who connected to what and from where, are they busy enough to need more instances, and who created shareable links? | Network team, security owners, platform operations |
| [DNS](workbook/dns.workbook.json) | Dashboard | Is Azure Firewall DNS proxy set up so FQDN rules and private zones work, are the private DNS zones single, central and linked, are the resolvers, rulesets and DNS security policies healthy, which DNS servers does each VNet use, and what are the DNS servers failing to answer? | Network team, platform operations |
| [Cloud Center of Excellence](workbook/cloud-center-of-excellence.workbook.json) | Dashboard | Across governance, tagging, landing zone placement, security, privileged access, savings, idle resources, monitoring, patching and retirements, where does each subscription stand, and who needs to act? | Cloud Center of Excellence, cloud governance board |
| [Well-Architected Framework](workbook/well-architected.workbook.json) | Dashboard | For one workload, what does it get wrong against each of the five pillars (Reliability, Security, Cost Optimization, Operational Excellence, Performance Efficiency), from Azure Advisor, its configuration and optionally its logs; how does it answer the Well-Architected checklist; and how do all the workloads compare? | Workload and application owners, architects running a Well-Architected review |
| [Monthly availability report](workbook/availability-report.workbook.json) | Report | How available was each platform service last month against its target, what incidents caused the downtime, and what did Azure Service Health report? | Service owners, management service reviews |
| [Firewalls: blocked connections](workbook/firewall-troubleshoot.workbook.json) | Troubleshooter | Is a firewall blocking this connection, and which rule did it? | Network team |
| [Routing](workbook/routing.workbook.json) | Troubleshooter | What path does traffic from A to B take, and does the reply come back the same way? | Network team |
| [DNS and private endpoints](workbook/dns-troubleshoot.workbook.json) | Troubleshooter | Why does this name not resolve, or resolve to the wrong address? | Network team, application teams |
| [What changed?](workbook/changes.workbook.json) | Troubleshooter | What changed here, who did it, and what else happened at the same time? | Anyone running an incident |
| [Why was this request refused?](workbook/policy-denials.workbook.json) | Troubleshooter | Which policy (or missing permission, lock or quota) refused this deployment, and how do I get past it? | Governance owners, application teams |
| [Azure Virtual Desktop: one user](workbook/avd-user.workbook.json) | Troubleshooter | Why is this user's session failing, slow to start, or laggy? | End-user computing, service desk |
| [AVD disconnections and Azure Firewall](workbook/avd-firewall.workbook.json) | Troubleshooter | Do users drop off virtual desktop when the firewall is short of SNAT ports, unhealthy, slow or scaling? | End-user computing, network team |
| [Log Analytics: cost and noise](workbook/log-cost.workbook.json) | Troubleshooter | Where is ingestion going, and what could we stop paying for? | Monitoring owners, FinOps |
| [Grafana dashboards](#grafana-dashboards) | Dashboard | The platform health view in Azure Managed Grafana or Azure Monitor dashboards with Grafana | NOC screens, teams that work in Grafana |

## Which workbook for which problem

Start from the symptom:

| Symptom | Start with | Then |
|---|---|---|
| "Something is down or slow" (no specific lead) | **Platform health**: Overview, Issues board | The tab it points to; **What changed?** for the affected resource group |
| "It worked yesterday" | **What changed?**, scoped to the resource group, over the window since it last worked | **Why was this request refused?** if a change failed |
| "I can't connect from A to B" | **DNS and private endpoints**, if the target is a name | **Routing** for the path and NSGs, then **Firewalls** for the rule that blocked it |
| "My private endpoint resolves to a public IP" | **DNS and private endpoints** | The zone links, or the on-premises conditional forwarder it flags |
| "Lots of names are failing to resolve" or "DNS is slow" | **DNS**: *Queries* (which server, which names), then *Firewall DNS proxy* for SERVFAIL, proxy errors and answer times | **DNS and private endpoints** for one of the names; *VNet DNS settings* for clients pointed at the wrong server |
| "An FQDN network rule doesn't match" | **DNS**: *Firewall DNS proxy* (is the proxy on, do the clients use it, can the firewall resolve the FQDN?) | **Firewalls: blocked connections** for the deny itself |
| "Connections time out but the firewall allowed them" | **Routing**, for asymmetric routing | **Firewalls**: *Allowed but no reply* and out-of-state drops |
| "My deployment failed with RequestDisallowedByPolicy / AuthorizationFailed / ScopeLocked" | **Why was this request refused?** with the correlation id | Create a policy exemption, or grant the role it names |
| "A user can't get onto (or is slow on) virtual desktop" | **Azure Virtual Desktop: one user** | **Platform health**: AVD and Storage (FSLogix) tabs for the host pool as a whole |
| "Lots of users keep dropping off virtual desktop" | **AVD disconnections and Azure Firewall**: *Does the firewall explain the disconnections?* | **Firewalls: blocked connections** for any deny it finds; **Azure Virtual Desktop: one user** if nothing lines up |
| "The FinOps reports stopped updating" (Power BI shows old or missing months) | **FinOps hubs**: Overview, then Data Explorer *Data in the hub* | Data Factory tab for stopped triggers and failed runs; Storage & exports for the exports' last run |
| "Whose IP address is this?" (a partner's allow-list, an abuse report, an address in a log) | **Public IP addresses**: *Find an IP* | **What changed?** for the resource it belongs to; **Routing** if it is meant to be the egress address |
| "The firewall is running out of SNAT ports" (outbound connections failing or timing out under load) | **Azure Firewall**: *SNAT ports*, top to bottom: capacity, the SNAT chart, then the destinations and busiest minutes | *Health & capacity* for whether scale-out kept up; **Routing** to find what a source address is |
| "I can't connect to my VM through Bastion" | **Azure Bastion**: *Reach & bypass* (is there a Bastion in its VNet or a peered VNet?), then *Configuration* (the AzureBastionSubnet's NSG and route table) | *Health & capacity* for communication status and concurrent sessions; **Routing** for an IP-based connection |
| "Who logged on to this server, and from where?" | **Azure Bastion**: *Sessions*, with the VM in *Target* at the top | **What changed?** for the VM over the same window |
| "Our Log Analytics bill went up" | **Log Analytics: cost and noise**, *Spikes*, then select the table | **What changed?** for the resource that started sending |
| "Are we protected if this region or resource is lost?" | **Backup & Recovery** | **Platform health**: Governance (service retirements, locks) |
| "Something is wrong in AVS" (VMs slow, vSAN full, workloads unreachable) | **Azure VMware Solution**: Overview, then Capacity or Logs | *Private cloud* tab for the hub connection, Global Reach and NSX segments; **Platform health** ExpressRoute tab for the gateway |
| "Sentinel didn't alert on something it should have" | **Microsoft Sentinel operations**: Data collection (did the table go silent?) | Detections: failed runs, rules turned off, rule changes in the audit |
| "A certificate expired and the site is down" | **Expiry and renewals**: Certificates & secrets | Point the service at the versionless Key Vault secret id so the next renewal is picked up by itself |
| "How compliant are we, and what do we fix first?" (an audit, or a security review) | **Azure Policy compliance**: Overview, then Regulatory frameworks for the initiative being audited | Remediation for what can be fixed by a remediation task; Public exposure for what is reachable from the internet |
| "We have a Well-Architected review for this application next week" | **Well-Architected Framework**, with the workload picked at the top: Overview, then each pillar tab | **Backup & Recovery** for recovery testing; **Azure Policy compliance** Public exposure for what the workload exposes |
| "Which subscriptions are behind on our standards?" (a CCoE or governance board meeting) | **Cloud Center of Excellence**: the Scorecard, then the tab for the measure that is amber | The detailed workbook that tab names (Azure Policy compliance, Platform health, Privileged access) |
| "Who gave this person admin, and was it approved?" | **Privileged access**: Activations and Approvals | Assignments, for roles granted outside PIM; **What changed?** for Azure role assignments |

For a connectivity ticket, work in this order: **DNS** (does the name resolve to the right address?),
**Routing** (does the traffic go the right way, both ways, and do the NSGs allow it?), **Firewalls** (which rule
decided?). Most "the firewall is blocking me" tickets turn out to be DNS or a missing return route.

## Suggested routine

| When | What |
|---|---|
| **Daily** | Platform health: the Overview's Issues board, active Service Health events and fired alerts. Backup & Recovery, Azure VMware Solution, Sentinel operations and FinOps hubs: the Overview tiles |
| **Weekly** | Expiry and renewals: the Overview, with the window at 30 days. Privileged access over 7 days: approvals (rushed or self-approved), roles assigned outside PIM, break-glass sign-ins. What changed? over 7 days with *Changed by* empty, to spot changes made outside the pipelines (Client = Azure Portal). Platform health: Security and Monitoring tabs (silent alert rules, resources not logging). Why was this request refused? over 7 days, for policies that keep blocking teams. Azure Policy compliance: Public exposure, and exemptions expiring within 30 days. DNS: the Overview's findings and *Private Link names missing*. Azure Bastion over 7 days: *Worth a second look* on the Sessions tab, NSG rules opening RDP or SSH to the internet, and shareable links created |
| **Monthly** | Monthly availability report for the month just ended, with commentary, for the service review. Expiry and renewals with the window at 90 days, to plan renewals and reservation exchanges. Log Analytics: cost and noise over 30 days. Public IP addresses: *Clean-up & cost* (unused addresses and prefixes, Basic SKU) and the DDoS protection coverage. Platform health: Capacity (quotas, subnet space) and Governance (service retirements, policy exemptions about to expire, orphaned resources). Backup & Recovery: test failovers due. Cloud Center of Excellence: the Scorecard and the subscription table, for the governance board |
| **Each release or design review of a workload** | Well-Architected Framework, filtered to the workload: every pillar tab, recording what is fixed and what is accepted |
| **After a platform change** | What changed? scoped to the change's resource groups, then Platform health for the services involved |

## Setting up

### Import a workbook

1. Azure portal → **Monitor** → **Workbooks** → **+ New**.
2. Open the **Advanced Editor** (`</>` on the toolbar), choose **Gallery Template**.
3. Paste the contents of the workbook's JSON file from [workbook/](workbook/) → **Apply** → **Save**.

Save the workbooks as **shared** workbooks in one resource group in the platform management subscription, so the
whole team sees one copy and an update reaches everyone. To update a workbook, open it, choose **Edit** → Advanced
Editor, paste the new JSON over the old and save. Pin the panels you look at every day to an Azure dashboard,
or use the Grafana dashboards for a NOC screen.

### Permissions

Workbooks run every query **as the person viewing them**, so each person sees only what they have access to.
For the full picture, the platform team needs:

| Access | For | Typical role |
|---|---|---|
| Read on the management group root (or every landing zone subscription) | Resource Graph and Resource Manager panels (inventory, configuration, policy, changes, routing) | Reader |
| Read on the central Log Analytics workspace | Every log panel | Log Analytics Reader |
| Read on resource metrics | Metric charts | Monitoring Reader (included in Reader) |
| Save shared workbooks in the management resource group | Importing and updating the workbooks | Workbook Contributor |

Application teams can use the troubleshooters (DNS, What changed?, Why was this request refused?) with Reader on
their own subscriptions. They see their own resources, plus whatever shared networking they can read.

### Logs to collect

Every workbook runs without a workspace, but the log panels need data in the **central platform workspace**.
Configure these once, preferably through Azure Policy (the Azure Landing Zone diagnostic policies cover most of
them) so new resources are included automatically:

| Logs | Sent from | Used by |
|---|---|---|
| Activity log (`AzureActivity`), including the *ResourceHealth* and *ServiceHealth* categories | Each subscription's diagnostic setting | What changed?, Why was this request refused?, Platform health, Sentinel operations, Privileged access, Monthly availability report, Azure Bastion (shareable links) |
| Key Vault audit logs (`AzureDiagnostics` or `AZKVAuditLogs`) | Each vault's diagnostic setting | Expiry and renewals (near-expiry events), Platform health |
| Azure Firewall, resource-specific (`AZFW*`), including *DNS query* (`AZFWDnsQuery`) and *FQDN Resolution Failure* (`AZFWInternalFqdnResolutionFailure`); optional flow trace (`AZFWFlowTrace`) | Each firewall's diagnostic setting | Azure Firewall, Firewalls, DNS and private endpoints, DNS, Platform health |
| Palo Alto / Check Point CEF (`CommonSecurityLog`) | The NVAs, through a syslog forwarder with the Azure Monitor Agent | Firewalls |
| VNet flow logs with Traffic Analytics (`NTANetAnalytics`) | Network Watcher | Firewalls (NSG decisions), Platform health (Connectivity) |
| DNS security policy (`DNSQueryLogs`), Windows DNS server events (`ASimDnsActivityLogs`, `Microsoft-Windows-DNSServer` in `Event`, or `DnsEvents`) | DNS security policy on the hub and spoke networks; DNS servers | DNS and private endpoints, DNS |
| Azure Virtual Desktop (`WVD*`) | Each host pool's and AVD workspace's diagnostic setting | Azure Virtual Desktop: one user, AVD disconnections and Azure Firewall, Platform health |
| Azure Firewall metrics (`AzureMetrics`), category *AllMetrics* | Each firewall's diagnostic setting | AVD disconnections and Azure Firewall |
| Session host performance (`Perf` or `InsightsMetrics`), including `LogicalDisk(*)` free space (AVD Insights collects only C:, which misses the FSLogix profile disks), and FSLogix / User Profile Service and System (low disk warning, event 2013) events (`Event`) | Data collection rules on the session hosts | Azure Virtual Desktop: one user, Platform health (AVD disk space) |
| Entra ID sign-in and audit logs (`SigninLogs`, `AuditLogs`, …) | Entra ID diagnostic settings | Azure Virtual Desktop: one user, Platform health (Identity), Privileged access (including `AADNonInteractiveUserSignInLogs` for break-glass accounts), Microsoft 365 licensing (`AuditLogs`, kept for at least 12 months for the high-water marks) |
| DDoS Protection notifications, mitigation reports and flow logs (`AzureDiagnostics`) | Each public IP's diagnostic setting (only IPs with DDoS Network or IP Protection log anything) | Public IP addresses (*DDoS protection*) |
| Bastion audit logs (`MicrosoftAzureBastionAuditLogs`, or `AzureDiagnostics` category *BastionAuditLogs*) | Each Bastion host's diagnostic setting | Azure Bastion (*Sessions*, concurrent sessions) |
| Query audit (`LAQueryLogs`) | The workspace's own diagnostic setting, category *Audit* | Log Analytics: cost and noise (*Who reads it*) |
| Backup and Site Recovery, resource-specific (`AddonAzureBackupJobs`, `AzureSiteRecovery*`) | Each vault's diagnostic setting | Backup & Recovery |
| VMware syslog (`AVSSyslog`): vCenter, ESXi, vSAN and NSX, including NSX firewall rule logging | Each AVS private cloud's diagnostic setting, category *VMware Syslog* | Azure VMware Solution |
| Sentinel health and audit (`SentinelHealth`, `SentinelAudit`) | Sentinel → Settings → *Auditing and health monitoring* | Sentinel operations |
| Machine heartbeats and performance (`Heartbeat`, `Perf` or `InsightsMetrics`), workspace-based Application Insights (`AppRequests`), Key Vault audit and storage blob logs (`AZKVAuditLogs` or `AzureDiagnostics`, `StorageBlobLogs`) | The Azure Monitor Agent's data collection rules, Application Insights, each vault's and account's diagnostic setting | Well-Architected Framework (availability, request failures, refused access, right-sizing) |
| FinOps hub Data Factory runs (`ADFPipelineRun`, `ADFActivityRun`, `ADFTriggerRun`, or `AzureDiagnostics`), Data Explorer ingestion and commands (`SucceededIngestion`, `FailedIngestion`, `ADXCommand`), blob logs (`StorageBlobLogs`) | Each hub data factory's, cluster's and data lake storage account's diagnostic setting | FinOps hubs |

The Platform health workbook's *Monitoring* tab lists platform resources that are not logging, and the cost
workbook shows what each of these costs once it is flowing.

### Good to know

- **Resource Graph keeps 14 days** of resource changes and health transitions. For longer history, select a
  workspace in What changed? to add the activity log, which keeps as long as the workspace retains it.
- **The troubleshooters read configuration, not live traffic,** except where they say they read logs. Routing in
  particular cannot see routes learned over BGP; its effective-routes link gives the definitive answer.
- **Multi-tenant or Azure Lighthouse:** the subscription picker lists every subscription the viewer can see, across
  tenants, so a managed-service team can use one copy.
- **Customising:** the workbooks are generated from the scripts in [src/](src/). Change a script and regenerate (see
  [Editing](#editing)) rather than editing a workbook in the portal, or the next import overwrites your change.

## Platform health workbook

The health, capacity and throughput of every shared platform service, one tab per area, with an Overview that
gathers every problem the other tabs find into one Issues board.
[workbook/alz-platform-health.workbook.json](workbook/alz-platform-health.workbook.json).

### Tabs

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Metrics, Logs* | Issues board (one count per check across every tab, with the tab that has the detail), Service Health event summary, per-service health tiles (including Front Door, API Management and AI Foundry), Policy / Defender / Advisor / Backup tiles, Azure VMware Solution tiles (private clouds, CPU, memory, vSAN used), unhealthy resources, fired alerts, active Service Health events, health state changes over the time range, availability % per resource, recent changes (who changed what), failed operations and deployments*, full inventory |
| Virtual WAN | Resource Graph, Metrics | WANs and hubs (routing state, routing units), hub BGP peers, spoke VM utilisation, routes, spoke peering state |
| Firewall | Resource Graph, Metrics, Logs* | Health %, SNAT, throughput, observed capacity, latency, rule hits, firewall policy posture (threat intel, IDPS, TLS inspection, DNS proxy, rule counts), denied flows*, threat intel & IDPS*, DNS proxy queries* |
| ExpressRoute | Metrics | Circuit/provider state, BGP & ARP availability, bandwidth utilisation, vWAN ER gateway CPU/throughput/routes, connections |
| VPN | Metrics, Logs* | vWAN S2S & P2S gateways, VPN sites, connections, tunnel bandwidth, BGP status, drops, tunnel events* |
| Connectivity | Resource Graph, Logs* | Network Watcher connection monitors, latest result per test*, packet loss and round-trip time by path*, VNet flow log coverage, traffic by flow type*, top talkers* and top denied flows* |
| App Delivery | Resource Graph, Metrics, Logs* | Application Gateway backend health, responses, latency and capacity; Front Door origin health, error rates, latency and WAF actions; API Management capacity, requests by response, duration and failing operations*; WAF policies and their mode; top WAF rule matches* |
| AI Foundry | Resource Graph, Metrics, Resource Manager, Logs* | AI Foundry and Azure OpenAI resources, model deployments, hubs and projects, requests by status and deployment, tokens, time to response, provisioned utilisation, model quota for one subscription and region, failed or throttled requests* |
| Shared | Resource Graph, Metrics | Bastion, DDoS coverage & attacks, DNS Private Resolver, Private DNS zone limits/links, private endpoint connection and DNS state, duplicate Private Link zones, Key Vault health |
| Identity | Resource Graph, Metrics, Logs* | Entra ID sign-ins, failure reasons, Conditional Access blocks, failing service principals, users at risk and directory changes*, Entra Domain Services replica sets and health alerts, domain controller VMs (health, power, pending patches), CPU and memory, heartbeats*, directory/replication/DNS errors*, failed logons and lockouts* |
| Agents | Resource Graph, Metrics, Logs* | Agent scale sets (instances running/deallocated, ADO config checks), CPU, memory, disk IOPS, heartbeats*, free disk* |
| AVS (Azure VMware Solution) | Metrics | CPU and memory per cluster, vSAN usage per datastore (75% SLA threshold) |
| AVD (Azure Virtual Desktop) | Resource Graph, Logs* | Host pools (and whether Nerdio Manager runs them), session host status, sessions/users, connection RTT, connection success rate, time to sign in, logon time by stage, sessions by host pool, top errors, session host disk space per volume (C:, data disks, and the mounted FSLogix profile disks) with Windows' low disk warnings*; **Nerdio Manager**: its own resources and their health, the session hosts it manages by power state, hosts held out of auto-scale, auto-scale actions over time*, who acts on the session hosts*, failed scaling actions with the reason*, and Nerdio Manager's application errors* |
| Storage | Metrics | Availability, latency, transactions by response type (throttling), Azure Files (FSLogix) transactions, used capacity and quota by share |
| Governance | Resource Graph, Logs* | Service retirements, planned maintenance, AVD registration tokens, Key Vault expiry events*, policy exemptions and their expiry, Policy compliance, subscriptions outside the management group hierarchy, resource locks by service, orphaned resources, empty resource groups, pending patches by machine (Azure Update Manager), Advisor recommendations |
| Security | Resource Graph, Logs* | Defender for Cloud secure score, controls, active alerts and unhealthy recommendations, Defender plans on and off per subscription, Owner and access administrator assignments by scope, Sentinel open incidents, time to close and failing connectors or rules* |
| Monitoring | Resource Graph, Logs* | Workspace caps & ingestion status, ingestion by table*, workspace errors*, agent heartbeats*, machines with no Azure Monitor Agent or data collection rule, data collection rules, platform resources that are not logging*, ingestion delay by table*, platform resources with no alert rule, disabled or silent alert rules, alerts fired per day and the rules that fire most, action groups and their receivers, Service Health / Resource Health alerts per subscription, backup vaults/jobs/items, virtual machines with no backup, Site Recovery |
| Capacity | Resource Graph, Resource Manager | vCPU and compute quotas by subscription and region, network quotas for one subscription and region, month-to-date cost by service and budgets for one subscription, subnet address utilisation |
| Throughput | Metrics, Logs* | Hub, firewall, ExpressRoute, VPN, P2S, storage and AVD bandwidth side by side |

\* Log panels appear once a **Log Analytics workspace** is selected, and need the matching diagnostic
settings (`AZFW*` resource-specific firewall tables, VPN `TunnelDiagnosticLog`, AVD `WVD*` tables,
Connection Monitor `NWConnectionMonitorTestResult`, Traffic Analytics `NTANetAnalytics`, Application Gateway and Front Door WAF logs, API Management gateway logs, AI Foundry request logs, Key Vault audit logs, the subscription activity log (`AzureActivity`),
Entra ID sign-in, audit, service principal sign-in and risky user logs,
Sentinel incidents and health (`SecurityIncident`, `SentinelHealth`),
Windows event logs and security events from domain controllers,
Azure Monitor Agent / VM insights on build agents).

### Parameters

- **Subscriptions** – defaults to all you can see.
- **Time range** – applies to metrics and log panels.
- **Log Analytics workspace** – optional; enables the log panels.
- **Domain controller name pattern** – regex matched against virtual machine and computer names to identify domain controllers.
- **Build agent name pattern** – regex matched against scale set names to identify build agent pools.
- **Nerdio Manager name pattern** – regex matched against resource names to find Nerdio Manager's own resources (default `(?i)^nmw-app`).
- **Nerdio tag prefix** – the prefix of the tags Nerdio Manager puts on what it manages (default `NMW_`; change it if it was changed at install).
- **Nerdio Manager app id** – optional; the application (client) id of Nerdio's app registration, so its actions on session hosts are labelled *Nerdio Manager* rather than *Automation*. The AVD tab's *Who acts on the session hosts* lists the ids to choose from.

### Health signal

Overview status uses Azure Resource Health where Resource Graph has a record for the resource; otherwise
it falls back to configuration state (provisioning state, hub routing state, ExpressRoute circuit/provider
state, DNS resolver state, Private DNS limits/links, workspace ingestion status, storage primary status).
The *Signal* column shows which was used.

Those are current states. *Health state changes* lists the Resource Health transitions during the time
range, so an outage that has already recovered still shows. It covers only resource types that report
to Resource Health, and Resource Graph keeps 14 days.

*Availability over the time range* turns those transitions into a percentage per resource. Time spent
Unavailable or Degraded counts as impaired. Resources with no incident are not listed, and an incident that
began before the time range (or more than 14 days ago) is not counted.

## Firewall troubleshooting workbook

A single-page workbook for one question: **is a firewall blocking this connection, and which rule did it?** It
covers Azure Firewall, Palo Alto, Check Point and NSGs side by side.
[workbook/firewall-troubleshoot.workbook.json](workbook/firewall-troubleshoot.workbook.json).

Pick the workspace your firewalls log to, then fill in whatever you know. Every filter is optional:

| Filter | Takes |
|---|---|
| Platforms | Azure Firewall, Palo Alto, Check Point, NSG. Empty for all |
| Firewalls | Firewalls that logged in the time range. Empty for all of them |
| Source IP / CIDR | IPs or ranges, comma separated |
| Destination IP / CIDR / FQDN | IPs, ranges or FQDNs. FQDNs match as whole words, so `contoso.com` matches `www.contoso.com` |
| Destination port | Ports and ranges, comma separated, e.g. `1433, 11000-11999` |
| Match hops on | Source, destination and port (default), or destination and port only when the source is NATed between firewalls |
| Show | Blocked only (default), allowed only, or both. The path view always uses both |

The key panel is **Path through the firewalls**. For traffic that crosses several hops (source → Azure
Firewall → Palo Alto or Check Point → NSG → destination) it lines each flow up across them, shows what each did
and which rule decided it, and names where the flow stopped: blocked at a hop, asymmetric routing (an NVA dropping
packets that did not start a session), no reply from the destination (allowed everywhere, but nothing came back),
allowed by Azure Firewall but never seen at the NVA (a routing or logging problem), seen at the NVA but never at
Azure Firewall (a routing bypass), or allowed everywhere (look past the network). **Allowed but no reply** lists
the unanswered sessions and out-of-state drops behind those verdicts. If Azure Firewall
SNATs traffic before the NVA, set *Match hops on* to *Destination and port* so the hops still line up.

Other panels: events by verdict and source, events over time, the latest verdict per flow and firewall (always
blocked and allowed, so a flow fixed by a rule change shows, and a flow through two firewalls shows what each
did), the rules that matched, top sources and destinations, the latest 500 events, and Azure Firewall DNS
failures.

| Platform | Logs read | Notes |
|---|---|---|
| Azure Firewall | `AZFWNetworkRule`, `AZFWApplicationRule`, `AZFWNatRule`, `AZFWThreatIntel`, `AZFWIdpsSignature`, `AZFWDnsQuery`, `AZFWInternalFqdnResolutionFailure` (category *AZFWFqdnResolveFailure*) | Resource-specific diagnostic tables; the legacy `AzureDiagnostics` format is not read. Traffic that matched no rule is labelled *default deny* |
| Palo Alto | `CommonSecurityLog` where the vendor is Palo Alto Networks | CEF traffic and threat logs. Rule name from the custom string labelled *Rule* |
| Check Point | `CommonSecurityLog` where the vendor is Check Point | CEF from Log Exporter. Rule name and layer from the custom strings labelled *Rule Name* and *Layer Name* |
| NSG | `NTANetAnalytics` | VNet flow logs with Traffic Analytics. Carries reply byte counts, so it also shows unanswered sessions |
| Azure Firewall (optional) | `AZFWFlowTrace` | Flow trace logs. Adds Azure Firewall packets outside a known session to the asymmetric routing check |

Palo Alto and Check Point must send CEF (the Sentinel connectors do), and only rules with logging turned on
appear. Plain syslog in the `Syslog` table is not read. *No reply* uses byte counts, which Palo Alto, Check Point
and VNet flow logs carry and Azure Firewall rule logs do not.

**SQL Managed Instance checks** sit behind a button at the bottom, since they are not needed every time. From
Resource Graph: each instance's connection type and the ports it needs (Proxy 1433; Redirect also 11000-11999 to
the instance subnet; 3342 for the public endpoint), the routes on its subnet (service routes, and default routes
to a firewall), the NSG rules on its subnet that cover those ports, and changes to the instance, its network,
route table and NSG over the time range.

## Backup & Recovery workbook

**Is everything that should be backed up or replicated protected, is it working, and could it be restored?**
[workbook/backup-recovery.workbook.json](workbook/backup-recovery.workbook.json). It runs on Resource Graph without a workspace; pick one for job history and Site Recovery RPO trends.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph | Failed jobs, backup items with problems, VMs with no backup, replication problems, vaults without soft delete or immutability, SQL with local-only backups; jobs per day; protected items by workload; every item needing attention with the reason |
| Azure Backup | Resource Graph, Logs* | Recovery Services and Backup vaults (redundancy, cross-region restore, soft delete, immutability, multi-user authorisation, job failure alerts), protected items with stale backups flagged, Backup vault instances, jobs that did not complete, job trend, duration and failure codes*, virtual machines with no backup |
| Site Recovery | Resource Graph, Logs* | Replicated items (health, RPO, last test failover, errors), recovery plans and when they were last tested, failed jobs, RPO over time* |
| SQL | Resource Graph, Resource Manager | Azure SQL databases (backup redundancy, point-in-time restore window), failover groups, latest long-term retention backup per database (one subscription and region), managed instances, SQL Server VMs and whether Azure Backup protects them, SQL / SAP HANA databases in Azure Backup |
| Storage | Resource Graph, Resource Manager | Storage accounts by blob and file share backup, Azure Files shares in vaults, blob and file share soft delete, versioning and point-in-time restore for a chosen account |

\* Needs the vaults' diagnostic settings in *Resource specific* mode (`AddonAzureBackupJobs`,
`AzureSiteRecoveryReplicatedItems`, `AzureSiteRecoveryJobs`).

Two thresholds at the top: when a backup counts as stale (default 26 hours) and when a test failover is due
(default 180 days).

## Azure VMware Solution workbook

**Are the private clouds healthy, do they have room to grow, are they connected and monitored, and what are
vCenter, ESXi and NSX reporting?** [workbook/avs.workbook.json](workbook/avs.workbook.json). It goes further than
the Platform health workbook's AVS tab. It runs without a workspace; pick one for the Logs tab.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Metrics | Private clouds and their health, clouds not connected to a hub, clouds missing CPU / memory / vSAN alert rules, active Service Health events, Advisor recommendations; CPU, memory and vSAN tiles; alert rule coverage per cloud, Service Health events for AVS, Resource Health changes |
| Capacity | Metrics | CPU, memory and vSAN used per private cloud, CPU and memory by cluster, vSAN used % and datastore used and capacity by datastore |
| Private cloud | Resource Graph, Resource Manager | For one private cloud: vCenter, NSX and HCX endpoints, network blocks, internet access, stretched cluster, customer-managed keys; clusters and host counts, add-ons; the ExpressRoute connections that use its circuit, Global Reach connections, NSX segments, DNS forwarder zones; run command history, diagnostic settings, changes |
| Logs | Logs* | Which private clouds are sending logs, syslog by level, errors and warnings by source, vCenter alarms raised, most frequent error messages, NSX firewall drops (for rules with logging on), Azure operations on AVS from the activity log |

\* Needs each private cloud's diagnostic setting sending *VMware Syslog* to the workspace (`AVSSyslog`), and the
activity log (`AzureActivity`) for the last panel.

## FinOps hubs workbook

**Are the FinOps hubs healthy and up to date, are the Cost Management exports landing, are the Data Factory
pipelines and triggers running, and is Azure Data Explorer ingesting and holding current data?**
[workbook/finops-hubs.workbook.json](workbook/finops-hubs.workbook.json). Built for
[FinOps toolkit](https://github.com/microsoft/finops-toolkit) v15 hubs; earlier hubs work too. A hub is every resource
carrying the tag the hub template puts on all it deploys, `cm-resource-parent` = `.../providers/Microsoft.Cloud/hubs/<name>`,
and its version comes from the `ftk-version` tag. It runs without a workspace; pick one for the Logs tab and the
data checks.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Metrics | Hubs and hubs older than the *Latest version* parameter (default 15.0), unhealthy hub resources, Data Explorer clusters not running or on a Dev SKU, deployment scripts left behind by a failed deploy, factories and clusters with no failure alerts, Service Health and Advisor; each hub's version, data store, network mode and remote hub status; pipeline, activity and trigger run counts per factory; keep alive, CPU, ingestion and cache per cluster; every hub resource with its health; Resource Health changes; changes |
| Data Factory | Resource Manager, Metrics | For one factory: every trigger and whether it is started, managed private endpoints and their approval, pipeline runs and failures by pipeline, activity and trigger failures, the last 100 pipeline runs (select one for its activity runs and errors), trigger runs, diagnostic settings |
| Data Explorer | Resource Graph, Resource Manager, Metrics, Logs* | For one cluster: state, SKU, auto-stop, public network access, databases with their cache and retention; keep alive, CPU, cache, ingestion result, latency, volume by database, query duration; *with a workspace*, rows and latest date of each Hub dataset (Costs, Prices, CommitmentDiscountUsage, Recommendations, Transactions), cost and rows per month for 13 months, hub settings and scopes |
| Storage & exports | Resource Graph, Metrics, Resource Manager | Hub storage accounts (hierarchical namespace, network, shared key, TLS), availability, transactions, latency and capacity; the Cost Management exports at a scope you enter, with their last run status, error, next run and destination |
| Network & security | Resource Graph, Metrics | v15 VNet and private network modes: virtual networks, subnets, NAT gateway, NSGs, private endpoints to hub resources and their approval, managed identities, metric alert coverage on factories and clusters, Key Vault availability (remote hubs) |
| Logs | Logs* | Which hub resources are sending logs; pipeline runs by status, trigger runs, each pipeline's last status and last success, failed activities by error; ingestions by result, last successful ingestion per table, failed ingestions, failed commands; files written to msexports, ingestion and config, storage errors; Azure operations in the hubs' resource groups |

\* Needs the diagnostic settings listed under [Logs to collect](#logs-to-collect). The data checks on the Data Explorer tab read the
cluster's Hub and Ingestion databases with a cross-service `adx()` query from the workspace, so the viewer needs at
least *Viewer* on those databases and the portal must reach the cluster (they show an error when the cluster's
public network access is off). Pipeline and trigger runs come from Data Factory, which keeps 45 days. A hub that
stores its data in Microsoft Fabric has no cluster to show; the rest of the workbook still applies.

## Microsoft Sentinel operations workbook

**Is Sentinel collecting what it should, are its detections and automation running, is the incident queue being
worked, what does it cost, and is Purview data arriving?** [workbook/sentinel.workbook.json](workbook/sentinel.workbook.json).
It is for the team that runs Sentinel. The analysts working incidents have Sentinel's own workbooks (*Security
Operations Efficiency* and others in the Content hub). Pick the Sentinel workspace at the top; the picker lists only
workspaces with Sentinel turned on.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Logs, Resource Graph | Tables gone silent or dropped, connectors / rules / automation failing, open high-severity incidents, incidents not triaged in time, subscriptions not sending the activity log, retention and daily cap; ingestion by table, incidents per day, everything failing now |
| Data collection | Logs, Resource Manager | Every table's last record and last 24 hours against its 7-day average, data connector health, data connectors configured, subscriptions sending the activity log, ingestion over time |
| Detections | Logs, Resource Manager | Analytics rules with failed runs, every analytics rule (enabled, severity, frequency), rules to tune (closed incidents that were not true positives), noisiest rules, rules that ran without alerting, changes to rules and settings |
| Incidents | Logs | Open incidents by severity and age, incidents still New after the triage target, time to triage and close by severity, workload by owner, closed incidents by source and classification |
| Automation | Resource Manager, Logs, Resource Graph, Metrics | Automation rules, automation rule and playbook run failures, playbooks (state, managed identity), playbook runs failed and actions throttled |
| Cost and retention | Resource Graph, Logs, Resource Manager | Commitment tier, retention, daily cap and network access; billable GB per day against the tier; billable and free ingestion; billable GB by table; every table's plan and retention |
| Purview | Logs | Whether each Purview-related table is receiving data, DLP / Insider Risk / Information Protection alerts, sensitivity label activity, labels removed or downgraded |

Needs Sentinel's **Auditing and health monitoring** turned on (Sentinel → Settings) for `SentinelHealth` and
`SentinelAudit`; without it the health and audit panels are empty. Two thresholds at the top: when a table counts
as silent (default 24 hours) and the triage target (default 4 hours). Open incidents and table baselines use fixed
windows (90 and 8 days) whatever the time range.

## Privileged access workbook

**Who is using privileged access, were the activations properly approved, what was granted outside PIM, and do
admins sign in safely?** [workbook/privileged-access.workbook.json](workbook/privileged-access.workbook.json).
It needs the workspace that receives the Entra ID audit and sign-in logs (often the Sentinel workspace).

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Logs, Resource Graph | Role activations, approval decisions (denied, rushed, self-approved), requests awaiting approval, roles assigned outside PIM, break-glass sign-ins, privileged accounts without phishing-resistant MFA, risky app permissions granted, Azure access admins assigned to users; activations and decisions per day |
| Activations | Logs | Activations by role and by person, every activation with its justification and ticket, weak justifications flagged; Entra roles, PIM for Groups and Azure resources |
| Approvals | Logs | Requests awaiting approval, every approval decision (approver, requester, role, minutes to decide, justification, approver's reason), decisions by approver with rushed and self-approved counts |
| Assignments | Logs, Resource Graph | Entra role assignments made outside PIM (including to service principals), eligible and active assignments made or removed in PIM, application permissions / credentials / owners with risky permissions flagged, Owner and access administrator assignments in Azure, and who made them |
| Sign-ins | Logs | Break-glass account sign-ins, how each privileged account signs in (weakest method), risky sign-ins by privileged accounts, legacy authentication, changes to Conditional Access, authentication methods and PIM role settings |

Set **Break-glass accounts** (a regular expression of their user principal names) and, if your admins use separate
accounts, the **Admin account pattern**. A *rushed* approval is one decided within 2 minutes of the request (change it
at the top). Logs record changes, not standing state: a role held permanently and not touched in the time range
does not appear, because the current members of an Entra ID role are only in Microsoft Graph.

## Microsoft 365 licensing workbook

**How have user licences moved?** [workbook/m365-licensing.workbook.json](workbook/m365-licensing.workbook.json).
It reads licence changes from the Entra ID audit log (`AuditLogs`), so it needs the workspace that receives it, and
it shows history only as far back as the workspace keeps that table. Pick a time range up to 12 months.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Logs | Net change in suites, Copilot and agents, Power Platform and everything else, with licences assigned and removed and the people involved; deleted users whose licences cannot be counted; net change per week by category; suites and Copilot over time, relative to the start of the time range |
| Products | Logs | For each product: assigned, removed, net change, how far it rose above and fell below its starting count; net change by month |
| Suite moves | Logs | People moved from one suite to another (Office 365 E3 to Microsoft 365 E5, E5 to E7 and so on), and moves per month |
| Copilot and Power Platform | Logs | Microsoft 365 Copilot, Agent 365, other Copilots, Power Apps, Power Automate, Power BI and Copilot Studio: changes by product and who assigned them, and every change |
| Every change | Logs | Who assigns licences (people and the group-based licensing service), every licence change, deleted users with no licence history |

The audit log records changes, not totals, and a workbook cannot read today's counts from Microsoft Graph, so the
workbook shows movement only. For the **12-month high-water mark of every user licence**, for a renegotiation with
Microsoft, run [scripts/m365-licensing/Get-M365LicensePosition.ps1](scripts/m365-licensing/README.md). It replays the
same history, from the same query, backwards from today's counts in Graph, and adds what each user holds: suites with
their add-ons and standalone licences (Entra ID P2 and the like), licences paid for twice, and consolidation options
(for example Microsoft 365 E3 + Power BI Pro to E5, or Visio Plan 1 alongside Plan 2), costed at Microsoft's US
list prices or your own.

## Expiry and renewals workbook

**What falls due in the next 90 days, and what is already overdue?**
[workbook/expiry.workbook.json](workbook/expiry.workbook.json). It gathers the dates that are otherwise spread over
the Governance tab, the Azure portal and the billing blades. Choose how far ahead to look with **Due within** (30
days to a year).

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Logs* | One tile per kind of deadline (certificates on services, storage account keys, AVD registration tokens, App Gateway certificates renewed by hand, Key Vault objects expiring, policy exemptions, service retirements, planned maintenance); everything held on a resource that falls due in the window; exemptions and retirements due in the window |
| Certificates & secrets | Resource Graph, Logs* | App Service, API Management, Front Door and Entra Domain Services (secure LDAP) certificates with their expiry and how they are renewed, storage account keys with a key expiration policy, AVD registration tokens; Application Gateway listener certificates and whether they come from Key Vault (latest or pinned version) or were uploaded; Key Vault certificates, secrets and keys flagged by Azure Policy's expiry audits; Key Vault's own near-expiry and expired events* |
| Exemptions & retirements | Resource Graph | Policy exemptions with their expiry, service retirements from Azure Advisor with the resources affected, planned maintenance and retirement notices from Service Health |
| Reservations | Resource Manager | Reservations and savings plans with expiry, automatic renewal, state, term and scope |

\* Needs a Log Analytics workspace that receives the Key Vault audit logs.

A workbook cannot read inside a key vault. To list every certificate, secret and key that is due across all vaults,
assign the built-in Azure Policy definitions *Certificates should not expire within the specified number of days*,
*Secrets should have more than the specified number of days before expiration* and *Keys should have more than the
specified number of days before expiration* (effect Audit) at the landing zone root, with the number of days set to
your window; the *Certificates & secrets* tab lists what they flag. Application Gateway does not expose the expiry of
an uploaded certificate, so the tab shows where each one comes from instead: one read from Key Vault by its
versionless id renews itself. Reading reservations needs the *Reservations Reader* role at the tenant (and *Savings
plan Reader* for savings plans). Entra ID application secrets are in Microsoft Graph, which workbooks cannot query,
so they are not covered.

## Public IP addresses workbook

**What are our public IPs used for, which could go, and are they protected?**
[workbook/public-ip.workbook.json](workbook/public-ip.workbook.json). Every public IP address and public IP prefix in
the selected subscriptions, from Resource Graph, with Azure Monitor metrics for traffic and attacks.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph | Tiles for total addresses, not in use (with an estimated monthly cost), Basic SKU, pinned to one zone, DDoS protection disabled, on virtual machines, and free addresses in prefixes; addresses by what uses them and by region; every problem found, one row per address and problem, with the fix |
| Inventory | Resource Graph | Every public IP with its address, what it is attached to (the VM rather than its NIC), DNS name, SKU and tier, allocation, zones, DDoS setting, prefix, IP tags (routing preference) and idle timeout; every public IP prefix with how much of it is used |
| Find an IP | Resource Graph | Whose an address or DNS name is: public IPs, prefixes that contain it, and the addresses Azure manages without a public IP resource (App Service outbound addresses, secured virtual hub firewalls, Virtual WAN VPN gateways) |
| Clean-up & cost | Resource Graph | Addresses not attached to anything or left on a NIC whose VM was deleted, with the cost per month and whether they are tagged as kept; prefixes less than half used; Basic SKU addresses to upgrade; Azure Advisor recommendations |
| DDoS protection | Resource Graph, Logs* | Effective protection of each address (IP Protection, Network Protection through its VNet's plan, or platform default only), worked out from the VNet of the resource using it; DDoS protection plans; mitigation notifications, reports and flow logs* |
| Traffic | Metrics | Data path availability, bytes, packets, SYN packets and DDoS attack state for the selected addresses (the first 10 attached by default) |
| Changes | Resource Graph | Public IPs and prefixes created, changed and deleted in the last 14 days, and addresses attached, detached or moved between resources |

\* Needs a Log Analytics workspace that receives the public IPs' DDoS diagnostic logs.

Set **Price per IP a month** at the top to what a Standard public IP costs you (the default, 3.65, is the US dollar
list price). An address taken from a public IP prefix is paid for through the prefix, so deleting it saves nothing
until the prefix is shrunk. *Find an IP* cannot see addresses in subscriptions you cannot read, or Microsoft's
shared platform addresses (use the Azure IP ranges and service tags download for those).

## Azure Firewall workbook

**Are the firewalls healthy, and why are they running out of SNAT ports?**
[workbook/firewall.workbook.json](workbook/firewall.workbook.json). Every Azure Firewall in the selected subscriptions
(narrow them with **Firewalls** at the top), from Resource Graph, Azure Monitor metrics and the resource-specific
firewall logs.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Metrics | Tiles for firewalls, hub VNet firewalls with no NAT gateway, outbound on one public IP, private traffic SNATed, not zone-redundant, not provisioned; health, SNAT, capacity, throughput and latency per firewall; inventory with tier, hub, policy, zones and public IPs |
| SNAT ports | Resource Graph, Metrics, Logs* | Per firewall: outbound through its public IPs or a NAT gateway, SNAT ports that gives, what is not SNATed, and the fix that applies; SNAT use by protocol beside observed capacity; new outbound connections over time*; the destinations and sources taking the most connections a minute*; the busiest minutes, with every connection in the one selected*; what to do, in order of effect |
| Sources by destination | Logs*, Resource Graph | For one destination (an IP, IP:port or part of an FQDN): every source connecting to it, with its share, peak per minute, allowed and denied counts and the rules that let it through*; the top sources over time*; and what each source is: its VM, private endpoint or network interface, subnet and VNet, or not in Azure (on-premises or VPN) |
| Health & capacity | Metrics | Health, latency probe, throughput, observed capacity, data processed, rule hits |
| Policy | Resource Graph | Each policy's tier, threat intel, IDPS, TLS inspection, DNS proxy, SNAT private ranges, parent, rule counts, and the firewalls using it |
| Traffic & threats | Logs* | Top denied flows, threat intelligence and IDPS hits, DNS proxy queries by response code and the top failures |

\* Needs a Log Analytics workspace that receives the resource-specific firewall logs (`AZFWNetworkRule`,
`AZFWApplicationRule`, `AZFWThreatIntel`, `AZFWIdpsSignature`, `AZFWDnsQuery`).

**SNAT port exhaustion.** Azure Firewall has 2,496 SNAT ports per public IP per instance, and a port is reused only
for a different destination IP and port, so ports usually run out because of many connections to **one
destination**, not total traffic. The SNAT tab ranks destinations and sources by their peak connections a minute,
so the cause is normally the top row; type that destination into *Sources by destination* to see which machines are behind it. The logs record new connections, so they show how fast ports are taken
rather than how many are held: line the busiest minutes up with the SNAT chart. The biggest fix is usually a NAT
gateway on `AzureFirewallSubnet` (64,512 ports per public IP); a firewall in a Virtual WAN secured hub cannot use
one, so add public IPs to it instead.

## Azure Bastion workbook

**Are our Bastion hosts right, and who is using them?**
[workbook/bastion.workbook.json](workbook/bastion.workbook.json). Every Bastion host in the selected subscriptions,
from Resource Graph, with Azure Monitor metrics for health and load and the Bastion audit logs for sessions.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Logs* | Tiles for hosts by SKU, Bastion subnets with problems, VMs with no Bastion path, NSG rules opening RDP or SSH to the internet, shareable links on; session totals*; findings per host with advice; sessions by protocol* |
| Configuration | Resource Graph | Each host's SKU, instance count, access (public IP, private only, Developer), VNet, zones and features (native client, IP-based connection, shareable links, file copy, copy and paste, Kerberos, session recording); every AzureBastionSubnet checked for size (/26), route table and the NSG rules Bastion needs |
| Reach & bypass | Resource Graph | Every VM and the Bastion that reaches it (its own VNet or a directly peered one), or none; NSG rules that allow RDP or SSH in from any address |
| Sessions | Logs* | Every session with who, from which address, to which VM, protocol, length and client (native or browser); by person and by machine; sessions of 8 hours or more and people connecting from a new address |
| Health & capacity | Metrics, Logs* | Communication status, peak sessions, CPU and memory per host; concurrent sessions per host from the audit logs*, against about 20 RDP or 40 SSH sessions per instance |
| Changes & admin | Resource Graph, Logs† | Hosts created, changed and deleted in the last 14 days; shareable links created, listed and deleted, and sessions disconnected, from the Activity log† |

\* Needs a Log Analytics workspace that receives the Bastion audit logs.
† Needs the Activity log in the workspace.

Use **User** and **Target** at the top to follow one person, or to see everyone who connected to one VM (by name or
IP address). Reach is worked out from VNet peering: in a Virtual WAN landing zone, spokes are not peered with each
other, so a host reaches VMs in other spokes only by IP-based connection (Standard or Premium), which the workbook
cannot check; those VMs are listed as having no Bastion path.

## DNS workbook

**Is DNS set up right across the estate, and what is it failing to answer?**
[workbook/dns.workbook.json](workbook/dns.workbook.json). The estate-wide view; the **DNS and private endpoints**
troubleshooter follows one name.

| Tab | Data source | What it shows |
|---|---|---|
| Overview | Resource Graph, Logs* | Tiles for firewalls with DNS proxy (and findings), private DNS zones, VNets with DNS findings, DNS Private Resolvers, private endpoints without a zone group, and lookups, NXDOMAIN, SERVFAIL and missing Private Link names*; every firewall's DNS proxy state; zone findings; VNets by kind of DNS server; lookups by result* |
| Firewall DNS proxy | Resource Graph, Logs* | Each firewall's DNS proxy address, whether the proxy is on (from its policy, the parent policy, or classic settings), where it forwards, how many VNets use it, and how many FQDN network rules depend on it, with findings; what each custom forwarder is (resolver inbound endpoint, VM, outside Azure); proxy lookups by response code, answer time, by firewall, names it failed, busiest clients, slow names and proxy errors*; FQDN network rules the firewall cannot resolve* |
| Private DNS zones | Resource Graph, Metrics | Every zone with record set and link use against the limits, copies and findings (unlinked, duplicated, outside the central subscription, near a limit); every VNet link with its state, auto-registration and internet fallback, and links to VNets that no longer exist; private endpoints with no DNS zone group; queries and record set use per zone |
| Resolvers & policies | Resource Graph, Resource Manager, Logs* | DNS Private Resolvers with their inbound addresses and outbound endpoints; forwarding rulesets, and for a chosen ruleset its rules and linked VNets; DNS security policies and domain lists; lookups a policy blocked or alerted on* |
| VNet DNS settings | Resource Graph | The DNS servers every VNet hands out and what each is (Azure DNS, firewall proxy, resolver, VM, outside Azure), with findings (proxy off, mixed servers, servers outside Azure, a single DNS VM); NICs that override their VNet's servers |
| Queries | Logs* | Lookups from every DNS log in one shape: by result over time, by log and server, Private Link names that returned NXDOMAIN, names that failed, busiest clients |
| Windows DNS servers | Logs* | What the domain controllers answer from their own zones (internal) and what they forward (external): which DNS server logs the workspace holds, lookups by how they were answered, every forwarder with forwards, timeouts and kind (Azure DNS, private, public, watched), internal zones, forwarded domains, the names sent to the *Watched forwarders* (Cisco Umbrella / OpenDNS by default) and the clients that asked for them, and port 53 straight to those forwarders through Azure Firewall from anything that is not a DNS server |

\* Needs a Log Analytics workspace that receives the Azure Firewall DNS logs (resource-specific), DNS security
policy logs or DNS server logs.

The *Firewall DNS proxy* tab checks the things that break with a proxy in the path: VNets pointed at a firewall whose
proxy is off, FQDN network rules on a firewall without the proxy (they never match) or whose clients do not use it
(clients and firewall can get different answers), and secured virtual hub firewalls that forward to Azure DNS, which
cannot resolve private DNS zones because a Virtual WAN hub cannot be linked to them. *Name contains* and *Client IP*
at the top filter every log panel.

The *Windows DNS servers* tab needs the DNS server's query events (analytical log, event IDs 256 to 262), from Sentinel's *Windows DNS Events via AMA* connector (`ASimDnsActivityLogs`) or `Microsoft-Windows-DNSServer` events in `Event` or `WindowsEvent`. The DNS Server event log records server and zone changes, not lookups. `DnsEvents` (DNS Analytics) has lookups but nothing on forwarding, so set *Internal suffixes* to split those.

## Internet exposure workbook

**What could CVE-2026-142748 reach, and is the WAF mitigation in place?**
[workbook/internet-exposure.workbook.json](workbook/internet-exposure.workbook.json). CVE-2026-142748 is a remote
code execution flaw in ASP.NET on .NET Framework, triggered by crafted characters in the URL path. The fix is the
.NET Framework security update; until every server is patched, Microsoft's
[guidance](https://techcommunity.microsoft.com/blog/azurenetworksecurityblog/addressing-cve-2026-142748-upgrade-guidance-and-azure-waf-mitigations/4580359)
gives a WAF custom rule named `CVE2026142748` for Front Door and Application Gateway. The first two tabs read only
Resource Graph; the *Attack traffic* tab needs a workspace.

| Tab | Data source | What it shows |
|---|---|---|
| Edge services | Resource Graph | A count of Application Gateways, Front Door profiles (Standard / Premium and classic) and API Management instances. For each Application Gateway: whether it has a public frontend, whether its WAF policy has the `CVE2026142748` rule and is in Prevention mode, which variant of the rule its managed rule set needs (CRS 3.2 / DRS 2.x or CRS 3.1 and older), WAF mode and rule set, host names and backends. For each Front Door: the same rule check across its security policies, endpoints, custom domains and origins. For each API Management instance: VNet mode, public and private addresses, gateway and custom host names, SKU and platform version |
| Public IP addresses | Resource Graph | Every Public IP resource that is attached, with what it is attached to (a NIC's address is shown against its VM), DNS name, SKU and DDoS protection; addresses held without a Public IP resource (API Management, secured-hub firewalls, Virtual WAN VPN gateways); Public IP resources attached to nothing |
| Attack traffic | Logs* | Requests that look like the attack, across Azure Firewall, Palo Alto, Check Point and the Application Gateway and Front Door WAF and access logs: the `CVE2026142748` WAF rule firing, URLs matching the advisory's patterns (pasted into **URL patterns**), and IDPS or threat signatures that name the CVE. Counts by source, a timeline, the client IPs behind them and the matching requests |

\* Needs the Log Analytics workspaces that receive the Azure Firewall (`AZFW*`), Palo Alto and Check Point (`CommonSecurityLog`), Application Gateway and Front Door logs.

The rule check matches the custom rule by its name, so a rule added under another name shows as *Missing*, and it
cannot tell whether the rule is enabled. Only a WAF policy attached to the whole Application Gateway is read, not
one attached to a single listener. PaaS services reachable on a public endpoint without a Public IP resource are on
the *Public exposure* tab of the Azure Policy compliance workbook.

## Azure Policy compliance workbook

**How compliant is the estate with Azure Policy, and what needs attention?**
[workbook/policy-compliance.workbook.json](workbook/policy-compliance.workbook.json). It reads only Resource Graph, so
it needs no workspace. *Why was this request refused?* explains one denied deployment; this workbook is the
estate-wide view.

| Tab | What it shows |
|---|---|
| Overview | Resource and policy compliance tiles, exemption tiles; compliance by state, resource category and effect; by management group (including child groups) and subscription; top failing policies and resource groups |
| Policies & assignments | Compliance per policy (select a row for its failing resources), by policy category, and per assignment, with enforcement mode, managed identity, exclusions and whether it has a non-compliance message |
| Resources | Compliance by resource type and region; every evaluated resource with its status (select one for every policy state that applies to it) |
| Public exposure | Read from live configuration, not policy results: NSG inbound rules open to the internet (Critical for all ports, High for SSH, RDP, SMB, databases and other sensitive ports), VMs with public IPs, PaaS services with public endpoints, storage anonymous access / HTTPS / TLS, AKS API server exposure, App Service HTTPS, application gateways without WAF, the public IP inventory (including unattached IPs), and exposure-related policy compliance |
| Exemptions | Expiry status, a 12-month expiry timeline, what expires within 30 days, the full register (justification, metadata, orphan check) and exempt resources per assignment. Extra filters for expiry status and Waiver / Mitigated |
| Regulatory frameworks | Compliance per assigned initiative; pick one for pass/fail per control and domain, and select a control for its failing resources |
| Remediation | DeployIfNotExists and Modify backlog by assignment, flagging assignments with no managed identity (they cannot remediate); the top manual fixes |
| Governance hygiene | DoNotEnforce assignments, assignments with no non-compliance message, exclusions (notScopes), deprecated or preview policies in use, expired or orphaned exemptions, subscriptions with no evaluation results, unused custom definitions |

The filters apply to every tab: management group (everything under it, plus assignments and exemptions inherited from
above), subscription, resource category (resource providers grouped by service area), policy category, effect,
initiative and compliance state. On *Public exposure* only the management group, subscription and resource category
filters apply, except to its policy table.

**Compliance %** is the share of evaluated resources with no non-compliant policy state; exempt and unknown count as
compliant, as in the Azure portal. The compliance state filter works on individual results (one per resource and
policy), so choosing *Non-compliant* drops the compliant results and the compliance % reads 0: use it to narrow
lists, not to read the headline figures. The Regulatory tab works with any initiative that uses
`policyDefinitionGroups`; the built-in CIS Azure Foundations, NIST SP 800-53 Rev. 5, ISO 27001 and Microsoft cloud
security benchmark initiatives all do, and a custom initiative with one group per control appears the same way.
Resource Graph holds only the latest state; for compliance trends, export policy states to Log Analytics.

## Cloud Center of Excellence workbook

**Where does each subscription stand against our cloud standards, and who needs to act?**
[workbook/cloud-center-of-excellence.workbook.json](workbook/cloud-center-of-excellence.workbook.json). A roll-up
for the team that sets the standards, grouped by the Cloud Adoption Framework's disciplines. It reads only Resource
Graph, so it needs no workspace. It shows who is behind; each tab names the workbook with the detail.

| Tab | What it shows |
|---|---|
| Scorecard | Tiles under *Govern* (policy compliance, tag coverage, subscriptions at the tenant root, resources outside approved regions), *Secure* (Defender for Cloud secure score, privileged roles held by users directly), *Manage cost* (Advisor savings a year, idle resources) and *Operate* (Advisor high-impact issues, machines without the Azure Monitor Agent, retirements within 180 days); then a scorecard per subscription with its parent management group, owner, tag coverage, policy compliance and secure score |
| Landing zones | Subscriptions by parent management group and by offer; every subscription with its state, placement, owner, resource and resource group counts; resources created and deleted per day (14 days); the most common resource types; resources by region |
| Governance & tagging | Policy compliance by subscription; tag coverage by tag and by subscription; subscriptions, resource groups and resources missing a required tag; resources outside the approved regions |
| Cost | Advisor savings a year (all, and from reservations and savings plans) by subscription and by recommendation; idle resources by subscription and in full, with what to do; Windows and SQL Server VMs not using Azure Hybrid Benefit |
| Security & identity | Secure score and Defender for Cloud plans by subscription; high-severity recommendations by subscription; Owner, User Access Administrator and RBAC Administrator assignments by scope and principal type; those held by users directly; custom roles with wildcard actions |
| Operations | Monitoring agent coverage (Azure Monitor Agent, legacy agent, none) and patching by subscription; Advisor high-impact recommendations by subscription and pillar; changes by tool, and the share made in the portal, by subscription (14 days); retirements within 180 days; resources currently unavailable or degraded |

Set **Required tags** to the tags your tagging policy requires (compared without case), **Owner tag** to the
subscription tag that names its owner, and **Approved regions** to the regions you deploy to (leave it empty to
skip the region check). *Tag coverage* ignores types the platform creates itself (VM extensions, Network Watcher,
restore point collections). *Idle resources* are unattached disks, unused public IPs, VMs stopped but not
deallocated, App Service plans with no apps, Standard load balancers with no backend pools, NAT gateways on no
subnet, and snapshots older than 90 days. The policy, secure score and Advisor tiles are the same figures as on the
Platform health overview. Resource Graph holds no spend and only 14 days of changes; for cost, use Cost Management
or the FinOps hubs data.

## Well-Architected Framework workbook

**What does this workload get wrong against the Well-Architected Framework?**
[workbook/well-architected.workbook.json](workbook/well-architected.workbook.json). A Well-Architected review is
done per workload, so pick one (or more) at the top: workloads are found from the values of the **Workload tag**
(`workload` unless you change it). *All* covers everything in the selected subscriptions, tagged or not. Everything
except the log panels reads Resource Graph, so it needs no workspace; pick a **Log Analytics workspace** (and a
**Time range**) to add the checks only logs can answer.

| Tab | What it shows |
|---|---|
| Overview | A tile per pillar counting failed configuration checks plus Azure Advisor recommendations (red when any is high severity); Advisor score per pillar; the self-assessment score per pillar from the Assessment tab; Advisor recommendations by pillar and impact; the list of every check |
| Workloads | Every workload side by side: its resources, failed checks per pillar, high-severity findings and Advisor recommendations, with *(untagged)* for resources no workload claims |
| Reliability | Single VMs and App Service plans, resources not spread across availability zones, LRS storage and backup vaults, retired SKUs and services (Basic public IPs and load balancers, Application Gateway v1, API Management stv1, PostgreSQL, MySQL and MariaDB single servers, CDN from Edgio, Front Door and CDN classic), non-AZ gateways, SQL, AKS, Redis, Cosmos DB, API Management, Container Apps and PostgreSQL/MySQL high availability, Key Vault purge protection and vault soft delete; VMs with no backup or replication; resources currently unavailable; machine availability from heartbeats* and Application Insights request failures and response times* |
| Security | Storage, Key Vault, SQL, Cosmos DB, AI services and PostgreSQL/MySQL public network access, anonymous blob access, HTTP and TLS below 1.2 (including API Management and messaging), shared key, local and password authentication, AKS API exposure and local accounts, container registry admin user and anonymous pull, WAF policies in Detection mode and Application Gateways with no WAF, VMs without Trusted Launch; Defender for Cloud recommendations and alerts (30 days); secure score; requests Key Vault and Storage refused* |
| Cost Optimization | Idle resources (the same checks as the Cloud Center of Excellence workbook), unused DDoS protection plans, stopped database servers, VMs and SQL Server VMs not using Azure Hybrid Benefit, deallocated VMs on Premium SSD, workspaces keeping data searchable for over 90 days or on a legacy pricing tier; Advisor's cost recommendations with its savings a year; billable log ingestion by resource* (loads when asked) |
| Operational Excellence | Patch assessment off, AKS with no monitoring or auto-upgrade, classic Application Insights, Container Apps logging nowhere, unapproved private endpoints, disabled alert rules and action groups; the monitoring agent on each machine; patching; changes by tool and those made in the portal (14 days); retirements; alerts fired (30 days); resources that sent nothing to the workspace in a day* (loads when asked) |
| Performance Efficiency | Older VM sizes, Standard HDD disks, accelerated networking off, general-purpose v1 storage, App Service Premium v2 or older, AKS with no autoscaling or on managed OS disks, Burstable database servers; autoscale on scale sets and App Service plans; machine CPU and memory with a right-sizing verdict* |
| Assessment | The Well-Architected checklist for each pillar (RE:01 to PE:12, 59 questions), answered Yes, Partly, No or Not applicable, with a score per pillar, notes, where this workbook has evidence for each question, and every No and Partly as the gaps to act on |

\* Needs a workspace. The log panels are narrowed to the workload through a hidden list of its resource ids (logs
carry no tags), matched on the top-level resource, so a storage account's blob service or a SQL server's databases
count as the account or server. The two panels that read every table (ingestion, resources sending nothing) load
only when their button is selected.

On every pillar tab, selecting an Advisor recommendation lists its resources, and the failed checks are summarised
with what to do before being listed resource by resource. Tag names in **Workload tag** match case. The workload
filter reaches Advisor, Defender for Cloud, Resource Health, alerts and change records through the resource they
are about, so recommendations on a subscription (reservations, for example) drop out once a workload is picked;
*Advisor score* and the secure score are per subscription and are never narrowed.

The **Assessment** tab covers what no setting shows: design, process and recovery testing, following the same
checklist as the [Azure Well-Architected Review](https://learn.microsoft.com/assessments/azure-architecture-review/).
Each answer is a workbook parameter, so the answers are kept only when the workbook is **saved**: save a copy per
workload (and per review, to keep the history), and export the tables to Excel for the review record.

## Monthly availability report

**How available was each platform service last month?**
[workbook/availability-report.workbook.json](workbook/availability-report.workbook.json). A single page with no tabs,
so it prints in full, for a monthly service review. Choose the **Month** (last month by default), the **Target**,
and optionally type a few lines of **Commentary** to show at the top.

| Section | What it shows |
|---|---|
| Summary tiles | Services meeting the target, the lowest service availability, Resource Health incidents and resources affected, Azure Service Health incidents (hours of impact) and planned maintenance |
| Availability by service | For every platform service: available %, target met or missed, resources, resources affected, incidents, minutes impaired, longest incident, and the average availability of its resources; minutes impaired per day |
| Six-month trend | Available % for each service in the month and the five before it |
| Resource Health incidents | Every period a platform resource was impaired, longest first, with Resource Health's cause and title |
| Azure Service Health | Incidents posted to the subscriptions (impact window, services, regions, whether a post-incident review is published) and planned maintenance |

*Available %* is the share of the month in which no resource of the service was impaired, so a single firewall
down counts against Azure Firewall for as long as it was down; *average resource %* spreads the downtime over every
resource of the service. Impaired means *Unavailable*, and optionally *Degraded* (**Count as down**). Periods
Resource Health marks as user-initiated are left out unless **User-initiated** says to count them.

The report needs the central workspace that receives every subscription's activity log: Resource Graph keeps only
14 days of health changes, but the activity log's *ResourceHealth* events keep for as long as the workspace retains
them, so set the workspace's retention to at least 7 months for the trend. The list of platform resources comes
from Resource Graph (through `arg("")` in the query), so resources deleted since are left out, and build agent
scale sets are not included. Resource Health is Microsoft's view of each resource and does not see faults in your
own configuration, so present it alongside the incidents your team handled.

## More troubleshooting workbooks

Like the firewall workbook, each of these is a single page that answers one question. See
[Which workbook for which problem](#which-workbook-for-which-problem) for when to use each.

| Workbook | Question | Needs a workspace? |
|---|---|---|
| [DNS and private endpoints](workbook/dns-troubleshoot.workbook.json) | Why does this name not resolve, or resolve to the wrong address? | Optional: adds what the DNS servers answered |
| [What changed?](workbook/changes.workbook.json) | What changed in this resource group or resource, who changed it, and what else happened at the same time? | Optional: adds the activity log |
| [Why was this request refused?](workbook/policy-denials.workbook.json) | Which policy denied my deployment, and how do I get past it? | Yes for refused requests; the policy panels work without one |
| [Azure Virtual Desktop: one user](workbook/avd-user.workbook.json) | Why is this user's session failing, slow to start, or laggy? | Yes |
| [AVD disconnections and Azure Firewall](workbook/avd-firewall.workbook.json) | Do AVD disconnections line up with the firewall being short of SNAT ports, unhealthy, slow or scaling? | Yes |
| [Log Analytics: cost and noise](workbook/log-cost.workbook.json) | Where is ingestion going, and what could we stop paying for? | Yes (the one being analysed) |
| [Routing](workbook/routing.workbook.json) | What path does traffic from A to B take, and does the reply come back the same way? | No |

### DNS and private endpoints

Type the name (`mystg.blob.core.windows.net`, or a URL) and, optionally, the client's IP or the DNS server it uses.
It follows the name the way Azure DNS does:

- **The private endpoint** serving the name: whether it is approved, whether it has a DNS zone group (so its record
  is written into the zone), and the address the name should resolve to.
- **The private DNS zones** that can answer it (the `privatelink.` zone and any parent zone), how many copies of each
  exist, whether one is linked to the network the lookup is made from, and whether *internet fallback* is on.
- **The client's DNS servers** and where each looks names up: Azure-provided DNS (the client's own network), a DNS
  Private Resolver inbound endpoint (the resolver's network), Azure Firewall DNS proxy (the firewall's network, or
  the servers its policy forwards to) or a DNS server VM. Enter a forwarder's address as the DNS server to follow
  the next hop.
- **The records** in a chosen zone and the **forwarding rules** of a chosen resolver ruleset, from Resource Manager.
- **What the DNS servers answered** (with a workspace): lookups for the name from Azure Firewall DNS proxy
  (`AZFWDnsQuery`), DNS security policy (`DNSQueryLogs`) and Windows DNS servers (`DnsEvents` or
  `ASimDnsActivityLogs`), flagging answers that returned a public address, which means the private zone was not used.

### What changed?

Narrow it down by resource group, part of a resource name or id, and who made the change. From Resource Graph
(14 days): the number of changes, creates, deletes and people; changes over time; who changed things and with which
tools; the most changed resources (select one to filter); and **every change, property by property, with its
value before and after**. Platform bookkeeping (etags, provisioning state) is hidden unless *Show* is set to *All
changes*. Alongside: Resource Health transitions, alerts fired, Service Health events, role assignments created and
policy assignments or exemptions changed in the same window. With a workspace receiving the activity log
(`AzureActivity`): events by category, failed operations, deployments with duration and error, role assignments
added and removed, and every operation with its final status.

### Why was this request refused?

Paste a correlation id, a resource or deployment name, or a caller into *Search*, or leave it empty for everything.
From the activity log, every refused request is sorted by reason: **policy**, Azure restriction (region or
service), **permissions** (with the action and scope that were missing), **resource lock**, quota or capacity,
template or request errors, or conflicts. For each **policy denial** it names the assignment, the policy and its
initiative, and **why**: the field, its value and what the policy expected (`location = westeurope (NotIn
["uksouth"])`).

Select a denial, or a row of *Policies that deny*, or pick an assignment, to see from Resource Graph: its scope,
excluded scopes, enforcement mode, effect overrides and non-compliance message; **every policy in it and the effect
each resolves to** (through the initiative's and assignment's parameters); its exemptions and when they expire; and
the resources it finds non-compliant. Locks are listed too. The page explains the ways round a denial, from
changing the request to an exemption.

### Azure Virtual Desktop: one user

Pick the user from the drop-down: it lists the users who connected, or failed to, in the time range, most recent
first, with their error count. On a large estate, type part of the name in *Find user* first to narrow the list
(the drop-down holds the 1,000 most recent matches). For their connections over the time range:

- **Connection attempts**: when, which host and host pool, how each ended, time to the desktop, round-trip time,
  bandwidth, client, client IP and gateway region.
- **Errors and their likely cause**: whether Azure Virtual Desktop failed or the host, configuration or client
  did, with a plain explanation of the common codes (no host available, not assigned, broken domain trust, sign-in
  failed, timed out, network dropped, profile failed).
- **Time to the desktop**, less any time at a credential prompt, and the slowest Windows sign-in stages (profile,
  group policy, shell).
- **Round-trip time and bandwidth** over time, per host.
- **The session hosts they used**: latest health report and failing health checks, drain mode and sessions; CPU,
  free memory and input delay; FSLogix and User Profile Service errors on those hosts, flagging ones that name the
  user.
- **Disk space on those hosts**: free space on each volume, latest and lowest, and Windows' low disk warnings. A
  low disk space warning in a session is usually the user's FSLogix profile disk (a *mounted virtual disk*), not C:.
- **Auto-scale and other actions on those hosts**: starts, deallocations, drain mode, rebuilds, log-offs and
  messages from Nerdio Manager, scaling plans or admins, flagging the ones made while the user was on that host
  (set *Nerdio Manager app id* to label Nerdio's own).
- **Entra ID sign-ins** to Azure Virtual Desktop, with Conditional Access results.

Needs the host pool and workspace diagnostic settings (`WVD*` tables). Host load, profile events and sign-ins use
`Perf` or `InsightsMetrics`, `Event` and `SigninLogs` when they are in the same workspace; actions on the hosts use
the activity log (`AzureActivity`).

### AVD disconnections and Azure Firewall

Pick the host pools whose session hosts reach Azure Virtual Desktop through the firewall, and the firewalls on that
path. A disconnection is a connection attempt that hit a network error: a dropped session, or a failed connection
(*ReverseConnect* codes are the session host failing to reach the gateway, the leg that crosses the firewall). On
the same time bins (1, 5 or 15 minutes) it lines up:

- **Does the firewall explain the disconnections?** For each firewall signal (SNAT port use above a threshold,
  health below 100%, latency probe at twice its median, scale-out, any scale operation, Resource Health events,
  denies from the session hosts, throughput) the disconnections per bin while it was under stress against the rest,
  how many times as many, the correlation, and a verdict: *Likely related*, *Possibly related* or *No sign of a link*.
- **Timelines**: disconnections, SNAT use and health, capacity units per firewall (a step is a scale operation),
  latency, throughput against users disconnected.
- **Disconnection spikes** with the firewall's state at the time and the error codes users got.
- **Scale operations and Resource Health events** with the disconnections in the 15 minutes before and after each.
- **Error codes**, and **firewall denies** whose source is a session host's address.
- **What to do next** for each kind of link: more public IPs or sending AVD traffic around the firewall for SNAT,
  a minimum capacity for scaling, support for health or latency.

A link is a lead, not proof: the drops and the firewall's stress can both come from the same burst of users. Needs
`WVDConnections` and `WVDErrors`, and each firewall's diagnostic setting sending **AllMetrics** to the same workspace
(`AzureMetrics`); the firewall rule logs and the activity log add denies and Resource Health events.

### Log Analytics: cost and noise

Pick one workspace and set *Price per GB* to what you pay for Analytics logs, in your currency (default 2.30). It
shows the workspace's plan, commitment tier, retention and daily cap; billable GB, the average per day and an
estimated monthly cost; GB per day for the ten biggest tables; and per table its share, cost and change over the
last 7 days. **Select a table** to see its biggest sources and what inside it makes it big: the diagnostic category,
event ID, performance counter, syslog facility, firewall vendor or app. Also:

- **Spikes**: days at least twice a table's normal volume.
- **Who reads it**: each table against the queries run on the workspace (`LAQueryLogs`, from the workspace's own
  *Audit* diagnostic setting), flagging tables nobody queries.
- **Who sends it**: the biggest resources and computers across every table, behind a button because it reads every
  table.
- **Collected twice**: machines reporting through both the Azure Monitor Agent and the legacy agent, or sending
  counters to both `Perf` and `InsightsMetrics`.
- **Ingestion warnings** (daily cap, dropped or throttled data), and every table's plan and retention from
  Resource Manager.

### Routing

Enter a source and a destination IP, and optionally a port and protocol. From configuration in Resource Graph:

- **Where the addresses are**: virtual network, subnet, route table, NSGs, network interface and VM, or the VPN site
  or local network gateway that covers them, with links to the interface's *effective routes* and *effective
  security rules* in the portal.
- **The route each side picks** for the other, longest prefix first: user routes, the network's own address space,
  peerings (a peering to `HV_…` is a Virtual WAN hub), Azure's default internet route, and the private ranges Azure
  drops. The next hop is identified: Azure Firewall, an appliance (flagging one with IP forwarding off) or an
  internal load balancer.
- **The verdict**: direct, symmetric through the same appliance, or **asymmetric** (one direction skips the
  firewall, which drops the session), or no route.
- **Every NSG on the path** in the order Azure applies them (source NIC and subnet outbound, destination subnet and
  NIC inbound), the rule that decides at each, and the rules that might match first.
- **Virtual WAN**: the routing intent, network connections and route tables of the hub the networks are connected to.

Routes a network learns over BGP (ExpressRoute, VPN, Virtual WAN, Route Server) are not in Resource Graph, so where
they apply the answer is an approximation; the *effective routes* link gives the definitive one.

## Grafana dashboards

Two dashboards for [Azure Monitor dashboards with Grafana](https://learn.microsoft.com/azure/azure-monitor/visualize/visualize-grafana-overview)
are generated from the same definition as the workbook, so they stay in step with it:

| File | What it is |
|---|---|
| [grafana/alz-platform-health.dashboard.json](grafana/alz-platform-health.dashboard.json) | Every workbook tab as a collapsible row. A collapsed row loads nothing until it is opened. |
| [grafana/alz-platform-overview.dashboard.json](grafana/alz-platform-overview.dashboard.json) | The Overview tab only: Issues, at-a-glance tiles, platform services and resources needing attention. |

To import one: Azure portal → **Monitor** → **Dashboards with Grafana** → **New** → **Import**, load the JSON
file, then choose a subscription, resource group and region to save it in.

They carry the workbook's Resource Graph and Log Analytics panels, its text, and its subscription, workspace
and name-pattern parameters. They do **not** carry:

- **Metric charts.** A Grafana metrics query covers one subscription and region, where a workbook chart
  covers every resource in the estate. Each row says how many charts it left in the workbook.
- **Resource Manager panels** (network quota, cost, budgets, model quota): the data source cannot call
  Resource Manager.
- **Workbook behaviour:** load-on-demand buttons become collapsed rows, and the "select a workspace" hints
  are dropped, so a log panel with no workspace selected shows an error or no data.

Tiles become stat panels. A tile's status shows as a coloured dot before its name, not as an icon, and the
line of detail under the number is not shown. The workspace picker lists the workspaces of one subscription,
chosen in the *Workspace subscription* picker beside it.

## Performance

A tab runs its queries only when it is first opened, so the cost of opening the workbook is the Overview.
Its heaviest tables (health history, availability, changes, failed operations and the full inventory) wait
behind two buttons under *History and inventory*. Resource pickers that can match hundreds of resources
(key vaults, public IPs) start with the first 10 selected; choose **All** in the picker to chart every one.
A tab stays loaded once opened, so a long session that has visited most tabs is heavier than a fresh one:
reload the page to reset it.

## Editing

The JSON is generated: each workbook by its own script in [src/](src/), all built from the helpers in
[src/build_workbook.py](src/build_workbook.py). Edit the scripts and regenerate:

```sh
python src/build_workbook.py
python src/build_firewall_troubleshoot.py
python src/build_backup.py
python src/build_dns_troubleshoot.py
python src/build_changes.py
python src/build_policy_denials.py
python src/build_avd_user.py
python src/build_avd_firewall.py
python src/build_log_cost.py
python src/build_routing.py
python src/build_avs.py
python src/build_sentinel.py
python src/build_privileged_access.py
python src/build_licensing.py
python src/build_expiry.py
python src/build_internet_exposure.py
python src/build_availability.py
python src/build_finops_hubs.py
python src/build_policy_compliance.py
python src/build_ccoe.py
python src/build_well_architected.py
python src/build_public_ip.py
python src/build_bastion.py
python src/build_firewall.py
python src/build_dns.py
python src/build_grafana.py
python src/build_docs.py
```

Commit the scripts and every generated JSON file (twenty-five workbooks, two dashboards). `src/build_licensing.py` also
writes the generated block of `scripts/m365-licensing/Get-M365LicensePosition.ps1` (product names, classification
rules and the history query), so commit that too. A check on every pull request regenerates them and fails
if the committed files differ.

## Licence

Released under the [MIT licence](LICENSE).
