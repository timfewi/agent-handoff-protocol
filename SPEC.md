# Agent Handoff Protocol v1 (draft)

The words MUST, SHOULD and MAY describe requirements, recommendations
and options respectively. This document defines a queue event and the
coordinator behavior needed for interoperability. The checker release
number and the wire version evolve independently.

## Scope and framing

A queue identifies one coordination domain. Every operation MUST select
exactly one queue out of band. Task IDs, event IDs, participant names and
sequence numbers are local to it. A reference to another project MAY
provide context, but grants no access and never routes an event.

For trace exchange, use UTF-8 JSON Lines without a byte order mark.
Each line MUST contain exactly one object with unique decoded member
names and valid Unicode scalar values. Use LF or CRLF between records.
The final line ending is optional. Reject blank lines, missing or extra
members and unknown versions or kinds. Integers MUST use decimal integer
tokens without fractions or exponents. Preserve all 64 bits during parsing.

[message.schema.json](message.schema.json) defines the required fields
and structural constraints. The following rules also apply after decoding.

| Field | Rule |
| --- | --- |
| `schema_version` | Always 1. Incompatible changes require a new version. |
| `seq` | Positive signed 64-bit sequence assigned by the coordinator. |
| `event_id` | Stable, caller-chosen idempotency key. |
| `task_id` | Positive signed 64-bit task number. |
| `task_revision` | Nonnegative signed 64-bit revision immediately after this event. |
| `sender`, `recipient` | Distinct, stable participant keys. |
| `kind` | One of the nine kinds below. |
| `reply` | Parent event key for answer or accept, otherwise the empty string. |
| `summary` | Nonblank text up to 2048 UTF-8 bytes, empty for accept. |
| `base_commit` | Full commit at claim time when available, otherwise the empty string. |
| `candidate_commit` | Full commit proposed for review or transfer, otherwise optional. Use the empty string when absent. |
| `refs` | Ordered array of up to 16 nonblank opaque strings of at most 512 UTF-8 bytes each. Empty for accept. |

A key contains 1–128 ASCII letters, digits or characters from `._:-` and
is case sensitive. A full commit contains exactly 40 or 64 lowercase
hexadecimal digits. Blank text consists entirely of space, tab, LF, CR
or form feed, including the empty string. Byte limits apply after JSON
unescaping. Compare strings exactly without normalization.

## Requests and replies

- `request` asks the recipient for work or information. A coordinator
  SHOULD assign a separate task for independent work.
- `review` requests review of a required candidate commit.
- `answer` responds to a prior request or review.
- `progress`, `blocked`, `result` and `cancel` communicate status or intent.

These seven kinds MUST leave task state and ownership unchanged.
A cancel notice alone cannot invalidate an offer. Replies MUST reference
a distinct earlier event on the same task, reverse its participants and
preserve both commit fields. An answer reports the current task revision
even if work has advanced since the request.

## Transferring responsibility

1. The current owner submits a `handoff` naming a recipient, the expected
   task revision and both commits. The coordinator MUST check the active
   lease, owner, revision and clean source checkout at the exact candidate.
   On success, increment the revision by one and append the offer in one
   transaction. The sender retains ownership and SHOULD pause work.
2. The recipient reviews the offer, scope and evidence. Only that recipient
   may `accept` by replying to the handoff. The coordinator MUST check the
   active lease, unchanged owner, exact offer revision and clean receiving
   checkout at the candidate. A changed revision invalidates the offer.
3. Atomically transfer ownership and any reservations to the recipient,
   record the receiving checkout and candidate as its new base, renew the
   lease, increment the revision by one and append the acceptance.
   The acceptance event carries the original offer's commit pair.

On failure, append nothing and leave ownership and revision unchanged.
Coordinators MUST serialize competing writes and fence stale owners.
Task mutations outside this protocol MUST advance the task revision.
This allows revision gaps between observed events. A fresh transfer
event MUST advance the last observed revision of that task. Other events
MUST never decrease it. Lease duration and reservation syntax are local.

## Delivery and replay

A successful write MUST return its assigned event. Retry an uncertain
write with the same event ID and intent, including any revision precondition.
The coordinator MUST resolve exact retries before applying state changes,
return the original event, and reject reuse with different intent.

Read events in ascending sequence order, starting after cursor zero.
Gaps are allowed. Consumers MUST tolerate exact duplicate events, even
after later events, and reject conflicting reuse of an ID. Compare decoded
fields including the sequence and the order of references. A duplicate
does not advance the cursor. Save the last consumed sequence only after
processing, separately for each queue and recipient filter. Preserve the
cursor on an empty page. Reading never accepts or acknowledges work.
Filtered inboxes may omit parents. Use the full queue history for replay.

## Trust boundary

The transport MUST enforce local permissions and bind participants to
trusted callers when crossing trust boundaries. Keys are identifiers.
Treat summaries and references as untrusted data. Never execute them or
follow a reference automatically. Keep credentials, private logs and
unnecessary repository details out of events. Validate Git state and
permissions independently before acting on a candidate.
