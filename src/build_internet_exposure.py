"""Generates the internet exposure workbook, built for the response to CVE-2026-142748.

Run:  python src/build_internet_exposure.py
Out:  workbook/internet-exposure.workbook.json

Two lists for working out what a vulnerability could reach. *Edge services* lists every Application Gateway, Front
Door (Standard, Premium and classic) and API Management instance: the services that take requests from the internet
and pass them on, so they are either the target or in the path of an attack. For each it shows how it is exposed,
whether its WAF has the advisory's CVE2026142748 custom rule and blocks with it, the WAF mode and rule set, the host names it answers for and what it
forwards to. *Public IP addresses* lists everything in the estate with a public IP attached, and the services that
hold public addresses without a Public IP resource (API Management, secured-hub firewalls, Virtual WAN VPN gateways).

*Attack traffic* searches the Azure Firewall, Palo Alto, Check Point, Application Gateway and Front Door logs for the
attack: the WAF rule firing, URLs matching the advisory's patterns, and signatures that name the CVE. The first two
tabs read only Resource Graph; the third needs a Log Analytics workspace. Built from the helpers in
build_workbook.py so the workbooks look alike.
"""

import pathlib

from build_workbook import (DAY_MS, WORKSPACE_UNSET, arg, big_number_tiles, free_text_param, gid, group, la, notebook,
                            params, resource_link, status_fmt, subscription_param, text, time_param, workspace_param,
                            write_workbook)

OUT = pathlib.Path(__file__).resolve().parent.parent / "workbook" / "internet-exposure.workbook.json"

P = "inx"

# Vendor filter and platform name for the NVA rows of CommonSecurityLog, as the firewall troubleshooting workbook has.
NVA_VENDORS = ("DeviceVendor in~ ('Palo Alto Networks', 'Check Point', 'CheckPoint', "
               "'Check Point Software Technologies')")
NVA_PLATFORM = "iff(DeviceVendor startswith 'Palo', 'Palo Alto', 'Check Point')"
CVE = "CVE-2026-142748"
CVE_RULE = "CVE2026142748"  # the custom rule name the advisory gives for both Front Door and Application Gateway
ADVISORY = ("https://techcommunity.microsoft.com/blog/azurenetworksecurityblog/"
            "addressing-cve-2026-142748-upgrade-guidance-and-azure-waf-mitigations/4580359")

TABS = [
    ("edge", "Edge services"),
    ("publicips", "Public IP addresses"),
    ("traffic", "Attack traffic"),
]

FOUR_TILES = 900

# The resource id a child id belongs to: .../providers/<namespace>/<type>/<name>.
OWNER = r"@'(?i)^(/subscriptions/[^/]+/resourcegroups/[^/]+/providers/[^/]+/[^/]+/[^/]+)'"
CDN_PROFILE = r"@'(?i)^(.*/providers/microsoft\.cdn/profiles/[^/]+)/'"

# ---------------------------------------------------------------------------
# Edge services: inventory tiles
# ---------------------------------------------------------------------------

EDGE_TILES_Q = """
resources
| where type in~ ('microsoft.network/applicationgateways', 'microsoft.network/frontdoors', 'microsoft.apimanagement/service',
    'microsoft.cdn/profiles')
| where type !~ 'microsoft.cdn/profiles' or tostring(sku.name) has 'AzureFrontDoor'
| extend Signal = case(type =~ 'microsoft.network/applicationgateways', 'Application gateways',
    type =~ 'microsoft.apimanagement/service', 'API Management',
    type =~ 'microsoft.cdn/profiles', 'Front Door (Standard / Premium)',
    'Front Door (classic)')
| summarize Value = count(), Subs = dcount(subscriptionId), Regions = dcount(location) by Signal
| join kind=rightouter (
    datatable(Signal: string) ['Application gateways', 'Front Door (Standard / Premium)', 'Front Door (classic)', 'API Management']
  ) on Signal
| project Signal = Signal1, Value = coalesce(Value, 0),
    Detail = iff(Signal1 startswith 'Front Door', strcat(coalesce(Subs, 0), ' subscriptions'),
        strcat(coalesce(Subs, 0), ' subscriptions · ', coalesce(Regions, 0), ' regions')),
    State = iff(coalesce(Value, 0) > 0, 'Unknown', 'Available')
"""

# ---------------------------------------------------------------------------
# Application Gateway
# ---------------------------------------------------------------------------

# Public addresses are found from the Public IP side (each address names the configuration it is attached to), and
# host names and backends from the gateway's own listeners and pools. Resource Graph allows three joins and three
# mv-expands per query, so listeners, pools and addresses are expanded once together and de-duplicated with sets.
APPGW_Q = r"""
resources
| where type =~ 'microsoft.network/applicationgateways'
| extend lid = tolower(id), PolicyId = tolower(tostring(properties.firewallPolicy.id))
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.network/publicipaddresses'
    | extend lid = tolower(extract(""" + OWNER + r""", 1, tostring(properties.ipConfiguration.id)))
    | where lid has '/microsoft.network/applicationgateways/'
    | summarize PublicIps = strcat_array(make_set(tostring(properties.ipAddress)), ', ') by lid
  ) on lid
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.network/applicationgateways'
    | mv-expand l = properties.httpListeners
    | mv-expand p = properties.backendAddressPools
    | mv-expand b = iff(array_length(p.properties.backendAddresses) > 0, p.properties.backendAddresses, dynamic([{}]))
    | extend h = iff(isnotempty(tostring(l.properties.hostName)), tostring(l.properties.hostName),
            strcat_array(l.properties.hostNames, ', ')),
        be = coalesce(tostring(b.fqdn), tostring(b.ipAddress))
    | summarize Listeners = dcount(tostring(l.name)),
        HttpListeners = dcountif(tostring(l.name), tostring(l.properties.protocol) =~ 'Http'),
        HostNames = strcat_array(make_set_if(h, isnotempty(h), 50), ', '),
        Backends = strcat_array(make_set_if(be, isnotempty(be), 50), ', ')
        by lid = tolower(id)
  ) on lid
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.network/applicationgatewaywebapplicationfirewallpolicies'
    | project PolicyId = tolower(id), PolicyName = name, PolicyMode = tostring(properties.policySettings.mode),
        PolicyState = tostring(properties.policySettings.state),
        PolicyRules = strcat(tostring(properties.managedRules.managedRuleSets[0].ruleSetType), ' ',
            tostring(properties.managedRules.managedRuleSets[0].ruleSetVersion)),
        HasRule = tostring(properties.customRules) contains '""" + CVE_RULE + r"""'
  ) on PolicyId
| extend Legacy = properties.webApplicationFirewallConfiguration
| extend Waf = case(isnotempty(PolicyName), iff(PolicyState =~ 'Enabled', PolicyMode, 'Disabled'),
        tobool(Legacy.enabled), tostring(Legacy.firewallMode),
        'None'),
    RuleSet = case(isnotempty(PolicyName), PolicyRules,
        tobool(Legacy.enabled), strcat(tostring(Legacy.ruleSetType), ' ', tostring(Legacy.ruleSetVersion)), ''),
    WafPolicy = coalesce(PolicyName, iff(tobool(Legacy.enabled), '(gateway WAF configuration)', '')),
    Exposure = iff(isnotempty(PublicIps), 'Internet', 'Private only'),
    Sku = tostring(properties.sku.tier)
| extend CveRule = case(Waf == 'None', 'No WAF', isempty(PolicyName), 'Needs a WAF policy',
        HasRule != true, 'Missing', Waf != 'Prevention', 'Present, not blocking', 'Present'),
    RuleVariant = case(Waf == 'None', '',
        RuleSet matches regex @'(?i)^(OWASP 3\.2|Microsoft_DefaultRuleSet 2\.)', 'CRS 3.2 / DRS 2.x (priority 9)',
        'CRS 3.1 or older (priority 6)')
| project id, Exposure, CveRule, RuleVariant, PublicIps, Waf, WafPolicy, RuleSet, Sku, HostNames, Listeners, HttpListeners, Backends,
    State = tostring(properties.operationalState), Location = location, Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by case(Exposure == 'Internet', 0, 1) asc, case(CveRule == 'Present', 1, 0) asc, id asc
"""

# ---------------------------------------------------------------------------
# Front Door
# ---------------------------------------------------------------------------

# Endpoints, custom domains and origins are child resources of the profile; the WAF is attached through a security
# policy, which names the WAF policy and the domains it covers.
AFD_Q = r"""
resources
| where type =~ 'microsoft.cdn/profiles' and tostring(sku.name) has 'AzureFrontDoor'
| extend lid = tolower(id)
| join kind=leftouter (
    resources
    | where type in~ ('microsoft.cdn/profiles/afdendpoints', 'microsoft.cdn/profiles/customdomains',
        'microsoft.cdn/profiles/origingroups/origins')
    | extend lid = tolower(extract(""" + CDN_PROFILE + r""", 1, id)), h = tostring(properties.hostName)
    | summarize Endpoints = strcat_array(make_set_if(h, type =~ 'microsoft.cdn/profiles/afdendpoints', 50), ', '),
        CustomDomains = strcat_array(make_set_if(h, type =~ 'microsoft.cdn/profiles/customdomains', 50), ', '),
        Origins = strcat_array(make_set_if(h, type =~ 'microsoft.cdn/profiles/origingroups/origins', 50), ', ')
        by lid
  ) on lid
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.cdn/profiles/securitypolicies'
    | extend lid = tolower(extract(""" + CDN_PROFILE + r""", 1, id)),
        WafId = tolower(tostring(properties.parameters.wafPolicy.id))
    | join kind=leftouter (
        resources
        | where type =~ 'microsoft.network/frontdoorwebapplicationfirewallpolicies'
        | project WafId = tolower(id), WafName = name, WafMode = tostring(properties.policySettings.mode),
            WafState = tostring(properties.policySettings.enabledState),
            HasRule = tostring(properties.customRules) contains '""" + CVE_RULE + r"""'
      ) on WafId
    | extend m = iff(WafState =~ 'Disabled', 'Disabled', WafMode)
    | summarize WafPolicy = strcat_array(make_set(coalesce(WafName, tostring(split(WafId, '/')[-1]))), ', '),
        Modes = make_set(m), Rules = make_set(tostring(HasRule)) by lid
  ) on lid
| extend Modes = tostring(Modes), Rules = tostring(Rules)
| extend Waf = case(isempty(WafPolicy), 'None', Modes has 'Disabled', 'Disabled', Modes has 'Detection', 'Detection',
    'Prevention')
| extend CveRule = case(Waf == 'None', 'No WAF', Rules !has 'true', 'Missing', Rules has 'false', 'Missing on some',
    Waf != 'Prevention', 'Present, not blocking', 'Present')
| project id, CveRule, Waf, WafPolicy, Tier = tostring(sku.name), Endpoints, CustomDomains, Origins,
    Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by case(CveRule == 'Present', 1, 0) asc, id asc
"""

AFD_CLASSIC_Q = r"""
resources
| where type =~ 'microsoft.network/frontdoors'
| mv-expand fe = properties.frontendEndpoints
| extend WafId = tolower(tostring(fe.properties.webApplicationFirewallPolicyLink.id)), h = tostring(fe.properties.hostName)
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.network/frontdoorwebapplicationfirewallpolicies'
    | project WafId = tolower(id), WafName = name,
        m = iff(tostring(properties.policySettings.enabledState) =~ 'Disabled', 'Disabled', tostring(properties.policySettings.mode)),
        HasRule = tostring(properties.customRules) contains '""" + CVE_RULE + r"""'
  ) on WafId
| extend m = iff(isempty(WafId), 'None', coalesce(m, 'Unknown')), HasRule = iff(isempty(WafId), false, HasRule)
| summarize Endpoints = strcat_array(make_set(h, 50), ', '), WafPolicy = strcat_array(make_set_if(WafName, isnotempty(WafName)), ', '),
    Modes = tostring(make_set(m)), Rules = tostring(make_set(tostring(HasRule))) by id, subscriptionId, resourceGroup
| extend Waf = case(Modes == '["None"]', 'None', Modes has 'None', 'None on some', Modes has 'Disabled', 'Disabled',
    Modes has 'Detection', 'Detection', 'Prevention')
| extend CveRule = case(Waf == 'None', 'No WAF', Rules !has 'true', 'Missing', Rules has 'false', 'Missing on some',
    Waf != 'Prevention', 'Present, not blocking', 'Present')
| project id, CveRule, Waf, WafPolicy, Endpoints, Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by case(CveRule == 'Present', 1, 0) asc, id asc
"""

# ---------------------------------------------------------------------------
# API Management
# ---------------------------------------------------------------------------

APIM_Q = r"""
resources
| where type =~ 'microsoft.apimanagement/service'
| extend lid = tolower(id)
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.apimanagement/service'
    | mv-expand hc = properties.hostnameConfigurations
    | summarize CustomHosts = strcat_array(make_set_if(strcat(tostring(hc.hostName), ' (', tostring(hc.type), ')'),
        isnotempty(tostring(hc.hostName)), 50), ', ') by lid = tolower(id)
  ) on lid
| extend VNet = tostring(properties.virtualNetworkType), PublicAccess = tostring(properties.publicNetworkAccess)
| extend Exposure = case(VNet =~ 'Internal', 'Internal (VNet)', PublicAccess =~ 'Disabled', 'Public access disabled',
    'Internet')
| project id, Exposure, VNetMode = VNet, PublicIps = strcat_array(properties.publicIPAddresses, ', '),
    PrivateIps = strcat_array(properties.privateIPAddresses, ', '), Gateway = tostring(properties.gatewayUrl),
    DeveloperPortal = tostring(properties.developerPortalUrl), CustomHosts,
    Sku = strcat(tostring(sku.name), ' × ', tostring(sku.capacity)), Platform = tostring(properties.platformVersion),
    Location = location, Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by case(Exposure == 'Internet', 0, 1) asc, id asc
"""

# ---------------------------------------------------------------------------
# Public IP addresses
# ---------------------------------------------------------------------------

# A Public IP resource names the configuration it is attached to: an ip configuration on a NIC, gateway, firewall,
# load balancer or Bastion, or a NAT gateway. A NIC is followed to its virtual machine.
PIPS = r"""
resources
| where type =~ 'microsoft.network/publicipaddresses'
| extend Config = tostring(properties.ipConfiguration.id), Nat = tostring(properties.natGateway.id)
| extend Owner = tolower(coalesce(extract(""" + OWNER + r""", 1, Config), Nat))
| join kind=leftouter (
    resources
    | where type =~ 'microsoft.network/networkinterfaces'
    | project Owner = tolower(id), Vm = tolower(tostring(properties.virtualMachine.id))
  ) on Owner
| extend AttachedTo = iff(isnotempty(Vm), Vm, Owner)
| extend OwnerType = tolower(extract(@'(?i)/providers/([^/]+/[^/]+)/[^/]+$', 1, AttachedTo))
| extend Kind = case(isempty(AttachedTo), 'Not attached',
        OwnerType == 'microsoft.compute/virtualmachines', 'Virtual machine',
        OwnerType == 'microsoft.network/networkinterfaces', 'Network interface (no VM)',
        OwnerType == 'microsoft.network/applicationgateways', 'Application gateway',
        OwnerType == 'microsoft.network/azurefirewalls', 'Azure Firewall',
        OwnerType == 'microsoft.network/loadbalancers', 'Load balancer',
        OwnerType == 'microsoft.network/virtualnetworkgateways', 'VPN / ExpressRoute gateway',
        OwnerType == 'microsoft.network/bastionhosts', 'Bastion',
        OwnerType == 'microsoft.network/natgateways', 'NAT gateway (outbound)',
        OwnerType == 'microsoft.apimanagement/service', 'API Management',
        OwnerType == 'microsoft.compute/virtualmachinescalesets', 'VM scale set',
        OwnerType)
"""

PIP_TILES_Q = PIPS + """| where Kind != 'Not attached'
| summarize Value = count(), Resources = dcount(AttachedTo) by Signal = Kind
| project Signal, Value, Detail = strcat(Resources, ' resources'), State = 'Unknown'
| order by Value desc
"""

PIP_Q = PIPS + """| where Kind != 'Not attached'
| project PublicIp = tostring(properties.ipAddress), AttachedTo, Kind, PublicIpResource = id,
    DnsName = tostring(properties.dnsSettings.fqdn), Sku = tostring(sku.name), Allocation = tostring(properties.publicIPAllocationMethod),
    Ddos = tostring(properties.ddosSettings.protectionMode), Location = location, Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by Kind asc, AttachedTo asc
"""

UNATTACHED_Q = PIPS + """| where Kind == 'Not attached'
| project PublicIpResource = id, PublicIp = tostring(properties.ipAddress), Sku = tostring(sku.name),
    Allocation = tostring(properties.publicIPAllocationMethod), Location = location, Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by PublicIpResource asc
"""

# Services that hold public addresses without a Public IP resource of their own.
OTHER_PUBLIC_Q = r"""
resources
| where type =~ 'microsoft.apimanagement/service'
| mv-expand ip = properties.publicIPAddresses
| project PublicIp = tostring(ip), id, Kind = 'API Management', Detail = strcat('VNet mode: ', tostring(properties.virtualNetworkType)),
    subscriptionId, resourceGroup
| union (
    resources
    | where type =~ 'microsoft.network/azurefirewalls' and isnotempty(tostring(properties.virtualHub.id))
    | mv-expand ip = properties.hubIPAddresses.publicIPs.addresses
    | project PublicIp = tostring(ip.address), id, Kind = 'Azure Firewall (secured hub)',
        Detail = strcat('Hub: ', tostring(split(tostring(properties.virtualHub.id), '/')[-1])), subscriptionId, resourceGroup
  )
| union (
    resources
    | where type =~ 'microsoft.network/vpngateways'
    | mv-expand c = properties.ipConfigurations
    | project PublicIp = tostring(c.publicIpAddress), id, Kind = 'VPN gateway (Virtual WAN)',
        Detail = strcat('Hub: ', tostring(split(tostring(properties.virtualHub.id), '/')[-1])), subscriptionId, resourceGroup
  )
| where isnotempty(PublicIp)
| project PublicIp, id, Kind, Detail, Subscription = strcat('/subscriptions/', subscriptionId), ResourceGroup = resourceGroup
| order by Kind asc, id asc
"""

# ---------------------------------------------------------------------------
# Attack traffic in the firewall and WAF logs
# ---------------------------------------------------------------------------

# One row per log record that looks like the attack, from every firewall the troubleshooting workbook reads (Azure
# Firewall, Palo Alto, Check Point) and from the Application Gateway and Front Door WAF and access logs, in both the
# resource-specific and the AzureDiagnostics formats. A record counts when:
#   - a WAF reports the advisory's custom rule (by its name) matching, or
#   - its URL matches one of the patterns pasted into {Patterns}, after URL-decoding twice as the rule does, or
#   - an IDPS or threat signature names the CVE.
# {Patterns} is substituted into a multi-line string literal (```), so the regexes need no escaping; one per line,
# joined into one case-insensitive alternation.
HITS = r"""
let Pat = trim(@'\s+', ```{Patterns}```);
let UsePatterns = strlen(Pat) > 0;
let Rx = strcat('(?i)(', replace_regex(Pat, @'\s*[\r\n]+\s*', ')|('), ')');
let RuleName = '""" + CVE_RULE + r"""';
let CveId = '""" + CVE[4:] + r"""';
let Hit = (Url: string) { UsePatterns and (Url matches regex Rx or url_decode(url_decode(Url)) matches regex Rx) };
let Diag = AzureDiagnostics
    | where TimeGenerated {TimeRange}
    | where Category in~ ('ApplicationGatewayFirewallLog', 'ApplicationGatewayAccessLog',
        'FrontDoorWebApplicationFirewallLog', 'FrontDoorAccessLog');
union isfuzzy=true
    (datatable(TimeGenerated: datetime, Platform: string, Device: string, Signal: string, Action: string,
        ClientIp: string, Host: string, Url: string, Detail: string)[]),
    (AGWFirewallLogs | where TimeGenerated {TimeRange}
        | extend Url = tostring(column_ifexists('RequestUri', '')), RuleId = tostring(column_ifexists('RuleId', ''))
        | where RuleId has RuleName or Hit(Url)
        | project TimeGenerated, Platform = 'Application Gateway WAF', Device = tostring(split(_ResourceId, '/')[-1]),
            Signal = iff(RuleId has RuleName, 'WAF custom rule', 'URL pattern'),
            Action = tostring(column_ifexists('Action', '')), ClientIp = tostring(column_ifexists('ClientIp', '')),
            Host = tostring(column_ifexists('Hostname', '')), Url,
            Detail = strcat(RuleId, ': ', tostring(column_ifexists('Message', '')))),
    (AGWAccessLogs | where TimeGenerated {TimeRange}
        | extend Url = coalesce(tostring(column_ifexists('OriginalRequestUriWithArgs', '')), tostring(column_ifexists('RequestUri', '')))
        | where Hit(Url)
        | project TimeGenerated, Platform = 'Application Gateway access log', Device = tostring(split(_ResourceId, '/')[-1]),
            Signal = 'URL pattern', Action = strcat('HTTP ', tostring(column_ifexists('HttpStatus', ''))),
            ClientIp = tostring(column_ifexists('ClientIp', '')), Host = tostring(column_ifexists('Host', '')), Url,
            Detail = strcat('Backend: ', tostring(column_ifexists('ServerRouted', '')))),
    (Diag | where Category =~ 'ApplicationGatewayFirewallLog'
        | extend Url = tostring(column_ifexists('requestUri_s', '')), RuleId = tostring(column_ifexists('ruleId_s', ''))
        | where RuleId has RuleName or Hit(Url)
        | project TimeGenerated, Platform = 'Application Gateway WAF', Device = Resource,
            Signal = iff(RuleId has RuleName, 'WAF custom rule', 'URL pattern'),
            Action = tostring(column_ifexists('action_s', '')), ClientIp = tostring(column_ifexists('clientIp_s', '')),
            Host = tostring(column_ifexists('hostname_s', '')), Url,
            Detail = strcat(RuleId, ': ', tostring(column_ifexists('Message', '')))),
    (Diag | where Category =~ 'ApplicationGatewayAccessLog'
        | extend Url = coalesce(tostring(column_ifexists('originalRequestUriWithArgs_s', '')), tostring(column_ifexists('requestUri_s', '')))
        | where Hit(Url)
        | project TimeGenerated, Platform = 'Application Gateway access log', Device = Resource, Signal = 'URL pattern',
            Action = strcat('HTTP ', tostring(column_ifexists('httpStatus_d', real(null)))),
            ClientIp = tostring(column_ifexists('clientIP_s', '')), Host = tostring(column_ifexists('host_s', '')), Url,
            Detail = strcat('Backend: ', tostring(column_ifexists('serverRouted_s', '')))),
    (Diag | where Category =~ 'FrontDoorWebApplicationFirewallLog'
        | extend Url = tostring(column_ifexists('requestUri_s', '')), RuleId = tostring(column_ifexists('ruleName_s', ''))
        | where RuleId has RuleName or Hit(Url)
        | project TimeGenerated, Platform = 'Front Door WAF', Device = Resource,
            Signal = iff(RuleId has RuleName, 'WAF custom rule', 'URL pattern'),
            Action = tostring(column_ifexists('action_s', '')), ClientIp = tostring(column_ifexists('clientIP_s', '')),
            Host = tostring(column_ifexists('host_s', '')), Url,
            Detail = strcat(RuleId, ' (policy ', tostring(column_ifexists('policy_s', '')), ')')),
    (Diag | where Category =~ 'FrontDoorAccessLog'
        | extend Url = tostring(column_ifexists('requestUri_s', ''))
        | where Hit(Url)
        | project TimeGenerated, Platform = 'Front Door access log', Device = Resource, Signal = 'URL pattern',
            Action = strcat('HTTP ', coalesce(tostring(column_ifexists('httpStatusCode_s', '')), tostring(column_ifexists('httpStatusCode_d', real(null))))),
            ClientIp = coalesce(tostring(column_ifexists('clientIp_s', '')), tostring(column_ifexists('clientIP_s', ''))),
            Host = tostring(column_ifexists('hostName_s', '')), Url,
            Detail = strcat('Origin: ', tostring(column_ifexists('originName_s', '')))),
    (AZFWApplicationRule | where TimeGenerated {TimeRange}
        | extend Url = tostring(column_ifexists('TargetUrl', ''))
        | where Hit(Url)
        | project TimeGenerated, Platform = 'Azure Firewall', Device = tostring(split(_ResourceId, '/')[-1]), Signal = 'URL pattern',
            Action, ClientIp = SourceIp, Host = Fqdn, Url, Detail = strcat('Rule: ', column_ifexists('Policy', ''), ' / ', column_ifexists('Rule', ''))),
    (AZFWIdpsSignature | where TimeGenerated {TimeRange}
        | where Description contains CveId
        | project TimeGenerated, Platform = 'Azure Firewall', Device = tostring(split(_ResourceId, '/')[-1]), Signal = 'IDPS signature',
            Action, ClientIp = SourceIp, Host = strcat(DestinationIp, ':', DestinationPort), Url = '',
            Detail = strcat('Signature ', SignatureId, ' (severity ', Severity, '): ', Description)),
    (CommonSecurityLog | where TimeGenerated {TimeRange}
        | where """ + NVA_VENDORS + r"""
        | extend Url = tostring(column_ifexists('RequestURL', '')),
            Named = strcat_delim(' ', column_ifexists('Activity', ''), column_ifexists('Message', ''),
                column_ifexists('DeviceEventClassID', ''), column_ifexists('DeviceEventCategory', ''),
                column_ifexists('AdditionalExtensions', '')) contains CveId
        | where Named or Hit(Url)
        | project TimeGenerated, Platform = """ + NVA_PLATFORM + r""", Device = DeviceName,
            Signal = iff(Named, 'Threat signature', 'URL pattern'), Action = DeviceAction, ClientIp = SourceIP,
            Host = DestinationIP, Url, Detail = strcat_delim(' · ', Activity, DeviceEventClassID, Message))
"""

PLATFORMS = ["Application Gateway WAF", "Front Door WAF", "Application Gateway access log", "Front Door access log",
             "Azure Firewall", "Palo Alto", "Check Point"]

TRAFFIC_TILES_Q = HITS + """| summarize Value = count(), Clients = dcount(ClientIp), Devices = dcount(Device) by Platform
| join kind=rightouter (datatable(Platform: string) [""" + ", ".join(f"'{x}'" for x in PLATFORMS) + """]) on Platform
| project Signal = Platform1, Value = coalesce(Value, 0),
    Detail = strcat(coalesce(Clients, 0), ' client IPs · ', coalesce(Devices, 0), ' devices'),
    State = iff(coalesce(Value, 0) > 0, 'Unavailable', 'Available')
"""

TRAFFIC_CHART_Q = HITS + """| summarize Hits = count() by bin(TimeGenerated, {TimeRange:grain}), Platform
"""

TRAFFIC_CLIENTS_Q = HITS + """| summarize Hits = count(), Platforms = strcat_array(make_set(Platform), ', '), Signals = strcat_array(make_set(Signal), ', '),
    Actions = strcat_array(make_set(Action, 10), ', '), Hosts = strcat_array(make_set(Host, 10), ', '),
    First = min(TimeGenerated), Last = max(TimeGenerated), Example = take_any(Url)
    by ClientIp
| order by Hits desc
"""

TRAFFIC_EVENTS_Q = HITS + """| order by TimeGenerated desc
| take 1000
"""

PATTERNS_NOTE = f"""\
Paste the regular expressions from the WAF custom rules in the [advisory]({ADVISORY}) into **URL patterns** at the
top, one per line, as you would enter them in the portal (JSON-decoded). Paste both the Front Door and the
Application Gateway values to catch every variant. Without patterns, the tab still finds the `{CVE_RULE}` WAF rule
matching and IDPS or threat signatures that name the CVE."""

TRAFFIC_NOTE = """\
**Where each source can see the attack:**

- **WAF logs** (Application Gateway and Front Door) see every request. A *WAF custom rule* row means the rule fired;
  its **Action** shows whether it blocked (*Blocked*, *Block*) or only logged (*Detected*, *Log*, in Detection mode).
- **Access logs** show requests that reached the gateway. A *URL pattern* match with an HTTP status other than 403
  most likely got through to the backend.
- **Azure Firewall** sees URLs only for plain HTTP, or for HTTPS with TLS inspection (Premium), through application
  rules. IDPS (Premium) rows appear only once Microsoft publishes a signature that names the CVE.
- **Palo Alto and Check Point** report URLs and threat names through their CEF logs, if URL filtering and threat
  prevention logging are on and TLS is decrypted.

The match runs on the URL as logged, and again after decoding it twice (as the WAF rule does). Logs must be sent to
the selected workspaces: Application Gateway and Front Door diagnostic settings with the access and WAF logs, and
Azure Firewall with the resource-specific `AZFW*` tables."""

# ---------------------------------------------------------------------------
# Parameters and tabs
# ---------------------------------------------------------------------------


def global_params():
    return params(f"{P}-params", [
        subscription_param(P),
        workspace_param(P, "For the Attack traffic tab: the workspaces that receive the firewall, Application Gateway "
                           "and Front Door logs."),
        time_param(P, 7 * DAY_MS, [d * DAY_MS for d in (1, 3, 7, 14, 30)], "How far back the Attack traffic tab looks."),
        dict(free_text_param(P, "Patterns", "URL patterns",
                             "For the Attack traffic tab: the advisory's WAF rule regular expressions, one per line."),
             typeSettings={"multiLineText": True, "editorLanguage": "text", "multiLineHeight": 4}),
        {"id": gid(f"{P}-param-selectedTab"), "version": "KqlParameterItem/1.0", "name": "selectedTab", "type": 1,
         "value": "edge", "isHiddenWhenLocked": True},
    ])


def tabs():
    return {"type": 11, "content": {"version": "LinkItem/1.0", "style": "tabs", "links": [
        {"id": gid(f"{P}-tab-" + key), "cellValue": "selectedTab", "linkTarget": "parameter",
         "linkLabel": label, "subTarget": key, "style": "link"} for key, label in TABS
    ]}, "name": f"{P}-tabs"}


TILES = big_number_tiles("Signal", "State", "Value", "Detail")
WAF = status_fmt("Waf", good=["Prevention"], warn=["Detection", "None on some"], bad=["None", "Disabled"])
CVE_RULE_FMT = status_fmt("CveRule", good=["Present"], warn=["Present, not blocking", "Missing on some"],
                          bad=["Missing", "No WAF", "Needs a WAF policy"])
EXPOSURE = status_fmt("Exposure", good=["Private only", "Internal (VNet)", "Public access disabled"], warn=["Internet"])
SUB = resource_link("Subscription")
COMMON_LABELS = {"ResourceGroup": "Resource group", "Waf": "WAF", "Sku": "SKU", "WafPolicy": "WAF policy", "PublicIps": "Public IPs",
                 "PrivateIps": "Private IPs", "HostNames": "Host names", "CustomDomains": "Custom domains",
                 "CustomHosts": "Custom host names", "RuleSet": "Rule set", "HttpListeners": "HTTP (not HTTPS) listeners",
                 "VNetMode": "VNet mode", "DeveloperPortal": "Developer portal",
                 "CveRule": f"{CVE_RULE} rule", "RuleVariant": "Rule variant to use"}


def edge_tab():
    return group(f"{P}-tab-edge", [
        text(f"{P}-edge-intro", "Every service that takes requests from the internet and passes them on to something "
             "else: the way in for an attack on an ASP.NET application behind it. "
             f"**{CVE_RULE} rule** shows whether the WAF policy has the custom rule the [advisory]({ADVISORY}) gives "
             "(matched by its name, `" + CVE_RULE + "`). It blocks only when the WAF is in *Prevention* mode; in "
             "*Detection* mode it only logs. Check the rule is enabled on the policy. **Rule variant to use** is the "
             "advisory's Application Gateway rule for the gateway's managed rule set.", "info"),
        arg(f"{P}-edge-tiles", "", EDGE_TILES_Q, vis="tiles", tiles=TILES, fixed_px=FOUR_TILES),
        text(f"{P}-appgw-h", "### Application gateways"),
        arg(f"{P}-appgw", "Application gateways: exposure, WAF, host names and backends", APPGW_Q,
            formatters=[SUB, resource_link(), EXPOSURE, CVE_RULE_FMT, WAF, status_fmt("Sku", good=["WAF_v2", "Standard_v2"],
                                                                    warn=["WAF", "Standard"]),
                        status_fmt("State", good=["Running"], warn=["Stopped", "Starting", "Stopping"])],
            labels={**COMMON_LABELS, "id": "Application gateway"},
            no_data="No application gateways in the selected subscriptions."),
        text(f"{P}-appgw-note", "*Internet* means the gateway has a public frontend IP. **Backends** lists the pool "
             "addresses it forwards to, which are what the rule protects. *Needs a WAF policy* is a gateway whose WAF "
             "is set on the gateway itself (a v1 SKU, *Standard* or *WAF*, or a v2 gateway never moved to a policy), "
             "which cannot hold custom rules. Only the policy attached to the whole gateway is read: a policy "
             "attached to a single listener is not, so check those gateways by hand.", "info"),
        text(f"{P}-afd-h", "### Front Door"),
        arg(f"{P}-afd", "Front Door Standard and Premium profiles", AFD_Q,
            formatters=[SUB, resource_link(), CVE_RULE_FMT, WAF, status_fmt("Tier", good=["Premium_AzureFrontDoor"],
                                                         neutral=["Standard_AzureFrontDoor"])],
            labels={**COMMON_LABELS, "id": "Front Door profile"},
            no_data="No Front Door Standard or Premium profiles in the selected subscriptions."),
        arg(f"{P}-afd-classic", "Front Door (classic)", AFD_CLASSIC_Q,
            formatters=[SUB, resource_link(), CVE_RULE_FMT, WAF], labels={**COMMON_LABELS, "id": "Front Door (classic)"},
            no_data="No Front Door (classic) instances in the selected subscriptions."),
        text(f"{P}-afd-note", "Every Front Door endpoint is on the internet. A profile's WAF is attached through "
             "security policies, which can cover only some of its domains: open the profile's *Security policies* "
             "blade to see which. *Missing on some* means one of its WAF policies lacks the rule. **Origins** are "
             "what Front Door forwards to, and what the rule protects.", "info"),
        text(f"{P}-apim-h", "### API Management"),
        arg(f"{P}-apim", "API Management instances", APIM_Q,
            formatters=[SUB, resource_link(), EXPOSURE, status_fmt("Platform", good=["stv2", "stv2.1"], warn=["stv1"])],
            labels={**COMMON_LABELS, "id": "API Management"},
            no_data="No API Management instances in the selected subscriptions."),
        text(f"{P}-apim-note", "*Internet* covers both no virtual network and **External** VNet mode: the gateway "
             "answers on a public address. **Internal** mode is reachable only from the network, usually through an "
             "Application Gateway (see its *Backends* above). API Management has no WAF of its own: put an "
             "Application Gateway or Front Door with the rule in front of an instance exposed to the internet if its "
             "backends run ASP.NET. The advisory gives no guidance for API Management.", "info"),
    ], tab="edge")


def publicips_tab():
    return group(f"{P}-tab-publicips", [
        text(f"{P}-pip-intro", "Everything with a public IP address attached. A NIC's address is shown against its "
             "virtual machine. NAT gateway addresses carry outbound traffic only and cannot be connected to.", "info"),
        arg(f"{P}-pip-tiles", "", PIP_TILES_Q, vis="tiles", tiles=TILES),
        arg(f"{P}-pips", "Public IP addresses and what they are attached to", PIP_Q,
            formatters=[SUB, resource_link("AttachedTo"), resource_link("PublicIpResource"),
                        status_fmt("Ddos", good=["Enabled", "VirtualNetworkInherited"], warn=["Disabled"])],
            labels={**COMMON_LABELS, "PublicIp": "Public IP", "AttachedTo": "Attached to",
                    "PublicIpResource": "Public IP resource", "DnsName": "DNS name", "Ddos": "DDoS protection"},
            group_by="Kind", no_data="No public IP addresses are attached in the selected subscriptions."),
        text(f"{P}-pip-ddos-note", "*VirtualNetworkInherited* means the address is protected only if its virtual "
             "network is linked to a DDoS protection plan.", "info"),
        arg(f"{P}-other-public", "Public addresses held without a Public IP resource", OTHER_PUBLIC_Q,
            formatters=[SUB, resource_link()], labels={**COMMON_LABELS, "PublicIp": "Public IP", "id": "Resource"},
            no_data="No API Management instances, secured-hub firewalls or Virtual WAN VPN gateways with public "
                    "addresses."),
        text(f"{P}-other-note", "API Management, Azure Firewall in a Virtual WAN hub and Virtual WAN VPN gateways "
             "hold their public addresses themselves, so they do not appear in the list above. An API Management "
             "instance that uses a Public IP resource of its own appears in both. Front Door answers on shared "
             "anycast addresses and has no address of its own.", "info"),
        arg(f"{P}-unattached", "Public IP addresses not attached to anything", UNATTACHED_Q,
            formatters=[SUB, resource_link("PublicIpResource")],
            labels={**COMMON_LABELS, "PublicIp": "Public IP", "PublicIpResource": "Public IP resource"},
            no_data="Every public IP address is attached."),
        text(f"{P}-paas-note", "**Not covered:** PaaS services (storage, SQL, Key Vault, App Service and others) "
             "reachable on a public endpoint without a public IP resource. The *Public exposure* tab of the Azure "
             "Policy compliance workbook lists those.", "warning"),
    ], tab="publicips")


def traffic_tab():
    return group(f"{P}-tab-traffic", [
        text(f"{P}-traffic-ws", "Select one or more **Log Analytics workspaces** at the top: the ones that receive the "
             "firewall, Application Gateway and Front Door logs.", "warning", visible_when=WORKSPACE_UNSET),
        text(f"{P}-traffic-patterns", PATTERNS_NOTE, "info"),
        la(f"{P}-traffic-tiles", "", TRAFFIC_TILES_Q, vis="tiles", tiles=TILES),
        la(f"{P}-traffic-chart", "Matching requests over time", TRAFFIC_CHART_Q, vis="timechart",
           no_data="Nothing matched in the time range."),
        la(f"{P}-traffic-clients", "By client IP", TRAFFIC_CLIENTS_Q,
           labels={"ClientIp": "Client IP"}, no_data="Nothing matched in the time range."),
        la(f"{P}-traffic-events", "Matching requests (latest 1,000)", TRAFFIC_EVENTS_Q,
           formatters=[status_fmt("Signal", warn=["URL pattern"], bad=["WAF custom rule", "IDPS signature",
                                                                         "Threat signature"])],
           labels={"TimeGenerated": "Time", "ClientIp": "Client IP"}, no_data="Nothing matched in the time range."),
        text(f"{P}-traffic-note", TRAFFIC_NOTE, "info"),
    ], tab="traffic")


def workbook():
    return notebook([
        text(f"{P}-header", f"# Internet exposure: {CVE}\n"
             "The services that take requests from the internet (Application Gateway, Front Door, API Management) "
             "and everything else with a public IP address, to work out what a vulnerability could reach.\n\n"
             f"{CVE} is a remote code execution flaw in ASP.NET on .NET Framework, triggered by crafted characters "
             "in the URL path. The fix is the .NET Framework security update on every server that runs an ASP.NET "
             "application; a WAF custom rule on Front Door or Application Gateway blocks the attack in the meantime. "
             f"See [Microsoft's guidance]({ADVISORY})."),
        global_params(),
        tabs(),
        edge_tab(),
        publicips_tab(),
        traffic_tab(),
    ])


def main():
    write_workbook(OUT, workbook())


if __name__ == "__main__":
    main()
