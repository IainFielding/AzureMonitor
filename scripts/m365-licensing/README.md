# Microsoft 365 licence position

[Get-M365LicensePosition.ps1](Get-M365LicensePosition.ps1) builds the licence position for a renegotiation with
Microsoft:

- the **12-month high-water mark** of every user licence (the most assigned at the end of any day), with its date,
  the peak for each month, and the count at the start of the year and today;
- the same for each **product family and suite**, so all the variants of E3 (with and without Teams, Office 365 and
  Microsoft 365) are counted together, day by day;
- **Copilot and Power Platform**: Microsoft 365 Copilot, Agent 365, other Copilots, Power Apps, Power Automate,
  Power BI and Copilot Studio, each with its own high-water mark;
- **standalone licences** (Entra ID P1 and P2, Entra ID Governance, Defender, Purview, Intune, EMS, Teams Phone,
  Visio, Project, Windows and the rest), each with its own high-water mark, grouped as Identity (Entra), Security
  (Defender), Compliance (Purview) and Device management, and with which suites their holders are on;
- **Office extras**: Visio Plan 1 and 2, Planner Plan 1, Planner and Project Plan 3, Project Plan 5, kept as their
  own category, *Project and Visio*;
- **list prices**: what each SKU and family costs a year at Microsoft's US list price (the RRP), for what is bought,
  what is assigned and at the high-water mark, as the baseline to negotiate down from;
- **consolidation options**: for each combination of licences, whether keeping the suite and dropping what it or
  another licence already includes (Visio Plan 1 alongside Plan 2, Power BI Pro alongside Premium Per User, Planner
  Plan 1 alongside Project Plan 3), or moving up a suite (Microsoft 365 F1 to F3, Business Basic to Standard or Premium, any suite to Microsoft
  365 E3, E5 or E7), would replace licences bought separately (for example Microsoft 365 E3 + Power BI Pro to E5), and what each option costs per user and per year;
- **bundles**: users grouped by suite and add-ons (Microsoft 365 E5 + Copilot, E3 + E5 Security + E5 Compliance, and so
  on), and who could move to a bundle: E5 + Copilot to **E7** (Microsoft 365 E7 is E5, Microsoft 365 Copilot, Entra
  Suite and Agent 365), E3 with both E5 add-ons to **E5**, F3 with the separate F5 Security and F5 Compliance add-ons to the combined
  F5 Security + Compliance add-on;
- **waste**: licences a user's suite already includes, users with two suites, disabled accounts and users who have not
  signed in for 90 days (optionally, Copilot licences not used in 90 days);
- **subscriptions**: quantity, status, start and next renewal for each one, for co-terming.

It only reads. Nothing in the tenant is changed.

## How it works

Microsoft Graph has today's counts, bought and assigned, but no history of them. The Entra ID audit log records every
licence change, and Log Analytics keeps it as long as the workspace's retention allows. The script reads a year of
changes and replays them backwards from today's counts, which gives the number assigned on every day of the year.

The history query, the product names and the classification rules are generated from
[src/build_licensing.py](../../src/build_licensing.py), which also builds the
[Microsoft 365 licensing workbook](../../workbook/m365-licensing.workbook.json) from the same definitions. Edit them
there and run `python src/build_licensing.py`; the block between the generated markers in the script is overwritten.

## What it needs

- **Windows PowerShell 5.1 or PowerShell 7**, with `Microsoft.Graph.Authentication`, and `Az.Accounts` to query Log
  Analytics directly. `ImportExcel` is optional: with it the script also writes one Excel workbook.

  ```powershell
  Install-Module Microsoft.Graph.Authentication, Az.Accounts, ImportExcel -Scope CurrentUser
  ```

- **Graph permissions**, consented for the account that runs it: `Directory.Read.All`; `AuditLog.Read.All` for last
  sign-in (needs Entra ID P1; without it inactive users are not reported); `Reports.Read.All` only with
  `-IncludeCopilotUsage`. A Global Reader can run it once an admin has consented to these for Microsoft Graph
  Command Line Tools.
- **Log Analytics Reader** on the workspace that receives the Entra ID audit log, with `AuditLogs` kept for at least
  12 months. Check with `AuditLogs | summarize min(TimeGenerated)`.

## Running it

The script is a single file: copy it to a machine that can reach the tenant.

**With access to the workspace** (the workspace id is on its Overview page):

```powershell
.\Get-M365LicensePosition.ps1 -WorkspaceId <workspace-id> -TenantId <tenant-id>
```

**Without Az PowerShell**, run the query in the portal instead:

```powershell
.\Get-M365LicensePosition.ps1 -ExportQuery
# In the portal: the workspace > Logs > KQL mode, time range "Set in query".
# Run history.kql and history-meta.kql, and export each with Export > CSV (all columns). Then:
.\Get-M365LicensePosition.ps1 -HistoryCsv .\history.csv -HistoryMetaCsv .\history-meta.csv
```

Costs use list prices until you give your own. The first run writes `PriceList.csv`: one row per product, with
`ListPricePerUserMonth` and `ListPriceSource`. Put your negotiated monthly price per user in
`YourPricePerUserMonth` (leave it empty to keep the list price) and run again:

```powershell
.\Get-M365LicensePosition.ps1 -WorkspaceId <workspace-id> -PriceListCsv .\PriceList.csv
```

Other options: `-Months` (default 12), `-InactiveDays` (default 90), `-IncludeUserDetail` (a row per licensed user;
off by default, because it is personal data the negotiation does not need), `-IncludeCopilotUsage`, `-SkipHistory`
(today only), `-OutputFolder`. `Get-Help .\Get-M365LicensePosition.ps1 -Full` describes them all.

The history query reads a year of the audit log and takes a few minutes on a large tenant.

## The output

| File | For |
|---|---|
| `Summary.csv` | The tenant, the window, how far back the audit log really goes, and the caveats below |
| `Families.csv` | **Start here.** Suites, Copilot, Power Platform, standalone licences and the rest by family: bought now, assigned now, high-water mark and date, monthly peaks, for each licence that is not a suite which suites its holders are on (`HeldBySuite`), and the list value a year bought, assigned and at the high-water mark |
| `Skus.csv` | The same for each SKU, with the lowest point, licences assigned and removed in the year, a check column, and the list price per user per month with its source |
| `Monthly.csv` | One row per SKU per month (peak, end of month, lowest), for a pivot table or a chart |
| `Bundles.csv` | Users by their exact combination of licences (suite, then every other paid licence), with how many are disabled or inactive |
| `Consolidation.csv` | For each combination: each option (keep the suite and drop what it includes, or move up a suite), what it replaces, what is still needed, what it adds, users, the cost a year before and after, the change per year and per user per month, whether it is at list or your prices (`PricedAt`), and any product with no price (`PricesMissing`). Savings sort first |
| `PriceList.csv` | Every paid licence held and every suite an option could move to, with its list price and source: add your prices in `YourPricePerUserMonth` and pass it back with `-PriceListCsv` |
| `Findings.csv` | E7 and E5 candidates, licences paid for twice, two suites, disabled and inactive users, by department |
| `Subscriptions.csv` | Each subscription with quantity, status, start, next renewal or expiry and whether it is a trial |
| `TenantSkus.csv` | Capacity bought for the tenant rather than users (Dataverse capacity, Power Apps per app and so on) |
| `Users.csv` | Only with `-IncludeUserDetail` |
| `M365LicensePosition.xlsx` | All of the above as worksheets, when ImportExcel is installed |

Free, trial and no-cost SKUs (Power Automate Free, Fabric free, developer plans, "suite features" companions) are
kept in `Skus.csv` under *Free, trial or no-cost* but left out of the families and bundles.

Consolidation compares licences, not features in use: an option replaces a licence because the bigger suite or
licence includes that product. Microsoft 365 E5 includes Power BI Pro, Entra ID P2, Defender for Cloud Apps, the
Intune Suite, the Defender Suite (formerly E5 Security) and the Purview Suite (formerly E5 Compliance); E7 adds
Microsoft 365 Copilot, Entra Suite and Agent 365. Microsoft 365 E3 includes Defender for Office 365 Plan 1 and
Intune Plan 2 from July 2026. Microsoft 365 F1 and F3 include Entra ID P1, Intune Plan 1 and Information Protection
P1, and F3 adds Windows Enterprise E3. Business Premium includes Entra ID P1, Intune Plan 1, Defender for Business
and Defender for Office 365 Plan 1, and is capped at 300 users, so check the head count before acting on a move to
it. Within a product line the higher plan includes the lower (Visio Plan 2 includes Plan 1,
Project Plan 5 includes Plan 3 and Planner Plan 1). A move to a suite is priced at the same *no Teams* variant as the
user's current suite. Moving to a suite usually costs more per user than the licences it replaces; the *Adds* column
says what the difference buys.

### List prices

The built-in prices are US dollars per user per month on an annual commitment, checked on 2026-12-17, after
Microsoft's July 2026 price changes. Each has its source in the `ListPriceSource` column:

- **Microsoft**: the suites (Enterprise, Business and frontline, with and without Teams), Defender Suite and Purview Suite, Windows Enterprise, Microsoft 365 Apps, EMS and Entra
  ID P1 and P2, from Microsoft's
  [2026 packaging and pricing update](https://www.microsoft.com/en-us/licensing/news/2026-m365-packaging-pricing-updates);
  E7 and Agent 365 from the [general availability announcement](https://techcommunity.microsoft.com/blog/microsoft_365blog/microsoft-365-e7-and-agent-365-are-now-generally-available/4516295);
  Visio from the [Visio plans page](https://products.office.com/en/visio/microsoft-visio-plans-and-pricing-compare-visio-options).
- **Survey**: Copilot, Power BI, Power Apps, Power Automate, Planner and Project, Teams Premium and Teams Phone,
  Entra Suite and Entra ID Governance, from published price surveys. Check these against Microsoft's pages or your
  reseller before quoting them.

Not built in: Office 365 F3, the F5 Security and F5 Compliance add-ons, the Intune Suite and Defender for Cloud Apps
standalone, E7 without Teams, Dynamics 365 and anything
else without a stable public price. These show in `PricesMissing`; add a price in `PriceList.csv` to include them.
List prices in other currencies, and the EEA no-Teams prices, differ: replace them in `PriceList.csv`.

Education (A1, A3, A5) and government (G1, G3, G5) SKUs are counted, with their high-water marks, but have no list
prices or consolidation options.

## What to check before relying on it

- **Retention.** If `Summary.csv` warns that the audit log starts later than the window, counts before that date are
  flat and an earlier peak is missed.
- **Deleted users.** Deleting a user frees their licences without a licence change in the audit log. The script
  counts it for every user whose licences it saw in a change during the year. A user deleted with licences that were
  never changed during the year cannot be counted; `Summary.csv` gives how many such users there were, and each can
  understate the counts before their deletion by one for each licence they held.
- **Check column.** A SKU whose replayed count goes below zero has history missing; it is flagged in `Skus.csv`.
- **Purchased quantities** are today's. For seats bought over the year, use the invoices, the Microsoft 365 admin
  center (Billing > Your products) or the EA / MCA billing data.
- **High-water mark** is the most assigned at the end of a day. `HighestAtAnyMoment` in `Skus.csv` includes changes
  reversed within the same day (a licence removed and given back), which are rarely what a true-up counts.
