# Power Automate Workflows

## 1. Manual Booking Intake

Batch A implements `NFI - Booking Intake - Manual` in solution
version `0.1.0.4`. An operator can record a freight request before
shipment details are available. The flow preserves the original
request and uses the source event ID to recognize resubmissions.

## 2. Trigger and Inputs

The manual button trigger requires three strings.

| Input | Trigger property | Validation |
|---|---|---|
| Source Event ID | `text` | Must contain text after trimming. The generated key must fit within 100 characters. |
| Original Request | `text_1` | Must contain text after trimming. The original value must fit within 20,000 characters. |
| Sender Email | `text_2` | Maximum 254 characters. The flow checks length only. |

Only the event ID is normalized. The flow checks the trimmed request
for blank content and stores the original request and sender email
as supplied.

## 3. Processing Sequence

1. `Process_Booking` reads the trigger values through `Raw_Event_ID`,
   `Original_Request`, and `Sender_Email` in that order.
2. `Source_Event_Key` trims the ID, converts it to lowercase, and
   adds the `MANUAL:` prefix. For example, `  EVT-42  ` becomes
   `MANUAL:evt-42`. The prefix uses seven of the 100 characters.
3. `Validate_Input` checks the rules above. Invalid input terminates
   the run before any Dataverse operation.
4. `Find_Existing_Booking` queries Dataverse for the key.
   `Check_Duplicate` runs after a successful lookup.
5. A match runs `Duplicate_Booking_Skipped` and leaves the existing
   record intact. An empty result runs `Create_Booking`.

## 4. Dataverse Integration

The flow uses the solution connection reference
`nfi_sharedcommondataserviceforapps_6c9be` for both operations
on the Booking table (`nfi_bookings`).

### Booking Field Mappings

| Column | Logical name | Value |
|---|---|---|
| Booking Reference | `nfi_bookingreference` | `BKG-` followed by a new GUID |
| Booking Status | `nfi_bookingstatus` | Received (`872010000`) |
| Intake Channel | `nfi_intakechannel` | Manual (`872010001`) |
| Original Request | `nfi_originalrequest` | Original Request input |
| Received At | `nfi_receivedat` | Current UTC time from `utcNow()` |
| Sender Email | `nfi_senderemail` | Sender Email input |
| Source Event Key | `nfi_sourceeventkey` | Normalized manual event key |

### Idempotency

The lookup selects `nfi_bookingid` and `nfi_sourceeventkey` for
at most one matching row. It doubles apostrophes in the key to
escape them in the OData filter.

Operators must reuse the same event ID for a retry and assign a
distinct ID to each new request. A repeated ID skips creation
even if the request text changes.

The Booking table defines an alternate key on `nfi_sourceeventkey`.
The lookup and create are separate operations. If two runs both
find no match, an active alternate key can reject the second
insert. The flow handles that rejection as a processing failure.

## 5. Error Handling

| Condition | Action | Outcome |
|---|---|---|
| Invalid input | `Terminate_Invalid_Input` | Failed with `InvalidInput` |
| Processing scope fails or times out | `Handle_Failure` runs `Terminate_Processing_Failure` | Failed with `BookingProcessingFailed` |

The failure scope runs only when `Process_Booking` returns
`Failed` or `TimedOut`. The invalid input branch terminates
the run directly. The processing error uses a generic message,
so diagnosis requires the action details in run history.

## 6. Functional Test Results

The following results were reported for Batch A.

| Scenario | Result |
|---|---|
| Valid booking creation | Passed |
| Duplicate booking prevention | Passed |
| Invalid input rejection | Passed with `InvalidInput` |
| Injected runtime failure | Passed. `Handle_Failure` ran and returned `BookingProcessingFailed`. |
| Booking creation after removing the temporary failure action | Passed |
| Flow checker | Zero errors and zero warnings |

The solution was exported and unpacked at version `0.1.0.4`.
The exported flow contains no Test Injected Failure action.

## 7. Known Limitations and Remaining Risks

- The flow accepts blank or malformed sender addresses within the
  length limit. It preserves internal whitespace and control
  characters in event IDs.
- Duplicate detection depends on the event ID. The same request
  submitted with a different ID can create another booking.
- Intake stores the request as text. Shipment extraction and
  consistency checks are outside this workflow.
- Concurrent duplicate submissions, timeout handling, and
  production deployment were not tested.
