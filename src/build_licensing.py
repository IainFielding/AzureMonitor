"""Generates the Microsoft 365 licensing workbook, and the generated block of the licence position script.

Run:  python src/build_licensing.py
Out:  workbook/m365-licensing.workbook.json
      scripts/m365-licensing/Get-M365LicensePosition.ps1 (only the block between the generated markers)

How have user licences moved: which products were assigned and removed, how far each rose above and fell below
where it started, who moved between suites, and who gained or lost Copilot and Power Platform licences? Reads the
Entra ID audit log (AuditLogs) from Log Analytics. Built from the helpers in build_workbook.py so the workbooks look
alike.

The audit log records changes, not totals: how many licences are assigned today is in Microsoft Graph, which a
workbook cannot read. So the workbook shows movement relative to the start of the time range, and the PowerShell
script anchors the same history to today's counts from Graph to give absolute high-water marks. The product names,
the classification rules and the history query are defined once, here, and written into both.
"""

import pathlib
import re

from build_workbook import (DAY_MS, ONE_TILE, WORKSPACE_UNSET, big_number_tiles, gid, group, la, notebook, params,
                            status_fmt, subscription_param, text, time_param, workspace_param, write_workbook)

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "workbook" / "m365-licensing.workbook.json"
SCRIPT = ROOT / "scripts" / "m365-licensing" / "Get-M365LicensePosition.ps1"

P = "lic"

TABS = [
    ("overview", "Overview"),
    ("products", "Products"),
    ("suites", "Suite moves"),
    ("addons", "Copilot and Power Platform"),
    ("changes", "Every change"),
]

# ---------------------------------------------------------------------------
# Products: one definition, used by the workbook's queries and written into the PowerShell script
# ---------------------------------------------------------------------------

# Part number (skuPartNumber, the SkuName in the audit log) to product name, for the common user licences, as
# Microsoft's published list names them. The script prefers that list when it can download it; this is the fallback,
# and the only source of names in the workbook. A part number missing here is shown as itself.
PRODUCT_NAMES = {
    "SPE_E3": "Microsoft 365 E3",
    "SPE_E5": "Microsoft 365 E5",
    "SPE_E3_RPA1": "Microsoft 365 E3 - Unattended License",
    "SPE_E5_NOPSTNCONF": "Microsoft 365 E5 without Audio Conferencing",
    "Microsoft_365_E3_(no_Teams)": "Microsoft 365 E3 (no Teams)",
    "Microsoft_365_E5_(no_Teams)": "Microsoft 365 E5 (no Teams)",
    "O365_w/o_Teams_Bundle_M3": "Microsoft 365 E3 EEA (no Teams)",
    "O365_w/o_Teams_Bundle_M5": "Microsoft 365 E5 EEA (no Teams)",
    "ENTERPRISEPACK": "Office 365 E3",
    "ENTERPRISEPREMIUM": "Office 365 E5",
    "ENTERPRISEPREMIUM_NOPSTNCONF": "Office 365 E5 Without Audio Conferencing",
    "Office_365_E3_(no_Teams)": "Office 365 E3 (no Teams)",
    "Office_365_E5_(no_Teams)": "Office 365 E5 (no Teams)",
    "STANDARDPACK": "Office 365 E1",
    "SPE_F1": "Microsoft 365 F3",
    "M365_F1": "Microsoft 365 F1",
    "DESKLESSPACK": "Office 365 F3",
    "SPB": "Microsoft 365 Business Premium",
    "O365_BUSINESS_PREMIUM": "Microsoft 365 Business Standard",
    "O365_BUSINESS_ESSENTIALS": "Microsoft 365 Business Basic",
    "M365EDU_A3_FACULTY": "Microsoft 365 A3 for Faculty",
    "M365EDU_A5_FACULTY": "Microsoft 365 A5 for faculty",
    "DEVELOPERPACK_E5": "Microsoft 365 E5 Developer (without Windows and Audio Conferencing)",
    "Microsoft_365_Copilot": "Microsoft Copilot for Microsoft 365",
    "MICROSOFT_365_E7": "Microsoft 365 E7",
    "AGENT_365": "Agent 365",
    "IDENTITY_THREAT_PROTECTION": "Microsoft 365 E5 Security",
    "INFORMATION_PROTECTION_COMPLIANCE": "Microsoft 365 E5 Compliance",
    "EMS": "Enterprise Mobility + Security E3",
    "EMSPREMIUM": "Enterprise Mobility + Security E5",
    "AAD_PREMIUM": "Microsoft Entra ID P1",
    "AAD_PREMIUM_P2": "Microsoft Entra ID P2",
    "INTUNE_A": "Intune",
    "Microsoft_Intune_Suite": "Microsoft Intune Suite",
    "ATP_ENTERPRISE": "Microsoft Defender for Office 365 (Plan 1)",
    "THREAT_INTELLIGENCE": "Microsoft Defender for Office 365 (Plan 2)",
    "DEFENDER_ENDPOINT_P1": "Microsoft Defender for Endpoint P1",
    "WIN_DEF_ATP": "Microsoft Defender for Endpoint",
    "WIN10_VDA_E3": "Windows 10/11 Enterprise E3",
    "WIN10_VDA_E5": "Windows 10/11 Enterprise E5",
    "POWER_BI_PRO": "Power BI Pro",
    "PBI_PREMIUM_PER_USER": "Power BI Premium Per User",
    "POWER_BI_STANDARD": "Microsoft Fabric (Free)",
    "POWERAPPS_PER_USER": "Power Apps Premium",
    "POWERAPPS_DEV": "Microsoft Power Apps for Developer",
    "POWERAPPS_VIRAL": "Microsoft Power Apps Plan 2 Trial",
    "FLOW_PER_USER": "Power Automate per user plan",
    "POWERAUTOMATE_ATTENDED_RPA": "Power Automate Premium",
    "FLOW_FREE": "Microsoft Power Automate Free",
    "Microsoft_Teams_Premium": "Microsoft Teams Premium",
    "Microsoft_Teams_Enterprise_New": "Microsoft Teams Enterprise",
    "TEAMS_EXPLORATORY": "Microsoft Teams Exploratory",
    "MCOEV": "Microsoft Teams Phone Standard",
    "MCOMEETADV": "Microsoft 365 Audio Conferencing",
    "MCOPSTN1": "Skype for Business PSTN Domestic Calling",
    "VISIOCLIENT": "Visio Plan 2",
    "PROJECTPREMIUM": "Project Online Premium",
    "PROJECTPROFESSIONAL": "Planner and Project Plan 3",
    "PROJECT_P1": "Planner Plan 1",
    "OFFICESUBSCRIPTION": "Microsoft 365 Apps for Enterprise",
    "O365_BUSINESS": "Microsoft 365 Apps for Business",
    "EXCHANGESTANDARD": "Exchange Online (Plan 1)",
    "EXCHANGEENTERPRISE": "Exchange Online (Plan 2)",
    "EXCHANGEDESKLESS": "Exchange Online Kiosk",
    "RIGHTSMANAGEMENT_ADHOC": "Rights Management Adhoc",
}

SUITE = "Suite"
COPILOT = "Copilot and agents"
POWER = "Power Platform"
IDENTITY = "Identity (Entra)"
SECURITY = "Security (Defender)"
COMPLIANCE = "Compliance (Purview)"
DEVICES = "Device management (Intune, EMS)"
FREE = "Free, trial or no-cost"

# Classification, first match wins. Each pattern is matched against "<product name> <part number>", so a product
# Microsoft has renamed is still found by its part number. Family groups the variants of one product (with and
# without Teams, with and without Audio Conferencing); an empty family means the product name. Tier is set for
# suites only. The patterns must work in .NET (the script) and RE2 (Log Analytics): no lookarounds.
SUITE_TIERS = ["E5", "E3", "E1", "A5", "A3", "A1", "G5", "G3", "G1", "F3", "F1"]
RULES = [
    (FREE, "", "", r"(?i)\b(free|trial|vtrial|viral|developer|exploratory)\b|_(free|viral|trial|dev)\b"
                   r"|\b(rightsmanagement_adhoc|mcopstnc|windows_store|power_bi_standard)\b"
                   r"|suite features|extra features"),
    (SUITE, "Microsoft 365 E7", "E7", r"(?i)\bE7(\b|_)"),
    (SECURITY, "", "", r"(?i)\b[EF]5 security|\bidentity_threat_protection\b"),
    (COMPLIANCE, "", "", r"(?i)\b[EF]5 (compliance|ediscovery|insider|information protection)"
                         r"|\binformation_protection_compliance\b|security and compliance"),
    (POWER, "Copilot Studio", "", r"(?i)copilot studio|power virtual agents?\b|virtual_agent"),
    (COPILOT, "", "", r"(?i)copilot for (sales|service|finance)|sales copilot"),
    (COPILOT, "Microsoft 365 Copilot", "", r"(?i)microsoft 365 copilot|copilot for microsoft 365|\bm365_copilot\b"),
    (COPILOT, "Agent 365", "", r"(?i)\bagent 365|\bagent_365\b"),
    (COPILOT, "", "", r"(?i)copilot"),
    *[(SUITE, f"{brand} 365 {tier}", tier, rf"(?i)\b{brand} 365 (GCC )?{tier}(\b|_)")
      for tier in SUITE_TIERS for brand in ("Microsoft", "Office")],
    *[(SUITE, f"Microsoft 365 Business {edition}", f"Business {edition}", rf"(?i)\bMicrosoft 365 Business {edition}\b")
      for edition in ("Premium", "Standard", "Basic")],
    (POWER, "Power BI", "", r"(?i)power bi|\bfabric\b|\bpbi_"),
    (POWER, "Power Apps", "", r"(?i)power ?apps|power pages|dataverse"),
    (POWER, "Power Automate", "", r"(?i)power ?automate|\bflow_"),
    (POWER, "Power Platform (other)", "", r"(?i)ai builder|power platform|common data service|\bcds_"),
    ("Dynamics 365", "", "", r"(?i)dynamics|\bdyn365|\bd365"),
    (DEVICES, "", "", r"(?i)enterprise mobility|\bems|intune"),
    (IDENTITY, "", "", r"(?i)entra|azure active directory|\baad_|multi-factor|workload identities"),
    (SECURITY, "", "", r"(?i)defender|threat|exchange online protection|cloud app security|\bmde_|\bata\b"),
    (COMPLIANCE, "", "", r"(?i)purview|information protection|rights management|compliance|privacy management"
                         r"|audit log|ediscovery|insider risk"),
    ("Teams and telephony", "", "", r"(?i)teams|phone|calling|audio conferencing|skype|voice|\bmco"),
    ("Windows and Windows 365", "", "", r"(?i)windows|cloud pc"),
    ("Project and Visio", "", "", r"(?i)\bproject\b|visio|planner plan"),
    ("Apps and workloads", "", "", r"(?i)microsoft 365 apps|proplus|exchange|sharepoint|onedrive|viva|clipchamp"
                                   r"|stream|kaizala|bookings|planner|\bloop\b|forms|sway|workplace analytics"),
]
OTHER = "Other"

# What each suite already includes, as a pattern over the product and family names of a user's other licences: a match
# is a licence the user is paying for twice. Includes Microsoft's July 2026 packaging changes: Microsoft 365 E3 gained
# Defender for Office 365 Plan 1, Intune Plan 2, Remote Help and Advanced Analytics, and E5 the rest of the Intune
# Suite. Microsoft 365 E5 Security and E5 Compliance are now sold as the Defender Suite and the Purview Suite. Microsoft 365 E7 is Microsoft 365 E5, Microsoft 365 Copilot, Microsoft Entra
# Suite and Microsoft Agent 365. Teams is handled in the script, because whether a suite includes it depends on the
# variant (the "no Teams" suites do not).
# Frontline: Microsoft 365 F1 and F3 include Entra ID P1, Intune Plan 1 and Purview Information Protection P1 (the
# frontline Enterprise Mobility + Security E3); F3 adds Office 365 F3 (an Exchange Online Kiosk mailbox, the Office
# web and mobile apps) and Windows Enterprise E3. The Business plans are capped at 300 users: Standard adds the
# desktop apps to Basic, and Premium adds Entra ID P1, Intune Plan 1, Defender for Business, Defender for Office 365
# Plan 1, Information Protection P1 and Exchange Online Archiving to Standard.
_O365_F3 = r"Exchange Online Kiosk|SharePoint Online Kiosk"
_M365_F1 = (r"Entra ID P1|Azure Active Directory Premium P1|Intune Plan 1|^(Microsoft )?Intune$"
            r"|Azure Information Protection Plan 1|Information Protection P1|Enterprise Mobility \+ Security E3")
_M365_F3 = (_M365_F1 + "|" + _O365_F3 + r"|Office 365 F3\b|Microsoft 365 F1\b|Windows 1\d(/11)? Enterprise E3"
            r"|Windows Enterprise E3")
_BUSINESS_BASIC = r"Exchange Online \(Plan 1\)|Exchange Online Kiosk|SharePoint Online \(Plan 1\)|Office 365 F3\b"
_BUSINESS_STANDARD = _BUSINESS_BASIC + r"|Microsoft 365 Business Basic|Microsoft 365 Apps for Business"
_BUSINESS_PREMIUM = (_BUSINESS_STANDARD + "|" + _M365_F1 + r"|Microsoft 365 Business Standard|Defender for Business"
                     r"|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving")
_O365_E1 = r"Exchange Online \(Plan 1\)|Exchange Online Kiosk|SharePoint Online \(Plan 1\)|Office 365 F3\b"
_O365_E3 = (r"Office 365 E1\b|Office 365 F3|Microsoft 365 Apps|Exchange Online \(Plan [12]\)|Exchange Online Kiosk"
            r"|SharePoint Online \(Plan [12]\)|Defender for Office 365 \(Plan 1\)|Exchange Online Archiving"
            r"|Microsoft 365 Business (Basic|Standard)")
_M365_E3 = (_O365_E3 + r"|Office 365 E3\b|Microsoft 365 F[13]\b|Microsoft 365 Business Premium|Defender for Business"
            r"|Entra ID P1|Azure Active Directory Premium P1"
            r"|Enterprise Mobility \+ Security E3|Intune Plan 1|^(Microsoft )?Intune$|Windows 1\d(/11)? Enterprise E3"
            r"|Windows Enterprise E3|Azure Information Protection Plan 1|Defender for Endpoint P1|Intune Plan 2"
            r"|Intune Advanced Analytics|Remote Help")
_O365_E5 = _O365_E3 + r"|Office 365 E3\b|Defender for Office 365|Teams Phone Standard|Audio Conferencing|Power BI Pro"
_M365_E5 = (_M365_E3 + "|" + _O365_E5 + r"|Office 365 E5\b|Microsoft 365 E3\b|Entra ID P2"
            r"|Azure Active Directory Premium P2|Enterprise Mobility \+ Security E5|Defender for (Endpoint|Identity|Cloud Apps)"
            r"|Cloud App Security|Azure Information Protection Premium P2|Office 365 Advanced Compliance"
            r"|Defender Suite|Purview Suite|Intune Suite|Endpoint Privilege Management|Cloud PKI"
            r"|Microsoft 365 E5 (Security|Compliance)|Windows 1\d(/11)? Enterprise E5|Windows Enterprise E5")
SUITE_COVERS = {
    "Office 365 F3": _O365_F3,
    "Microsoft 365 F1": _M365_F1,
    "Microsoft 365 F3": _M365_F3,
    "Microsoft 365 Business Basic": _BUSINESS_BASIC,
    "Microsoft 365 Business Standard": _BUSINESS_STANDARD,
    "Microsoft 365 Business Premium": _BUSINESS_PREMIUM,
    "Office 365 E1": _O365_E1,
    "Office 365 E3": _O365_E3,
    "Microsoft 365 E3": _M365_E3,
    "Office 365 E5": _O365_E5,
    "Microsoft 365 E5": _M365_E5,
    "Microsoft 365 E7": _M365_E5 + r"|Microsoft 365 E5\b|^Microsoft 365 Copilot$|Entra Suite|^Agent 365$"
                                  r"|Entra ID Governance|Entra (Private|Internet) Access",
}

# Within a product line, a higher plan includes a lower one: a user holding both pays twice. Pairs of (pattern for the
# plan that includes, pattern for the plans it includes), over product names. No suite includes Visio or Project
# plans, so these are the only consolidation for them.
LICENSE_INCLUDES = [
    (r"^Visio Plan 2", r"^Visio Plan 1"),
    (r"^Project Online Premium|^Project Plan 5|^Planner and Project Plan 5",
     r"^Planner and Project Plan 3|^Project Plan 3|^Planner Plan 1|^Project Plan 1|^Project Online Essentials"
     r"|^Project Online Professional|^Project for Office 365"),
    (r"^Planner and Project Plan 3|^Project Plan 3|^Project Online Professional",
     r"^Planner Plan 1|^Project Plan 1|^Project Online Essentials"),
    (r"^Power BI Premium Per User", r"^Power BI Pro"),
    (r"^Power Automate Premium", r"^Power Automate per user"),
    (r"Entra ID P2|Azure Active Directory Premium P2", r"Entra ID P1|Azure Active Directory Premium P1"),
    (r"Enterprise Mobility \+ Security E5", r"Enterprise Mobility \+ Security E3|Entra ID P[12]|Azure Active Directory Premium P[12]"
                                           r"|^Intune$|Intune Plan 1|Azure Information Protection"),
    (r"Enterprise Mobility \+ Security E3", r"Entra ID P1|Azure Active Directory Premium P1|^Intune$|Intune Plan 1"
                                           r"|Azure Information Protection Plan 1"),
    (r"Defender for Office 365 \(Plan 2\)", r"Defender for Office 365 \(Plan 1\)"),
    (r"^Microsoft Defender for Endpoint$|Defender for Endpoint P2", r"Defender for Endpoint P1"),
    (r"Exchange Online \(Plan 2\)", r"Exchange Online \(Plan 1\)|Exchange Online Kiosk"),
    (r"^Microsoft Entra Suite$", r"Entra ID Governance|Entra (Private|Internet) Access"),
    (r"Microsoft 365 Apps for Enterprise", r"Microsoft 365 Apps for Business"),
    (r"Windows 1\d/11 Enterprise E5", r"Windows 1\d/11 Enterprise E3"),
    (r"Intune Suite", r"Intune Advanced Analytics|Remote Help|Endpoint Privilege Management|Cloud PKI"),
    (r"Defender Suite|Microsoft 365 E5 Security", r"Defender for (Office 365|Endpoint|Identity|Cloud Apps)|Cloud App Security"),
    (r"Purview Suite|Microsoft 365 E5 Compliance", r"Information Protection|Office 365 Advanced Compliance"),
    (r"F5 Security \+ Compliance", r"F5 Security Add-on|F5 Compliance Add-on"),
    (r"F5 Security", r"Defender for (Office 365|Endpoint|Identity|Cloud Apps)|Cloud App Security|Entra ID P2"
                     r"|Azure Active Directory Premium P2"),
    (r"F5 Security \+ Compliance|F5 Compliance", r"Information Protection|Office 365 Advanced Compliance"),
]

# List prices (RRP): US dollars per user per month on an annual commitment, as checked on 2026-12-17. Used to cost the
# consolidation options and value the high-water marks when no price of your own is given. Each is (pattern over the
# product name, price, source). A product with no match has no list price and is reported as missing.
PRICE_SOURCES = {
    "ms": "Microsoft, Microsoft 365 pricing and packaging updates, July 2026: "
          "https://www.microsoft.com/en-us/licensing/news/2026-m365-packaging-pricing-updates",
    "e7": "Microsoft, Microsoft 365 E7 and Agent 365 generally available, May 2026: "
          "https://techcommunity.microsoft.com/blog/microsoft_365blog/microsoft-365-e7-and-agent-365-are-now-generally-available/4516295",
    "visio": "Microsoft, Visio plans and pricing: https://products.office.com/en/visio/microsoft-visio-plans-and-pricing-compare-visio-options",
    "survey": "Third-party price surveys, November-December 2026, not confirmed on a Microsoft page: verify before use",
}
_NT = r" (EEA )?\(no Teams\)$"
LIST_PRICES = [
    (r"^Microsoft 365 E7$", 99.00, "e7"),
    (r"^Microsoft 365 E5$", 60.00, "ms"), (r"^Microsoft 365 E5" + _NT, 51.45, "ms"),
    (r"^Microsoft 365 E3$", 39.00, "ms"), (r"^Microsoft 365 E3" + _NT, 30.45, "ms"),
    (r"^Office 365 E5$", 41.00, "ms"), (r"^Office 365 E5" + _NT, 32.45, "ms"),
    (r"^Office 365 E3$", 26.00, "ms"), (r"^Office 365 E3" + _NT, 17.45, "ms"),
    (r"^Office 365 E1$", 10.00, "ms"), (r"^Office 365 E1" + _NT, 6.79, "ms"),
    (r"^Microsoft 365 F3$", 10.00, "ms"), (r"^Microsoft 365 F3" + _NT, 8.93, "ms"),
    (r"^Microsoft 365 F1$", 3.00, "ms"), (r"^Microsoft 365 F1" + _NT, 2.50, "ms"),
    (r"^Microsoft 365 Business Basic$", 7.00, "ms"), (r"^Microsoft 365 Business Basic" + _NT, 5.40, "ms"),
    (r"^Microsoft 365 Business Standard$", 14.00, "ms"), (r"^Microsoft 365 Business Standard" + _NT, 10.79, "ms"),
    (r"^Microsoft 365 Business Premium$", 22.00, "ms"), (r"^Microsoft 365 Business Premium" + _NT, 18.79, "ms"),
    (r"^Microsoft 365 E5 Security$|Defender Suite$", 12.00, "ms"),
    (r"^Microsoft 365 E5 Compliance$|Purview Suite$", 12.00, "ms"),
    (r"^Windows 1\d/11 Enterprise E3$", 7.63, "ms"), (r"^Windows 1\d/11 Enterprise E5$", 12.81, "ms"),
    (r"^Microsoft 365 Apps for Enterprise$", 14.00, "ms"), (r"^Microsoft 365 Apps for Business$", 10.00, "ms"),
    (r"^Enterprise Mobility \+ Security E3$", 12.00, "ms"), (r"^Enterprise Mobility \+ Security E5$", 18.00, "ms"),
    (r"^Microsoft Entra ID P1$", 7.00, "ms"), (r"^Microsoft Entra ID P2$", 10.00, "ms"),
    (r"^Microsoft Entra Suite$", 12.00, "survey"), (r"^Microsoft Entra ID Governance$", 7.00, "survey"),
    (r"^Microsoft Copilot for Microsoft 365$|^Microsoft 365 Copilot$", 30.00, "survey"),
    (r"^(Microsoft )?Agent 365$", 15.00, "e7"),
    (r"^Power BI Pro$", 14.00, "survey"), (r"^Power BI Premium Per User$", 24.00, "survey"),
    (r"^Power Apps Premium$", 20.00, "survey"), (r"^Power Automate Premium$", 15.00, "survey"),
    (r"^Visio Plan 1$", 5.00, "visio"), (r"^Visio Plan 2$", 15.00, "visio"),
    (r"^Planner Plan 1$", 10.00, "survey"), (r"^Planner and Project Plan 3$", 30.00, "survey"),
    (r"^Project Online Premium$|^Planner and Project Plan 5$|^Project Plan 5$", 55.00, "survey"),
    (r"^Microsoft Teams Premium", 10.00, "survey"), (r"^Microsoft Teams Phone Standard$", 10.00, "survey"),
]
assert all(src in PRICE_SOURCES for _, _, src in LIST_PRICES)

# Consolidation: the suites each suite (or no suite) can move up to. The script offers a move when the bigger suite
# would replace at least one licence the user pays for separately, judged by SUITE_COVERS above.
SUITE_UPGRADES = {
    "No suite": ["Microsoft 365 E3", "Microsoft 365 E5"],
    "Microsoft 365 F1": ["Microsoft 365 F3", "Microsoft 365 E3"],
    "Office 365 F3": ["Microsoft 365 F3", "Microsoft 365 E3"],
    "Microsoft 365 F3": ["Microsoft 365 E3"],
    "Microsoft 365 Business Basic": ["Microsoft 365 Business Standard", "Microsoft 365 Business Premium", "Microsoft 365 E3"],
    "Microsoft 365 Business Standard": ["Microsoft 365 Business Premium", "Microsoft 365 E3"],
    "Microsoft 365 Business Premium": ["Microsoft 365 E3", "Microsoft 365 E5"],
    "Office 365 E1": ["Office 365 E3", "Microsoft 365 E3", "Microsoft 365 E5"],
    "Office 365 E3": ["Microsoft 365 E3", "Office 365 E5", "Microsoft 365 E5", "Microsoft 365 E7"],
    "Microsoft 365 E3": ["Microsoft 365 E5", "Microsoft 365 E7"],
    "Office 365 E5": ["Microsoft 365 E5", "Microsoft 365 E7"],
    "Microsoft 365 E5": ["Microsoft 365 E7"],
}
# What a move to each suite brings that the user may not have today, in a line, for the consolidation options.
SUITE_ADDS = {
    "Microsoft 365 F3": "An Exchange Online Kiosk mailbox (2 GB), the Office web and mobile apps, Windows Enterprise E3",
    "Microsoft 365 Business Standard": "Desktop Office apps (Microsoft 365 Apps for business), webinars, Bookings",
    "Microsoft 365 Business Premium": "Entra ID P1, Intune Plan 1, Defender for Business, Defender for Office 365 P1, "
                                      "Purview Information Protection P1 (300 users at most)",
    "Office 365 E3": "Exchange Online Plan 2, SharePoint Plan 2, Microsoft 365 Apps",
    "Microsoft 365 E3": "Entra ID P1, Intune Plan 1, Windows Enterprise E3, Defender for Endpoint P1, Purview Information Protection P1",
    "Office 365 E5": "Defender for Office 365 P2, Teams Phone, Audio Conferencing, Power BI Pro, Purview eDiscovery Premium",
    "Microsoft 365 E5": "Entra ID P2, Defender XDR (Endpoint P2, Office 365 P2, Identity, Cloud Apps), Purview E5 compliance, "
                        "Windows Enterprise E5, Power BI Pro, Teams Phone and Audio Conferencing",
    "Microsoft 365 E7": "Microsoft 365 Copilot, Entra Suite (ID Governance, Private Access, Internet Access), Agent 365",
}
assert all(t in SUITE_COVERS for ts in SUITE_UPGRADES.values() for t in ts)
assert all(t in SUITE_ADDS for ts in SUITE_UPGRADES.values() for t in ts)

for pattern in [r for *_, r in RULES] + [x for pair in LICENSE_INCLUDES for x in pair] + [r for r, _, _ in LIST_PRICES]:
    re.compile(pattern)  # fail the build on a bad pattern, not the script or the query

# ---------------------------------------------------------------------------
# The licence history: one row for each time a user gained or lost a licence
# ---------------------------------------------------------------------------

# Every user licence change in the time range. A licence change is an audit event (Update user, Change user license,
# and the group-based licensing service's own updates) whose target has an AssignedLicense property; its old and new
# values list every SKU the user held before and after, so each event gives a row for each of them, changed or not.
# Deleting a user frees their licences and restoring them takes the licences back, without an AssignedLicense change,
# so deletions and restores are added for every SKU the user is known to have held from a change in the range.
#
# The scan walks each user's events for each SKU in order and keeps whether they hold it, so an event that repeats
# a change already counted (a direct and a group-based assignment of the same licence) adds nothing. Delta is +1
# when the user gained the SKU and -1 when they lost it.
LICENSE_EVENTS = r"""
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
"""

# For the script: each SKU's running total for each day with a change, relative to the start of the time range.
# Changes at the same moment are netted first, so a licence swapped between two users does not make a peak. Days are
# text, so the result reads the same from the API and from a CSV exported in the portal (which localises datetimes).
HISTORY = LICENSE_EVENTS + """licenseDeltas
| summarize Delta = sum(Delta), SkuName = take_any(SkuName) by TimeGenerated, SkuId
| sort by SkuId asc, TimeGenerated asc
| extend Rel = row_cumsum(Delta, SkuId != prev(SkuId))
| summarize arg_max(TimeGenerated, Rel), MaxRel = max(Rel), MinRel = min(Rel), Added = sumif(Delta, Delta > 0),
    Removed = -sumif(Delta, Delta < 0), SkuName = take_any(SkuName) by SkuId, Day = startofday(TimeGenerated)
| order by SkuId asc, Day asc
| project SkuId, SkuName, Day = format_datetime(Day, 'yyyy-MM-dd'), EndRel = Rel, MaxRel, MinRel, Added, Removed"""

# For the script: how much history there is, and how many deleted users it cannot account for.
HISTORY_META = LICENSE_EVENTS + """print Earliest = format_datetime(toscalar(auditWindow | summarize min(TimeGenerated)), 'yyyy-MM-dd'),
    Latest = format_datetime(toscalar(auditWindow | summarize max(TimeGenerated)), 'yyyy-MM-dd'),
    LicenseChanges = toscalar(licenseDeltas | count),
    DeletedWithoutHistory = toscalar(lifecycle | where Kind == 'delete'
        | join kind=leftanti (licenseRows | distinct UserId) on UserId | summarize dcount(UserId))"""


def _kql_str(s):
    return "'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'"


def _kql_regex(pattern):
    assert "'" not in pattern
    return "@'" + pattern + "'"


# The workbook names and classifies each SKU from its part number with the same table and rules as the script.
_names = ",\n    ".join(f"SkuName =~ {_kql_str(k)}, {_kql_str(v)}" for k, v in PRODUCT_NAMES.items())
_cats = ",\n    ".join(f"k matches regex {_kql_regex(r)}, {_kql_str(c)}" for c, _, _, r in RULES)
_fams = ",\n    ".join(f"k matches regex {_kql_regex(r)}, {_kql_str(f) if f else 'Product'}" for _, f, _, r in RULES)
CLASSIFY = f"""
| extend Product = case({_names},
    isnotempty(SkuName), SkuName, SkuId)
| extend k = strcat(Product, ' ', SkuName)
| extend Category = case({_cats},
    {_kql_str(OTHER)}),
  Family = case({_fams},
    Product)
| project-away k"""

CHANGES = LICENSE_EVENTS + "licenseDeltas" + CLASSIFY + """
| extend Change = iff(Delta > 0, 'Assigned', 'Removed')"""

# ---------------------------------------------------------------------------
# Panels
# ---------------------------------------------------------------------------

TILES_Q = CHANGES + """
| summarize Assigned = countif(Delta > 0), Removed = countif(Delta < 0), Net = sum(Delta),
    People = dcount(UserId) by Group = case(Category == 'Suite', 'Suites (E3, E5, E7…)', Category == 'Copilot and agents',
    'Copilot and agents', Category == 'Power Platform', 'Power Platform', 'All other licences')
| union (datatable(Group: string)['Suites (E3, E5, E7…)', 'Copilot and agents', 'Power Platform', 'All other licences']
    | extend Assigned = 0, Removed = 0, Net = 0, People = 0)
| summarize Assigned = sum(Assigned), Removed = sum(Removed), Net = sum(Net), People = sum(People) by Group
| project Signal = strcat(Group, ': net change'), Value = Net,
    Detail = strcat('+', Assigned, ' assigned · −', Removed, ' removed · ', People, ' people'), State = 'Available',
    Order = case(Group startswith 'Suites', 0, Group startswith 'Copilot', 1, Group startswith 'Power', 2, 3)
| order by Order asc
| project-away Order"""

UNKNOWN_DELETES_TILE_Q = LICENSE_EVENTS + """lifecycle
| where Kind == 'delete'
| join kind=leftanti (licenseRows | distinct UserId) on UserId
| summarize Users = dcount(UserId)
| project Signal = 'Deleted users with unknown licences', Value = Users,
    Detail = iff(Users == 0, 'every deletion is accounted for', 'their licences before deletion are not counted'),
    State = iff(Users > 0, 'Degraded', 'Available')"""

WEEKLY_Q = CHANGES + """
| summarize Net = sum(Delta) by Week = startofweek(TimeGenerated), Category"""

RUNNING_SUITES_Q = CHANGES + """
| where Category in ('Suite', 'Copilot and agents')
| summarize Delta = sum(Delta) by Day = startofday(TimeGenerated), Family
| sort by Family asc, Day asc
| extend ChangeSinceStart = row_cumsum(Delta, Family != prev(Family))
| project Day, Family, ChangeSinceStart"""

BY_PRODUCT_Q = CHANGES + """
| summarize Delta = sum(Delta), Assigned = countif(Delta > 0), Removed = countif(Delta < 0), People = dcount(UserId),
    LastChange = max(TimeGenerated) by TimeGenerated, Category, Family, Product, SkuName
| sort by Product asc, TimeGenerated asc
| extend Rel = row_cumsum(Delta, Product != prev(Product))
| summarize Assigned = sum(Assigned), Removed = sum(Removed), Net = sum(Delta), Highest = max(Rel), Lowest = min(Rel),
    LastChange = max(LastChange) by Category, Family, Product, PartNumber = SkuName
| extend Highest = max_of(Highest, 0), Lowest = min_of(Lowest, 0)
| order by Category asc, Family asc, Product asc"""

MONTHLY_Q = CHANGES + """
| summarize Net = sum(Delta) by Category, Product, Month = format_datetime(startofmonth(TimeGenerated), 'yyyy-MM')
| evaluate pivot(Month, sum(Net), Category, Product)
| order by Category asc, Product asc"""

SUITE_MOVES_Q = CHANGES + """
| where Category == 'Suite'
| summarize From = take_anyif(Family, Delta < 0), To = take_anyif(Family, Delta > 0) by UserId, Day = startofday(TimeGenerated)
| where isnotempty(From) and isnotempty(To) and From != To
| summarize People = count(), First = min(Day), Last = max(Day) by From, To
| order by People desc"""

SUITE_MOVES_MONTH_Q = CHANGES + """
| where Category == 'Suite'
| summarize From = take_anyif(Family, Delta < 0), To = take_anyif(Family, Delta > 0) by UserId, Day = startofday(TimeGenerated)
| where isnotempty(From) and isnotempty(To) and From != To
| summarize People = count() by Month = startofmonth(Day), Move = strcat(From, ' → ', To)"""

ADDON_PEOPLE_Q = CHANGES + """
| where Category in ('Copilot and agents', 'Power Platform')
| summarize Assigned = countif(Delta > 0), Removed = countif(Delta < 0), Net = sum(Delta), People = dcount(UserId),
    Assigners = strcat_array(make_set(Actor, 5), ', ') by Category, Family, Product
| order by Category asc, Net desc"""

ADDON_CHANGES_Q = CHANGES + """
| where Category in ('Copilot and agents', 'Power Platform')
| project TimeGenerated, User, Change, Product, Category, Actor, Operation = OperationName
| order by TimeGenerated desc
| take 2000"""

ASSIGNERS_Q = CHANGES + """
| summarize Changes = count(), Assigned = countif(Delta > 0), Removed = countif(Delta < 0), People = dcount(UserId),
    Products = strcat_array(make_set(Product, 8), ', ') by Actor
| order by Changes desc"""

ALL_CHANGES_Q = CHANGES + """
| project TimeGenerated, User, Change, Product, Category, Family, PartNumber = SkuName, Actor, Operation = OperationName
| order by TimeGenerated desc
| take 5000"""

UNKNOWN_DELETES_Q = LICENSE_EVENTS + """lifecycle
| where Kind == 'delete'
| join kind=leftanti (licenseRows | distinct UserId) on UserId
| project TimeGenerated, User, UserId, Actor
| order by TimeGenerated desc"""

CHANGE_FMT = status_fmt("Change", good=["Assigned"], neutral=["Removed"])

HOW_IT_WORKS = """\
The audit log records **changes**, not totals, so every number here is relative to the start of the time range:
*Highest* is how far a product rose above where it started, *Lowest* how far it fell below. For absolute counts and
12-month high-water marks for a renegotiation, run `scripts/m365-licensing/Get-M365LicensePosition.ps1`, which
anchors this same history to today's counts from Microsoft Graph. Set the time range to the period the workspace
keeps `AuditLogs` for: changes older than that are not counted."""


def global_params():
    return params(f"{P}-params", [
        subscription_param(P),
        time_param(P, 365 * DAY_MS, [d * DAY_MS for d in (30, 90, 180, 365)],
                   "The period to show licence changes for. Keep it within the workspace's AuditLogs retention."),
        workspace_param(P, "The workspace that receives the Entra ID audit log (often the Sentinel workspace).",
                        required=True),
        {"id": gid(f"{P}-param-selectedTab"), "version": "KqlParameterItem/1.0", "name": "selectedTab", "type": 1,
         "value": "overview", "isHiddenWhenLocked": True},
    ])


def tabs():
    return {"type": 11, "content": {"version": "LinkItem/1.0", "style": "tabs", "links": [
        {"id": gid(f"{P}-tab-" + key), "cellValue": "selectedTab", "linkTarget": "parameter",
         "linkLabel": label, "subTarget": key, "style": "link"} for key, label in TABS
    ]}, "name": f"{P}-tabs"}


TILES = big_number_tiles("Signal", "State", "Value", "Detail")


def overview_tab():
    return group(f"{P}-tab-overview", [
        text(f"{P}-how", HOW_IT_WORKS, "info"),
        la(f"{P}-tiles", "", TILES_Q, vis="tiles", tiles=TILES),
        la(f"{P}-tile-deletes", "", UNKNOWN_DELETES_TILE_Q, vis="tiles", tiles=TILES, fixed_px=ONE_TILE),
        la(f"{P}-weekly", "Net licence change per week by category", WEEKLY_Q, vis="barchart", width=50,
           no_data="No licence changes in the time range."),
        la(f"{P}-running", "Suites and Copilot: change since the start of the time range", RUNNING_SUITES_Q,
           vis="timechart", width=50, no_data="No suite or Copilot licence changes in the time range."),
    ], tab="overview")


def products_tab():
    return group(f"{P}-tab-products", [
        la(f"{P}-by-product", "Movement by product", BY_PRODUCT_Q,
           labels={"PartNumber": "Part number", "Highest": "Highest above start", "Lowest": "Lowest below start",
                   "LastChange": "Last change"},
           no_data="No licence changes in the time range."),
        la(f"{P}-monthly", "Net change by month", MONTHLY_Q, no_data="No licence changes in the time range."),
        text(f"{P}-products-note", "*Highest above start* is the most the product's assigned count rose above "
             "its count at the start of the time range; add that starting count (the script's *Start* column) for "
             "the high-water mark. Changes at the same moment are netted first, so a licence moved from one person "
             "to another does not show as a peak.", "info"),
    ], tab="products")


def suites_tab():
    return group(f"{P}-tab-suites", [
        la(f"{P}-moves", "People moved from one suite to another", SUITE_MOVES_Q, width=50,
           labels={"First": "First move", "Last": "Last move"},
           no_data="Nobody moved between suites in the time range."),
        la(f"{P}-moves-month", "Suite moves per month", SUITE_MOVES_MONTH_Q, vis="barchart", width=50,
           no_data="Nobody moved between suites in the time range."),
        text(f"{P}-moves-note", "A *move* is one suite removed and another assigned to the same person on the "
             "same day, for example Office 365 E3 to Microsoft 365 E5. Moves to Microsoft 365 E7 replace E5 "
             "and a separate Microsoft 365 Copilot licence, so expect Copilot removals on the same days.", "info"),
    ], tab="suites")


def addons_tab():
    return group(f"{P}-tab-addons", [
        la(f"{P}-addon-products", "Copilot, agent and Power Platform licences", ADDON_PEOPLE_Q,
           labels={"Assigners": "Assigned by"},
           no_data="No Copilot or Power Platform licence changes in the time range."),
        la(f"{P}-addon-changes", "Every Copilot, agent and Power Platform licence change", ADDON_CHANGES_Q,
           formatters=[CHANGE_FMT], labels={"TimeGenerated": "Changed"},
           no_data="No Copilot or Power Platform licence changes in the time range."),
        text(f"{P}-addon-note", "Free, trial and developer plans (Power Automate Free, Power Apps for Developer, "
             "Fabric free, trials) are under *Free, trial or no-cost*, not here. Copilot Studio is counted with "
             "Power Platform. Capacity licences bought for the tenant rather than a user (Power Apps per app, "
             "Copilot Studio messages, Dataverse capacity) are never assigned to users, so they do not appear.",
             "info"),
    ], tab="addons")


def changes_tab():
    return group(f"{P}-tab-changes", [
        la(f"{P}-assigners", "Who assigns licences", ASSIGNERS_Q,
           no_data="No licence changes in the time range."),
        la(f"{P}-all", "Every licence change (latest 5,000)", ALL_CHANGES_Q, formatters=[CHANGE_FMT],
           labels={"TimeGenerated": "Changed", "PartNumber": "Part number"},
           no_data="No licence changes in the time range."),
        la(f"{P}-unknown-deletes", "Deleted users with no licence change in the time range", UNKNOWN_DELETES_Q,
           labels={"TimeGenerated": "Deleted", "UserId": "User id"},
           no_data="Every user deleted in the time range had a licence change before it."),
        text(f"{P}-changes-note", "Group-based licensing makes its changes as the licensing service, so *Actor* "
             "names that service rather than the person who changed the group. A deleted user frees their "
             "licences, and the audit log does not say which they held, so a user deleted with licences assigned "
             "before the time range is not counted before the deletion. Each such user can understate the counts "
             "before their deletion by one for each licence they held.", "info"),
    ], tab="changes")


def workbook():
    return notebook([
        text(f"{P}-header", "# Microsoft 365 licensing\n"
             "How have user licences moved? Licences assigned and removed by product, how far each rose and fell, "
             "people moving between suites (E3, E5, E7), and Copilot and Power Platform licences, from the Entra "
             "ID audit log."),
        global_params(),
        text(f"{P}-la-hint", "Select the **Log Analytics workspace** that receives the Entra ID audit log.",
             "warning", visible_when=WORKSPACE_UNSET),
        tabs(),
        overview_tab(),
        products_tab(),
        suites_tab(),
        addons_tab(),
        changes_tab(),
    ])


# ---------------------------------------------------------------------------
# The script's generated block
# ---------------------------------------------------------------------------

BEGIN = "# <generated by src/build_licensing.py: edit the generator, not this block>"
END = "# </generated>"


def _ps_str(s):
    return "'" + s.replace("'", "''") + "'"


def _ps_here(name, body):
    body = body.strip("\n")
    assert "\n'@" not in body
    return f"$Script:{name} = @'\n{body}\n'@"


def script_block():
    names = "\n".join(f"    {_ps_str(k)} = {_ps_str(v)}" for k, v in PRODUCT_NAMES.items())
    rules = "\n".join(f"    [pscustomobject]@{{ Category = {_ps_str(c)}; Family = {_ps_str(f)}; Tier = {_ps_str(t)}; "
                      f"Pattern = {_ps_str(r)} }}" for c, f, t, r in RULES)
    covers = "\n".join(f"    {_ps_str(k)} = {_ps_str(v)}" for k, v in SUITE_COVERS.items())
    upgrades = "\n".join(f"    {_ps_str(k)} = @({', '.join(_ps_str(t) for t in v)})" for k, v in SUITE_UPGRADES.items())
    adds = "\n".join(f"    {_ps_str(k)} = {_ps_str(v)}" for k, v in SUITE_ADDS.items())
    includes = "\n".join(f"    [pscustomobject]@{{ Includer = {_ps_str(a)}; Included = {_ps_str(b)} }}" for a, b in LICENSE_INCLUDES)
    prices = "\n".join(f"    [pscustomobject]@{{ Pattern = {_ps_str(r)}; Price = [decimal]'{v:.2f}'; Source = {_ps_str(src)} }}"
                       for r, v, src in LIST_PRICES)
    sources = "\n".join(f"    {_ps_str(k)} = {_ps_str(v)}" for k, v in PRICE_SOURCES.items())
    return "\n".join([
        BEGIN,
        _ps_here("HistoryKql", HISTORY),
        _ps_here("HistoryMetaKql", HISTORY_META),
        f"$Script:ProductNames = @{{\n{names}\n}}",
        f"$Script:ProductRules = @(\n{rules}\n)",
        f"$Script:OtherCategory = {_ps_str(OTHER)}",
        f"$Script:SuiteCovers = [ordered]@{{\n{covers}\n}}",
        f"$Script:SuiteUpgrades = [ordered]@{{\n{upgrades}\n}}",
        f"$Script:SuiteAdds = [ordered]@{{\n{adds}\n}}",
        f"$Script:LicenseIncludes = @(\n{includes}\n)",
        f"$Script:ListPrices = @(\n{prices}\n)",
        f"$Script:PriceSources = [ordered]@{{\n{sources}\n}}",
        "$Script:ListPricesCheckedOn = '2026-12-17'",
        END,
    ])


def write_script_block():
    block = script_block()
    # Windows PowerShell 5.1 reads a UTF-8 file without a byte order mark as ANSI, so the script stays ASCII.
    assert block.isascii(), "the script's generated block must be ASCII"
    src = SCRIPT.read_text(encoding="utf-8")
    start, end = src.index(BEGIN), src.index(END) + len(END)
    new = src[:start] + block + src[end:]
    if new != src:
        SCRIPT.write_text(new, encoding="utf-8", newline="\n")
    print(f"Wrote {SCRIPT}")


def main():
    write_workbook(OUT, workbook())
    write_script_block()


if __name__ == "__main__":
    main()
