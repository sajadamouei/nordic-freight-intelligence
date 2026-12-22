# Data Model

## 1. Overview

The platform uses Microsoft Dataverse as its operational
data platform.

Custom tables use the `nfi` publisher prefix and share
a relational data model.

## 2. Customer Table

Stores organizations requesting freight transportation services.

### Table Configuration

| Property | Value |
|---|---|
| Display name | Customer |
| Schema name | nfi_Customer |
| Logical name | nfi_customer |
| Table type | Standard |
| Ownership | User or team |

### Column Definitions

| Column | Logical name | Type | Required |
|---|---|---|---|
| Customer ID | nfi_customerid | GUID | Yes |
| Customer Name | nfi_customername | Text (200) | Yes |
| Customer Reference | nfi_customerreference | Text (50) | Yes |
| Country Code | nfi_countrycode | Text (2) | Yes |
| Contact Email | nfi_contactemail | Email (254) | No |

### Keys

- Primary key: nfi_customerid
- Alternate key: nfi_customerreferencekey
- Alternate key column: nfi_customerreference

The alternate key provides a unique business identifier
for external system integration.

### Design Decisions

- Customer references support external system integration.
- Country codes follow ISO 3166-1 alpha-2 conventions.
- Built-in Dataverse status fields manage active and inactive records.
- System-generated GUIDs identify internal records.

### Data Normalization

Customer references must be normalized before validation
and persistence.

Testing revealed that a reference containing a leading tab
character could be stored alongside a visually identical
reference.

Normalization must address:

- Leading and trailing whitespace
- Hidden control characters
- Consistent identifier casing
- Invalid identifier formats

Normalization is planned for the data intake layer and
has not yet been implemented.

### Functional Test Results

Test date: 2026-12-14

| Test ID | Scenario | Result |
|---|---|---|
| TC-CUS-001 | Insert unique customer records | Passed |
| TC-CUS-002 | Update a reference to an existing exact value | Save rejected |
| TC-CUS-003 | Verify persisted records through Web API | Passed |
| TC-CUS-004 | Insert reference containing hidden whitespace | Normalization required |

The exact duplicate update was rejected by the editor.
The detailed database error was not captured.

The hidden-whitespace scenario will be included in the
future evaluation dataset.
