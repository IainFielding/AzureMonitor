# Microsoft 365 licensing

*Reference for [m365-licensing.workbook.json](../workbook/m365-licensing.workbook.json). Generated from the workbook by `src/build_docs.py`: do not edit by hand.*

How have user licences moved? Licences assigned and removed by product, how far each rose and fell, people moving between suites (E3, E5, E7), and Copilot and Power Platform licences, from the Entra ID audit log.

It has 13 panels across 5 tabs. Each is listed below with what kind of panel it is, where its data comes from and, for tables, its columns. Log Analytics panels need the named tables in the selected workspace; see *Logs to collect* in the [main README](../README.md#logs-to-collect).

## Parameters

| Parameter | What it does |
|---|---|
| Subscriptions | The subscriptions to read. Defaults to all you can see. |
| Time range | The period to show licence changes for. Keep it within the workspace's AuditLogs retention. |
| Log Analytics workspace | The workspace that receives the Entra ID audit log (often the Sentinel workspace). |

> Select the **Log Analytics workspace** that receives the Entra ID audit log.

## Tab: Overview

> The audit log records **changes**, not totals, so every number here is relative to the start of the time range:
> *Highest* is how far a product rose above where it started, *Lowest* how far it fell below. For absolute counts and
> 12-month high-water marks for a renegotiation, run `scripts/m365-licensing/Get-M365LicensePosition.ps1`, which
> anchors this same history to today's counts from Microsoft Graph. Set the time range to the period the workspace
> keeps `AuditLogs` for: changes older than that are not counted.

#### Tiles

*Tiles · Log Analytics* · reads `AuditLogs`

#### Tile deletes

*Tiles · Log Analytics* · reads `AuditLogs`

#### Net licence change per week by category

*Bar chart · Log Analytics* · reads `AuditLogs`

When there is nothing to show: *No licence changes in the time range.*

#### Suites and Copilot: change since the start of the time range

*Time chart · Log Analytics* · reads `AuditLogs`

When there is nothing to show: *No suite or Copilot licence changes in the time range.*

## Tab: Products

#### Movement by product

*Table · Log Analytics* · reads `AuditLogs`

Columns: Time Generated, Operation Name, User Id, User, Actor, Kind.

When there is nothing to show: *No licence changes in the time range.*

#### Net change by month

*Table · Log Analytics* · reads `AuditLogs`

Columns: Time Generated, Operation Name, User Id, User, Actor, Kind.

When there is nothing to show: *No licence changes in the time range.*

> *Highest above start* is the most the product's assigned count rose above its count at the start of the time range; add that starting count (the script's *Start* column) for the high-water mark. Changes at the same moment are netted first, so a licence moved from one person to another does not show as a peak.

## Tab: Suite moves

#### People moved from one suite to another

*Table · Log Analytics* · reads `AuditLogs`

Columns: Time Generated, Operation Name, User Id, User, Actor, Kind.

When there is nothing to show: *Nobody moved between suites in the time range.*

#### Suite moves per month

*Bar chart · Log Analytics* · reads `AuditLogs`

When there is nothing to show: *Nobody moved between suites in the time range.*

> A *move* is one suite removed and another assigned to the same person on the same day, for example Office 365 E3 to Microsoft 365 E5. Moves to Microsoft 365 E7 replace E5 and a separate Microsoft 365 Copilot licence, so expect Copilot removals on the same days.

## Tab: Copilot and Power Platform

#### Copilot, agent and Power Platform licences

*Table · Log Analytics* · reads `AuditLogs`

Columns: Time Generated, Operation Name, User Id, User, Actor, Kind.

When there is nothing to show: *No Copilot or Power Platform licence changes in the time range.*

#### Every Copilot, agent and Power Platform licence change

*Table · Log Analytics* · reads `AuditLogs`

Columns: Changed, User, Change, Product, Category, Actor, Operation.

When there is nothing to show: *No Copilot or Power Platform licence changes in the time range.*

> Free, trial and developer plans (Power Automate Free, Power Apps for Developer, Fabric free, trials) are under *Free, trial or no-cost*, not here. Copilot Studio is counted with Power Platform. Capacity licences bought for the tenant rather than a user (Power Apps per app, Copilot Studio messages, Dataverse capacity) are never assigned to users, so they do not appear.

## Tab: Every change

#### Who assigns licences

*Table · Log Analytics* · reads `AuditLogs`

Columns: Time Generated, Operation Name, User Id, User, Actor, Kind.

When there is nothing to show: *No licence changes in the time range.*

#### Every licence change (latest 5,000)

*Table · Log Analytics* · reads `AuditLogs`

Columns: Changed, User, Change, Product, Category, Family, Part number, Actor, Operation.

When there is nothing to show: *No licence changes in the time range.*

#### Deleted users with no licence change in the time range

*Table · Log Analytics* · reads `AuditLogs`

Columns: Deleted, User, User id, Actor.

When there is nothing to show: *Every user deleted in the time range had a licence change before it.*

> Group-based licensing makes its changes as the licensing service, so *Actor* names that service rather than the person who changed the group. A deleted user frees their licences, and the audit log does not say which they held, so a user deleted with licences assigned before the time range is not counted before the deletion. Each such user can understate the counts before their deletion by one for each licence they held.
