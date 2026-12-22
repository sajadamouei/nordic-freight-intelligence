#Requires -Version 7.4
[CmdletBinding()]
param(
    [ValidateSet('Plan', 'Apply', 'Verify')][string]$Mode = 'Plan',
    [switch]$ApproveChanges
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($Mode -eq 'Apply' -and -not $ApproveChanges) {
    throw 'Apply requires explicit approval via -Mode Apply -ApproveChanges.'
}
if ($Mode -ne 'Apply' -and $ApproveChanges) {
    throw '-ApproveChanges is only valid in Apply mode.'
}

Import-Module "$PSScriptRoot/Nfi.Dataverse.psm1"

$contract = Get-NfiSolutionContract
$session = Connect-NfiDataverse -AllowWrite:($Mode -eq 'Apply')
$plan = @(Get-NfiRelationshipPlan -Session $session -Contract $contract)
if (@($plan.MetadataId | Sort-Object -Unique).Count -ne $plan.Count) {
    throw 'Dataverse returned duplicate metadata identifiers for the relationship allowlist.'
}
$directory = New-NfiLocalRunDirectory -Purpose relationships
$reportPath = Join-Path $directory 'plan.json'
$summary = @($plan | Select-Object SchemaName, Parent, Child, Lookup, CurrentDelete, ProposedDelete, RequiresChange)
Write-NfiLocalJson -Path $reportPath -Data ([ordered]@{
    Mode           = $Mode
    OrganizationId = $session.Configuration.OrganizationId
    DataverseUrl   = $session.Configuration.Origin
    ExportVersion  = $contract.Version
    Relationships  = $summary
})
Write-Host "Relationship report saved to $reportPath"
$summary

if ($Mode -eq 'Plan') { return }
if ($Mode -eq 'Verify') {
    Assert-NfiRelationshipProtection -Plan $plan
    return
}

$changes = @($plan | Where-Object RequiresChange)
if (-not $changes.Count) { return }

# Prepare and validate every update before sending the first write.
$updates = foreach ($change in $changes) {
    if ($change.CurrentDelete -cne 'RemoveLink' -or $change.Metadata.IsManaged -ne $false -or
        $change.Metadata.IsCustomizable.Value -ne $true) {
        throw "Unexpected delete behavior or customization state for '$($change.SchemaName)'. Review the plan before applying."
    }
    [pscustomobject]@{
        Relationship = $change
        Payload      = New-NfiRelationshipPayload -Metadata $change.Metadata -Restrict
    }
}

$affectedTables = @($changes.Parent + $changes.Child | Sort-Object -Unique)
$entityElements = ($affectedTables | ForEach-Object { "<entity>$_</entity>" }) -join ''
$backupPath = Join-Path $directory 'relationship-metadata-backup.json'
Write-NfiLocalJson -Path $backupPath -Data ([ordered]@{
    OrganizationId = $session.Configuration.OrganizationId
    DataverseUrl   = $session.Configuration.Origin
    ExportVersion  = $contract.Version
    RetrievedAtUtc = [DateTime]::UtcNow.ToString('o')
    AffectedTables = $affectedTables
    Relationships  = @($plan.Metadata)
})
Write-Host "Relationship metadata backup saved to $backupPath"

foreach ($update in $updates) {
    $id = $update.Relationship.MetadataId
    $null = Invoke-NfiDataverseRequest -Session $session -Method Put -Path "RelationshipDefinitions($id)" -Body $update.Payload `
        -Headers @{ 'MSCRM.MergeLabels' = 'true' }
    Write-Host "Updated $($update.Relationship.SchemaName)"
}

$null = Invoke-NfiDataverseRequest -Session $session -Method Post -Path 'PublishXml' -Body @{
    ParameterXml = "<importexportxml><entities>$entityElements</entities></importexportxml>"
}

$verification = @(Get-NfiRelationshipPlan -Session $session -Contract $contract)
Write-NfiLocalJson -Path (Join-Path $directory 'verification.json') -Data @($verification | Select-Object SchemaName, CurrentDelete)
Assert-NfiRelationshipProtection -Plan $verification
foreach ($update in $updates) {
    $after = $verification | Where-Object SchemaName -CEQ $update.Relationship.SchemaName
    if (-not (Test-NfiRelationshipMetadata -ExpectedPayload $update.Payload -ActualMetadata $after.Metadata)) {
        throw "Published metadata for '$($after.SchemaName)' differs from the prepared definition. Review $backupPath."
    }
}
Write-Host "Published $($affectedTables -join ', ') and verified all eleven delete settings."
