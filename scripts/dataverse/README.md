# Dataverse foundation automation

These scripts use the unpacked unmanaged solution in `solutions/NordicFreightIntelligence/` as the schema reference. They check eleven business relationships, eight tables, 92 project columns and ten alternate keys. The 0.1.0.2 export provides the baseline for the planned deletion change.

## Prerequisites

- PowerShell 7.4 or later and a current `Az.Accounts` module. The offline tests need only PowerShell and the checkout.
- A Dataverse identity in the target tenant. Use an identity with metadata read access for Plan and Verify. Apply requires customization and publish privileges. Integration testing also requires Create, Read and Delete on the fixture tables and Append and Append To privileges for the lookups.
- An isolated development environment for Apply and integration testing. Coordinate a customization window before Apply. Review unpublished changes on the affected tables and keep record-triggered automation from modifying other data in response to the synthetic fixtures.

Set the three environment variables and sign in from the same PowerShell 7 session. Use the environment URL from the Power Platform admin center as the HTTPS organization origin. Use the Dataverse organization ID for `NFI_DATAVERSE_ORGANIZATION_ID`. The Power Platform environment ID is a separate identifier.

```powershell
Install-Module Az.Accounts -Scope CurrentUser

$env:NFI_DATAVERSE_URL = '<Dataverse HTTPS organization origin>'
$env:NFI_DATAVERSE_TENANT_ID = '<Microsoft Entra tenant GUID>'
$env:NFI_DATAVERSE_ORGANIZATION_ID = '<Dataverse organization GUID>'

Disable-AzContextAutosave -Scope Process | Out-Null
Connect-AzAccount -Tenant $env:NFI_DATAVERSE_TENANT_ID -SkipContextPopulation -Scope Process | Out-Null
```

The module verifies the Az context tenant and the target organization returned by `WhoAmI()` before other Dataverse requests. It passes the secure string returned by `Get-AzAccessToken` to `Invoke-RestMethod` as a Bearer token and disables HTTP redirects. Plan and Verify use a read-only request session. The Power Platform CLI sign-in is independent of the Az session. [Azure context persistence](https://learn.microsoft.com/en-us/powershell/azure/context-persistence), [Get-AzAccessToken](https://learn.microsoft.com/en-us/powershell/module/az.accounts/get-azaccesstoken), [WhoAmI response](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/reference/whoamiresponse)

## Commands

Run these from the repository root in the configured PowerShell 7 session.

```powershell
# Plan (also the default)
./scripts/dataverse/Set-NfiRelationshipProtection.ps1 -Mode Plan

# Apply after reviewing the plan
./scripts/dataverse/Set-NfiRelationshipProtection.ps1 -Mode Apply -ApproveChanges

# Verify relationship protection
./scripts/dataverse/Set-NfiRelationshipProtection.ps1 -Mode Verify

# Verify all eight tables, their project columns, relationships and key indexes
./scripts/dataverse/Test-NfiIntegrity.ps1

# Exercise data constraints after the metadata checks pass
./scripts/dataverse/Test-NfiIntegrity.ps1 -RunIntegrationTests

# Run offline with mocked responses
pwsh -NoProfile -File ./scripts/dataverse/tests/Invoke-NfiOfflineTests.ps1
```

## Relationship protection

Plan reports current and proposed `CascadeConfiguration.Delete` values. The allowlist matches the export's relationship schema names, parent and child tables and lookup columns, including Exception's Latest Validation Result lookup. Live reads confirm the relationship type, endpoints and navigation properties before Apply can write. System relationships, file attachments and other customizations are outside the allowlist. [Retrieve relationship metadata by name](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/retrieve-metadata-name-metadataid)

Apply skips `Restrict` and accepts `RemoveLink` as the starting state for an editable target. It writes a full metadata backup before sending any updates. Each full-definition `PUT` changes `CascadeConfiguration.Delete` to `Restrict` and sends `MSCRM.MergeLabels: true`. The request carries the stored translations. Dataverse supplies the read-only `UserLocalizedLabel` projection. Apply uses `PublishXml` for the parent and child tables of the changed relationships, then rereads all eleven relationships and checks the resulting definitions for the updated relationships. [Update relationships](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/create-update-entity-relationships-using-web-api#update-relationships), [Metadata labels](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/create-update-entity-definitions-using-web-api), [PublishXml](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/reference/publishxml)

The PUTs and publication are separate operations. A failure can leave updates saved and unpublished, and a lost response can make the last write's outcome uncertain. Inspect the environment's pending customizations and the backup before retrying. `PublishXml` is scoped to tables and can publish other pending changes on those tables. Coordinate with other customizers so the metadata stays stable between the read and full-definition PUT. Re-export the unmanaged solution after a successful live run if you want the checkout to reflect the published change. [Published and unpublished metadata](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/best-practices/work-with-metadata/retrieve-published-metadata)

## Integrity testing and cleanup

The metadata check confirms the expected table definitions, columns, lookup relationships and key columns against the unpacked solution. It requires `Restrict` on all eleven relationships and an `Active` index for each of the ten alternate keys. [Dataverse alternate keys](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/define-alternate-keys-entity)

The integration switch uses synthetic customers, bookings, documents, rules, runs, results and exceptions. Choice values come from the exported local or global choice definitions. The duplicate cases require `0x80060892` and the intended alternate key's name in the response. The two deletion cases require `0x80040227` and verify that the synthetic parent and the child's lookup still exist. Positive fixtures also show that changing either component of each composite key permits creation. [Dataverse error codes](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/reference/web-service-error-codes), [Create rows and set lookups](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/create-entity-web-api)

Each candidate gets a fresh primary GUID and a run-specific ownership marker. The script journals those values before POST, then checks the marker and uses the current ETag for conditional cleanup. Cleanup runs children before parents, including after a failed test. Following a forced termination, transport ambiguity or cleanup failure, use the journal and cleanup report to check the indicated candidates in the verified organization. [Conditional Web API requests](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/webapi/perform-conditional-operations-using-web-api)

Reports, metadata backups and fixture journals go under the repository's ignored `/.nfi-local/` directory. They contain environment identifiers and operational metadata.
