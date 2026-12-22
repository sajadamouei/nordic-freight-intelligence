#Requires -Version 7.4
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$scripts = Split-Path $PSScriptRoot -Parent
$module = Import-Module "$scripts/Nfi.Dataverse.psm1" -Force -PassThru
$contract = Get-NfiSolutionContract

function Assert-NfiTest {
    param([bool]$Condition, [string]$Message)

    if (-not $Condition) { throw $Message }
}

function Assert-NfiThrows {
    param([scriptblock]$Action, [string]$Pattern)

    try { $null = & $Action }
    catch {
        if ($_.Exception.Message -match $Pattern) { return }
        throw
    }
    throw "Expected terminating error matching '$Pattern'."
}

$expectedRelationships = @(
    'nfi_booking_Customer_nfi_customer'
    'nfi_shipment_Booking_nfi_booking'
    'nfi_document_Booking_nfi_booking'
    'nfi_document_Shipment_nfi_shipment'
    'nfi_validationrun_Booking_nfi_booking'
    'nfi_validationrun_Shipment_nfi_shipment'
    'nfi_validationresult_ValidationRun_nfi_validationrun'
    'nfi_validationresult_ValidationRule_nfi_validationrule'
    'nfi_exception_Booking_nfi_booking'
    'nfi_exception_Shipment_nfi_shipment'
    'nfi_exception_LatestValidationResult_nfi_validationresult'
)

$mock = @{
    OrganizationId = [guid]::NewGuid().Guid
    TenantId       = [guid]::NewGuid().Guid
    Relationships  = @{}
    Tables         = @{}
    Requests       = [System.Collections.Generic.List[object]]::new()
    Reports        = [System.Collections.Generic.List[object]]::new()
}
$mock['ExpectedOrganizationId'] = $mock.OrganizationId
foreach ($target in $contract.Relationships) {
    $mock.Relationships[$target.SchemaName] = [pscustomobject]@{
        '@odata.context'                     = 'mock-context'
        MetadataId                           = [guid]::NewGuid().Guid
        SchemaName                           = $target.SchemaName
        RelationshipType                     = 'OneToManyRelationship'
        ReferencedEntity                     = $target.ReferencedEntity
        ReferencedAttribute                  = $contract.Tables[$target.ReferencedEntity].PrimaryId
        ReferencingEntity                    = $target.ReferencingEntity
        ReferencingAttribute                 = $target.ReferencingAttribute
        ReferencedEntityNavigationPropertyName = $target.ReferencedNavigation
        ReferencingEntityNavigationPropertyName = $target.ReferencingNavigation
        IsCustomRelationship                 = $true
        IsManaged                            = $false
        IsHierarchical                       = $false
        IsValidForAdvancedFind               = $true
        IsCustomizable                       = [pscustomobject]@{ Value = $true; CanBeChanged = $true }
        AssociatedMenuConfiguration          = [pscustomobject]@{
            Order = 10000; Behavior = 'UseLabel'; Group = 'Details'
            Label = [pscustomobject]@{
                LocalizedLabels = @(
                    [pscustomobject]@{ LanguageCode = 1033; Label = 'Fixture records' }
                    [pscustomobject]@{ LanguageCode = 1044; Label = 'Syntetiske poster' }
                )
                UserLocalizedLabel = [pscustomobject]@{ LanguageCode = 1033; Label = 'Fixture records' }
            }
        }
        CascadeConfiguration                 = [pscustomobject]@{
            Delete = 'RemoveLink'; Assign = 'NoCascade'; Archive = 'RemoveLink'; Merge = 'Cascade'
            Reparent = 'NoCascade'; Share = 'NoCascade'; Unshare = 'NoCascade'; RollupView = 'NoCascade'
        }
    }
}
foreach ($table in $contract.Tables.Values) {
    $mock.Tables[$table.LogicalName] = [pscustomobject]@{
        LogicalName        = $table.LogicalName
        SchemaName         = $table.SchemaName
        EntitySetName      = $table.EntitySetName
        PrimaryIdAttribute = $table.PrimaryId
        IsCustomEntity     = $true
        Attributes         = @($table.Columns | ForEach-Object { [pscustomobject]@{ LogicalName = $_ } })
        Keys               = @($table.Keys | ForEach-Object {
            [pscustomobject]@{
                SchemaName = $_.SchemaName; LogicalName = $_.LogicalName; KeyAttributes = $_.Columns
                EntityKeyIndexStatus = 'Active'; DisplayName = [pscustomobject]@{ LocalizedLabels = @() }
            }
        })
    }
}

# Replace Az, HTTP and artifact I/O in the loaded module. The fake host is reserved for testing.
& $module {
    param($State)

    $script:Mock = $State
    function script:Import-Module { param($Name, $ErrorAction) }
    function script:Disable-AzContextAutosave { param($Scope, $ErrorAction) }
    function script:Get-AzContext { param($ErrorAction) @{ Tenant = @{ Id = $script:Mock.TenantId } } }
    function script:Get-AzAccessToken {
        param($ResourceUrl, $TenantId, $DefaultProfile, [switch]$AsSecureString, $ErrorAction, $Verbose, $Debug)

        if ($ResourceUrl -ne 'https://nfi-offline.invalid' -or $TenantId -ne $script:Mock.TenantId -or -not $AsSecureString) {
            throw 'Unexpected token request.'
        }
        @{ Token = ConvertTo-SecureString 'offline-placeholder' -AsPlainText -Force }
    }
    function script:Invoke-RestMethod {
        param(
            $Uri, $Method, $Headers, $Authentication, $Token, $MaximumRedirection, $TimeoutSec, $SkipHeaderValidation,
            $SkipHttpErrorCheck, $StatusCodeVariable, $ErrorAction, $Verbose, $Debug, $Body, $ContentType
        )

        if ($Uri.Host -ne 'nfi-offline.invalid' -or $Method -ne 'Get' -or $Authentication -ne 'Bearer' -or
            $Token -isnot [securestring] -or $MaximumRedirection -ne 0) {
            throw 'Unexpected offline HTTP request.'
        }
        $script:Mock.Requests.Add([pscustomobject]@{ Method = $Method; Path = $Uri.PathAndQuery })
        Set-Variable -Name $StatusCodeVariable -Value 200 -Scope 1
        if ($Uri.AbsolutePath -ceq '/api/data/v9.2/WhoAmI()') {
            return [pscustomobject]@{ OrganizationId = $script:Mock.OrganizationId }
        }
        if ($Uri.AbsolutePath -cmatch "RelationshipDefinitions\(SchemaName='([^']+)'\)/Microsoft\.Dynamics\.CRM\.OneToManyRelationshipMetadata$") {
            if ($Headers.Consistency -ne 'Strong') { throw 'Relationship metadata should bypass the cache.' }
            return $script:Mock.Relationships[$Matches[1]]
        }
        if ($Headers['If-None-Match'] -ceq 'null' -and
            -not $SkipHeaderValidation) {
            throw 'Dataverse null ETag header requires SkipHeaderValidation.'
        }
        if ($Uri.AbsolutePath -cmatch "EntityDefinitions\(LogicalName='([^']+)'\)$") {
            return $script:Mock.Tables[$Matches[1]]
        }
        throw 'Unexpected mock route.'
    }
    function script:New-NfiLocalRunDirectory { param($Purpose) $PSScriptRoot }
    function script:Write-NfiLocalJson {
        param($Path, $Data)
        $script:Mock.Reports.Add($Data)
    }
} $mock

$tests = [ordered]@{
    'Relationship allowlist matches the export and excludes other relationship types' = {
        $actual = @($contract.Relationships.SchemaName)
        Assert-NfiTest ($actual.Count -eq 11 -and -not (Compare-Object $expectedRelationships $actual -CaseSensitive)) 'Allowlist mismatch.'
        $latest = $contract.Relationships | Where-Object SchemaName -CEQ 'nfi_exception_LatestValidationResult_nfi_validationresult'
        Assert-NfiTest ($latest.ReferencedEntity -ceq 'nfi_validationresult' -and $latest.ReferencingAttribute -ceq 'nfi_latestvalidationresult') 'Latest-result lookup mismatch.'
        Assert-NfiTest (@($contract.Relationships | Where-Object ExportedDelete -EQ Restrict).Count -eq 11) 'Expected the protected Restrict export.'
    }
    'Default Plan performs only reads and reports current and proposed values' = {
        $mock.Requests.Clear()
        $mock.Reports.Clear()
        $protected = $mock.Relationships[$expectedRelationships[0]].CascadeConfiguration
        $protected.Delete = 'Restrict'
        try { $plan = @(& "$scripts/Set-NfiRelationshipProtection.ps1" 6>$null) }
        finally { $protected.Delete = 'RemoveLink' }
        Assert-NfiTest ($mock.Requests.Count -eq 12 -and $mock.Requests[0].Path -like '*/WhoAmI()') 'Expected WhoAmI followed by eleven metadata GETs.'
        Assert-NfiTest (@($mock.Requests | Where-Object Method -NE Get).Count -eq 0) 'Plan sent a non-GET request.'
        Assert-NfiTest ($mock.Reports[0].Mode -eq 'Plan' -and $plan.Count -eq 11) 'Default plan was incomplete.'
        Assert-NfiTest ($plan[0].CurrentDelete -eq 'Restrict' -and -not $plan[0].RequiresChange) 'Plan did not skip the already-protected relationship.'
        Assert-NfiTest (@($plan | Where-Object { $_.CurrentDelete -eq 'RemoveLink' -and $_.ProposedDelete -eq 'Restrict' -and $_.RequiresChange }).Count -eq 10) 'Plan did not propose the expected changes.'
    }
    'Organization mismatch prevents relationship reads and report creation' = {
        $mock.Requests.Clear()
        $mock.Reports.Clear()
        $mock.OrganizationId = [guid]::NewGuid().Guid
        try { Assert-NfiThrows { & "$scripts/Set-NfiRelationshipProtection.ps1" } 'WhoAmI organization verification failed' }
        finally { $mock.OrganizationId = $mock.ExpectedOrganizationId }
        Assert-NfiTest ($mock.Requests.Count -eq 1 -and $mock.Requests[0].Path -like '*/WhoAmI()' -and $mock.Reports.Count -eq 0) 'An operation continued after the mismatch.'
    }
    'Read-only session rejects writes before calling HTTP' = {
        $session = Connect-NfiDataverse
        $mock.Requests.Clear()
        Assert-NfiThrows { Invoke-NfiDataverseRequest -Session $session -Method Post -Path PublishXml } 'read-only'
        Assert-NfiTest ($mock.Requests.Count -eq 0) 'The read-only session reached HTTP.'
    }
    'Live metadata with the wrong lookup fails closed' = {
        $relationship = $mock.Relationships[$expectedRelationships[0]]
        $before = $relationship.ReferencingAttribute
        $relationship.ReferencingAttribute = 'nfi_otherlookup'
        try {
            $session = Connect-NfiDataverse
            Assert-NfiThrows { Get-NfiRelationshipPlan -Session $session -Contract $contract } 'Unexpected Dataverse metadata'
        }
        finally { $relationship.ReferencingAttribute = $before }
    }
    'PUT payload preserves all other properties and localized labels' = {
        $original = $mock.Relationships[$expectedRelationships[0]]
        $before = ConvertTo-Json -InputObject $original -Depth 100 -Compress
        $expected = $before | ConvertFrom-Json -AsHashtable
        [void]$expected.Remove('@odata.context')
        [void]$expected.AssociatedMenuConfiguration.Label.Remove('UserLocalizedLabel')
        $expected['@odata.type'] = '#Microsoft.Dynamics.CRM.OneToManyRelationshipMetadata'
        $expected.CascadeConfiguration.Delete = 'Restrict'

        $actual = New-NfiRelationshipPayload -Metadata $original -Restrict
        $expectedJson = [System.Text.Json.Nodes.JsonNode]::Parse((ConvertTo-Json -InputObject $expected -Depth 100))
        $actualJson = [System.Text.Json.Nodes.JsonNode]::Parse((ConvertTo-Json -InputObject $actual -Depth 100))
        Assert-NfiTest ([System.Text.Json.Nodes.JsonNode]::DeepEquals($expectedJson, $actualJson)) 'Unexpected metadata change in the PUT body.'
        Assert-NfiTest ((ConvertTo-Json -InputObject $original -Depth 100 -Compress) -ceq $before) 'Original metadata snapshot was mutated.'
    }
    'Published relationship comparison detects changes outside delete behavior' = {
        $original = $mock.Relationships[$expectedRelationships[0]]
        $payload = New-NfiRelationshipPayload -Metadata $original -Restrict
        $published = ConvertTo-Json -InputObject $original -Depth 100 | ConvertFrom-Json -AsHashtable
        $published.CascadeConfiguration.Delete = 'Restrict'
        [array]::Reverse($published.AssociatedMenuConfiguration.Label.LocalizedLabels)
        $published['HasChanged'] = $true
        Assert-NfiTest (Test-NfiRelationshipMetadata -ExpectedPayload $payload -ActualMetadata $published) 'Equivalent published definition was rejected.'
        $published.CascadeConfiguration.Share = 'Cascade'
        Assert-NfiTest (-not (Test-NfiRelationshipMetadata -ExpectedPayload $payload -ActualMetadata $published)) 'Unexpected cascade change went undetected.'
    }
    'Integrity verification reads eight tables, eleven relationships and ten active keys' = {
        $mock.Requests.Clear()
        $mock.Reports.Clear()
        foreach ($relationship in $mock.Relationships.Values) { $relationship.CascadeConfiguration.Delete = 'Restrict' }
        try { $null = & "$scripts/Test-NfiIntegrity.ps1" 6>$null }
        finally {
            foreach ($relationship in $mock.Relationships.Values) { $relationship.CascadeConfiguration.Delete = 'RemoveLink' }
        }
        Assert-NfiTest ($mock.Requests.Count -eq 20 -and $mock.Reports.Count -eq 1) 'Unexpected integrity verification requests or reports.'
        $report = $mock.Reports[0]
        $keys = @($report.Tables | ForEach-Object Keys)
        Assert-NfiTest ($report.Tables.Count -eq 8 -and $keys.Count -eq 10 -and @($keys | Where-Object IndexStatus -EQ Active).Count -eq 10 -and
            $report.Relationships.Count -eq 11) 'Integrity verification reported incorrect table, key or relationship counts.'
        Assert-NfiTest (($report.Tables.ExpectedColumns | Measure-Object -Sum).Sum -eq 92) 'Integrity verification reported the wrong project column count.'
    }
    'Embedded and global choices are resolved from exported XML' = {
        Assert-NfiTest ((Get-NfiChoiceValue $contract nfi_booking nfi_intakechannel API) -eq 872010002) 'Wrong booking intake choice.'
        Assert-NfiTest ((Get-NfiChoiceValue $contract nfi_exception nfi_severity Medium) -eq 872010001) 'Wrong global severity choice.'
        Assert-NfiThrows { Get-NfiChoiceValue $contract nfi_exception nfi_severity 'Unknown fixture value' } 'Expected one visible English choice'
    }
    'Structured error codes are extracted from Dataverse responses' = {
        $response = [pscustomobject]@{ Body = ('{"error":{"code":"0x80060892"}}' | ConvertFrom-Json) }
        Assert-NfiTest ((Get-NfiDataverseErrorCode $response) -eq '0x80060892') 'Alternate key error code was lost.'
        $response.Body = @{ error = @{ code = '0x80040227' } }
        Assert-NfiTest ((Get-NfiDataverseErrorCode $response) -eq '0x80040227') 'Association error code was lost.'
        $response.Body = '<html>Proxy error</html>'
        Assert-NfiTest ((Get-NfiDataverseErrorCode $response) -eq 'unavailable') 'Unexpected code for a non-Dataverse error.'
    }
}

$variables = @{
    NFI_DATAVERSE_URL             = 'https://nfi-offline.invalid'
    NFI_DATAVERSE_TENANT_ID       = $mock.TenantId
    NFI_DATAVERSE_ORGANIZATION_ID = $mock.ExpectedOrganizationId
}
$previous = @{}
$failed = 0
try {
    foreach ($name in $variables.Keys) {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, $variables[$name])
    }
    foreach ($test in $tests.GetEnumerator()) {
        try {
            & $test.Value
            Write-Host "PASS $($test.Key)"
        }
        catch {
            $failed++
            Write-Host "FAIL $($test.Key)"
            Write-Host $_.Exception.Message
            Write-Host $_.ScriptStackTrace
        }
    }
}
finally {
    foreach ($name in $previous.Keys) { [Environment]::SetEnvironmentVariable($name, $previous[$name]) }
    Remove-Module $module
}

Write-Host "$($tests.Count - $failed) passed, $failed failed."
if ($failed) { throw 'Offline Dataverse tests failed.' }
