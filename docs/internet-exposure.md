# Internet exposure: CVE-2026-142748

*Reference for [internet-exposure.workbook.json](../workbook/internet-exposure.workbook.json). Generated from the workbook by `src/build_docs.py`: do not edit by hand.*

The services that take requests from the internet (Application Gateway, Front Door, API Management) and everything else with a public IP address, to work out what a vulnerability could reach.

CVE-2026-142748 is a remote code execution flaw in ASP.NET on .NET Framework, triggered by crafted characters in the URL path. The fix is the .NET Framework security update on every server that runs an ASP.NET application; a WAF custom rule on Front Door or Application Gateway blocks the attack in the meantime. See [Microsoft's guidance](https://techcommunity.microsoft.com/blog/azurenetworksecurityblog/addressing-cve-2026-142748-upgrade-guidance-and-azure-waf-mitigations/4580359).

It has 13 panels across 3 tabs. Each is listed below with what kind of panel it is, where its data comes from and, for tables, its columns. Log Analytics panels need the named tables in the selected workspace; see *Logs to collect* in the [main README](../README.md#logs-to-collect).

## Parameters

| Parameter | What it does |
|---|---|
| Subscriptions | The subscriptions to read. Defaults to all you can see. |
| Log Analytics workspace | For the Attack traffic tab: the workspaces that receive the firewall, Application Gateway and Front Door logs. |
| Time range | How far back the Attack traffic tab looks. |
| URL patterns | For the Attack traffic tab: the advisory's WAF rule regular expressions, one per line. |

## Tab: Edge services

> Every service that takes requests from the internet and passes them on to something else: the way in for an attack on an ASP.NET application behind it. **CVE2026142748 rule** shows whether the WAF policy has the custom rule the [advisory](https://techcommunity.microsoft.com/blog/azurenetworksecurityblog/addressing-cve-2026-142748-upgrade-guidance-and-azure-waf-mitigations/4580359) gives (matched by its name, `CVE2026142748`). It blocks only when the WAF is in *Prevention* mode; in *Detection* mode it only logs. Check the rule is enabled on the policy. **Rule variant to use** is the advisory's Application Gateway rule for the gateway's managed rule set.

#### Edge tiles

*Tiles · Azure Resource Graph*

### Application gateways

#### Application gateways: exposure, WAF, host names and backends

*Table · Azure Resource Graph*

Columns: Application gateway, Exposure, CVE2026142748 rule, Rule variant to use, Public IPs, WAF, WAF policy, Rule set, SKU, Host names, Listeners, HTTP (not HTTPS) listeners, Backends, State, Location, Subscription, Resource group.

When there is nothing to show: *No application gateways in the selected subscriptions.*

> *Internet* means the gateway has a public frontend IP. **Backends** lists the pool addresses it forwards to, which are what the rule protects. *Needs a WAF policy* is a gateway whose WAF is set on the gateway itself (a v1 SKU, *Standard* or *WAF*, or a v2 gateway never moved to a policy), which cannot hold custom rules. Only the policy attached to the whole gateway is read: a policy attached to a single listener is not, so check those gateways by hand.

### Front Door

#### Front Door Standard and Premium profiles

*Table · Azure Resource Graph*

Columns: Front Door profile, CVE2026142748 rule, WAF, WAF policy, Tier, Endpoints, Custom domains, Origins, Subscription, Resource group.

When there is nothing to show: *No Front Door Standard or Premium profiles in the selected subscriptions.*

#### Front Door (classic)

*Table · Azure Resource Graph*

Columns: Front Door (classic), CVE2026142748 rule, WAF, WAF policy, Endpoints, Subscription, Resource group.

When there is nothing to show: *No Front Door (classic) instances in the selected subscriptions.*

> Every Front Door endpoint is on the internet. A profile's WAF is attached through security policies, which can cover only some of its domains: open the profile's *Security policies* blade to see which. *Missing on some* means one of its WAF policies lacks the rule. **Origins** are what Front Door forwards to, and what the rule protects.

### API Management

#### API Management instances

*Table · Azure Resource Graph*

Columns: API Management, Exposure, VNet mode, Public IPs, Private IPs, Gateway, Developer portal, Custom host names, SKU, Platform, Location, Subscription, Resource group.

When there is nothing to show: *No API Management instances in the selected subscriptions.*

> *Internet* covers both no virtual network and **External** VNet mode: the gateway answers on a public address. **Internal** mode is reachable only from the network, usually through an Application Gateway (see its *Backends* above). API Management has no WAF of its own: put an Application Gateway or Front Door with the rule in front of an instance exposed to the internet if its backends run ASP.NET. The advisory gives no guidance for API Management.

## Tab: Public IP addresses

> Everything with a public IP address attached. A NIC's address is shown against its virtual machine. NAT gateway addresses carry outbound traffic only and cannot be connected to.

#### Pip tiles

*Tiles · Azure Resource Graph*

#### Public IP addresses and what they are attached to

*Table · Azure Resource Graph*

Columns: Public IP, Attached to, Kind, Public IP resource, DNS name, SKU, Allocation, DDoS protection, Location, Subscription, Resource group.

When there is nothing to show: *No public IP addresses are attached in the selected subscriptions.*

> *VirtualNetworkInherited* means the address is protected only if its virtual network is linked to a DDoS protection plan.

#### Public addresses held without a Public IP resource

*Table · Azure Resource Graph*

Columns: Public IP, Resource, Kind, Detail, Subscription, Resource group.

When there is nothing to show: *No API Management instances, secured-hub firewalls or Virtual WAN VPN gateways with public addresses.*

> API Management, Azure Firewall in a Virtual WAN hub and Virtual WAN VPN gateways hold their public addresses themselves, so they do not appear in the list above. An API Management instance that uses a Public IP resource of its own appears in both. Front Door answers on shared anycast addresses and has no address of its own.

#### Public IP addresses not attached to anything

*Table · Azure Resource Graph*

Columns: Public IP resource, Public IP, SKU, Allocation, Location, Subscription, Resource group.

When there is nothing to show: *Every public IP address is attached.*

> **Not covered:** PaaS services (storage, SQL, Key Vault, App Service and others) reachable on a public endpoint without a public IP resource. The *Public exposure* tab of the Azure Policy compliance workbook lists those.

## Tab: Attack traffic

> Select one or more **Log Analytics workspaces** at the top: the ones that receive the firewall, Application Gateway and Front Door logs.

> Paste the regular expressions from the WAF custom rules in the [advisory](https://techcommunity.microsoft.com/blog/azurenetworksecurityblog/addressing-cve-2026-142748-upgrade-guidance-and-azure-waf-mitigations/4580359) into **URL patterns** at the
> top, one per line, as you would enter them in the portal (JSON-decoded). Paste both the Front Door and the
> Application Gateway values to catch every variant. Without patterns, the tab still finds the `CVE2026142748` WAF rule
> matching and IDPS or threat signatures that name the CVE.

#### Traffic tiles

*Tiles · Log Analytics* · reads `AzureDiagnostics`, `AGWFirewallLogs`, `AGWAccessLogs`, `AZFWApplicationRule`, `AZFWIdpsSignature`, `CommonSecurityLog`

#### Matching requests over time

*Time chart · Log Analytics* · reads `AzureDiagnostics`, `AGWFirewallLogs`, `AGWAccessLogs`, `AZFWApplicationRule`, `AZFWIdpsSignature`, `CommonSecurityLog`

When there is nothing to show: *Nothing matched in the time range.*

#### By client IP

*Table · Log Analytics* · reads `AzureDiagnostics`, `AGWFirewallLogs`, `AGWAccessLogs`, `AZFWApplicationRule`, `AZFWIdpsSignature`, `CommonSecurityLog`

When there is nothing to show: *Nothing matched in the time range.*

#### Matching requests (latest 1,000)

*Table · Log Analytics* · reads `AzureDiagnostics`, `AGWFirewallLogs`, `AGWAccessLogs`, `AZFWApplicationRule`, `AZFWIdpsSignature`, `CommonSecurityLog`

When there is nothing to show: *Nothing matched in the time range.*

> **Where each source can see the attack:**
>
> - **WAF logs** (Application Gateway and Front Door) see every request. A *WAF custom rule* row means the rule fired;
>   its **Action** shows whether it blocked (*Blocked*, *Block*) or only logged (*Detected*, *Log*, in Detection mode).
> - **Access logs** show requests that reached the gateway. A *URL pattern* match with an HTTP status other than 403
>   most likely got through to the backend.
> - **Azure Firewall** sees URLs only for plain HTTP, or for HTTPS with TLS inspection (Premium), through application
>   rules. IDPS (Premium) rows appear only once Microsoft publishes a signature that names the CVE.
> - **Palo Alto and Check Point** report URLs and threat names through their CEF logs, if URL filtering and threat
>   prevention logging are on and TLS is decrypted.
>
> The match runs on the URL as logged, and again after decoding it twice (as the WAF rule does). Logs must be sent to
> the selected workspaces: Application Gateway and Front Door diagnostic settings with the access and WAF logs, and
> Azure Firewall with the resource-specific `AZFW*` tables.
