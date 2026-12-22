#Requires -Version 7.4
[CmdletBinding()]
param([switch]$RunIntegrationTests)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/Nfi.Dataverse.psm1"

function Get-NfiTableChecks {
    foreach ($name in ($contract.Tables.Keys | Sort-Object)) {
        $expected = $contract.Tables[$name]
        $path = 'EntityDefinitions(LogicalName=''{0}'')?$select=LogicalName,SchemaName,EntitySetName,PrimaryIdAttribute,IsCustomEntity&$expand=Attributes($select=LogicalName),Keys($select=SchemaName,LogicalName,KeyAttributes,EntityKeyIndexStatus,DisplayName)' -f $name
        $live = Invoke-NfiDataverseRequest -Session $session -Method Get -Path $path -Headers @{ 'If-None-Match' = 'null' }
        $missingColumns = @($expected.Columns | Where-Object { $_ -cnotin $live.Attributes.LogicalName })
        $keys = @(foreach ($key in $expected.Keys) {
            $found = @($live.Keys | Where-Object SchemaName -CEQ $key.SchemaName)
            $status = 'Missing or ambiguous'
            $matches = $false
            if ($found.Count -eq 1) {
                $status = [string]$found[0].EntityKeyIndexStatus
                $matches = $found[0].LogicalName -ceq $key.LogicalName -and
                    -not (Compare-Object $key.Columns @($found[0].KeyAttributes) -CaseSensitive)
                $translations = @($found[0].DisplayName.LocalizedLabels | ForEach-Object Label)
                $keyNames[$key.SchemaName] = @($key.SchemaName; $key.LogicalName; $translations) |
                    Where-Object { $_ } | Sort-Object -Unique
            }
            [pscustomobject]@{
                SchemaName     = $key.SchemaName
                Columns        = $key.Columns
                ColumnsMatch   = $matches
                IndexStatus    = $status
                Passed         = $matches -and $status -ceq 'Active'
            }
        })

        [pscustomobject]@{
            Table           = $name
            ExpectedColumns = $expected.Columns.Count
            MissingColumns  = $missingColumns
            Keys            = $keys
            Passed          = $live.LogicalName -ceq $name -and $live.SchemaName -ceq $expected.SchemaName -and
                $live.EntitySetName -ceq $expected.EntitySetName -and $live.PrimaryIdAttribute -ceq $expected.PrimaryId -and
                $live.IsCustomEntity -eq $true -and $missingColumns.Count -eq 0 -and
                @($keys | Where-Object { -not $_.Passed }).Count -eq 0
        }
    }
}

function Add-NfiIntegrationResult {
    param([string]$Test, [string]$Code)

    $results.Add([pscustomobject]@{ Test = $Test; DataverseCode = $Code; Result = 'Passed' })
}

function New-NfiTestRow {
    param(
        [string]$Table,
        [hashtable]$Fields,
        [string]$MarkerColumn,
        [string]$DuplicateKey,
        [string]$Test
    )

    $definition = $contract.Tables[$Table]
    $id = [guid]::NewGuid()
    $Fields[$definition.PrimaryId] = $id.Guid
    $record = [pscustomobject]@{
        Id           = $id.Guid
        Path         = "$($definition.EntitySetName)($id)"
        MarkerColumn = $MarkerColumn
        Marker       = $Fields[$MarkerColumn]
    }
    if (-not $record.Marker -or -not $record.Marker.StartsWith($tag, [StringComparison]::Ordinal)) {
        throw "Synthetic ownership marker missing for '$Table'."
    }
    # Write the candidate before POST so a lost response still leaves a recovery record.
    ConvertTo-Json -InputObject $record -Compress | Add-Content -LiteralPath $journal -Encoding utf8
    $rows.Add($record)

    $response = Invoke-NfiDataverseRequest -Session $session -Method Post -Path $definition.EntitySetName `
        -Body $Fields -Headers @{ 'MSCRM.SuppressDuplicateDetection' = 'true' } -ReturnResponse
    if ($DuplicateKey) {
        $code = Get-NfiDataverseErrorCode $response
        if ($response.StatusCode -lt 400 -or $response.StatusCode -in @(401, 403, 429) -or $code -ne '0x80060892') {
            throw "$Test failed. Expected alternate key '$DuplicateKey' (HTTP $($response.StatusCode), code $code)."
        }
        $keyPatterns = $keyNames[$DuplicateKey] | ForEach-Object { [regex]::Escape($_) }
        $pattern = '(?<![\w])(?:' + ($keyPatterns -join '|') + ')(?![\w])'
        if ($response.Body.error.message -notmatch $pattern) {
            throw "$Test failed. Dataverse reported an alternate key violation without identifying '$DuplicateKey'."
        }
        if (Get-NfiOwnedRow -Record $record) {
            throw "$Test failed. The duplicate candidate exists after the constraint error."
        }
        $rows.RemoveAt($rows.Count - 1)
        Add-NfiIntegrationResult -Test $Test -Code $code
        return
    }
    if ($response.StatusCode -ne 204) {
        $code = Get-NfiDataverseErrorCode $response
        throw "Synthetic fixture creation failed for '$Table' (HTTP $($response.StatusCode), code $code)."
    }
    $record
}

function Get-NfiOwnedRow {
    param($Record, [string]$ExtraColumn)

    $columns = @($Record.MarkerColumn; if ($ExtraColumn) { $ExtraColumn }) -join ','
    $path = '{0}?$select={1}' -f $Record.Path, $columns
    $read = Invoke-NfiDataverseRequest -Session $session -Method Get -Path $path `
        -Headers @{ 'If-None-Match' = 'null' } -ReturnResponse
    $code = Get-NfiDataverseErrorCode $read
    if ($read.StatusCode -eq 404 -and $code -eq '0x80040217') { return }
    if ($read.StatusCode -ne 200) {
        throw "Could not read fixture '$($Record.Path)' (HTTP $($read.StatusCode), code $code)."
    }
    if ($read.Body.($Record.MarkerColumn) -cne $Record.Marker -or
        $read.Body.'@odata.etag' -notmatch '^W/"[^"\r\n]+"$') {
        throw "Ownership marker or row version mismatch for '$($Record.Path)'."
    }
    $read.Body
}

function Assert-NfiRestrictedDelete {
    param($Parent, $Child, [string]$Lookup, [string]$Test)

    $lookupProperty = "_${Lookup}_value"
    $parentBody = Get-NfiOwnedRow -Record $Parent
    $childBody = Get-NfiOwnedRow -Record $Child -ExtraColumn $lookupProperty
    if (-not $parentBody -or -not $childBody -or $childBody.$lookupProperty -ne $Parent.Id) {
        throw "$Test failed. The expected synthetic parent-child association is missing."
    }
    $response = Invoke-NfiDataverseRequest -Session $session -Method Delete -Path $Parent.Path `
        -Headers @{ 'If-Match' = $parentBody.'@odata.etag' } -ReturnResponse
    $code = Get-NfiDataverseErrorCode $response
    if ($response.StatusCode -lt 400 -or $response.StatusCode -in @(401, 403, 429) -or $code -ne '0x80040227') {
        throw "$Test failed. Expected CannotDeleteDueToAssociation (HTTP $($response.StatusCode), code $code)."
    }
    $parentBody = Get-NfiOwnedRow -Record $Parent
    $childBody = Get-NfiOwnedRow -Record $Child -ExtraColumn $lookupProperty
    if (-not $parentBody -or -not $childBody -or $childBody.$lookupProperty -ne $Parent.Id) {
        throw "$Test failed. The parent or lookup was changed."
    }
    Add-NfiIntegrationResult -Test $Test -Code $code
}

function Remove-NfiTestRows {
    for ($i = $rows.Count - 1; $i -ge 0; $i--) {
        $record = $rows[$i]
        try {
            $body = Get-NfiOwnedRow -Record $record
            if (-not $body) {
                [pscustomobject]@{ Path = $record.Path; Result = 'Absent' }
                continue
            }
            $response = Invoke-NfiDataverseRequest -Session $session -Method Delete -Path $record.Path `
                -Headers @{ 'If-Match' = $body.'@odata.etag' } -ReturnResponse
            $code = Get-NfiDataverseErrorCode $response
            if ($response.StatusCode -ne 204 -and -not ($response.StatusCode -eq 404 -and $code -eq '0x80040217')) {
                throw "Conditional cleanup failed (HTTP $($response.StatusCode), code $code)."
            }
            [pscustomobject]@{ Path = $record.Path; Result = 'Removed or already absent' }
        }
        catch {
            [pscustomobject]@{ Path = $record.Path; Result = 'Needs review'; Error = $_.Exception.Message }
        }
    }
}

function Invoke-NfiConstraintCases {
    $customerData = @{
        nfi_customerreference = "$tag-c"; nfi_customername = "$tag-c1"; nfi_countrycode = 'NO'
    }
    $customer = New-NfiTestRow nfi_customer $customerData nfi_customername
    $duplicate = $customerData.Clone()
    $duplicate.nfi_customername = "$tag-c2"
    New-NfiTestRow nfi_customer $duplicate nfi_customername -DuplicateKey nfi_CustomerReferenceKey -Test 'Duplicate customer reference'

    $bookingData = @{
        nfi_bookingreference = "$tag-b1"; nfi_sourceeventkey = "$tag-event"
        nfi_bookingstatus = $choices.BookingStatus; nfi_intakechannel = $choices.IntakeChannel
        'nfi_Customer@odata.bind' = "/$($customer.Path)"
    }
    $booking = New-NfiTestRow nfi_booking $bookingData nfi_bookingreference
    $duplicate = $bookingData.Clone()
    $duplicate.nfi_bookingreference = "$tag-b2"
    New-NfiTestRow nfi_booking $duplicate nfi_bookingreference -DuplicateKey nfi_SourceEventKey -Test 'Duplicate booking source event key'
    Assert-NfiRestrictedDelete $customer $booking nfi_customer 'Restricted customer deletion with booking'

    $document = New-NfiTestRow nfi_document @{
        nfi_documentreference = "$tag-doc"; nfi_documentstatus = $choices.DocumentStatus
        nfi_documenttype = $choices.DocumentType; 'nfi_Booking@odata.bind' = "/$($booking.Path)"
    } nfi_documentreference
    Assert-NfiRestrictedDelete $booking $document nfi_booking 'Restricted booking deletion with document'

    $ruleData = @{
        nfi_rulecode = "$tag-rule"; nfi_ruleversion = 1
        nfi_rulename = "$tag-r1"; nfi_ruledescription = 'Synthetic integrity test'
        nfi_rulescope = $choices.RuleScope; nfi_severity = $choices.RuleSeverity
    }
    $rule = New-NfiTestRow nfi_validationrule $ruleData nfi_rulename
    $duplicate = $ruleData.Clone()
    $duplicate.nfi_rulename = "$tag-r2"
    New-NfiTestRow nfi_validationrule $duplicate nfi_rulename -DuplicateKey nfi_RuleVersionKey -Test 'Duplicate rule code and version'
    $secondVersion = $ruleData.Clone()
    $secondVersion.nfi_ruleversion = 2
    $secondVersion.nfi_rulename = "$tag-r3"
    $otherRule = New-NfiTestRow nfi_validationrule $secondVersion nfi_rulename
    $differentCode = $ruleData.Clone()
    $differentCode.nfi_rulecode = "$tag-other"
    $differentCode.nfi_rulename = "$tag-r4"
    $null = New-NfiTestRow nfi_validationrule $differentCode nfi_rulename

    $runData = @{
        nfi_runreference = "$tag-run1"; nfi_runstatus = $choices.RunStatus
        nfi_startedat = [DateTime]::UtcNow.ToString('o'); 'nfi_Booking@odata.bind' = "/$($booking.Path)"
    }
    $run = New-NfiTestRow nfi_validationrun $runData nfi_runreference
    $secondRunData = $runData.Clone()
    $secondRunData.nfi_runreference = "$tag-run2"
    $otherRun = New-NfiTestRow nfi_validationrun $secondRunData nfi_runreference
    $resultData = @{
        nfi_resultreference = "$tag-res1"; nfi_outcome = $choices.Outcome
        'nfi_ValidationRun@odata.bind' = "/$($run.Path)"; 'nfi_ValidationRule@odata.bind' = "/$($rule.Path)"
    }
    $result = New-NfiTestRow nfi_validationresult $resultData nfi_resultreference
    $duplicate = $resultData.Clone()
    $duplicate.nfi_resultreference = "$tag-res2"
    New-NfiTestRow nfi_validationresult $duplicate nfi_resultreference -DuplicateKey nfi_RunRuleKey -Test 'Duplicate validation run and rule'
    $differentRule = $resultData.Clone()
    $differentRule.nfi_resultreference = "$tag-res3"
    $differentRule['nfi_ValidationRule@odata.bind'] = "/$($otherRule.Path)"
    $null = New-NfiTestRow nfi_validationresult $differentRule nfi_resultreference
    $differentRun = $resultData.Clone()
    $differentRun.nfi_resultreference = "$tag-res4"
    $differentRun['nfi_ValidationRun@odata.bind'] = "/$($otherRun.Path)"
    $null = New-NfiTestRow nfi_validationresult $differentRun nfi_resultreference

    $exceptionData = @{
        nfi_exceptionreference = "$tag-e1"; nfi_exceptionkey = "$tag-identity"; nfi_description = 'Synthetic integrity test'
        nfi_exceptionstatus = $choices.ExceptionStatus; nfi_exceptiontype = $choices.ExceptionType
        nfi_severity = $choices.ExceptionSeverity; 'nfi_Booking@odata.bind' = "/$($booking.Path)"
        'nfi_LatestValidationResult@odata.bind' = "/$($result.Path)"
    }
    $null = New-NfiTestRow nfi_exception $exceptionData nfi_exceptionreference
    $duplicate = $exceptionData.Clone()
    $duplicate.nfi_exceptionreference = "$tag-e2"
    New-NfiTestRow nfi_exception $duplicate nfi_exceptionreference -DuplicateKey nfi_ExceptionIdentityKey -Test 'Duplicate exception identity'
}

$contract = Get-NfiSolutionContract
$session = Connect-NfiDataverse -AllowWrite:$RunIntegrationTests
$keyNames = @{}
$tables = @(Get-NfiTableChecks)
$relationships = @(Get-NfiRelationshipPlan -Session $session -Contract $contract)
$directory = New-NfiLocalRunDirectory -Purpose integrity
$report = [ordered]@{
    OrganizationId = $session.Configuration.OrganizationId
    DataverseUrl   = $session.Configuration.Origin
    ExportVersion  = $contract.Version
    Tables         = $tables
    Relationships  = @($relationships | Select-Object SchemaName, CurrentDelete, ProposedDelete, RequiresChange)
}
$reportPath = Join-Path $directory 'metadata-verification.json'
Write-NfiLocalJson -Path $reportPath -Data $report
Write-Host "Metadata verification saved to $reportPath"
$tables | Select-Object Table, ExpectedColumns, Passed
$failedTables = @($tables | Where-Object { -not $_.Passed })
if ($failedTables.Count) { throw "Table, column or key verification failed for $($failedTables.Table -join ', ')." }
Assert-NfiRelationshipProtection -Plan $relationships
if (-not $RunIntegrationTests) {
    Write-Host 'Verified eight project tables, eleven restricted relationships and ten active alternate keys.'
    return
}

foreach ($key in @('nfi_CustomerReferenceKey', 'nfi_SourceEventKey', 'nfi_RuleVersionKey', 'nfi_RunRuleKey', 'nfi_ExceptionIdentityKey')) {
    if (-not $keyNames.ContainsKey($key)) { throw "Required integration test key '$key' is missing." }
}
$choices = @{
    BookingStatus     = Get-NfiChoiceValue $contract nfi_booking nfi_bookingstatus Received
    IntakeChannel     = Get-NfiChoiceValue $contract nfi_booking nfi_intakechannel API
    DocumentStatus    = Get-NfiChoiceValue $contract nfi_document nfi_documentstatus Received
    DocumentType      = Get-NfiChoiceValue $contract nfi_document nfi_documenttype Unknown
    RuleScope         = Get-NfiChoiceValue $contract nfi_validationrule nfi_rulescope Booking
    RuleSeverity      = Get-NfiChoiceValue $contract nfi_validationrule nfi_severity Medium
    RunStatus         = Get-NfiChoiceValue $contract nfi_validationrun nfi_runstatus Completed
    Outcome           = Get-NfiChoiceValue $contract nfi_validationresult nfi_outcome Fail
    ExceptionStatus   = Get-NfiChoiceValue $contract nfi_exception nfi_exceptionstatus Open
    ExceptionType     = Get-NfiChoiceValue $contract nfi_exception nfi_exceptiontype 'Missing information'
    ExceptionSeverity = Get-NfiChoiceValue $contract nfi_exception nfi_severity Medium
}

$tag = "nfit-$([guid]::NewGuid().ToString('N'))"
$journal = Join-Path $directory 'create-candidates.jsonl'
$rows = [System.Collections.Generic.List[object]]::new()
$results = [System.Collections.Generic.List[object]]::new()
$failure = $null
Write-Host "Starting synthetic fixtures for $tag. Recovery journal at $journal"
try {
    Invoke-NfiConstraintCases
}
catch {
    $failure = $_
}
finally {
    $cleanup = @(Remove-NfiTestRows)
    Write-NfiLocalJson -Path (Join-Path $directory 'integration-results.json') -Data ([ordered]@{
        Run                 = $tag
        OrganizationId      = $session.Configuration.OrganizationId
        DataverseUrl        = $session.Configuration.Origin
        Cases               = $results.ToArray()
        Cleanup             = $cleanup
        TestFailure         = if ($failure) { $failure.Exception.Message }
    })
}

$results.ToArray()
$remaining = @($cleanup | Where-Object Result -EQ 'Needs review')
if ($remaining.Count) {
    $testFailure = if ($failure) { " Test failure was $($failure.Exception.Message)" }
    else { '' }
    throw "Cleanup needs review for $($remaining.Path -join ', '). See $directory.$testFailure"
}
if ($failure) { throw $failure }
