#Requires -Version 7.4
Set-StrictMode -Version Latest

$script:RepositoryRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$script:RelationshipType = 'Microsoft.Dynamics.CRM.OneToManyRelationshipMetadata'
$script:RelationshipAllowlist = [ordered]@{
    nfi_booking_Customer_nfi_customer                                     = @('nfi_Customer', 'nfi_Booking', 'nfi_Customer')
    nfi_shipment_Booking_nfi_booking                                       = @('nfi_Booking', 'nfi_Shipment', 'nfi_Booking')
    nfi_document_Booking_nfi_booking                                       = @('nfi_Booking', 'nfi_Document', 'nfi_Booking')
    nfi_document_Shipment_nfi_shipment                                     = @('nfi_Shipment', 'nfi_Document', 'nfi_Shipment')
    nfi_validationrun_Booking_nfi_booking                                  = @('nfi_Booking', 'nfi_ValidationRun', 'nfi_Booking')
    nfi_validationrun_Shipment_nfi_shipment                                = @('nfi_Shipment', 'nfi_ValidationRun', 'nfi_Shipment')
    nfi_validationresult_ValidationRun_nfi_validationrun                  = @('nfi_ValidationRun', 'nfi_ValidationResult', 'nfi_ValidationRun')
    nfi_validationresult_ValidationRule_nfi_validationrule                 = @('nfi_ValidationRule', 'nfi_ValidationResult', 'nfi_ValidationRule')
    nfi_exception_Booking_nfi_booking                                      = @('nfi_Booking', 'nfi_Exception', 'nfi_Booking')
    nfi_exception_Shipment_nfi_shipment                                    = @('nfi_Shipment', 'nfi_Exception', 'nfi_Shipment')
    nfi_exception_LatestValidationResult_nfi_validationresult             = @('nfi_ValidationResult', 'nfi_Exception', 'nfi_LatestValidationResult')
}

function Get-NfiConfiguration {
    $uri = $null
    if (-not [uri]::TryCreate($env:NFI_DATAVERSE_URL, [UriKind]::Absolute, [ref]$uri) -or
        $uri.Scheme -ne 'https' -or $uri.HostNameType -ne 'Dns' -or -not $uri.IsDefaultPort -or
        $uri.UserInfo -or $uri.PathAndQuery -ne '/' -or $uri.Fragment) {
        throw 'NFI_DATAVERSE_URL must be an HTTPS Dataverse organization origin.'
    }

    $tenantId = [guid]::Empty
    $organizationId = [guid]::Empty
    if (-not [guid]::TryParse($env:NFI_DATAVERSE_TENANT_ID, [ref]$tenantId) -or $tenantId -eq [guid]::Empty) {
        throw 'NFI_DATAVERSE_TENANT_ID must contain the Microsoft Entra tenant GUID.'
    }
    if (-not [guid]::TryParse($env:NFI_DATAVERSE_ORGANIZATION_ID, [ref]$organizationId) -or $organizationId -eq [guid]::Empty) {
        throw 'NFI_DATAVERSE_ORGANIZATION_ID must contain the Dataverse organization GUID.'
    }

    [pscustomobject]@{
        Origin         = $uri.GetLeftPart([UriPartial]::Authority)
        TenantId       = $tenantId
        OrganizationId = $organizationId
    }
}

function Invoke-NfiHttpRequest {
    param($Session, [string]$Method, [string]$Path, $Body, [hashtable]$Headers)

    $uri = [uri]::new("$($Session.Configuration.Origin)/api/data/v9.2/$Path")
    if ($uri.GetLeftPart([UriPartial]::Authority) -cne $Session.Configuration.Origin -or
        -not $uri.AbsolutePath.StartsWith('/api/data/v9.2/', [StringComparison]::Ordinal) -or
        $uri.Fragment -or $Path -match '^[/\\]|^[a-z][a-z0-9+.-]*:|[\r\n]') {
        throw 'The request path must remain within the configured Dataverse Web API.'
    }

    $requestHeaders = @{
        Accept             = 'application/json'
        'OData-Version'    = '4.0'
        'OData-MaxVersion' = '4.0'
    }
    if ($Headers) {
        foreach ($name in $Headers.Keys) {
            if ($name -notin @('Consistency', 'If-None-Match', 'If-Match', 'MSCRM.MergeLabels', 'MSCRM.SuppressDuplicateDetection')) {
                throw "Unsupported Dataverse request header '$name'."
            }
            $requestHeaders[$name] = $Headers[$name]
        }
    }

    try {
        $token = (Get-AzAccessToken -ResourceUrl $Session.Configuration.Origin -TenantId $Session.Configuration.TenantId.Guid `
            -DefaultProfile $Session.AzContext -AsSecureString -ErrorAction Stop -Verbose:$false -Debug:$false).Token
        if ($token -isnot [securestring] -or $token.Length -eq 0) { throw 'Secure token missing.' }
    }
    catch {
        throw 'Could not acquire a secure Dataverse access token. Check the Az.Accounts session and tenant.'
    }

    $request = @{
        Uri                       = $uri
        Method                    = $Method
        Headers                   = $requestHeaders
        Authentication            = 'Bearer'
        Token                     = $token
        MaximumRedirection        = 0
        TimeoutSec                = 120
        SkipHttpErrorCheck        = $true
        StatusCodeVariable        = 'statusCode'
        ErrorAction               = 'Stop'
        Verbose                   = $false
        Debug                     = $false
    }
    if ($Method -eq 'Get' -and $requestHeaders['If-None-Match'] -ceq 'null') {
        $request.SkipHeaderValidation = $true
    }
    if ($null -ne $Body) {
        $request.ContentType = 'application/json; charset=utf-8'
        $request.Body = ConvertTo-Json -InputObject $Body -Depth 100 -Compress -WarningAction Stop
    }

    try {
        $statusCode = 0
        $data = Invoke-RestMethod @request
    }
    catch {
        throw "Dataverse $Method $($uri.AbsolutePath) failed before a usable HTTP response was received. A write outcome may be unknown."
    }
    if ($statusCode -lt 100) { throw 'Dataverse did not return a valid HTTP status.' }

    [pscustomobject]@{ StatusCode = [int]$statusCode; Body = $data }
}

function Connect-NfiDataverse {
    [CmdletBinding()]
    param([switch]$AllowWrite)

    $configuration = Get-NfiConfiguration
    Import-Module Az.Accounts -ErrorAction Stop
    $null = Disable-AzContextAutosave -Scope Process -ErrorAction Stop
    $context = Get-AzContext -ErrorAction Stop
    if (-not $context -or -not $context.Tenant -or $context.Tenant.Id -ne $configuration.TenantId.Guid) {
        throw 'The Az.Accounts context does not match NFI_DATAVERSE_TENANT_ID. Sign in to the configured tenant.'
    }

    $session = [pscustomobject]@{
        Configuration = $configuration
        AzContext      = $context
        Verified       = $false
        AllowWrite     = [bool]$AllowWrite
    }
    $identity = Invoke-NfiHttpRequest -Session $session -Method Get -Path 'WhoAmI()'
    $actual = [guid]::Empty
    if ($identity.StatusCode -ne 200 -or -not $identity.Body -or
        -not $identity.Body.PSObject.Properties['OrganizationId'] -or
        -not [guid]::TryParse($identity.Body.OrganizationId, [ref]$actual) -or
        $actual -ne $configuration.OrganizationId) {
        throw 'WhoAmI organization verification failed. Check NFI_DATAVERSE_URL and NFI_DATAVERSE_ORGANIZATION_ID.'
    }
    $session.Verified = $true
    $session
}

function Invoke-NfiDataverseRequest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)][ValidateSet('Get', 'Post', 'Put', 'Delete')][string]$Method,
        [Parameter(Mandatory)][string]$Path,
        $Body,
        [hashtable]$Headers,
        [switch]$ReturnResponse
    )

    if (-not $Session.Verified) { throw 'A verified Dataverse session is required.' }
    if ($Method -ne 'Get' -and -not $Session.AllowWrite) { throw 'Dataverse session is read-only.' }
    $response = Invoke-NfiHttpRequest -Session $Session -Method $Method -Path $Path -Body $Body -Headers $Headers
    if ($ReturnResponse) { return $response }

    if ($response.StatusCode -lt 200 -or $response.StatusCode -ge 300) {
        $code = Get-NfiDataverseErrorCode $response
        throw "Dataverse $Method $Path failed (HTTP $($response.StatusCode), code $code)."
    }
    $response.Body
}

function Get-NfiDataverseErrorCode {
    param($Response)

    $code = if ($Response.Body -is [System.Collections.IDictionary] -and
        $Response.Body['error'] -is [System.Collections.IDictionary]) {
        $Response.Body['error']['code']
    }
    elseif ($Response.Body -is [pscustomobject] -and $Response.Body.PSObject.Properties['error'] -and
        $Response.Body.error -and $Response.Body.error.PSObject.Properties['code']) {
        $Response.Body.error.code
    }
    if ($code -match '^0x[0-9a-fA-F]{8}$') { return $code.ToLowerInvariant() }
    'unavailable'
}

function Read-NfiXml {
    param([string]$Path)

    $settings = [System.Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $reader = [System.Xml.XmlReader]::Create($Path, $settings)
    try {
        $document = [xml]::new()
        $document.Load($reader)
        $document
    }
    finally { $reader.Dispose() }
}

function Get-NfiSolutionContract {
    [CmdletBinding()]
    param([string]$SolutionRoot = (Join-Path $script:RepositoryRoot 'solutions/NordicFreightIntelligence'))

    $manifest = (Read-NfiXml (Join-Path $SolutionRoot 'Other/Solution.xml')).SelectSingleNode('/ImportExportXml/SolutionManifest')
    if ($manifest.UniqueName -cne 'NordicFreightIntelligence' -or $manifest.Managed -ne '0') {
        throw 'Expected the unpacked unmanaged NordicFreightIntelligence solution.'
    }
    $index = Read-NfiXml (Join-Path $SolutionRoot 'Other/Relationships.xml')
    $details = foreach ($file in Get-ChildItem -LiteralPath (Join-Path $SolutionRoot 'Other/Relationships') -Filter 'nfi_*.xml' -File) {
        (Read-NfiXml $file.FullName).SelectNodes('/EntityRelationships/EntityRelationship')
    }

    $relationships = foreach ($name in $script:RelationshipAllowlist.Keys) {
        $parent, $child, $lookup = $script:RelationshipAllowlist[$name]
        $indexMatch = @($index.SelectNodes('/EntityRelationships/EntityRelationship') | Where-Object Name -CEQ $name)
        $detailMatch = @($details | Where-Object Name -CEQ $name)
        if ($indexMatch.Count -ne 1 -or $detailMatch.Count -ne 1) {
            throw "Expected one index entry and one definition for relationship '$name'."
        }
        $definition = $detailMatch[0]
        $childRole = $definition.SelectSingleNode('EntityRelationshipRoles/EntityRelationshipRole[RelationshipRoleType="1"]')
        $parentRole = $definition.SelectSingleNode('EntityRelationshipRoles/EntityRelationshipRole[RelationshipRoleType="0"]')
        if ($definition.EntityRelationshipType -cne 'OneToMany' -or
            $definition.ReferencedEntityName -cne $parent -or $definition.ReferencingEntityName -cne $child -or
            $definition.ReferencingAttributeName -cne $lookup -or
            $childRole.NavigationPropertyName -cnotmatch '^nfi_[A-Za-z0-9_]+$' -or
            $parentRole.NavigationPropertyName -cnotmatch '^nfi_[A-Za-z0-9_]+$') {
            throw "Unexpected unpacked relationship definition for '$name'."
        }
        [pscustomobject]@{
            SchemaName                  = $name
            ReferencedEntity            = $parent.ToLowerInvariant()
            ReferencingEntity           = $child.ToLowerInvariant()
            ReferencingAttribute        = $lookup.ToLowerInvariant()
            ReferencedNavigation       = [string]$parentRole.NavigationPropertyName
            ReferencingNavigation      = [string]$childRole.NavigationPropertyName
            ExportedDelete              = [string]$definition.CascadeDelete
        }
    }

    $tableNames = @($relationships.ReferencedEntity + $relationships.ReferencingEntity | Sort-Object -Unique)
    $manifestTables = @($manifest.SelectNodes('RootComponents/RootComponent[@type="1"]') | ForEach-Object { $_.GetAttribute('schemaName') })
    if (Compare-Object $tableNames $manifestTables -CaseSensitive) { throw 'The solution table manifest differs from the eight expected project tables.' }

    $tables = @{}
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $SolutionRoot 'Entities') -Filter 'Entity.xml' -Recurse -File) {
        $table = (Read-NfiXml $file.FullName).SelectSingleNode('/Entity/EntityInfo/entity')
        $logicalName = $table.Name.ToLowerInvariant()
        if ($logicalName -cnotin $tableNames) { continue }
        if ($tables.ContainsKey($logicalName) -or $table.EntitySetName -cnotmatch '^nfi_[a-z0-9_]+$') {
            throw "Invalid or duplicate table definition for '$logicalName'."
        }
        $primary = $table.SelectSingleNode('attributes/attribute[Type="primarykey"]/LogicalName').InnerText
        if ($primary -cne "${logicalName}id") { throw "Unexpected primary identifier for '$logicalName'." }
        $keys = @(foreach ($key in $table.SelectNodes('EntityKeys/EntityKey')) {
            [pscustomobject]@{
                SchemaName  = $key.Name
                LogicalName = $key.LogicalName
                Columns     = @($key.SelectNodes('EntityKeyAttributes/AttributeName') | ForEach-Object InnerText)
            }
        })
        $tables[$logicalName] = [pscustomobject]@{
            SchemaName       = $table.Name
            LogicalName      = $logicalName
            EntitySetName    = $table.EntitySetName
            PrimaryId        = $primary
            Columns          = @($table.SelectNodes('attributes/attribute/LogicalName') | ForEach-Object InnerText | Where-Object { $_ -clike 'nfi_*' })
            Keys             = $keys
            Definition       = $table
        }
    }
    if ($tables.Count -ne 8 -or @($tables.Values | ForEach-Object { $_.Keys }).Count -ne 10) {
        throw 'Expected eight project tables and ten alternate keys in the unpacked solution.'
    }
    [pscustomobject]@{ Relationships = $relationships; Tables = $tables; Root = $SolutionRoot; Version = $manifest.Version }
}

function Get-NfiChoiceValue {
    param($Contract, [string]$Table, [string]$Column, [string]$Label)

    $attribute = $Contract.Tables[$Table].Definition.SelectSingleNode("attributes/attribute[LogicalName='$Column' and Type='picklist']")
    if (-not $attribute) { throw "Picklist '$Table.$Column' is missing from the unpacked solution." }
    $options = $attribute.SelectSingleNode('optionset')
    $globalName = $attribute.SelectSingleNode('OptionSetName')
    if ($globalName) {
        if ($globalName.InnerText -cnotmatch '^nfi_[a-z0-9_]+$') { throw "Invalid global choice name for '$Table.$Column'." }
        $options = (Read-NfiXml (Join-Path $Contract.Root "OptionSets/$($globalName.InnerText).xml")).DocumentElement
    }
    if (-not $options) { throw "No choice definition for '$Table.$Column'." }
    $matches = @($options.SelectNodes('options/option') | Where-Object {
        $_.SelectSingleNode('labels/label[@languagecode="1033"]').GetAttribute('description') -ceq $Label
    })
    if ($matches.Count -ne 1 -or $matches[0].GetAttribute('IsHidden') -eq '1') {
        throw "Expected one visible English choice '$Label' in '$Table.$Column'."
    }
    [int]$matches[0].GetAttribute('value')
}

function Get-NfiRelationshipPlan {
    param($Session, $Contract)

    foreach ($target in $Contract.Relationships) {
        $route = "RelationshipDefinitions(SchemaName='$($target.SchemaName)')/$script:RelationshipType"
        $metadata = Invoke-NfiDataverseRequest -Session $Session -Method Get -Path $route -Headers @{
            Consistency = 'Strong'
            'If-None-Match' = 'null'
        }
        $id = [guid]::Empty
        if ($metadata.SchemaName -cne $target.SchemaName -or $metadata.RelationshipType -cne 'OneToManyRelationship' -or
            $metadata.IsCustomRelationship -ne $true -or
            $metadata.ReferencedEntity -cne $target.ReferencedEntity -or
            $metadata.ReferencedAttribute -cne $Contract.Tables[$target.ReferencedEntity].PrimaryId -or
            $metadata.ReferencingEntity -cne $target.ReferencingEntity -or
            $metadata.ReferencingAttribute -cne $target.ReferencingAttribute -or
            $metadata.ReferencedEntityNavigationPropertyName -cne $target.ReferencedNavigation -or
            $metadata.ReferencingEntityNavigationPropertyName -cne $target.ReferencingNavigation -or
            -not [guid]::TryParse($metadata.MetadataId, [ref]$id) -or $id -eq [guid]::Empty -or
            -not $metadata.PSObject.Properties['AssociatedMenuConfiguration'] -or
            $metadata.CascadeConfiguration.Delete -cnotin @('RemoveLink', 'Restrict', 'Cascade')) {
            throw "Unexpected Dataverse metadata for relationship '$($target.SchemaName)'."
        }
        foreach ($action in @('Assign', 'Archive', 'Merge', 'Reparent', 'Share', 'Unshare', 'RollupView')) {
            if (-not $metadata.CascadeConfiguration.PSObject.Properties[$action]) {
                throw "Incomplete cascade configuration for '$($target.SchemaName)'."
            }
        }
        [pscustomobject]@{
            SchemaName        = $target.SchemaName
            Parent            = $target.ReferencedEntity
            Child             = $target.ReferencingEntity
            Lookup            = $target.ReferencingAttribute
            CurrentDelete     = $metadata.CascadeConfiguration.Delete
            ProposedDelete    = 'Restrict'
            RequiresChange    = $metadata.CascadeConfiguration.Delete -cne 'Restrict'
            MetadataId        = $id
            Metadata          = $metadata
        }
    }
}

function New-NfiRelationshipPayload {
    param($Metadata, [switch]$Restrict)

    # Copy the full response. Remove transport annotations and the caller-specific read-only label.
    $payload = ConvertTo-Json -InputObject $Metadata -Depth 100 -Compress -WarningAction Stop |
        ConvertFrom-Json -AsHashtable -Depth 100
    foreach ($name in @($payload.Keys | Where-Object { $_ -like '@odata.*' })) {
        [void]$payload.Remove($name)
    }
    $payload['@odata.type'] = "#$script:RelationshipType"
    $menu = $payload['AssociatedMenuConfiguration']
    if ($menu -and $menu['Label']) { [void]$menu['Label'].Remove('UserLocalizedLabel') }
    if ($Restrict) { $payload['CascadeConfiguration']['Delete'] = 'Restrict' }
    $payload
}

function ConvertTo-NfiComparablePayload {
    param($Metadata)

    $definition = New-NfiRelationshipPayload -Metadata $Metadata
    [void]$definition.Remove('HasChanged')
    $menu = $definition['AssociatedMenuConfiguration']
    $label = if ($menu) { $menu['Label'] }
    if ($label -and $label['LocalizedLabels']) {
        $label['LocalizedLabels'] = @($label['LocalizedLabels'] | Sort-Object LanguageCode)
        foreach ($translation in $label['LocalizedLabels']) { [void]$translation.Remove('HasChanged') }
    }
    ConvertTo-Json -InputObject $definition -Depth 100 -Compress -WarningAction Stop
}

function Test-NfiRelationshipMetadata {
    param($ExpectedPayload, $ActualMetadata)

    $expected = [System.Text.Json.Nodes.JsonNode]::Parse((ConvertTo-NfiComparablePayload $ExpectedPayload))
    $actual = [System.Text.Json.Nodes.JsonNode]::Parse((ConvertTo-NfiComparablePayload $ActualMetadata))
    [System.Text.Json.Nodes.JsonNode]::DeepEquals($expected, $actual)
}

function Assert-NfiRelationshipProtection {
    param([object[]]$Plan)

    $unprotected = @($Plan | Where-Object RequiresChange)
    if ($unprotected.Count) {
        throw "Expected Restrict for $($unprotected.SchemaName -join ', ')."
    }
}

function New-NfiLocalRunDirectory {
    param([ValidateSet('relationships', 'integrity')][string]$Purpose)

    $root = Join-Path $script:RepositoryRoot '.nfi-local'
    $name = '{0}-{1}-{2}' -f $Purpose, [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ'), [guid]::NewGuid().ToString('N')
    [System.IO.Directory]::CreateDirectory((Join-Path $root $name)).FullName
}

function Write-NfiLocalJson {
    param([string]$Path, $Data)

    ConvertTo-Json -InputObject $Data -Depth 100 -WarningAction Stop | Set-Content -LiteralPath $Path -Encoding utf8 -ErrorAction Stop
}

Export-ModuleMember -Function Connect-NfiDataverse, Invoke-NfiDataverseRequest, Get-NfiDataverseErrorCode,
    Get-NfiSolutionContract, Get-NfiChoiceValue, Get-NfiRelationshipPlan, New-NfiRelationshipPayload,
    Test-NfiRelationshipMetadata, Assert-NfiRelationshipProtection, New-NfiLocalRunDirectory, Write-NfiLocalJson
