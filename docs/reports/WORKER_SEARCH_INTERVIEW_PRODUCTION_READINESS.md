# Worker Search and Interview Scheduling: Production Readiness

Date: 2026-12-14. App: Customer (Flutter). Branch: `fix/home-empty-state-budget-validation` (base `827424c`).
Backend: deployed dev host `https://sevanest-backend.onrender.com/api/v1`, approved customer test account.

## A. Executive summary

**Readiness: READY FOR QA WITH KNOWN LIMITATIONS.** Not ready for production: native devices, push delivery and the worker's response were not verified, and the backend accepts interview starts inside its own documented notice period.

| Measure | Value |
| --- | --- |
| Journey scenarios investigated (section C) | 22 |
| PASS | 14 |
| PARTIAL | 3 |
| FAIL | 1 (same-day notice, backend) |
| BLOCKED | 4 |
| App defects confirmed and fixed (section B) | 21 |
| Known open app defects in this flow | None found |
| Backend dependencies (section H) | 7 |
| Environment blockers | No Android emulator or connected device, no macOS, no worker test login, one customer test account |

The previous review's report is not in this repository (it is uncommitted in a second checkout, which was read and left unchanged). Its conclusions were re-checked rather than assumed.

## B. Before and after

"Unit/widget" means automated tests with fakes. "Live" means the deployed dev backend. All rows are fixed in the working tree.

| ID | Issue | Severity | Root cause | Fix | Before | After | Evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| WS-01 | Search ignored working hours | P1 | Hours were never sent | Send `availableFrom` / `availableTo` from the draft | Workers not free at those hours listed | Backend filters by hours | Unit/widget; live parameter validation |
| WS-02 | Area name sent as `areaId` | P1 | Name fallback | Require the area id | Live 400 | Clear area error | Live 400; unit |
| WS-03 | Old results selectable and appended after criteria change; filters carried to another service | P2 | Previous provider value reused | Hide stale results, guard paging, reset filters on service change | Wrong workers shown | Only current results | Widget |
| WS-04 | "Best match" sort label | P3 | No backend ranking behind it (`sort=BEST` is 400) | Removed | Implied ranking | Experience / Rating only | Live 400; widget |
| WS-05 | Card showed only the first availability window | P3 | Took `first` | Show all | Hours hidden | All windows | Widget |
| IV-01 | Any minute could be typed as interview time | P1 | Clock picker with client-side window checks | Offer only backend start times | Unbookable times sent | Exact slots only | Widget; live |
| IV-02 | Changing the date kept the chosen time | P2 | Slot not cleared | Clear and re-read | Time not offered that day | Choose again | Widget |
| IV-03 | Date strip animation assertion | P3 | Overshooting curve gave negative blur | `easeOutCubic` | Debug assertion | None | Widget |
| IV-04 | Today and past judged in device time | P2 | Device clock | Use India time | Wrong day abroad | IST | Unit/widget |
| IV-05 | Malformed slot response looked like an empty day | P2 | Errors swallowed | Raise an error with retry | "No times" | Error state | Unit |
| IV-06 | Booking for an interview lacked `forInterview` | P1 | Field not sent | Send `forInterview: true` | Live 422 `WORKER_NOT_ELIGIBLE` | Live 201 | Live, both ways |
| IV-07 | Cached booking and idempotency key reused after the requirement changed | P1 | Key did not cover content | Hash requirement, date and note | Stale booking used | New booking for new content | Unit |
| IV-08 | Reschedule key reused for a new time | P1 | Same key | Key includes the time | Second change could be ignored | Applied | Unit; live single reschedule |
| IV-09 | Stuck after a partial failure (`DUPLICATE_BOOKING`) | P2 | Matched booking not reused | Reuse a matching booking with no open interview | Could not send | Sends | Unit |
| IV-10 | False success: any entry at the same time counted as "sent" | P1 | Weak recovery match | Require same booking, worker, type, time, open status | Could show sent | Only the real request | Unit/widget |
| IV-11 | Back could leave while sending | P2 | No guard | Block pop while busy | Outcome unseen | Stays | Widget |
| IV-12 | Slots not refreshed on app resume | P3 | No lifecycle observer | Re-read on resume | Stale times | Current times | Widget |
| IV-13 | Draft for another service used from Home or a booking | P2 | Draft not checked against worker | Ask for details | Wrong service sent | Customer chooses | Widget |
| IV-14 | Past draft start date sent | P2 | Not replaced | Use the interview date | Backend rejection likely | Valid date | Unit |
| IV-15 | Two quick taps opened two request forms | P3 | No guard | `_opening` flag | Two screens | One | Code inspection |
| IV-16 | Night shift hours caused a 400; budget and weekdays looked applied | P2 | Overnight window sent; no backend parameters | Do not send overnight hours, put them in the request note, tell the customer what did not filter | Error or silent mismatch | Search works with a notice | Live 400; unit/widget |

## C. Customer journey verification

| # | Step | Expected | Actual | Status | Evidence |
| --- | --- | --- | --- | --- | --- |
| 1 | Home to discovery | Opens service step | As expected | PASS | Existing widget tests |
| 2 | Service | Backend categories | Live list includes a junk category "FDF" | PASS (app) | Live |
| 3 | Engagement | Valid options per service | Approved client table for Babysitter and Cleaning Helper (DECISIONS 2026-12-02) | PASS | Unit/widget |
| 4 | Address | Saved serviceable address, area id | As expected | PASS | Unit, live |
| 5 | Timing | Hours and days used | Day hours filter; weekdays and night hours cannot | PARTIAL | Live, widget |
| 6 | Start date | Valid date | As expected | PASS | Widget |
| 7 | Budget | Used where relevant | No search parameter; disclosed to customer | PARTIAL | Live (ignored), widget |
| 8 | Review and search | Correct query, count and pages | `meta.total` matched count for all tested queries | PASS | Live, widget |
| 9 | Filters and sort | Only supported options | As expected | PASS | Live, widget |
| 10 | Worker profile | Backend data only; unknown worker handled | 404 `WORKER_NOT_FOUND` | PASS | Live, widget |
| 11 | Request entry points | From profile, shortlist, booking | As expected | PASS | Widget, code inspection |
| 12 | Dates | 14 days, IST | Backend rejects yesterday and day 15 | PASS | Live |
| 13 | Available dates known before choosing | Unavailable days marked | No multi-day endpoint; known only after tapping | PARTIAL | Contract |
| 14 | Time slots | Only offered starts, same-day notice respected | App shows exactly the backend list; backend offered starts 17 and 46 minutes ahead despite a one-hour rule | FAIL (backend) | Live |
| 15 | Submit | One request, idempotent | Retry with the same key returned the same id | PASS | Live, widget |
| 16 | Conflicts and errors | Message, slots re-read, no false success | As expected with simulated errors | PASS | Widget |
| 17 | Detail and list | Request visible with backend status and actions | `reschedule, cancel` | PASS | Live |
| 18 | Reschedule and cancel | Applied | Applied | PASS | Live |
| 19 | Worker accept, decline, propose | Customer sees the response | Not exercised live | BLOCKED | No worker login; widget tests only |
| 20 | Push notification | Delivered and opens the interview | Routing read in code only | BLOCKED | No device |
| 21 | Two customers, one slot | Second is refused | Not exercised live; a pending request does not hold a slot | BLOCKED | One test account |
| 22 | Android and iOS devices | Journey works natively | Not run | BLOCKED | No Android emulator or device; iOS needs macOS |

Trial requests are covered by automated tests only; live testing used Interview.

## D. API contract verification

| Endpoint | Purpose | Parameters verified | Response verified | Status |
| --- | --- | --- | --- | --- |
| `GET /service-categories` | Services and engagements | page, limit; 401 anonymous | Codes and `allowedEngagements` | PASS |
| `GET /service-areas` | Area ids | list | 9 areas | PASS |
| `GET /reference-data` | Scale, languages | none | `ratingScaleMax` 5, `["en"]` | PASS |
| `GET /search/workers` | Results | category, areaId, engagement, availableFrom/To, minRating, sort, startDate | Cards, `meta.total`; 400/422 errors | PASS |
| `GET /search/workers/count` | Count | same filters | Equals `meta.total` | PASS |
| `GET /search/workers/{id}` | Profile | id | 404 code | PASS |
| `GET /search/workers/{id}/slots` | Start times | date range limits | `slotMinutes` 60, `horizonDays` 14 | FAIL (notice) |
| `POST /bookings` | Request before interview | `forInterview`, hours, Idempotency-Key | 201 MATCHED; 400, 422 cases | PASS |
| `POST /interviews` | Create | Idempotency-Key | Same id on retry | PASS |
| `GET /interviews`, `GET /interviews/{id}` | List, detail | none beyond id | Keys and `allowedActions`; `worker.phone` present on list, not in OpenAPI | PARTIAL |
| `POST /interviews/{id}/reschedule` | Change time | time, Idempotency-Key | New time | PASS |
| `POST /interviews/{id}/cancel` | Cancel | Idempotency-Key | Cancelled | PASS |
| `POST /interviews/{id}/accept-proposal`, `reject-proposal`, `complete` | Worker proposal, outcome | Contract only | Not exercised live | BLOCKED |
| `POST /bookings/{id}/cancel` | Clean up QA data | reason | 200 CANCELLED | PASS |

Unknown search parameters (`weekdays`, `budgetMaxMinor`) return 200 and are ignored.

## E. Reference applications

Pages fetched 2026-12-14 unless marked. These are marketing or help pages, not tests of the apps. No branding or copy was reused.

| Application | Observed workflow | SevaNest behaviour | Gap | Improvement | Source |
| --- | --- | --- | --- | --- | --- |
| BookMyBai | Search, shortlist, interview several helpers, pay on hire | Search, shortlist, scheduled interview | Page shows no scheduling detail | None needed | [How it works](https://www.bookmybai.com/How-It-Works.aspx) |
| Helper4U | Search by role, timings, gender, pin code; buy a package; interview shortlisted helpers | Area and hours search; no paid contact unlock | No gender filter (backend has none; not a PRD filter) | Do not add without approval | [helper4u.in](https://www.helper4u.in/) |
| Broomees | Submit requirements, confirm with a relationship manager; subscription with replacement | Self-service; replacement separate | No human-assisted confirmation | Keep Support reachable (already is) | [broomees.com](https://broomees.com/) |
| Taskrabbit | Pick day and time shown from the Tasker's availability, up to 14 days ahead; scheduled once the Tasker schedules | Same horizon; only offered times; status "waiting for worker" | Availability before picking a date | Multi-day availability endpoint | [Hire a Tasker](https://support.taskrabbit.com/hc/en-us/articles/210861763) |
| Urban Company | Reschedule and cancel in app with time-based refund tiers (UK massage page, not home help) | Reschedule and cancel in app; no invented fee text | No published policy to show | Configure `app-config.policy` | [Cancel help](https://urban.co/en-gb/help/article/How-do-I-cancel-my-booking) |
| Housejoy | Current workflow unavailable: no reliable current source found (historical only) | Not compared | Unknown | None | Search only, not verified |

## F. Test results

| Category | Executed | Passed | Failed | Skipped | Status |
| --- | --- | --- | --- | --- | --- |
| `flutter test` (unit, widget, repository, regression) | 1683 | 1683 | 0 | 13 (live, need env) | PASS |
| Interview folder and BUG-CUST-027, re-run after final format | 83 | 83 | 0 | 0 | PASS |
| Live journey `test/live/worker_interview_live_test.dart` (create enabled) | 1 | 1 | 0 | 0 | PASS |
| `flutter analyze` | whole project | no errors or warnings | 0 | | PASS; 215 info notes, same as before the change |
| `dart format` on changed files | 22 | 22 | 0 | | PASS |
| Small screen and 1.3x text | Existing tests | Passed | 0 | | PARTIAL: new notices not checked separately |
| Native `integration_test/` | 0 | 0 | 0 | all | BLOCKED |

No test was deleted, skipped or weakened to pass. Tests for the removed clock picker were replaced with slot-selection tests. No analyzer rule was suppressed and no dependency or lockfile changed.

QA data created on the dev backend: one interview with its booking (live test) and one booking (contract probe), all cancelled. One open interview for 15 Dec 08:00 IST from the earlier review already existed and was not touched.

## G. Files changed

- `lib/features/worker_search/`: `domain/worker_search.dart`, `data/worker_search_repository_{remote,mock}.dart`, `presentation/providers/worker_search_providers.dart`, `presentation/screens/results_screen.dart`, `presentation/widgets/{filter_sheet,result_worker_card}.dart`
- `lib/features/interview_trial/`: `domain/interview.dart`, `data/interview_repository_{remote,over_bookings}.dart`, `presentation/providers/interview_providers.dart`, `presentation/screens/interview_request_screen.dart`, `presentation/widgets/interview_request_parts.dart`
- `lib/features/booking/`: `domain/booking.dart`, `data/booking_repository_remote.dart`
- `lib/features/service_discovery/domain/timing.dart`, `lib/features/worker_profile/presentation/screens/worker_detail_screen.dart`
- `lib/l10n/app_en.arb` and generated localisations
- Tests: `test/features/interview_trial/{interview_remote_test,interview_test}.dart`, `test/features/worker_search/worker_search_test.dart`, `test/regression/bug_cust_027_test.dart`, new `test/live/worker_interview_live_test.dart`
- Docs: this report, `DECISIONS`, `OPEN_QUESTIONS`, `BACKEND_REQUESTS`, `PROGRESS`, `modules/05`, `modules/07`, `README.md`

## H. Backend dependencies

Full entries (request, response, reproduction, acceptance and retest) are in [BACKEND_REQUESTS.md](../BACKEND_REQUESTS.md), section "Worker search and interview audit (2026-12-14)": BE-WS-1 same-day notice, BE-WS-2 budget and weekday search, BE-WS-3 overnight hours, BE-WS-4 slot reservation, BE-WS-5 multi-day availability, BE-WS-6 catalogue data, BE-WS-7 `worker.phone` in OpenAPI.

## I. Remaining risks

| Priority | Risk |
| --- | --- |
| P0 | None found |
| P1 | Customers can request interviews at shorter notice than the documented rule (BE-WS-1) |
| P1 | Worker response and push delivery never verified end to end |
| P1 | No native Android or iOS run of this flow |
| P2 | Several customers can request the same unconfirmed slot; conflict appears later |
| P2 | Budget, weekdays and night hours do not narrow results |
| P2 | A failure between booking creation and interview creation leaves a matched booking; the app reuses it on retry, but it stays if the customer abandons |
| P3 | Junk catalogue entries visible; 213 SDK deprecation notes |

## J. Final decision

**READY FOR QA WITH KNOWN LIMITATIONS.**

Needed before production: fix or approve BE-WS-1; run the journey on a real Android and iOS device; verify worker accept, decline and propose with a worker test login; verify push delivery; test a two-customer conflict.
