# Operator Application

## 1. Nordic Freight Operations

Batch B introduces a model-driven Power Apps application in solution
version `0.1.0.5`. The **Operations** group contains **Bookings** and
**Customers**. Operators review records created by
[manual intake](06-power-automate-workflows.md) and save edits directly
to Dataverse.

## 2. Booking Views

Both views sort by Received At descending and display Booking Reference,
Booking Status, Customer, Origin City, Destination City, Requested Pallet
Count, Requested Weight KG, and Received At.

| View | Configured filter |
|---|---|
| NFI – All Active Bookings | Active records in any booking status |
| NFI – Bookings Awaiting Processing | Active records with Booking Status set to Received or Review required |

## 3. Main Forms

The application selects **NFI - Booking Review** and
**NFI - Customer Management**. Booking Review has six sections.

| Section | Access | Fields |
|---|---|---|
| Intake and traceability | Read-only | Booking reference, intake channel, booking status, sender email, source event key, received at |
| Original request | Read-only | Original request text |
| Customer information | Editable | Customer lookup |
| Route information | Editable | Origin and destination cities and country codes, destination address |
| Cargo information | Editable | Goods description, pallet count, weight in kg |
| Scheduling | Editable | Requested pickup date |

Operators select a customer manually using the lookup. The existing
Customer main form was customized to show the reference, name, country
code, contact email, and owner.

Read-only controls restrict editing in the form only. Dataverse
permissions govern access through other clients. Operators can save
incomplete bookings for later validation.

## 4. Functional Tests

| Test | Observed behavior | Result |
|---|---|---|
| B-T01 | The operator application opened successfully. | Passed |
| B-T02 | A booking created through manual intake appeared in the application. | Passed |
| B-T03 | The customer lookup linked the booking to the selected customer. | Passed |
| B-T04 | Structured field edits persisted after reopening the booking. | Passed |
| B-T05 | The original request and source event key retained their values. | Passed |
| B-T06 | The incomplete booking could be saved for later validation. | Passed |
| B-T07 | Booking status remained Received. | Passed |
| B-T08 | Both views included the expected bookings and sorted by Received At descending. | Partial pass |

The team reviewed both view filters. Runtime exclusion of inactive
records and bookings outside the awaiting-processing statuses remains
untested. See the [evaluation strategy](04-evaluation-strategy.md)
for integrity verification results.

### 4.1. Synthetic Fixtures

Both bookings were saved and reopened successfully with status
**Received**. Preserve these synthetic records for Batch C validation.

| Field | Complete booking | Incomplete booking |
|---|---|---|
| Source Event Key | `MANUAL:nfi-b6-complete-001` | `MANUAL:nfi-b6-incomplete-001` |
| Route | Gothenburg, SE to Oslo, NO | Bergen, NO to Stockholm, SE |
| Pallets | 12 | 8 |
| Weight | 4,800 kg | Intentionally missing |
| Goods | Industrial equipment | Packaged components |
| Customer | Nordic Equipment Demo AS | Intentionally missing |
| Customer Reference | `CUST-NFI-001` | Intentionally missing |
| Pickup date | 2027-01-05 | 2027-01-06 |

### 4.2. Connection Reference Cleanup

After dependency inspection, the team removed both unused Office 365
Outlook connection references and published the solution. The manual
intake workflow retained its Dataverse connection reference.

Replaying the complete request with its existing Source Event ID
`nfi-b6-complete-001` succeeded. The workflow found the existing
booking and executed **Duplicate Booking Skipped**. The enriched
record retained its values, no duplicate appeared, and the active
booking count stayed at five. Fresh booking creation after cleanup
remains untested.

## 5. Booking Review Publishing Incident

**Symptom.** Save and Publish failed in the Power Apps form designer.
Browser DevTools showed HTTP 400, error code `0x80048425`
(`NoncompliantXml`). The response reported “The 'visible' attribute
is not declared.”

**Diagnosis.** The form XML contained `visible="true"` on the
`header` element. Disabling **Show header flyout** changed
`headerdensity` but left the attribute in place.

**Recovery.** A new PowerShell session lacked the required environment
variables, so the temporary authentication configuration was restored.
The team used the existing Dataverse PowerShell module, verified the
environment identity, ran read-only duplicate checks, and obtained
explicit write authorization.

The XML correction removed only the header visibility attribute and
preserved `visible="false"` on the Owner cell. The Dataverse Web API
POST to `systemforms` returned HTTP 204. The team retrieved the
recovered form, included it in the solution, published it, added it
to the application, and tested it. The existing Booking Information
form was preserved.

**Outcome.** The workaround bypassed the publishing failure. The
designer's internal cause and a permanent fix remain unconfirmed.
The subsequent Customer form customization succeeded in the designer.

## 6. Planned Capabilities

Deterministic booking validation, shipment creation, AI extraction,
agent capabilities, and email integration remain future work.
