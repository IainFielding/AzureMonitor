<#
.SYNOPSIS
    Microsoft 365 user licence position for a renegotiation: the 12-month high-water mark for every user licence,
    the suites (E3, E5, E7) with Copilot and Power Platform, and how each user's licences combine.

.DESCRIPTION
    Reads today's position from Microsoft Graph: the licences bought and assigned for every SKU, the subscriptions
    behind them, and the licences each user holds. Graph keeps no history of these counts, so the script reads 12
    months of licence changes from the Entra ID audit log in Log Analytics (AuditLogs) and replays them backwards
    from today's counts. That gives the number assigned on every day of the year, and so each SKU's high-water mark.

    Writes, to the output folder:
      Summary.csv            The tenant, the history window and how complete it is.
      Skus.csv               One row per user SKU: bought now, assigned now, assigned at the start of the window,
                             the high-water mark and its date, the lowest point, and the peak for each month.
      Families.csv           The same for each product family and suite (all E3 variants together, and so on),
                             counted day by day, so a user moved from one variant to another counts once.
      Monthly.csv            Long format: one row per SKU per month, for a pivot table.
      Subscriptions.csv      Each subscription: quantity, status, start, next renewal or expiry, trial.
      Bundles.csv            Users grouped by their combination of suite and add-ons (E5 + Copilot, and so on).
      Consolidation.csv      For each combination of licences: the options that replace licences bought separately
                             (keep the suite and drop what it includes, or move up: F1 to F3, Business Basic to
                             Standard or Premium, any suite to E3, E5 or E7), what each
                             replaces, what is still needed, what it adds, how many users, and
                             the cost per year before and after, at list prices (RRP) or your own.
      PriceList.csv          Every product priced: list price (RRP) and its source, and a column for your price.
      Findings.csv           Users who could move to a bundle (E5 + Copilot to E7, E3 + E5 Security + E5 Compliance
                             to E5, separate F5 Security and F5 Compliance add-ons to the combined add-on), pay
                             twice for what their suite includes, hold two suites, are disabled or
                             have not signed in.
      TenantSkus.csv         SKUs bought for the tenant rather than assigned to users (capacity), for completeness.
      Users.csv              Only with -IncludeUserDetail: one row per licensed user.
      M365LicensePosition.xlsx  All of the above as worksheets, when the ImportExcel module is installed.

    Purchased quantities are today's. Graph keeps no history of them either; for purchased seats over the year use
    the invoices or the Microsoft 365 admin center (Billing > Your products), or the EA / MCA billing data.

.PARAMETER WorkspaceId
    The workspace id (a GUID, on the workspace's Overview page) of the Log Analytics workspace that receives the
    Entra ID audit log. The script signs in to Azure with Az.Accounts to query it.

.PARAMETER HistoryCsv
    Instead of -WorkspaceId: the result of the history query, run in the portal and exported to CSV. Use
    -ExportQuery to get the query. Optionally pass -HistoryMetaCsv with the result of the second query.

.PARAMETER HistoryMetaCsv
    With -HistoryCsv: the exported result of the history-meta query (how far back the audit log goes).

.PARAMETER ExportQuery
    Write the two queries to the output folder, to run in the portal (Log Analytics > Logs), and stop.

.PARAMETER SkipHistory
    Today's position only: no high-water marks.

.PARAMETER Months
    How many months of history to replay. Default 12. Keep it within the workspace's AuditLogs retention.

.PARAMETER InactiveDays
    A licensed user with no sign-in for this many days is reported as inactive. Default 90.

.PARAMETER IncludeUserDetail
    Also write Users.csv: one row per licensed user, with name, department and licences. Off by default: it is
    personal data and the aggregate files are enough for a negotiation.

.PARAMETER IncludeCopilotUsage
    Also read the Microsoft 365 Copilot usage report (needs Reports.Read.All) and report Copilot licences that
    have not been used in -InactiveDays. If the tenant conceals user names in reports, the users cannot be matched
    and the script says so.

.PARAMETER ProductNamesCsv
    Microsoft's "Product names and service plan identifiers for licensing" CSV, as a path or URL. By default the
    script downloads it; offline, it falls back to the built-in names for the common SKUs.

.PARAMETER PriceListCsv
    Your own prices: the PriceList.csv an earlier run wrote, with YourPricePerUserMonth filled in for the products
    you have a price for. Without it, and for any product left blank, the built-in list price (RRP: US dollars per
    user per month on an annual commitment, with its source) is used.

.PARAMETER TenantId
    The tenant to sign in to. Default: the one your account signs in to.

.PARAMETER OutputFolder
    Where to write the files. Default: .\m365-licence-position-<date>.

.EXAMPLE
    .\Get-M365LicensePosition.ps1 -WorkspaceId 00000000-0000-0000-0000-000000000000

.EXAMPLE
    .\Get-M365LicensePosition.ps1 -ExportQuery
    # run history.kql and history-meta.kql in the portal, export each as CSV, then:
    .\Get-M365LicensePosition.ps1 -HistoryCsv .\history.csv -HistoryMetaCsv .\history-meta.csv

.NOTES
    Needs the Microsoft.Graph.Authentication module, and Az.Accounts for -WorkspaceId. Graph permissions (delegated):
    Directory.Read.All, AuditLog.Read.All (last sign-in; optional), Reports.Read.All (-IncludeCopilotUsage only).
    The account needs Log Analytics Reader (or Reader) on the workspace. Runs in Windows PowerShell 5.1 and
    PowerShell 7. It only reads: nothing in the tenant is changed.

    The SKU names, the classification rules and the history query are generated from src/build_licensing.py in
    the AzureMonitor repository, which builds the Microsoft 365 licensing workbook from the same definitions.
#>
[CmdletBinding(DefaultParameterSetName = 'Workspace')]
param(
    [Parameter(ParameterSetName = 'Workspace', Mandatory)]
    [ValidatePattern('^[0-9a-fA-F-]{36}$')]
    [string] $WorkspaceId,

    [Parameter(ParameterSetName = 'Csv', Mandatory)]
    [string] $HistoryCsv,

    [Parameter(ParameterSetName = 'Csv')]
    [string] $HistoryMetaCsv,

    [Parameter(ParameterSetName = 'ExportQuery', Mandatory)]
    [switch] $ExportQuery,

    [Parameter(ParameterSetName = 'NoHistory', Mandatory)]
    [switch] $SkipHistory,

    [ValidateRange(1, 24)]
    [int] $Months = 12,

    [ValidateRange(1, 365)]
    [int] $InactiveDays = 90,

    [switch] $IncludeUserDetail,

    [switch] $IncludeCopilotUsage,

    [string] $ProductNamesCsv = 'https://download.microsoft.com/download/e/3/e/e3e9faf2-f28b-490a-9ada-c6089a1fc5b0/Product%20names%20and%20service%20plan%20identifiers%20for%20licensing.csv',

    [string] $PriceListCsv,

    [string] $TenantId,

    [string] $OutputFolder = (Join-Path (Get-Location) ("m365-licence-position-" + (Get-Date -Format 'yyyy-MM-dd')))
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

# <generated by src/build_licensing.py: edit the generator, not this block>
$Script:HistoryKql = @'
let auditWindow = AuditLogs
| where TimeGenerated {TimeRange}
| where Result =~ 'success';
let licenseProps = materialize(auditWindow
| where TargetResources has 'AssignedLicense'
| mv-expand tr = TargetResources
| where tostring(tr.type) =~ 'User'
| mv-expand mp = tr.modifiedProperties
| where tostring(mp.displayName) =~ 'AssignedLicense'
| project TimeGenerated, OperationName, UserId = tostring(tr.id), User = tostring(tr.userPrincipalName),
    Actor = coalesce(tostring(InitiatedBy.user.userPrincipalName), tostring(InitiatedBy.app.displayName)),
    OldValue = tostring(mp.oldValue), NewValue = tostring(mp.newValue));
let skuNames = licenseProps
| mv-expand pair = extract_all(@'(?i)skuname=([^,\]]+)[^\]]*?skuid=([0-9a-f-]{36})', strcat(OldValue, NewValue))
| summarize SkuName = take_any(trim(@'\s+', tostring(pair[0]))) by SkuId = tolower(tostring(pair[1]))
| where isnotempty(SkuId);
let licenseRows = licenseProps
| extend OldSkus = extract_all(@'skuid=([0-9a-f-]{36})', tolower(OldValue)),
    NewSkus = extract_all(@'skuid=([0-9a-f-]{36})', tolower(NewValue))
| extend OldSkus = iff(isnull(OldSkus), dynamic([]), OldSkus), NewSkus = iff(isnull(NewSkus), dynamic([]), NewSkus)
| mv-expand SkuId = set_union(OldSkus, NewSkus) to typeof(string)
| where isnotempty(SkuId)
| extend Kind = 'license', Held = set_has_element(NewSkus, SkuId), Was = set_has_element(OldSkus, SkuId);
let lifecycle = auditWindow
| where OperationName in~ ('Delete user', 'Restore user')
| mv-expand tr = TargetResources
| where tostring(tr.type) =~ 'User'
| project TimeGenerated, OperationName, UserId = tostring(tr.id), User = tostring(tr.userPrincipalName),
    Actor = coalesce(tostring(InitiatedBy.user.userPrincipalName), tostring(InitiatedBy.app.displayName)),
    Kind = iff(OperationName =~ 'Delete user', 'delete', 'restore');
let licenseDeltas = union
    (licenseRows | project TimeGenerated, OperationName, UserId, User, Actor, SkuId, Kind, Held, Was),
    (lifecycle | join kind=inner (licenseRows | distinct UserId, SkuId) on UserId
        | project TimeGenerated, OperationName, UserId, User, Actor, SkuId, Kind, Held = false, Was = false)
| sort by UserId asc, SkuId asc, TimeGenerated asc
| extend First = UserId != prev(UserId) or SkuId != prev(SkuId)
| scan declare (State: bool = false, Saved: bool = false, Before: bool = false) with (
    step s: true => Before = iff(First, Kind == 'license' and Was, s.State),
        State = case(Kind == 'license', Held, Kind == 'delete', false, iff(First, false, s.Saved)),
        Saved = case(Kind == 'delete', iff(First, false, s.State), First, false, s.Saved);
  )
| extend Delta = toint(State) - toint(Before)
| where Delta != 0
| join kind=leftouter skuNames on SkuId
| project-away SkuId1, First, State, Saved, Before, Held, Was;
licenseDeltas
| summarize Delta = sum(Delta), SkuName = take_any(SkuName) by TimeGenerated, SkuId
| sort by SkuId asc, TimeGenerated asc
| extend Rel = row_cumsum(Delta, SkuId != prev(SkuId))
| summarize arg_max(TimeGenerated, Rel), MaxRel = max(Rel), MinRel = min(Rel), Added = sumif(Delta, Delta > 0),
    Removed = -sumif(Delta, Delta < 0), SkuName = take_any(SkuName) by SkuId, Day = startofday(TimeGenerated)
| order by SkuId asc, Day asc
| project SkuId, SkuName, Day = format_datetime(Day, 'yyyy-MM-dd'), EndRel = Rel, MaxRel, MinRel, Added, Removed
'@
$Script:HistoryMetaKql = @'
let auditWindow = AuditLogs
| where TimeGenerated {TimeRange}
| where Result =~ 'success';
let licenseProps = materialize(auditWindow
| where TargetResources has 'AssignedLicense'
| mv-expand tr = TargetResources
| where tostring(tr.type) =~ 'User'
| mv-expand mp = tr.modifiedProperties
| where tostring(mp.displayName) =~ 'AssignedLicense'
| project TimeGenerated, OperationName, UserId = tostring(tr.id), User = tostring(tr.userPrincipalName),
    Actor = coalesce(tostring(InitiatedBy.user.userPrincipalName), tostring(InitiatedBy.app.displayName)),
    OldValue = tostring(mp.oldValue), NewValue = tostring(mp.newValue));
let skuNames = licenseProps
| mv-expand pair = extract_all(@'(?i)skuname=([^,\]]+)[^\]]*?skuid=([0-9a-f-]{36})', strcat(OldValue, NewValue))
| summarize SkuName = take_any(trim(@'\s+', tostring(pair[0]))) by SkuId = tolower(tostring(pair[1]))
| where isnotempty(SkuId);
let licenseRows = licenseProps
| extend OldSkus = extract_all(@'skuid=([0-9a-f-]{36})', tolower(OldValue)),
    NewSkus = extract_all(@'skuid=([0-9a-f-]{36})', tolower(NewValue))
| extend OldSkus = iff(isnull(OldSkus), dynamic([]), OldSkus), NewSkus = iff(isnull(NewSkus), dynamic([]), NewSkus)
| mv-expand SkuId = set_union(OldSkus, NewSkus) to typeof(string)
| where isnotempty(SkuId)
| extend Kind = 'license', Held = set_has_element(NewSkus, SkuId), Was = set_has_element(OldSkus, SkuId);
let lifecycle = auditWindow
| where OperationName in~ ('Delete user', 'Restore user')
| mv-expand tr = TargetResources
| where tostring(tr.type) =~ 'User'
| project TimeGenerated, OperationName, UserId = tostring(tr.id), User = tostring(tr.userPrincipalName),
    Actor = coalesce(tostring(InitiatedBy.user.userPrincipalName), tostring(InitiatedBy.app.displayName)),
    Kind = iff(OperationName =~ 'Delete user', 'delete', 'restore');
let licenseDeltas = union
    (licenseRows | project TimeGenerated, OperationName, UserId, User, Actor, SkuId, Kind, Held, Was),
    (lifecycle | join kind=inner (licenseRows | distinct UserId, SkuId) on UserId
        | project TimeGenerated, OperationName, UserId, User, Actor, SkuId, Kind, Held = false, Was = false)
| sort by UserId asc, SkuId asc, TimeGenerated asc
| extend First = UserId != prev(UserId) or SkuId != prev(SkuId)
| scan declare (State: bool = false, Saved: bool = false, Before: bool = false) with (
    step s: true => Before = iff(First, Kind == 'license' and Was, s.State),
        State = case(Kind == 'license', Held, Kind == 'delete', false, iff(First, false, s.Saved)),
        Saved = case(Kind == 'delete', iff(First, false, s.State), First, false, s.Saved);
  )
| extend Delta = toint(State) - toint(Before)
| where Delta != 0
| join kind=leftouter skuNames on SkuId
| project-away SkuId1, First, State, Saved, Before, Held, Was;
print Earliest = format_datetime(toscalar(auditWindow | summarize min(TimeGenerated)), 'yyyy-MM-dd'),
    Latest = format_datetime(toscalar(auditWindow | summarize max(TimeGenerated)), 'yyyy-MM-dd'),
    LicenseChanges = toscalar(licenseDeltas | count),
    DeletedWithoutHistory = toscalar(lifecycle | where Kind == 'delete'
        | join kind=leftanti (licenseRows | distinct UserId) on UserId | summarize dcount(UserId))
'@
$Script:ProductNames = @{
    'SPE_E3' = 'Microsoft 365 E3'
    'SPE_E5' = 'Microsoft 365 E5'
    'SPE_E3_RPA1' = 'Microsoft 365 E3 - Unattended License'
    'SPE_E5_NOPSTNCONF' = 'Microsoft 365 E5 without Audio Conferencing'
    'Microsoft_365_E3_(no_Teams)' = 'Microsoft 365 E3 (no Teams)'
    'Microsoft_365_E5_(no_Teams)' = 'Microsoft 365 E5 (no Teams)'
    'O365_w/o_Teams_Bundle_M3' = 'Microsoft 365 E3 EEA (no Teams)'
    'O365_w/o_Teams_Bundle_M5' = 'Microsoft 365 E5 EEA (no Teams)'
    'ENTERPRISEPACK' = 'Office 365 E3'
    'ENTERPRISEPREMIUM' = 'Office 365 E5'
    'ENTERPRISEPREMIUM_NOPSTNCONF' = 'Office 365 E5 Without Audio Conferencing'
    'Office_365_E3_(no_Teams)' = 'Office 365 E3 (no Teams)'
    'Office_365_E5_(no_Teams)' = 'Office 365 E5 (no Teams)'
    'STANDARDPACK' = 'Office 365 E1'
    'SPE_F1' = 'Microsoft 365 F3'
    'M365_F1' = 'Microsoft 365 F1'
    'DESKLESSPACK' = 'Office 365 F3'
    'SPB' = 'Microsoft 365 Business Premium'
    'O365_BUSINESS_PREMIUM' = 'Microsoft 365 Business Standard'
    'O365_BUSINESS_ESSENTIALS' = 'Microsoft 365 Business Basic'
    'M365EDU_A3_FACULTY' = 'Microsoft 365 A3 for Faculty'
    'M365EDU_A5_FACULTY' = 'Microsoft 365 A5 for faculty'
    'DEVELOPERPACK_E5' = 'Microsoft 365 E5 Developer (without Windows and Audio Conferencing)'
    'Microsoft_365_Copilot' = 'Microsoft Copilot for Microsoft 365'
    'MICROSOFT_365_E7' = 'Microsoft 365 E7'
    'AGENT_365' = 'Agent 365'
    'IDENTITY_THREAT_PROTECTION' = 'Microsoft 365 E5 Security'
    'INFORMATION_PROTECTION_COMPLIANCE' = 'Microsoft 365 E5 Compliance'
    'EMS' = 'Enterprise Mobility + Security E3'
    'EMSPREMIUM' = 'Enterprise Mobility + Security E5'
    'AAD_PREMIUM' = 'Microsoft Entra ID P1'
    'AAD_PREMIUM_P2' = 'Microsoft Entra ID P2'
    'INTUNE_A' = 'Intune'
    'Microsoft_Intune_Suite' = 'Microsoft Intune Suite'
    'ATP_ENTERPRISE' = 'Microsoft Defender for Office 365 (Plan 1)'
    'THREAT_INTELLIGENCE' = 'Microsoft Defender for Office 365 (Plan 2)'
    'DEFENDER_ENDPOINT_P1' = 'Microsoft Defender for Endpoint P1'
    'WIN_DEF_ATP' = 'Microsoft Defender for Endpoint'
    'WIN10_VDA_E3' = 'Windows 10/11 Enterprise E3'
    'WIN10_VDA_E5' = 'Windows 10/11 Enterprise E5'
    'POWER_BI_PRO' = 'Power BI Pro'
    'PBI_PREMIUM_PER_USER' = 'Power BI Premium Per User'
    'POWER_BI_STANDARD' = 'Microsoft Fabric (Free)'
    'POWERAPPS_PER_USER' = 'Power Apps Premium'
    'POWERAPPS_DEV' = 'Microsoft Power Apps for Developer'
    'POWERAPPS_VIRAL' = 'Microsoft Power Apps Plan 2 Trial'
    'FLOW_PER_USER' = 'Power Automate per user plan'
    'POWERAUTOMATE_ATTENDED_RPA' = 'Power Automate Premium'
    'FLOW_FREE' = 'Microsoft Power Automate Free'
    'Microsoft_Teams_Premium' = 'Microsoft Teams Premium'
    'Microsoft_Teams_Enterprise_New' = 'Microsoft Teams Enterprise'
    'TEAMS_EXPLORATORY' = 'Microsoft Teams Exploratory'
    'MCOEV' = 'Microsoft Teams Phone Standard'
    'MCOMEETADV' = 'Microsoft 365 Audio Conferencing'
    'MCOPSTN1' = 'Skype for Business PSTN Domestic Calling'
    'VISIOCLIENT' = 'Visio Plan 2'
    'PROJECTPREMIUM' = 'Project Online Premium'
    'PROJECTPROFESSIONAL' = 'Planner and Project Plan 3'
    'PROJECT_P1' = 'Planner Plan 1'
    'OFFICESUBSCRIPTION' = 'Microsoft 365 Apps for Enterprise'
    'O365_BUSINESS' = 'Microsoft 365 Apps for Business'
    'EXCHANGESTANDARD' = 'Exchange Online (Plan 1)'
    'EXCHANGEENTERPRISE' = 'Exchange Online (Plan 2)'
    'EXCHANGEDESKLESS' = 'Exchange Online Kiosk'
    'RIGHTSMANAGEMENT_ADHOC' = 'Rights Management Adhoc'
}
$Script:ProductRules = @(
    [pscustomobject]@{ Category = 'Free, trial or no-cost'; Family = ''; Tier = ''; Pattern = '(?i)\b(free|trial|vtrial|viral|developer|exploratory)\b|_(free|viral|trial|dev)\b|\b(rightsmanagement_adhoc|mcopstnc|windows_store|power_bi_standard)\b|suite features|extra features' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 E7'; Tier = 'E7'; Pattern = '(?i)\bE7(\b|_)' }
    [pscustomobject]@{ Category = 'Security (Defender)'; Family = ''; Tier = ''; Pattern = '(?i)\b[EF]5 security|\bidentity_threat_protection\b' }
    [pscustomobject]@{ Category = 'Compliance (Purview)'; Family = ''; Tier = ''; Pattern = '(?i)\b[EF]5 (compliance|ediscovery|insider|information protection)|\binformation_protection_compliance\b|security and compliance' }
    [pscustomobject]@{ Category = 'Power Platform'; Family = 'Copilot Studio'; Tier = ''; Pattern = '(?i)copilot studio|power virtual agents?\b|virtual_agent' }
    [pscustomobject]@{ Category = 'Copilot and agents'; Family = ''; Tier = ''; Pattern = '(?i)copilot for (sales|service|finance)|sales copilot' }
    [pscustomobject]@{ Category = 'Copilot and agents'; Family = 'Microsoft 365 Copilot'; Tier = ''; Pattern = '(?i)microsoft 365 copilot|copilot for microsoft 365|\bm365_copilot\b' }
    [pscustomobject]@{ Category = 'Copilot and agents'; Family = 'Agent 365'; Tier = ''; Pattern = '(?i)\bagent 365|\bagent_365\b' }
    [pscustomobject]@{ Category = 'Copilot and agents'; Family = ''; Tier = ''; Pattern = '(?i)copilot' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 E5'; Tier = 'E5'; Pattern = '(?i)\bMicrosoft 365 (GCC )?E5(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 E5'; Tier = 'E5'; Pattern = '(?i)\bOffice 365 (GCC )?E5(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 E3'; Tier = 'E3'; Pattern = '(?i)\bMicrosoft 365 (GCC )?E3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 E3'; Tier = 'E3'; Pattern = '(?i)\bOffice 365 (GCC )?E3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 E1'; Tier = 'E1'; Pattern = '(?i)\bMicrosoft 365 (GCC )?E1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 E1'; Tier = 'E1'; Pattern = '(?i)\bOffice 365 (GCC )?E1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 A5'; Tier = 'A5'; Pattern = '(?i)\bMicrosoft 365 (GCC )?A5(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 A5'; Tier = 'A5'; Pattern = '(?i)\bOffice 365 (GCC )?A5(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 A3'; Tier = 'A3'; Pattern = '(?i)\bMicrosoft 365 (GCC )?A3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 A3'; Tier = 'A3'; Pattern = '(?i)\bOffice 365 (GCC )?A3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 A1'; Tier = 'A1'; Pattern = '(?i)\bMicrosoft 365 (GCC )?A1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 A1'; Tier = 'A1'; Pattern = '(?i)\bOffice 365 (GCC )?A1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 G5'; Tier = 'G5'; Pattern = '(?i)\bMicrosoft 365 (GCC )?G5(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 G5'; Tier = 'G5'; Pattern = '(?i)\bOffice 365 (GCC )?G5(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 G3'; Tier = 'G3'; Pattern = '(?i)\bMicrosoft 365 (GCC )?G3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 G3'; Tier = 'G3'; Pattern = '(?i)\bOffice 365 (GCC )?G3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 G1'; Tier = 'G1'; Pattern = '(?i)\bMicrosoft 365 (GCC )?G1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 G1'; Tier = 'G1'; Pattern = '(?i)\bOffice 365 (GCC )?G1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 F3'; Tier = 'F3'; Pattern = '(?i)\bMicrosoft 365 (GCC )?F3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 F3'; Tier = 'F3'; Pattern = '(?i)\bOffice 365 (GCC )?F3(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 F1'; Tier = 'F1'; Pattern = '(?i)\bMicrosoft 365 (GCC )?F1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Office 365 F1'; Tier = 'F1'; Pattern = '(?i)\bOffice 365 (GCC )?F1(\b|_)' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 Business Premium'; Tier = 'Business Premium'; Pattern = '(?i)\bMicrosoft 365 Business Premium\b' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 Business Standard'; Tier = 'Business Standard'; Pattern = '(?i)\bMicrosoft 365 Business Standard\b' }
    [pscustomobject]@{ Category = 'Suite'; Family = 'Microsoft 365 Business Basic'; Tier = 'Business Basic'; Pattern = '(?i)\bMicrosoft 365 Business Basic\b' }
    [pscustomobject]@{ Category = 'Power Platform'; Family = 'Power BI'; Tier = ''; Pattern = '(?i)power bi|\bfabric\b|\bpbi_' }
    [pscustomobject]@{ Category = 'Power Platform'; Family = 'Power Apps'; Tier = ''; Pattern = '(?i)power ?apps|power pages|dataverse' }
    [pscustomobject]@{ Category = 'Power Platform'; Family = 'Power Automate'; Tier = ''; Pattern = '(?i)power ?automate|\bflow_' }
    [pscustomobject]@{ Category = 'Power Platform'; Family = 'Power Platform (other)'; Tier = ''; Pattern = '(?i)ai builder|power platform|common data service|\bcds_' }
    [pscustomobject]@{ Category = 'Dynamics 365'; Family = ''; Tier = ''; Pattern = '(?i)dynamics|\bdyn365|\bd365' }
    [pscustomobject]@{ Category = 'Device management (Intune, EMS)'; Family = ''; Tier = ''; Pattern = '(?i)enterprise mobility|\bems|intune' }
    [pscustomobject]@{ Category = 'Identity (Entra)'; Family = ''; Tier = ''; Pattern = '(?i)entra|azure active directory|\baad_|multi-factor|workload identities' }
    [pscustomobject]@{ Category = 'Security (Defender)'; Family = ''; Tier = ''; Pattern = '(?i)defender|threat|exchange online protection|cloud app security|\bmde_|\bata\b' }
    [pscustomobject]@{ Category = 'Compliance (Purview)'; Family = ''; Tier = ''; Pattern = '(?i)purview|information protection|rights management|compliance|privacy management|audit log|ediscovery|insider risk' }
    [pscustomobject]@{ Category = 'Teams and telephony'; Family = ''; Tier = ''; Pattern = '(?i)teams|phone|calling|audio conferencing|skype|voice|\bmco' }
    [pscustomobject]@{ Category = 'Windows and Windows 365'; Family = ''; Tier = ''; Pattern = '(?i)windows|cloud pc' }
    [pscustomobject]@{ Category = 'Project and Visio'; Family = ''; Tier = ''; Pattern = '(?i)\bproject\b|visio|planner plan' }
    [pscustomobject]@{ Category = 'Apps and workloads'; Family = ''; Tier = ''; Pattern = '(?i)microsoft 365 apps|proplus|exchange|sharepoint|onedrive|viva|clipchamp|stream|kaizala|bookings|planner|\bloop\b|forms|sway|workplace analytics' }
)
$Script:OtherCategory = 'Other'
$Script:SuiteCovers = [ordered]@{
    'Office 365 F3' = 'Exchange Online Kiosk|SharePoint Online Kiosk'
    'Microsoft 365 F1' = 'Entra ID P1|Azure Active Directory Premium P1|Intune Plan 1|^(Microsoft )?Intune$|Azure Information Protection Plan 1|Information Protection P1|Enterprise Mobility \+ Security E3'
    'Microsoft 365 F3' = 'Entra ID P1|Azure Active Directory Premium P1|Intune Plan 1|^(Microsoft )?Intune$|Azure Information Protection Plan 1|Information Protection P1|Enterprise Mobility \+ Security E3|Exchange Online Kiosk|SharePoint Online Kiosk|Office 365 F3\b|Microsoft 365 F1\b|Windows 1\d(/11)? Enterprise E3|Windows Enterprise E3'
    'Microsoft 365 Business Basic' = 'Exchange Online \(Plan 1\)|Exchange Online Kiosk|SharePoint Online \(Plan 1\)|Office 365 F3\b'
    'Microsoft 365 Business Standard' = 'Exchange Online \(Plan 1\)|Exchange Online Kiosk|SharePoint Online \(Plan 1\)|Office 365 F3\b|Microsoft 365 Business Basic|Microsoft 365 Apps for Business'
    'Microsoft 365 Business Premium' = 'Exchange Online \(Plan 1\)|Exchange Online Kiosk|SharePoint Online \(Plan 1\)|Office 365 F3\b|Microsoft 365 Business Basic|Microsoft 365 Apps for Business|Entra ID P1|Azure Active Directory Premium P1|Intune Plan 1|^(Microsoft )?Intune$|Azure Information Protection Plan 1|Information Protection P1|Enterprise Mobility \+ Security E3|Microsoft 365 Business Standard|Defender for Business|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving'
    'Office 365 E1' = 'Exchange Online \(Plan 1\)|Exchange Online Kiosk|SharePoint Online \(Plan 1\)|Office 365 F3\b'
    'Office 365 E3' = 'Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)'
    'Microsoft 365 E3' = 'Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)|Office 365 E3\b|Microsoft 365 F[13]\b|Microsoft 365 Business Premium|Defender for Business|Entra ID P1|Azure Active Directory Premium P1|Enterprise Mobility \+ Security E3|Intune Plan 1|^(Microsoft )?Intune$|Windows 1\d(/11)? Enterprise E3|Windows Enterprise E3|Azure Information Protection Plan 1|Defender for Endpoint P1|Intune Plan 2|Intune Advanced Analytics|Remote Help'
    'Office 365 E5' = 'Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)|Office 365 E3\b|Defender for Office 365|Teams Phone Standard|Audio Conferencing|Power BI Pro'
    'Microsoft 365 E5' = 'Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)|Office 365 E3\b|Microsoft 365 F[13]\b|Microsoft 365 Business Premium|Defender for Business|Entra ID P1|Azure Active Directory Premium P1|Enterprise Mobility \+ Security E3|Intune Plan 1|^(Microsoft )?Intune$|Windows 1\d(/11)? Enterprise E3|Windows Enterprise E3|Azure Information Protection Plan 1|Defender for Endpoint P1|Intune Plan 2|Intune Advanced Analytics|Remote Help|Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)|Office 365 E3\b|Defender for Office 365|Teams Phone Standard|Audio Conferencing|Power BI Pro|Office 365 E5\b|Microsoft 365 E3\b|Entra ID P2|Azure Active Directory Premium P2|Enterprise Mobility \+ Security E5|Defender for (Endpoint|Identity|Cloud Apps)|Cloud App Security|Azure Information Protection Premium P2|Office 365 Advanced Compliance|Defender Suite|Purview Suite|Intune Suite|Endpoint Privilege Management|Cloud PKI|Microsoft 365 E5 (Security|Compliance)|Windows 1\d(/11)? Enterprise E5|Windows Enterprise E5'
    'Microsoft 365 E7' = 'Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)|Office 365 E3\b|Microsoft 365 F[13]\b|Microsoft 365 Business Premium|Defender for Business|Entra ID P1|Azure Active Directory Premium P1|Enterprise Mobility \+ Security E3|Intune Plan 1|^(Microsoft )?Intune$|Windows 1\d(/11)? Enterprise E3|Windows Enterprise E3|Azure Information Protection Plan 1|Defender for Endpoint P1|Intune Plan 2|Intune Advanced Analytics|Remote Help|Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving|Microsoft 365 Business (Basic|Standard)|Office 365 E3\b|Defender for Office 365|Teams Phone Standard|Audio Conferencing|Power BI Pro|Office 365 E5\b|Microsoft 365 E3\b|Entra ID P2|Azure Active Directory Premium P2|Enterprise Mobility \+ Security E5|Defender for (Endpoint|Identity|Cloud Apps)|Cloud App Security|Azure Information Protection Premium P2|Office 365 Advanced Compliance|Defender Suite|Purview Suite|Intune Suite|Endpoint Privilege Management|Cloud PKI|Microsoft 365 E5 (Security|Compliance)|Windows 1\d(/11)? Enterprise E5|Windows Enterprise E5|Microsoft 365 E5\b|^Microsoft 365 Copilot$|Entra Suite|^Agent 365$|Entra ID Governance|Entra (Private|Internet) Access'
}
$Script:SuiteUpgrades = [ordered]@{
    'No suite' = @('Microsoft 365 E3', 'Microsoft 365 E5')
    'Microsoft 365 F1' = @('Microsoft 365 F3', 'Microsoft 365 E3')
    'Office 365 F3' = @('Microsoft 365 F3', 'Microsoft 365 E3')
    'Microsoft 365 F3' = @('Microsoft 365 E3')
    'Microsoft 365 Business Basic' = @('Microsoft 365 Business Standard', 'Microsoft 365 Business Premium', 'Microsoft 365 E3')
    'Microsoft 365 Business Standard' = @('Microsoft 365 Business Premium', 'Microsoft 365 E3')
    'Microsoft 365 Business Premium' = @('Microsoft 365 E3', 'Microsoft 365 E5')
    'Office 365 E1' = @('Office 365 E3', 'Microsoft 365 E3', 'Microsoft 365 E5')
    'Office 365 E3' = @('Microsoft 365 E3', 'Office 365 E5', 'Microsoft 365 E5', 'Microsoft 365 E7')
    'Microsoft 365 E3' = @('Microsoft 365 E5', 'Microsoft 365 E7')
    'Office 365 E5' = @('Microsoft 365 E5', 'Microsoft 365 E7')
    'Microsoft 365 E5' = @('Microsoft 365 E7')
}
$Script:SuiteAdds = [ordered]@{
    'Microsoft 365 F3' = 'An Exchange Online Kiosk mailbox (2 GB), the Office web and mobile apps, Windows Enterprise E3'
    'Microsoft 365 Business Standard' = 'Desktop Office apps (Microsoft 365 Apps for business), webinars, Bookings'
    'Microsoft 365 Business Premium' = 'Entra ID P1, Intune Plan 1, Defender for Business, Defender for Office 365 P1, Purview Information Protection P1 (300 users at most)'
    'Office 365 E3' = 'Exchange Online Plan 2, SharePoint Plan 2, Microsoft 365 Apps'
    'Microsoft 365 E3' = 'Entra ID P1, Intune Plan 1, Windows Enterprise E3, Defender for Endpoint P1, Purview Information Protection P1'
    'Office 365 E5' = 'Defender for Office 365 P2, Teams Phone, Audio Conferencing, Power BI Pro, Purview eDiscovery Premium'
    'Microsoft 365 E5' = 'Entra ID P2, Defender XDR (Endpoint P2, Office 365 P2, Identity, Cloud Apps), Purview E5 compliance, Windows Enterprise E5, Power BI Pro, Teams Phone and Audio Conferencing'
    'Microsoft 365 E7' = 'Microsoft 365 Copilot, Entra Suite (ID Governance, Private Access, Internet Access), Agent 365'
}
$Script:LicenseIncludes = @(
    [pscustomobject]@{ Includer = '^Visio Plan 2'; Included = '^Visio Plan 1' }
    [pscustomobject]@{ Includer = '^Project Online Premium|^Project Plan 5|^Planner and Project Plan 5'; Included = '^Planner and Project Plan 3|^Project Plan 3|^Planner Plan 1|^Project Plan 1|^Project Online Essentials|^Project Online Professional|^Project for Office 365' }
    [pscustomobject]@{ Includer = '^Planner and Project Plan 3|^Project Plan 3|^Project Online Professional'; Included = '^Planner Plan 1|^Project Plan 1|^Project Online Essentials' }
    [pscustomobject]@{ Includer = '^Power BI Premium Per User'; Included = '^Power BI Pro' }
    [pscustomobject]@{ Includer = '^Power Automate Premium'; Included = '^Power Automate per user' }
    [pscustomobject]@{ Includer = 'Entra ID P2|Azure Active Directory Premium P2'; Included = 'Entra ID P1|Azure Active Directory Premium P1' }
    [pscustomobject]@{ Includer = 'Enterprise Mobility \+ Security E5'; Included = 'Enterprise Mobility \+ Security E3|Entra ID P[12]|Azure Active Directory Premium P[12]|^Intune$|Intune Plan 1|Azure Information Protection' }
    [pscustomobject]@{ Includer = 'Enterprise Mobility \+ Security E3'; Included = 'Entra ID P1|Azure Active Directory Premium P1|^Intune$|Intune Plan 1|Azure Information Protection Plan 1' }
    [pscustomobject]@{ Includer = 'Defender for Office 365 \(Plan 2\)'; Included = 'Defender for Office 365 \(Plan 1\)' }
    [pscustomobject]@{ Includer = '^Microsoft Defender for Endpoint$|Defender for Endpoint P2'; Included = 'Defender for Endpoint P1' }
    [pscustomobject]@{ Includer = 'Exchange Online \(Plan 2\)'; Included = 'Exchange Online \(Plan 1\)|Exchange Online Kiosk' }
    [pscustomobject]@{ Includer = '^Microsoft Entra Suite$'; Included = 'Entra ID Governance|Entra (Private|Internet) Access' }
    [pscustomobject]@{ Includer = 'Microsoft 365 Apps for Enterprise'; Included = 'Microsoft 365 Apps for Business' }
    [pscustomobject]@{ Includer = 'Windows 1\d/11 Enterprise E5'; Included = 'Windows 1\d/11 Enterprise E3' }
    [pscustomobject]@{ Includer = 'Intune Suite'; Included = 'Intune Advanced Analytics|Remote Help|Endpoint Privilege Management|Cloud PKI' }
    [pscustomobject]@{ Includer = 'Defender Suite|Microsoft 365 E5 Security'; Included = 'Defender for (Office 365|Endpoint|Identity|Cloud Apps)|Cloud App Security' }
    [pscustomobject]@{ Includer = 'Purview Suite|Microsoft 365 E5 Compliance'; Included = 'Information Protection|Office 365 Advanced Compliance' }
    [pscustomobject]@{ Includer = 'F5 Security \+ Compliance'; Included = 'F5 Security Add-on|F5 Compliance Add-on' }
    [pscustomobject]@{ Includer = 'F5 Security'; Included = 'Defender for (Office 365|Endpoint|Identity|Cloud Apps)|Cloud App Security|Entra ID P2|Azure Active Directory Premium P2' }
    [pscustomobject]@{ Includer = 'F5 Security \+ Compliance|F5 Compliance'; Included = 'Information Protection|Office 365 Advanced Compliance' }
)
$Script:ListPrices = @(
    [pscustomobject]@{ Pattern = '^Microsoft 365 E7$'; Price = [decimal]'99.00'; Source = 'e7' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 E5$'; Price = [decimal]'60.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 E5 (EEA )?\(no Teams\)$'; Price = [decimal]'51.45'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 E3$'; Price = [decimal]'39.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 E3 (EEA )?\(no Teams\)$'; Price = [decimal]'30.45'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Office 365 E5$'; Price = [decimal]'41.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Office 365 E5 (EEA )?\(no Teams\)$'; Price = [decimal]'32.45'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Office 365 E3$'; Price = [decimal]'26.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Office 365 E3 (EEA )?\(no Teams\)$'; Price = [decimal]'17.45'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Office 365 E1$'; Price = [decimal]'10.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Office 365 E1 (EEA )?\(no Teams\)$'; Price = [decimal]'6.79'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 F3$'; Price = [decimal]'10.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 F3 (EEA )?\(no Teams\)$'; Price = [decimal]'8.93'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 F1$'; Price = [decimal]'3.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 F1 (EEA )?\(no Teams\)$'; Price = [decimal]'2.50'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Business Basic$'; Price = [decimal]'7.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Business Basic (EEA )?\(no Teams\)$'; Price = [decimal]'5.40'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Business Standard$'; Price = [decimal]'14.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Business Standard (EEA )?\(no Teams\)$'; Price = [decimal]'10.79'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Business Premium$'; Price = [decimal]'22.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Business Premium (EEA )?\(no Teams\)$'; Price = [decimal]'18.79'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 E5 Security$|Defender Suite$'; Price = [decimal]'12.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 E5 Compliance$|Purview Suite$'; Price = [decimal]'12.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Windows 1\d/11 Enterprise E3$'; Price = [decimal]'7.63'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Windows 1\d/11 Enterprise E5$'; Price = [decimal]'12.81'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Apps for Enterprise$'; Price = [decimal]'14.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft 365 Apps for Business$'; Price = [decimal]'10.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Enterprise Mobility \+ Security E3$'; Price = [decimal]'12.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Enterprise Mobility \+ Security E5$'; Price = [decimal]'18.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft Entra ID P1$'; Price = [decimal]'7.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft Entra ID P2$'; Price = [decimal]'10.00'; Source = 'ms' }
    [pscustomobject]@{ Pattern = '^Microsoft Entra Suite$'; Price = [decimal]'12.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Microsoft Entra ID Governance$'; Price = [decimal]'7.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Microsoft Copilot for Microsoft 365$|^Microsoft 365 Copilot$'; Price = [decimal]'30.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^(Microsoft )?Agent 365$'; Price = [decimal]'15.00'; Source = 'e7' }
    [pscustomobject]@{ Pattern = '^Power BI Pro$'; Price = [decimal]'14.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Power BI Premium Per User$'; Price = [decimal]'24.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Power Apps Premium$'; Price = [decimal]'20.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Power Automate Premium$'; Price = [decimal]'15.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Visio Plan 1$'; Price = [decimal]'5.00'; Source = 'visio' }
    [pscustomobject]@{ Pattern = '^Visio Plan 2$'; Price = [decimal]'15.00'; Source = 'visio' }
    [pscustomobject]@{ Pattern = '^Planner Plan 1$'; Price = [decimal]'10.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Planner and Project Plan 3$'; Price = [decimal]'30.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Project Online Premium$|^Planner and Project Plan 5$|^Project Plan 5$'; Price = [decimal]'55.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Microsoft Teams Premium'; Price = [decimal]'10.00'; Source = 'survey' }
    [pscustomobject]@{ Pattern = '^Microsoft Teams Phone Standard$'; Price = [decimal]'10.00'; Source = 'survey' }
)
$Script:PriceSources = [ordered]@{
    'ms' = 'Microsoft, Microsoft 365 pricing and packaging updates, July 2026: https://www.microsoft.com/en-us/licensing/news/2026-m365-packaging-pricing-updates'
    'e7' = 'Microsoft, Microsoft 365 E7 and Agent 365 generally available, May 2026: https://techcommunity.microsoft.com/blog/microsoft_365blog/microsoft-365-e7-and-agent-365-are-now-generally-available/4516295'
    'visio' = 'Microsoft, Visio plans and pricing: https://products.office.com/en/visio/microsoft-visio-plans-and-pricing-compare-visio-options'
    'survey' = 'Third-party price surveys, November-December 2026, not confirmed on a Microsoft page: verify before use'
}
$Script:ListPricesCheckedOn = '2026-12-17'
# </generated>

$FreeCategory = 'Free, trial or no-cost'
$Utc = [datetime]::UtcNow
$Today = $Utc.Date
$WindowStart = $Today.AddMonths(-$Months)
$LookbackDays = [int][math]::Ceiling(($Utc - $WindowStart).TotalDays)
# The suite a user is counted under when they hold more than one, highest first.
$TierOrder = @('E7', 'E5', 'A5', 'G5', 'E3', 'A3', 'G3', 'Business Premium', 'E1', 'A1', 'G1', 'F3',
    'Business Standard', 'F1', 'Business Basic')
# The order categories are listed in, in bundle names and on screen.
$CategoryOrder = @('Suite', 'Copilot and agents', 'Power Platform', 'Identity (Entra)', 'Security (Defender)',
    'Compliance (Purview)', 'Device management (Intune, EMS)', 'Teams and telephony', 'Windows and Windows 365',
    'Project and Visio', 'Dynamics 365', 'Apps and workloads', 'Other')

function Write-Step([string] $Message) {
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Get-WindowKql([string] $Kql) {
    $Kql.Replace('{TimeRange}', "> ago(${LookbackDays}d)")
}

# ---------------------------------------------------------------------------------------------------------------
# Queries to run in the portal
# ---------------------------------------------------------------------------------------------------------------

New-Item -ItemType Directory -Force -Path $OutputFolder | Out-Null

if ($ExportQuery) {
    $h = Join-Path $OutputFolder 'history.kql'
    $m = Join-Path $OutputFolder 'history-meta.kql'
    Set-Content -Path $h -Value (Get-WindowKql $HistoryKql) -Encoding UTF8
    Set-Content -Path $m -Value (Get-WindowKql $HistoryMetaKql) -Encoding UTF8
    Write-Host @"
Wrote $h
Wrote $m

In the Azure portal, open the Log Analytics workspace that receives the Entra ID audit log > Logs, switch to KQL mode,
and set the time range to 'Set in query'. Run each query and export it with Export > CSV (all columns). The portal
returns at most 30,000 rows; the history query returns one row per SKU per day with a change, which is under that
for most tenants. Then run:

  .\Get-M365LicensePosition.ps1 -HistoryCsv <history.csv> -HistoryMetaCsv <history-meta.csv>
"@
    return
}

# ---------------------------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------------------------

function Invoke-GraphPaged([string] $Uri, [hashtable] $Headers = @{}) {
    $items = New-Object System.Collections.Generic.List[object]
    while ($Uri) {
        $page = Invoke-MgGraphRequest -Method GET -Uri $Uri -Headers $Headers -OutputType PSObject
        if ($page.PSObject.Properties['value']) {
            foreach ($v in $page.value) { $items.Add($v) }
        }
        $Uri = if ($page.PSObject.Properties['@odata.nextLink']) { $page.'@odata.nextLink' } else { $null }
    }
    , $items
}

function Get-Prop($Object, [string] $Name, $Default = $null) {
    if ($null -ne $Object -and $Object.PSObject.Properties[$Name] -and $null -ne $Object.$Name) { $Object.$Name } else { $Default }
}

function Get-ProductClass([string] $Name, [string] $Part) {
    $key = "$Name $Part"
    foreach ($rule in $ProductRules) {
        if ($key -match $rule.Pattern) {
            $family = if ($rule.Family) { $rule.Family } else { $Name }
            return [pscustomobject]@{ Category = $rule.Category; Family = $family; Tier = $rule.Tier }
        }
    }
    [pscustomobject]@{ Category = $OtherCategory; Family = $Name; Tier = '' }
}

function Invoke-LogAnalytics([string] $Kql) {
    $token = (Get-AzAccessToken -ResourceUrl 'https://api.loganalytics.io').Token
    if ($token -is [securestring]) {
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($token)
        try { $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    }
    $body = @{ query = $Kql; timespan = "P$($LookbackDays + 1)D" } | ConvertTo-Json -Compress
    $response = Invoke-RestMethod -Method POST -Uri "https://api.loganalytics.io/v1/workspaces/$WorkspaceId/query" `
        -Headers @{ Authorization = "Bearer $token"; Prefer = 'wait=600' } -ContentType 'application/json' `
        -Body $body -TimeoutSec 660
    $table = $response.tables[0]
    $names = @($table.columns | ForEach-Object { $_.name })
    foreach ($row in $table.rows) {
        $o = [ordered]@{}
        for ($i = 0; $i -lt $names.Count; $i++) { $o[$names[$i]] = $row[$i] }
        [pscustomobject]$o
    }
}

function ConvertTo-Day([string] $Text) {
    [datetime]::ParseExact($Text.Substring(0, 10), 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
}

function Get-MonthKeys {
    $keys = @()
    $m = New-Object datetime ($WindowStart.Year, $WindowStart.Month, 1)
    while ($m -le $Today) { $keys += $m.ToString('yyyy-MM'); $m = $m.AddMonths(1) }
    $keys
}

# ---------------------------------------------------------------------------------------------------------------
# Today's position, from Microsoft Graph
# ---------------------------------------------------------------------------------------------------------------

if (-not (Get-Module -ListAvailable Microsoft.Graph.Authentication)) {
    throw 'Install the Microsoft Graph module first: Install-Module Microsoft.Graph.Authentication -Scope CurrentUser'
}
$scopes = @('Directory.Read.All', 'AuditLog.Read.All')
if ($IncludeCopilotUsage) { $scopes += 'Reports.Read.All' }
Write-Step 'Signing in to Microsoft Graph'
$connect = @{ Scopes = $scopes; NoWelcome = $true }
if ($TenantId) { $connect.TenantId = $TenantId }
Connect-MgGraph @connect
$org = (Invoke-GraphPaged 'https://graph.microsoft.com/v1.0/organization?$select=id,displayName')[0]
Write-Host "    Tenant: $($org.displayName) ($($org.id))"

Write-Step 'Reading product names'
$namesById = @{}
try {
    $csv = if ($ProductNamesCsv -match '^https?://') {
        (Invoke-WebRequest -Uri $ProductNamesCsv -UseBasicParsing -TimeoutSec 60).Content | ConvertFrom-Csv
    } else { Import-Csv -Path $ProductNamesCsv }
    foreach ($r in $csv) {
        if ($r.GUID -and -not $namesById.ContainsKey($r.GUID.ToLower())) { $namesById[$r.GUID.ToLower()] = $r.Product_Display_Name }
    }
    Write-Host "    $($namesById.Count) product names from Microsoft's list"
} catch {
    Write-Warning "Could not read Microsoft's product name list ($($_.Exception.Message)). Using the built-in names; SKUs not in it show their part number."
}

Write-Step 'Reading SKUs and subscriptions'
$subscribedSkus = Invoke-GraphPaged 'https://graph.microsoft.com/v1.0/subscribedSkus'
$subscriptions = @()
try {
    $subscriptions = Invoke-GraphPaged 'https://graph.microsoft.com/v1.0/directory/subscriptions'
} catch {
    Write-Warning "Could not read the subscriptions ($($_.Exception.Message)). Subscriptions.csv will be empty."
}

# Every SKU, by id: from the tenant's SKUs, and later from the history for SKUs since removed.
$skus = @{}
function Add-Sku([string] $SkuId, [string] $Part, $Graph) {
    $id = $SkuId.ToLower()
    if ($skus.ContainsKey($id)) { return $skus[$id] }
    $name = if ($namesById.ContainsKey($id)) { $namesById[$id] }
            elseif ($Part -and $ProductNames.ContainsKey($Part)) { $ProductNames[$Part] }
            elseif ($Part) { $Part } else { $id }
    $class = Get-ProductClass $name $Part
    $prepaid = Get-Prop $Graph 'prepaidUnits'
    $sku = [pscustomobject]@{
        SkuId = $id; PartNumber = $Part; Product = $name; Category = $class.Category; Family = $class.Family
        Tier = $class.Tier
        AppliesTo = if ($Graph) { Get-Prop $Graph 'appliesTo' '' } else { 'No longer in the tenant' }
        Status = if ($Graph) { Get-Prop $Graph 'capabilityStatus' '' } else { '' }
        Purchased = [long](Get-Prop $prepaid 'enabled' 0)
        Warning = [long](Get-Prop $prepaid 'warning' 0)
        Suspended = [long](Get-Prop $prepaid 'suspended' 0)
        Assigned = [long](Get-Prop $Graph 'consumedUnits' 0)
        History = $null
    }
    $skus[$id] = $sku
    $sku
}
foreach ($s in $subscribedSkus) { Add-Sku $s.skuId $s.skuPartNumber $s | Out-Null }

Write-Step 'Reading users and their licences'
$select = 'id,userPrincipalName,displayName,accountEnabled,userType,department,jobTitle,companyName,country,usageLocation,assignedLicenses'
$haveSignIn = $true
try {
    $users = Invoke-GraphPaged "https://graph.microsoft.com/v1.0/users?`$select=$select,signInActivity&`$top=500"
} catch {
    Write-Warning "Could not read last sign-in times ($($_.Exception.Message)); it needs AuditLog.Read.All and Entra ID P1. Inactive users will not be reported."
    $haveSignIn = $false
    $users = Invoke-GraphPaged "https://graph.microsoft.com/v1.0/users?`$select=$select&`$top=999"
}
$licensed = @($users | Where-Object { @(Get-Prop $_ 'assignedLicenses' @()).Count -gt 0 })
foreach ($u in $licensed) {
    foreach ($l in $u.assignedLicenses) { Add-Sku ([string]$l.skuId) '' $null | Out-Null }
}
Write-Host "    $($users.Count) users, $($licensed.Count) with a licence"

$copilotActivity = @{}
if ($IncludeCopilotUsage) {
    Write-Step 'Reading Microsoft 365 Copilot usage'
    $period = if ($InactiveDays -le 7) { 'D7' } elseif ($InactiveDays -le 30) { 'D30' } elseif ($InactiveDays -le 90) { 'D90' } else { 'D180' }
    $usage = $null
    foreach ($uri in @("https://graph.microsoft.com/v1.0/copilot/reports/getMicrosoft365CopilotUsageUserDetail(period='$period')?`$format=application/json",
                       "https://graph.microsoft.com/beta/reports/getMicrosoft365CopilotUsageUserDetail(period='$period')?`$format=application/json")) {
        try { $usage = Invoke-GraphPaged $uri; break } catch { $usage = $null }
    }
    if ($null -eq $usage) {
        Write-Warning 'Could not read the Copilot usage report. Copilot use will not be reported.'
        $IncludeCopilotUsage = $false
    } else {
        foreach ($u in $usage) {
            $upn = [string](Get-Prop $u 'userPrincipalName' '')
            $last = [string](Get-Prop $u 'lastActivityDate' '')
            if ($upn) { $copilotActivity[$upn.ToLower()] = $last }
        }
        $matched = @($licensed | Where-Object { $copilotActivity.ContainsKey(([string]$_.userPrincipalName).ToLower()) }).Count
        if ($matched -eq 0 -and $copilotActivity.Count -gt 0) {
            Write-Warning 'The Copilot usage report conceals user names, so it cannot be matched to users. Turn off "Display concealed user, group, and site names" in Microsoft 365 admin center > Settings > Org settings > Reports to include it.'
            $IncludeCopilotUsage = $false
        }
    }
}

# ---------------------------------------------------------------------------------------------------------------
# The history, from the audit log
# ---------------------------------------------------------------------------------------------------------------

$history = @()
$meta = $null
if ($PSCmdlet.ParameterSetName -eq 'Workspace') {
    if (-not (Get-Module -ListAvailable Az.Accounts)) {
        throw 'Install Az.Accounts to query Log Analytics (Install-Module Az.Accounts -Scope CurrentUser), or use -ExportQuery and -HistoryCsv.'
    }
    if (-not (Get-AzContext -ErrorAction SilentlyContinue)) {
        Write-Step 'Signing in to Azure'
        $azConnect = @{}
        if ($TenantId) { $azConnect.TenantId = $TenantId }
        Connect-AzAccount @azConnect | Out-Null
    }
    Write-Step "Reading $Months months of licence changes from Log Analytics (this can take a few minutes)"
    $history = @(Invoke-LogAnalytics (Get-WindowKql $HistoryKql))
    $meta = @(Invoke-LogAnalytics (Get-WindowKql $HistoryMetaKql))[0]
} elseif ($PSCmdlet.ParameterSetName -eq 'Csv') {
    Write-Step 'Reading the exported licence changes'
    $history = @(Import-Csv -Path $HistoryCsv)
    if ($HistoryMetaCsv) { $meta = @(Import-Csv -Path $HistoryMetaCsv)[0] }
}
$haveHistory = $PSCmdlet.ParameterSetName -in @('Workspace', 'Csv')
if ($haveHistory) { Write-Host "    $($history.Count) SKU-days with a change" }

# Replay: a SKU's count on any day is today's count minus every change since. EndRel is the running total of
# changes at the end of each day with a change, relative to the start of the window, so the count at the start
# of the window is today's count minus the last EndRel.
$days = @()
for ($d = $WindowStart; $d -le $Today; $d = $d.AddDays(1)) { $days += $d }
$monthKeys = Get-MonthKeys

$historyBySku = @{}
foreach ($row in $history) {
    $id = ([string]$row.SkuId).ToLower()
    if (-not $historyBySku.ContainsKey($id)) { $historyBySku[$id] = New-Object System.Collections.Generic.List[object] }
    $historyBySku[$id].Add($row)
    if (-not $skus.ContainsKey($id)) { Add-Sku $id ([string]$row.SkuName) $null | Out-Null }
}

foreach ($sku in $skus.Values) {
    $rows = @{}
    $total = 0L; $added = 0L; $removed = 0L
    if ($historyBySku.ContainsKey($sku.SkuId)) {
        foreach ($r in $historyBySku[$sku.SkuId]) {
            $rows[(ConvertTo-Day ([string]$r.Day)).ToString('yyyy-MM-dd')] = $r
            $added += [long]$r.Added; $removed += [long]$r.Removed
        }
        $last = $historyBySku[$sku.SkuId] | Sort-Object { [string]$_.Day } | Select-Object -Last 1
        $total = [long]$last.EndRel
    }
    $start = $sku.Assigned - $total
    $level = $start
    $series = New-Object 'System.Collections.Generic.List[object]'
    foreach ($d in $days) {
        $key = $d.ToString('yyyy-MM-dd')
        if ($rows.ContainsKey($key)) {
            $r = $rows[$key]
            $eod = $start + [long]$r.EndRel
            $max = [math]::Max($level, $start + [long]$r.MaxRel)
            $min = [math]::Min($level, $start + [long]$r.MinRel)
        } else { $eod = $level; $max = $level; $min = $level }
        $series.Add([pscustomobject]@{ Day = $d; Month = $d.ToString('yyyy-MM'); End = $eod; Max = $max; Min = $min })
        $level = $eod
    }
    $sku.History = [pscustomobject]@{ Start = $start; Added = $added; Removed = $removed; Series = $series }
}

# ---------------------------------------------------------------------------------------------------------------
# Per SKU and per family
# ---------------------------------------------------------------------------------------------------------------

function Get-Peak($Series) {
    $peak = $Series | Sort-Object -Property @{ Expression = 'End'; Descending = $true }, @{ Expression = 'Day'; Descending = $false } | Select-Object -First 1
    $peak
}

# Prices: your own from -PriceListCsv where given, otherwise the built-in list price (RRP) for the product.
$yourPrices = @{}
if ($PriceListCsv) {
    foreach ($r in (Import-Csv -Path $PriceListCsv)) {
        $v = ([string](Get-Prop $r 'YourPricePerUserMonth' '')).Trim() -replace '[^0-9.,-]', ''
        if ($v -and $r.Product) { $yourPrices[[string]$r.Product] = [decimal]::Parse($v.Replace(',', '.'), [Globalization.CultureInfo]::InvariantCulture) }
    }
    Write-Host "    $($yourPrices.Count) prices of your own from $PriceListCsv"
}
function Get-ListPrice([string] $Product) {
    foreach ($lp in $ListPrices) { if ($Product -match $lp.Pattern) { return $lp } }
    $null
}
function Get-Price([string] $Product) {
    if ($yourPrices.ContainsKey($Product)) { return [pscustomobject]@{ Price = $yourPrices[$Product]; Basis = 'your prices' } }
    $lp = Get-ListPrice $Product
    if ($lp) { [pscustomobject]@{ Price = $lp.Price; Basis = 'list prices' } } else { $null }
}
function Get-Cost([string[]] $Products) {
    $total = [decimal]0; $missing = @(); $basis = @()
    foreach ($p in $Products) {
        if (-not $p) { continue }
        $price = Get-Price $p
        if ($price) { $total += $price.Price; $basis += $price.Basis } else { $missing += $p }
    }
    [pscustomobject]@{ Total = $total; Missing = $missing; Basis = @($basis | Select-Object -Unique) }
}

$userSkus = @($skus.Values | Where-Object { $_.AppliesTo -ne 'Company' } |
    Sort-Object Category, Family, Product)
$tenantSkus = @($skus.Values | Where-Object { $_.AppliesTo -eq 'Company' } | Sort-Object Category, Product)

$skuRows = foreach ($s in $userSkus) {
    $o = [ordered]@{
        Category = $s.Category; Family = $s.Family; Tier = $s.Tier; Product = $s.Product; PartNumber = $s.PartNumber
        SkuId = $s.SkuId; Status = $s.Status; PurchasedNow = $s.Purchased; WarningOrSuspended = $s.Warning + $s.Suspended
        AssignedNow = $s.Assigned; UnassignedNow = $s.Purchased - $s.Assigned
    }
    $lp = if ($s.Category -ne $FreeCategory) { Get-ListPrice $s.Product } else { $null }
    $o.ListPricePerUserMonth = if ($lp) { $lp.Price } else { '' }
    $o.ListPerYearPurchased = if ($lp) { $lp.Price * 12 * $s.Purchased } else { '' }
    $o.ListPerYearAssigned = if ($lp) { $lp.Price * 12 * $s.Assigned } else { '' }
    if ($haveHistory) {
        $series = $s.History.Series
        $peak = Get-Peak $series
        $o.AssignedAtStart = $s.History.Start
        $o.HighWaterMark = $peak.End
        $o.HighWaterDate = $peak.Day.ToString('yyyy-MM-dd')
        $o.HighestAtAnyMoment = ($series | Measure-Object -Property Max -Maximum).Maximum
        $o.Lowest = ($series | Measure-Object -Property End -Minimum).Minimum
        $o.AssignedInWindow = $s.History.Added
        $o.RemovedInWindow = $s.History.Removed
        $o.HeadroomAtPeak = $s.Purchased - $peak.End
        $o.ListPerYearAtHighWater = if ($lp) { $lp.Price * 12 * $peak.End } else { '' }
        $o.Check = if (($series | Measure-Object -Property Min -Minimum).Minimum -lt 0) { 'History incomplete: count goes below zero' } else { '' }
        foreach ($m in $monthKeys) {
            $o["Peak $m"] = ($series | Where-Object { $_.Month -eq $m } | Measure-Object -Property End -Maximum).Maximum
        }
    }
    $o.ListPriceSource = if ($lp) { $PriceSources[$lp.Source] } else { '' }
    [pscustomobject]$o
}

$monthlyRows = if ($haveHistory) {
    foreach ($s in $userSkus) {
        foreach ($g in ($s.History.Series | Group-Object Month)) {
            [pscustomobject]@{
                Month = $g.Name; Category = $s.Category; Family = $s.Family; Tier = $s.Tier; Product = $s.Product
                PartNumber = $s.PartNumber
                Peak = ($g.Group | Measure-Object -Property End -Maximum).Maximum
                PeakAtAnyMoment = ($g.Group | Measure-Object -Property Max -Maximum).Maximum
                EndOfMonth = ($g.Group | Select-Object -Last 1).End
                Lowest = ($g.Group | Measure-Object -Property End -Minimum).Minimum
            }
        }
    }
}

# Families are summed day by day before the peak is taken, so the peak counts each user once even on the day
# they moved between two variants of the same product.
$familyRows = foreach ($fg in ($userSkus | Where-Object { $_.Category -ne $FreeCategory } | Group-Object Category, Family)) {
    $members = $fg.Group
    $o = [ordered]@{
        Category = $members[0].Category; Family = $members[0].Family; Tier = $members[0].Tier
        Skus = ($members | ForEach-Object { $_.PartNumber }) -join ', '
        PurchasedNow = ($members | Measure-Object -Property Purchased -Sum).Sum
        AssignedNow = ($members | Measure-Object -Property Assigned -Sum).Sum
        HeldBySuite = ''
    }
    $memberPrices = @($members | ForEach-Object { Get-ListPrice $_.Product })
    $allPriced = -not @($memberPrices | Where-Object { $null -eq $_ }).Count
    $avgPrice = $null
    if ($allPriced) {
        $assignedValue = [decimal]0; $purchasedValue = [decimal]0
        for ($i = 0; $i -lt $members.Count; $i++) {
            $assignedValue += $memberPrices[$i].Price * $members[$i].Assigned
            $purchasedValue += $memberPrices[$i].Price * $members[$i].Purchased
        }
        $o.ListPerYearPurchased = $purchasedValue * 12
        $o.ListPerYearAssigned = $assignedValue * 12
        $avgPrice = if ($o.AssignedNow -gt 0) { $assignedValue / $o.AssignedNow } else { ($memberPrices | Measure-Object -Property Price -Average).Average }
    } else { $o.ListPerYearPurchased = ''; $o.ListPerYearAssigned = '' }
    if ($haveHistory) {
        $sum = @(for ($i = 0; $i -lt $days.Count; $i++) {
            $t = 0L
            foreach ($m in $members) { $t += $m.History.Series[$i].End }
            [pscustomobject]@{ Day = $days[$i]; Month = $days[$i].ToString('yyyy-MM'); End = $t }
        })
        $peak = Get-Peak $sum
        $o.AssignedAtStart = $sum[0].End
        $o.HighWaterMark = $peak.End
        $o.HighWaterDate = $peak.Day.ToString('yyyy-MM-dd')
        $o.Lowest = ($sum | Measure-Object -Property End -Minimum).Minimum
        $o.HeadroomAtPeak = $o.PurchasedNow - $peak.End
        $o.ListPerYearAtHighWater = if ($null -ne $avgPrice) { [math]::Round([decimal]$avgPrice * 12 * $peak.End, 2) } else { '' }
        foreach ($m in $monthKeys) {
            $o["Peak $m"] = ($sum | Where-Object { $_.Month -eq $m } | Measure-Object -Property End -Maximum).Maximum
        }
    }
    [pscustomobject]$o
}
$familyRows = @($familyRows | Sort-Object @{ Expression = { $i = [array]::IndexOf($CategoryOrder, $_.Category); if ($i -lt 0) { 99 } else { $i } } },
    @{ Expression = { $i = [array]::IndexOf($TierOrder, $_.Tier); if ($i -lt 0) { 99 } else { $i } } }, Family)

$subscriptionRows = foreach ($sub in $subscriptions) {
    $id = ([string](Get-Prop $sub 'skuId' '')).ToLower()
    $sku = if ($skus.ContainsKey($id)) { $skus[$id] } else { $null }
    [pscustomobject]@{
        Product = if ($sku) { $sku.Product } else { Get-Prop $sub 'skuPartNumber' '' }
        Category = if ($sku) { $sku.Category } else { '' }
        PartNumber = Get-Prop $sub 'skuPartNumber' ''
        Quantity = Get-Prop $sub 'totalLicenses' ''
        Status = Get-Prop $sub 'status' ''
        IsTrial = Get-Prop $sub 'isTrial' ''
        Created = Get-Prop $sub 'createdDateTime' ''
        NextLifecycle = Get-Prop $sub 'nextLifecycleDateTime' ''
        CommerceSubscriptionId = Get-Prop $sub 'commerceSubscriptionId' ''
        SubscriptionId = Get-Prop $sub 'id' ''
    }
}
$subscriptionRows = @($subscriptionRows | Sort-Object Category, Product, NextLifecycle)

# ---------------------------------------------------------------------------------------------------------------
# Each user's combination of licences
# ---------------------------------------------------------------------------------------------------------------

# The add-ons that matter in a renegotiation, in the order they appear in a bundle's name.
$addOns = [ordered]@{
    'Copilot'         = { param($p) $p.Family -eq 'Microsoft 365 Copilot' }
    'Other Copilot'   = { param($p) $p.Category -eq 'Copilot and agents' -and $p.Family -notin @('Microsoft 365 Copilot', 'Agent 365') }
    'Agent 365'       = { param($p) $p.Family -eq 'Agent 365' }
    'E5 Security'     = { param($p) $p.Product -match '\bE5 Security|Defender Suite' }
    'E5 Compliance'   = { param($p) $p.Product -match '\bE5 Compliance|Purview Suite' }
    'Entra Suite'     = { param($p) $p.Product -match 'Entra Suite' }
    'Teams Premium'   = { param($p) $p.Product -match 'Teams Premium' }
    'Teams Phone'     = { param($p) $p.Product -match 'Teams Phone' }
    'Power Apps'      = { param($p) $p.Category -eq 'Power Platform' -and $p.Family -eq 'Power Apps' }
    'Power Automate'  = { param($p) $p.Category -eq 'Power Platform' -and $p.Family -eq 'Power Automate' }
    'Power BI'        = { param($p) $p.Category -eq 'Power Platform' -and $p.Family -eq 'Power BI' }
    'Copilot Studio'  = { param($p) $p.Family -eq 'Copilot Studio' }
    'Dynamics 365'    = { param($p) $p.Category -eq 'Dynamics 365' }
}

# How a licence is named in bundles and consolidation options: Power Platform by product (Power BI Pro and Power BI
# Premium Per User are different licences), everything else by family; a suite's "no Teams" variant keeps its own name,
# because it is priced, and moved up, as its own variant.
function Get-Label($Sku) {
    if ($Sku.Category -eq 'Power Platform') { return $Sku.Product }
    if ($Sku.Category -eq 'Suite' -and $Sku.Product -match 'no Teams') { return "$($Sku.Family) (no Teams)" }
    $Sku.Family
}

$inactiveBefore = $Utc.AddDays(-$InactiveDays)
$userRows = foreach ($u in $licensed) {
    $held = @(foreach ($l in $u.assignedLicenses) {
        $id = ([string]$l.skuId).ToLower()
        $skus[$id]
    })
    $paid = @($held | Where-Object { $_.Category -ne $FreeCategory })
    $suites = @($paid | Where-Object { $_.Category -eq 'Suite' } |
        Sort-Object @{ Expression = { $i = [array]::IndexOf($TierOrder, $_.Tier); if ($i -lt 0) { 99 } else { $i } } })
    $suite = if ($suites.Count) { $suites[0] } else { $null }
    $has = [ordered]@{}
    foreach ($k in $addOns.Keys) { $has[$k] = [bool]@($paid | Where-Object { & $addOns[$k] $_ }).Count }
    $bundle = @(if ($suite) { Get-Label $suite } elseif ($paid.Count) { 'No suite' } else { 'Free or trial only' })
    $bundle += @($paid | Where-Object { -not $suite -or $_.SkuId -ne $suite.SkuId } | Sort-Object @{ Expression = {
            $i = [array]::IndexOf($CategoryOrder, $_.Category); if ($i -lt 0) { 99 } else { $i } } }, Family, Product |
        ForEach-Object { Get-Label $_ } | Select-Object -Unique)

    # Licences the suite already includes.
    $overlap = @()
    if ($suite -and $SuiteCovers.Contains($suite.Family)) {
        $covers = $SuiteCovers[$suite.Family]
        $overlap = @($paid | Where-Object { $_.SkuId -ne $suite.SkuId -and $_.Category -ne 'Suite' -and
                ($_.Product -match $covers -or $_.Family -match $covers) } |
            ForEach-Object { $_.Product })
        if ($suite.Product -notmatch 'no Teams') {
            $overlap += @($paid | Where-Object { $_.Product -match '^Microsoft Teams Enterprise' } | ForEach-Object { $_.Product })
        }
    }

    # Consolidation. Keep: drop what the suite includes, and lower plans of a product line the user also holds a
    # higher plan of (Visio Plan 1 beside Plan 2). Move: a bigger suite, offered only when it replaces something
    # beyond that, and from no suite only when it replaces at least two licences. Each option is costed for this user.
    $suiteFamily = if ($suite) { $suite.Family } else { 'No suite' }
    $extras = @($paid | Where-Object { -not $suite -or $_.SkuId -ne $suite.SkuId })
    $included = @()
    if ($SuiteCovers.Contains($suiteFamily)) {
        $c = $SuiteCovers[$suiteFamily]
        $included = @($extras | Where-Object { $_.Category -ne 'Suite' -or $_.Family -match $c } |
            Where-Object { $_.Product -match $c -or $_.Family -match $c } | ForEach-Object { Get-Label $_ } | Select-Object -Unique)
    }
    $lineIncluded = @(); $linePairs = @()
    foreach ($b in $extras) {
        foreach ($rule in $LicenseIncludes) {
            if ($b.Product -notmatch $rule.Included) { continue }
            $a = @($extras | Where-Object { $_.SkuId -ne $b.SkuId -and $_.Product -match $rule.Includer } | Select-Object -First 1)
            if ($a.Count) { $lineIncluded += Get-Label $b; $linePairs += "$($a[0].Product) already includes $($b.Product)"; break }
        }
    }
    $lineIncluded = @($lineIncluded | Select-Object -Unique)
    $currentProducts = @(@(if ($suite) { $suite.Product }) + @($extras | ForEach-Object { $_.Product }))
    $options = @()
    $keepDrops = @($included + $lineIncluded | Select-Object -Unique)
    if ($keepDrops.Count) {
        $options += [pscustomobject]@{
            Option = if ($suite) { "Keep $(Get-Label $suite), drop what it or another licence includes" } else { 'Drop licences another licence includes' }
            Target = $suiteFamily; Replaces = $keepDrops
            Still = @($extras | ForEach-Object { Get-Label $_ } | Select-Object -Unique | Where-Object { $_ -notin $keepDrops })
            Now = Get-Cost $currentProducts
            After = Get-Cost (@(if ($suite) { $suite.Product }) + @($extras | Where-Object { (Get-Label $_) -notin $keepDrops } | ForEach-Object { $_.Product }))
        }
    }
    if ($extras.Count -and $SuiteUpgrades.Contains($suiteFamily)) {
        foreach ($target in $SuiteUpgrades[$suiteFamily]) {
            $covers = $SuiteCovers[$target]
            $replaced = @($extras | Where-Object { $_.Family -eq $target -or $_.Product -match $covers -or $_.Family -match $covers } |
                ForEach-Object { Get-Label $_ } | Select-Object -Unique)
            $beyond = @($replaced | Where-Object { $_ -notin $included })
            if (-not $beyond.Count -or ($suiteFamily -eq 'No suite' -and $beyond.Count -lt 2)) { continue }
            $replaced = @($replaced + $lineIncluded | Select-Object -Unique)
            # Priced as the same variant as today's suite: a user on a "no Teams" suite moves to its "no Teams" version.
            $targetProduct = if ($suite -and $suite.Product -match 'no Teams') { "$target (no Teams)" } else { $target }
            $options += [pscustomobject]@{
                Option = "Move to $target"; Target = $target; Replaces = $replaced
                Still = @($extras | ForEach-Object { Get-Label $_ } | Select-Object -Unique | Where-Object { $_ -notin $replaced })
                Now = Get-Cost $currentProducts
                After = Get-Cost (@($targetProduct) + @($extras | Where-Object { (Get-Label $_) -notin $replaced } | ForEach-Object { $_.Product }))
            }
        }
    }

    $signIn = Get-Prop $u 'signInActivity'
    $lastSignIn = $null
    foreach ($p in 'lastSuccessfulSignInDateTime', 'lastSignInDateTime', 'lastNonInteractiveSignInDateTime') {
        $v = Get-Prop $signIn $p
        if ($v) { $t = [datetime]$v; if (-not $lastSignIn -or $t -gt $lastSignIn) { $lastSignIn = $t } }
    }
    $copilotLast = if ($IncludeCopilotUsage) { $copilotActivity[([string]$u.userPrincipalName).ToLower()] } else { $null }

    $findings = @()
    if ($suite -and $suite.Family -eq 'Microsoft 365 E5' -and $has['Copilot']) {
        $findings += 'E7 candidate: Microsoft 365 E5 and Microsoft 365 Copilot bought separately'
    }
    if ($suite -and $suite.Family -eq 'Microsoft 365 E3' -and $has['E5 Security'] -and $has['E5 Compliance']) {
        $findings += 'E5 candidate: Microsoft 365 E3 with both E5 Security (Defender Suite) and E5 Compliance (Purview Suite)'
    }
    if (@($paid | Where-Object { $_.Product -match '\bF5 Security Add-on' }).Count -and
        @($paid | Where-Object { $_.Product -match '\bF5 Compliance Add-on' }).Count) {
        $findings += 'F5 Security + Compliance candidate: the F5 Security and F5 Compliance add-ons bought separately'
    }
    if ($overlap.Count) { $findings += "Pays twice: $($suite.Family) already includes $($overlap -join ', ')" }
    foreach ($pair in $linePairs) { $findings += "Pays twice: $pair" }
    if ($suites.Count -gt 1) { $findings += "Two suites: $(($suites | ForEach-Object { $_.Product }) -join ' and ')" }
    $enabled = [bool](Get-Prop $u 'accountEnabled' $true)
    if ($paid.Count -and -not $enabled) { $findings += 'Licensed but the account is disabled' }
    if ($paid.Count -and $haveSignIn -and $enabled -and (-not $lastSignIn -or $lastSignIn -lt $inactiveBefore)) {
        $findings += "Licensed but no sign-in in $InactiveDays days"
    }
    if ($IncludeCopilotUsage -and $has['Copilot'] -and (-not $copilotLast -or [datetime]$copilotLast -lt $inactiveBefore)) {
        $findings += "Copilot licence not used in $InactiveDays days"
    }

    [pscustomobject]@{
        UserPrincipalName = $u.userPrincipalName; DisplayName = Get-Prop $u 'displayName' ''; AccountEnabled = $enabled
        UserType = Get-Prop $u 'userType' ''; Department = Get-Prop $u 'department' ''
        JobTitle = Get-Prop $u 'jobTitle' ''; Company = Get-Prop $u 'companyName' ''
        Country = Get-Prop $u 'country' ''; UsageLocation = Get-Prop $u 'usageLocation' ''
        LastSignIn = if ($lastSignIn) { $lastSignIn.ToString('yyyy-MM-dd') } else { '' }
        CopilotLastActivity = $copilotLast
        Suite = if ($suite) { $suite.Family } else { '' }
        Bundle = $bundle -join ' + '
        PaidLicences = $paid.Count
        Licences = ($held | ForEach-Object { $_.Product }) -join '; '
        Findings = $findings -join '; '
        _findings = $findings
        _has = $has
        _options = $options
        _families = @($paid | Where-Object { $_.Category -ne 'Suite' } | ForEach-Object { $_.Family } | Select-Object -Unique)
    }
}
$userRows = @($userRows)

# For each family other than a suite: how many of its holders are on each suite, so a standalone licence held mostly
# by E3 users (an argument for E5) can be told from one held by E5 users (paid twice).
$heldBy = @{}
foreach ($r in $userRows) {
    $suiteName = if ($r.Suite) { $r.Suite } else { 'No suite' }
    foreach ($f in $r._families) {
        if (-not $heldBy.ContainsKey($f)) { $heldBy[$f] = @{} }
        $heldBy[$f][$suiteName] = 1 + [int]$heldBy[$f][$suiteName]
    }
}
foreach ($row in $familyRows) {
    if ($row.Category -ne 'Suite' -and $heldBy.ContainsKey($row.Family)) {
        $row.HeldBySuite = (($heldBy[$row.Family].GetEnumerator() | Sort-Object Value -Descending |
            ForEach-Object { "$($_.Key): $($_.Value)" }) -join '; ')
    }
}

# Options grouped by combination of licences. Costs are summed over the users, so a group whose members hold
# different variants (with and without Teams) is still costed correctly.
$consolidationRows = foreach ($g in ($userRows | ForEach-Object { $row = $_; foreach ($o in $row._options) {
        [pscustomobject]@{ Bundle = $row.Bundle; Option = $o } } } | Group-Object Bundle, { $_.Option.Option })) {
    $o = $g.Group[0].Option
    $missing = @($g.Group | ForEach-Object { $_.Option.Now.Missing + $_.Option.After.Missing } | Where-Object { $_ } | Select-Object -Unique)
    $basis = @($g.Group | ForEach-Object { $_.Option.Now.Basis + $_.Option.After.Basis } | Where-Object { $_ } | Select-Object -Unique)
    $priced = -not $missing.Count
    $now = [decimal]0; $after = [decimal]0
    foreach ($x in $g.Group) { $now += $x.Option.Now.Total; $after += $x.Option.After.Total }
    [pscustomobject]@{
        CurrentLicences = $g.Group[0].Bundle
        Users = $g.Count
        Option = $o.Option
        Replaces = $o.Replaces -join ' + '
        StillNeeded = $o.Still -join ' + '
        Adds = if ($o.Option -like 'Move to *') { $SuiteAdds[$o.Target] } else { '' }
        CurrentPerYear = if ($priced) { $now * 12 } else { '' }
        OptionPerYear = if ($priced) { $after * 12 } else { '' }
        ChangePerYear = if ($priced) { ($after - $now) * 12 } else { '' }
        ChangePerUserMonth = if ($priced) { [math]::Round(($after - $now) / $g.Count, 2) } else { '' }
        PricedAt = if ($basis.Count -gt 1) { 'your prices and list prices' } elseif ($basis.Count) { $basis[0] } else { '' }
        PricesMissing = $missing -join ', '
    }
}
$consolidationRows = @($consolidationRows | Sort-Object @{ Expression = { if ($_.ChangePerYear -ne '') { [decimal]$_.ChangePerYear } else { [decimal]0 } } },
    @{ Expression = 'Users'; Descending = $true })

# The price list: every paid user licence in the tenant and every suite an option could move to, with its list price
# and source, and a column for your own price. Fill that in and pass the file back with -PriceListCsv.
$priceProducts = @($userSkus | Where-Object { $_.Category -ne $FreeCategory } | ForEach-Object { $_.Product })
foreach ($t in ($SuiteUpgrades.Values | ForEach-Object { $_ } | Select-Object -Unique)) { $priceProducts += $t; $priceProducts += "$t (no Teams)" }
$priceRows = foreach ($p in ($priceProducts | Select-Object -Unique | Sort-Object)) {
    $lp = Get-ListPrice $p
    [pscustomobject]@{
        Product = $p
        ListPricePerUserMonth = if ($lp) { $lp.Price } else { '' }
        ListPriceSource = if ($lp) { $PriceSources[$lp.Source] } else { '' }
        YourPricePerUserMonth = if ($yourPrices.ContainsKey($p)) { $yourPrices[$p] } else { '' }
    }
}

$bundleRows = foreach ($g in ($userRows | Group-Object Bundle)) {
    $o = [ordered]@{
        Bundle = $g.Name
        Suite = $g.Group[0].Suite
        Users = $g.Count
        Disabled = @($g.Group | Where-Object { -not $_.AccountEnabled }).Count
        Inactive = if ($haveSignIn) { @($g.Group | Where-Object { $_._findings -match '^Licensed but no sign-in' }).Count } else { '' }
    }
    if ($IncludeCopilotUsage) { $o.CopilotNotUsed = @($g.Group | Where-Object { $_._findings -match '^Copilot licence not used' }).Count }
    [pscustomobject]$o
}
$tierRank = @{}
foreach ($s in $skus.Values) { if ($s.Tier -and -not $tierRank.ContainsKey($s.Family)) { $tierRank[$s.Family] = [array]::IndexOf($TierOrder, $s.Tier) } }
$bundleRows = @($bundleRows | Sort-Object @{ Expression = { if ($_.Suite -and $tierRank.ContainsKey($_.Suite)) { $tierRank[$_.Suite] } else { 99 } } },
    @{ Expression = 'Users'; Descending = $true })

$findingRows = foreach ($g in ($userRows | ForEach-Object { foreach ($f in $_._findings) { [pscustomobject]@{ Finding = $f; User = $_ } } } | Group-Object Finding)) {
    [pscustomobject]@{
        Finding = $g.Name
        Users = $g.Count
        Departments = (($g.Group | Group-Object { $_.User.Department } | Sort-Object Count -Descending | Select-Object -First 5 |
            ForEach-Object { if ($_.Name) { "$($_.Name) ($($_.Count))" } else { "(none) ($($_.Count))" } }) -join ', ')
    }
}
$findingRows = @($findingRows | Sort-Object Users -Descending)

# ---------------------------------------------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------------------------------------------

$summary = [ordered]@{
    'Tenant' = "$($org.displayName) ($($org.id))"
    'Run at (UTC)' = $Utc.ToString('yyyy-MM-dd HH:mm')
    'Users with a licence' = $licensed.Count
    'User SKUs' = $userSkus.Count
    'History window' = if ($haveHistory) { "$($WindowStart.ToString('yyyy-MM-dd')) to $($Today.ToString('yyyy-MM-dd'))" } else { 'None (-SkipHistory): today only' }
}
if ($haveHistory) {
    $earliest = Get-Prop $meta 'Earliest' ''
    $summary['Earliest audit record in the window'] = if ($meta) { $earliest } else { 'Unknown (no meta query result)' }
    $summary['Licence changes replayed'] = Get-Prop $meta 'LicenseChanges' ''
    $summary['Deleted users with no licence history'] = Get-Prop $meta 'DeletedWithoutHistory' ''
    if ($earliest -and (ConvertTo-Day $earliest) -gt $WindowStart.AddDays(2)) {
        $summary['Warning'] = "The audit log only goes back to $earliest, not $($WindowStart.ToString('yyyy-MM-dd')): counts before then are flat, so a peak before it is missed."
    }
    $incomplete = @($skuRows | Where-Object { $_.Check }).Count
    if ($incomplete) { $summary['SKUs with incomplete history'] = "$incomplete (see the Check column in Skus)" }
}
$summary['Prices'] = "List prices (RRP) are US dollars per user per month on an annual commitment, as checked on $ListPricesCheckedOn; monthly billing costs more, and other currencies differ. Each price's source is in PriceList.csv; those marked as third-party surveys need checking. Your own prices, from -PriceListCsv, are used instead wherever given."
$summary['Purchased quantities'] = "Today's, from Graph. For the history of purchased seats use the invoices or the admin center (Billing > Your products)."
$summary['High-water mark'] = 'The highest number assigned at the end of any day in the window. HighestAtAnyMoment includes changes reversed within the same day.'
$summary['Deleted users'] = 'Deleting a user frees their licences without a licence change in the audit log. A user deleted with licences assigned before the window is not counted before their deletion, so early counts can be understated by up to the number above.'
$summaryRows = foreach ($k in $summary.Keys) { [pscustomobject]@{ Item = $k; Value = $summary[$k] } }

$tenantRows = foreach ($s in $tenantSkus) {
    [pscustomobject]@{ Category = $s.Category; Product = $s.Product; PartNumber = $s.PartNumber; SkuId = $s.SkuId
        Status = $s.Status; Purchased = $s.Purchased; Assigned = $s.Assigned }
}

$sheets = [ordered]@{
    Summary = $summaryRows
    Skus = $skuRows
    Families = $familyRows
    Monthly = $monthlyRows
    Subscriptions = $subscriptionRows
    Bundles = $bundleRows
    Consolidation = $consolidationRows
    PriceList = $priceRows
    Findings = $findingRows
    TenantSkus = $tenantRows
}
if ($IncludeUserDetail) {
    $sheets.Users = @($userRows | Select-Object * -ExcludeProperty _findings, _has, _families, _options | Sort-Object Suite, Bundle, UserPrincipalName)
}

Write-Step "Writing to $OutputFolder"
foreach ($name in $sheets.Keys) {
    $path = Join-Path $OutputFolder "$name.csv"
    @($sheets[$name]) | Export-Csv -Path $path -NoTypeInformation -Encoding UTF8
}
if (Get-Module -ListAvailable ImportExcel) {
    Import-Module ImportExcel
    $xlsx = Join-Path $OutputFolder 'M365LicensePosition.xlsx'
    if (Test-Path $xlsx) { Remove-Item $xlsx }
    foreach ($name in $sheets.Keys) {
        $rows = @($sheets[$name])
        if ($rows.Count) {
            $rows | Export-Excel -Path $xlsx -WorksheetName $name -AutoSize -FreezeTopRow -BoldTopRow -AutoFilter
        }
    }
    Write-Host "    $xlsx"
} else {
    Write-Host '    CSV files only. Install-Module ImportExcel -Scope CurrentUser to get one Excel workbook as well.'
}

# ---------------------------------------------------------------------------------------------------------------
# On screen: the suites and add-ons
# ---------------------------------------------------------------------------------------------------------------

Write-Host ''
$show = @($familyRows | Where-Object { [long]$_.AssignedNow -gt 0 -or ($haveHistory -and [long]$_.HighWaterMark -gt 0) })
$cols = @('Category', 'Family', 'PurchasedNow', 'AssignedNow')
if ($haveHistory) { $cols += @('HighWaterMark', 'HighWaterDate', 'AssignedAtStart') }
$show | Format-Table -Property $cols -AutoSize | Out-Host
if ($consolidationRows.Count) {
    $consolidationRows | Select-Object -First 15 | Format-Table CurrentLicences, Users, Option, Replaces, ChangePerYear -AutoSize -Wrap | Out-Host
    if (-not $PriceListCsv) { Write-Host 'Costed at list prices (RRP, USD). Put your own prices in PriceList.csv and run again with -PriceListCsv.' }
}
if ($findingRows.Count) {
    $findingRows | Format-Table Finding, Users -AutoSize | Out-Host
}
foreach ($k in @('Warning', 'SKUs with incomplete history')) {
    if ($summary.Contains($k)) { Write-Warning $summary[$k] }
}
