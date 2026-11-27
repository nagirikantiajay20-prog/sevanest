# Worker change, Find another worker and replacement: implementation

Customer app only. Updated 2026-11-09 against the confirmed backend contract: `docs/openapi.json` (copied from the supplied `openapi.json`) plus the replacement workflow contract text supplied in chat. The standalone `docs/api/replacement-workflow-contract.md` was not available as a file. No backend, schema or live call was touched; every test uses fakes. Nothing is committed.

## 1. Verified endpoints and payloads (docs/openapi.json)

| Call | Body / query | Result |
|---|---|---|
| `POST /replacement-requests` (+ `Idempotency-Key`) | `{bookingId, reasonCode, reason?, notes?, neededFrom?}` | 201 `ReplacementView` |
| `GET /replacement-requests/{id}` | | `ReplacementDetailView` (+ `timeline[]`, customer `decisionMessage`) |
| `GET /replacement-requests/{id}/alternatives?page&limit=20` | | `{data: WorkerCard[], meta}`; approved requests only |
| `POST /replacement-requests/{id}/select` (+ key) | `{workerId}` | `ReplacementView` COMPLETED, `replacementBookingId` set |
| `POST /replacement-requests/{id}/cancel` (+ key) | | `ReplacementView` CANCELLED |
| `POST /bookings/{id}/reopen-matching` (+ key) | completed path `{reasonCode, reason?, notes?}`; scheduled path: no reason | completed: `FindAnotherWorkerResponse {request, originalBooking, successorBooking}`; scheduled: the booking |
| `GET /reference-data` | | `replacementReasons: [{code, label}]` |

Admin-only and NOT integrated: `/admin/replacement-requests/*`, `/admin/replacement-reasons`, `POST /admin/payments/{paymentId}/refund`, `POST /admin/bookings/{id}/reopen-matching`. No customer screen offers refund approval.

## 2. Reason codes and reference data

Fixed enum: `WORK_QUALITY, BEHAVIOUR, ATTENDANCE, MISMATCH, WORKER_UNAVAILABLE, OTHER`.

`replacementReasonsProvider` (`replacement_providers.dart`) reads `replacementReasons` of `GET /reference-data`. Errors reach the UI (no swallowing, no auto-retry delay). `ReasonOption.listFrom` keeps known codes only, once each, with a non-empty backend label, and drops entries marked `isEnabled` / `enabled` false. The form shows loading, error + Retry, empty, and the backend labels; the exact code is submitted. The fixed list `mockReplacementReasons` is used only in mock-API mode (no backend). A `REPLACEMENT_REASON_DISABLED` answer reloads the list and clears the choice.

## 3. Validation (`booking/domain/worker_change.dart`, `WorkerChangeInput.validate`)

| Field | Rule |
|---|---|
| reasonCode | mandatory, must be in the enabled list |
| reason (description) | optional, max 1000, trimmed; required for `OTHER` |
| notes | optional, max 500, trimmed |

Both text fields show character counters and cap input. Submit stays disabled while invalid and validation runs before any request. The old 2000-character notes limit and `replacementNotesMaxProvider` are removed.

## 4. Eligibility and flows

- **Active-service replacement**: only `ACTIVE` bookings (the `replace` action is derived for ACTIVE only). `CONFIRMED` / `PENDING_PAYMENT` show an explanation ("Changing the worker before service starts") and the ACTIVE-only endpoint is never called; no pre-service flow or approval is simulated. An unexpected `422 REPLACEMENT_NOT_ELIGIBLE` locks the form with the not-eligible message. Admin approval is required before alternatives; select creates the successor (`MATCHED`) and marks the original `REPLACED`; cancel returns the original to `ACTIVE`. Status, timeline, paged alternatives, select and withdraw were already implemented and only changed for the reason fields and `decisionMessage`.
- **Find another worker, completed interview/trial** (`BookingDetailScreen` -> `FindAnotherSheet`): a reason sheet using the same form, then one `reopen-matching` with `reasonCode` (+ `reason`, `notes`). The parsed response (`FindAnotherResult`: request, original `REPLACED` with the former worker kept, successor `NEW_REQUEST` without a worker, `replacesBookingId`) drives the outcome. Booking, list, interview and home caches are invalidated and the app opens the successor booking. Nothing is set locally, the original booking and interview history are never deleted, and the admin does the matching, so the worker search is no longer opened.
- **Find another worker, scheduled but incomplete** (interview detail "not a fit" via `BookingRepository.reopenMatching`): a separate path with an empty body, no reason/notes and no key. The same booking returns to `MATCHED` as the server reports after a re-read; no successor.

## 5. Payments

Replacement is free. No code path creates a payment, refunds, transfers or edits amounts on create / select / cancel / find-another. Existing payments stay on the original booking; the successor follows the normal booking/payment lifecycle and shows only what the booking APIs return. Tests assert that no payment, refund or cancel call is made.

## 6. Idempotency and uncertain writes

- Replace form and Find-another sheet: one UUID per logical request; a retry reuses it; editing the form makes a new one. Select uses a key per chosen worker; withdraw has one key.
- Repeated taps are blocked while sending.
- Timeout / lost answer: the app never reports failure for an unknown outcome and never makes a new key to resubmit. Replace looks up the open request of the booking; Find-another re-reads the booking: `REPLACED` means it went through (the successor is found in the replacement chain), otherwise the message says the result is not confirmed and the retry reuses the same key.
- `IDEMPOTENCY_IN_PROGRESS` (409): "still processing", same key. `IDEMPOTENCY_KEY_REUSED` (422): ask the customer to review and resend with a new key. `INVALID_TRANSITION` (409): the booking is refreshed.
- **Limitation**: the backend documents idempotent replay, booking/request locks and a unique successor relation, but its endpoint integration tests are unverified (no PostgreSQL/Redis available). Server-side duplicate protection is NOT guaranteed or verified by this client. The scheduled-path `reopen-matching` sends no key.

## 7. Errors

`failureMessage` maps `REPLACEMENT_NOT_ELIGIBLE`, `REPLACEMENT_REASON_DISABLED`, `IDEMPOTENCY_KEY_REUSED` and `IDEMPOTENCY_IN_PROGRESS`, on top of the existing 401 / 403 / 404 / validation / network / timeout / server mapping. No raw backend text or stack traces are shown. Token refresh is untouched.

## 8. Files

Added: `lib/features/booking/domain/worker_change.dart`, `lib/features/booking/presentation/widgets/find_another_sheet.dart`, `lib/features/replacement/presentation/widgets/worker_change_form.dart`, `docs/openapi.json`, `test/features/replacement/worker_change_reasons_test.dart`.

Modified: booking `booking.dart`, `booking_repository_remote.dart`, `booking_repository_mock.dart`, `booking_detail_screen.dart`; replacement `replacement.dart`, `replacement_repository_remote.dart`, `replacement_repository_mock.dart`, `replacement_providers.dart`, `replacement_labels.dart`, `replacement_request_screen.dart`, `replacement_status_screen.dart`; `core/localization/failure_message.dart`; `lib/l10n/app_en.arb` (+ generated); tests `booking_test.dart`, `replacement_repository_test.dart`, `replacement_screens_test.dart`, `worker_change_contract_test.dart`. Earlier uncommitted work (`glass_parts.dart` counter) is kept.

## 9. Tests and results

See the final report for exact counts. New coverage: reasons parsing and states, validation boundaries (notes 500/501, reason 1000/1001, OTHER), create payload, timeline / `decisionMessage`, select, error mapping, Find-another payload / response / timeout / 403 / 409 / 422, scheduled path, ACTIVE-only eligibility, and the sheet flows (one call, keys, retry reuse, lost answer, disabled reason, 409 refresh).

### 9.1 Coverage pass (2026-11-09)

Overall line coverage 90.53% (23,221/25,650) -> 90.88% (23,311/25,650); the rest is the pre-existing legacy baseline, untouched. All 11 feature files are now at 100% (before: replacement_repository_remote 98.2, worker_change_form 96.0, find_another_sheet 91.7, replacement_repository_mock 92.0, failure_message 91.3, booking_repository_mock 89.6, replacement_request_screen 89.1, replacement_providers 85.4; worker_change, replacement, booking_repository_remote already 100). No uncovered lines remain in them.

Suite: 1,415 passed, 0 failed, 12 skipped (pre-existing skips); `dart format .` 0 changes, `flutter analyze` no issues. No production code changed.

Added tests (fakes only, no live backend):
- `test/features/replacement/worker_change_coverage_test.dart`: live `/reference-data` provider (parse, missing/wrong-type/non-map body -> empty, 500 and connection error surface as errors without auto-retry), live vs mock repository selection, remote `neededFrom` present/omitted, replacement mock (reject, notes trim, list by booking, chain successor), booking mock (rebook, history search, repeated create key), `failureMessage` codes.
- `replacement_screens_test.dart`: `REPLACEMENT_REASON_DISABLED` (pick cleared, new key), `IDEMPOTENCY_KEY_REUSED`, other 422, `IDEMPOTENCY_IN_PROGRESS` (same key on retry), 409 with nothing open, 404 lock, duplicate Submit sends once, needed-from pick / clear / cancel, request-without-open locks, booking-load Retry.
- `booking_test.dart` (Find another sheet): `IDEMPOTENCY_KEY_REUSED`, other 422, in-progress, offline (nothing sent, same key), `UnknownFailure` (not confirmed), server error (generic text), each leaving the sheet open and retryable.
- `worker_change_reasons_test.dart`: Retry buttons in the reasons error and empty states.

## 10. Remaining backend dependencies

1. Staging confirmation of idempotency and of concurrent select / find-another behaviour (backend integration tests blocked).
2. The real `GET /reference-data` response (the list is verified against controller/DTO source only).
3. What `reopen-matching` returns from the scheduled state (the client re-reads the booking either way).
4. Pre-service worker change stays unsupported by the backend.
