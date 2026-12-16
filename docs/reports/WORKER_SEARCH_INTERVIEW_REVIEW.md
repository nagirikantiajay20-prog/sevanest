# SevaNest customer review · 14 December 2026

> This report records the 14 December checks. On 15 December, search added `weekdays` for recurring work and `budgetMaxMinor` for capped monthly budgets. See [the updated search decisions](../DECISIONS.md).

**PARTIAL overall.** A customer can search, compare profiles, select a returned start time and submit an interview request. The dev backend stored the request and returned it in both detail and list. At the last check, the request was still awaiting the worker's reply. All code changes are in the Flutter customer app, tests and documentation.

**PASS** means the named check succeeded within the stated scope. **FAIL** identifies a reproduced or contract-confirmed fault. **PARTIAL** means some evidence or coverage is missing. **BLOCKED** means an external dependency prevented verification. Before and after columns distinguish original faults from current results.

## What happened in the dev environment

| Check | Status | Evidence |
|---|---|---|
| Service and address | PASS | The configured dev API rejected an anonymous catalog read with 401. The README test customer signed in through OTP. Eight enabled categories, nine service areas and one serviceable saved address were returned. Its area resolved to HITEC City. |
| Initial search and count | PASS | An exploratory babysitter search for 15 December returned seven candidates. Adding full-time, English and a returned 08:00–20:00 window reduced this to two. The count endpoint also returned two. |
| App search and selection | PASS | The Flutter providers sent BABYSITTER, the resolved area ID, FULL_TIME, en, 08:00–16:00 and a service start of 16 December. Two results matched. The selected profile had the same worker ID, verification, English and permission to request. The ratings endpoint returned zero reviews. |
| Sorting and zero results | PASS | Rating order returned two results. Adding minimum five years and rating four returned zero. No substitute workers were shown in the empty-state widget test. |
| Availability | PASS | For the selected worker, the server offered four starts on 14 December and twelve on 15 December. It returned a 60-minute duration and a 14-day horizon. A read for 28 December returned HTTP 400 VALIDATION_FAILED. |
| Same-day notice | FAIL | The endpoint description promises at least one hour of notice. With an HTTP Date of 14 December 10:01:23 GMT (15:31:23 IST), the API still offered 16:00 IST, less than 29 minutes away. A booking at that start was not attempted. Backend owners need to resolve the rule or its documentation. The app displays the supplied future starts and rechecks them before sending. |
| Submission and receipt | PASS | The app repositories re-read the starts, then created one matched booking and one interview, both HTTP 201. The detail and list reads returned HTTP 200. The worker, type and requested time matched **15 December 2026, 08:00–09:00 IST**. A second authenticated read showed one linked session, the booking still MATCHED and the interview REQUESTED. The seeded account retains one QA request in Upcoming. No payment, acceptance or cancellation was performed. |
| Final appointment and notification | BLOCKED | The last read returned REQUESTED, with reschedule and cancel available. Worker acceptance and push delivery were not observed. The user can check the request under Account → Interviews. |
| Booked-slot exclusion | PARTIAL | The requested time was still listed while pending. The deployed contract excludes held bookings and confirmed interviews. A pending request does not establish a reservation. A confirmed collision was not available to reproduce live. The frontend handled a disappearing start and HTTP 409 SLOT_TAKEN in controlled tests. |

No personal details, tokens, account identifiers or worker identifiers are included here. The single dev submission used the approved test accounts. The real API run exercised Flutter providers and repositories. A separate widget test exercised the customer taps with the project's existing test fixtures. These two runs do not establish device-level end-to-end coverage.

## Customer journey and changes

The deployed [SevaNest Swagger contract](https://sevanest-backend.onrender.com/docs) and observed responses take precedence over the older assumptions in modules 05 and 07.

| Customer step | Before | After | Behavior and change |
|---|---|---|---|
| Describe the work | PASS | PASS | Choose a service, engagement, saved location, timing, start date and budget. Hourly visits collect their date on Timing. Review allows edits and guards a double tap on Find workers. |
| Search for the right hours | FAIL | PASS | Search omitted the draft hours unless a separate preset was chosen. Search, filter count and booking now share the explicit service window. Results show editable hours. Presets remain available for flexible timing. The hourly date chip returns to Timing. |
| Resolve service location | FAIL | PASS | A failed lookup could send an area name as an ID. Search now waits for an enabled area ID and offers retry. Submission rechecks the saved address and stops for missing or unsupported locations. |
| Interpret results | FAIL | PASS | The first card claimed Best match even though the API ranks by experience. The duplicate order and unsupported ribbon were removed. Experience and Rating remain. Each card shows the returned hours, including additional windows. The total comes from the search page metadata. |
| Refine and recover | FAIL | PASS | A previous list could remain selectable after changing criteria. Results now retain earlier rows only for a refresh of the same query. A failed new query gets its own error and retry. Pagination uses 20 results per page, avoids duplicate IDs and cancels superseded requests. |
| Compare profiles | PASS | PASS | Cards show display identity, photo or initials, verification, experience, engagement, service areas, languages, hours and rating or new-worker state when available. View profile opens skills, all windows, verification details and reviews. Shortlist is optional. Interview can start on the card or profile. A withdrawn profile offers another search. |
| Resume incomplete work | FAIL | PASS | A partially filled draft could reach scheduling. The profile and shortlist action now checks the same missing-step rules as Review. A new request started from an existing matched booking carries its booking ID instead of creating a second booking. |
| Choose interview or trial | FAIL | PASS | The old clock accepted unlisted minutes between adjacent starts. The customer now taps an exact returned start. Switching dates clears the choice and no longer causes the shadow animation assertion. Past starts are hidden. A malformed day or duration becomes a retryable error. |
| Submit once | FAIL | PASS | The button locks before asynchronous consent and stays locked during the availability check and writes. Back cannot dismiss a pending submission. Booking creation sets forInterview only for this flow. Retries reuse the booking. Changed reschedule times use distinct keys. |
| Handle a conflict | FAIL | PASS | A lost slot clears the selection and refreshes availability. Duplicate booking and idempotency-in-progress responses no longer get treated as generic slot conflicts. Feedback is visible next to Send. The selected day and note remain. |
| Interpret confirmation | FAIL | PASS | A lost response formerly permitted a same-time list match with no worker ID. Recovery now checks the specific booking, worker, type, day, time and open status. Request sent shows the returned status. View request opens the detail in place of the form. |

### Which API decides what

- **PASS** · `GET /service-categories`, `GET /customers/me/addresses` and `GET /service-areas` supply the service and location. `GET /search/workers` accepts category, area ID, engagement, date, a paired time window, language, minimum experience in months, minimum rating, sort and page. The dev rating scale is five. The filter preview uses `GET /search/workers/count`. Profile and reviews use `GET /search/workers/{workerId}` and its `/ratings` subroute.
- **PARTIAL** · Budget is sent on the booking in minor currency units when specified. Search has no budget or weekday parameter. The app cannot guarantee a salary or recurring weekday match. Flexible timing uses the worker’s first stated availability window for the required booking time pair. The existing approved Babysitter choices omit the catalog’s part-time option. Cleaning Helper adds one-time to the catalog’s hourly option. Product and backend should reconcile these choices before changing the overrides.
- **PASS** · The date strip covers today plus 13 days in India. The app queries `GET /search/workers/{workerId}/slots?date=YYYY-MM-DD` on selection and again before submission. The server supplies the starts and duration. A profile's working hours alone cannot prove an interview is free.
- **PARTIAL** · Dates are candidates. Empty days are identified after a tap. The 14-day initial range matches the deployed contract. Only the per-day response provides `horizonDays`. No multi-day availability API was found.
- **PASS** · New requests use `POST /bookings` with the selected worker, requirement and `forInterview: true`, then `POST /interviews` with booking ID, INTERVIEW or TRIAL, UTC preferredAt and optional note. The flag separates interview eligibility from the requested working hours. An existing match skips the first write. A request is distinct from worker confirmation and from hiring.

## Reference workflows

These are public workflow descriptions, not hands-on transactions in competitor apps.

| Reference | Evidence | Implication for SevaNest |
|---|---|---|
| [Urban Company](https://uc-investor-reports.s3.ap-southeast-1.amazonaws.com/Urban_Company_Management_Presentation_August_2026.pdf#page=29) | PASS · The published service and cart screens show instant or scheduled arrival, with availability based on partner schedules and proximity. | Keep availability concrete. SevaNest customers choose an individual for ongoing work, so the profile and interview steps serve a purpose. |
| [Housejoy](https://yourstory.com/2015/06/hyperlocal) | PARTIAL · Historical reporting documents location-based professional matching, a quoted fee and an emailed invoice. Current profile selection, slot controls and interview handling could not be verified. | Location and explicit follow-up are useful comparisons. There is no evidence here for adopting a Housejoy interview rule. |
| [BookMyBai](https://www.bookmybai.com/How-It-Works.aspx) | PASS · Customers describe the role, compare nearby verified profiles, shortlist and interview candidates before hiring. | Closest domestic hiring comparison. Keep shortlisting optional and distinguish requesting an interview from hiring. |
| [Taskrabbit](https://support.taskrabbit.com/hc/en-gb/articles/46260422073755-How-Do-I-Hire-a-Tasker) | PASS · Customers enter an address, compare skills, rates and reviews, choose a person and select from that person's availability. Scheduling depends on the Tasker's response. | Exact starts and a clear pending state fit SevaNest. The API does not supply a comparable worker price for search. |

## Verification and remaining work

| Verification | Status | Result |
|---|---|---|
| Customer UI | PASS | A connected widget test tapped Home → service → engagement → address → timing → start → budget → review → results → profile → date → returned start → Send → View request. The existing test adapter schedules immediately. A separate test verified that a REQUESTED response shows Waiting for reply and Requested, with no scheduled claim. |
| Focused regression | PASS | 382 tests passed across discovery, search, profiles, interviews, booking and backend contract tests. The additional requested-state receipt test passed separately. Scenarios include loading, no matches, no slots, network errors and retry, stale results, partial drafts, duplicate taps, consent delay, invalid slot responses, a last-minute change, conflicts and lost write responses. |
| Dev integration | PASS | One opt-in live Flutter test passed using customer providers and repositories. An initial run disposed a test-only count subscription before it resolved and stopped before any booking write. Keeping the subscription alive fixed the harness. |
| Full app regression | PASS | 1,436 passed, 13 skipped, 0 failed. The live worker journey ran separately. |
| Formatting | PASS | All 24 changed handwritten Dart files passed the formatter check. Generated English localization files were refreshed. |
| Static analysis | PARTIAL | No errors or warnings. All 202 informational notices are SDK deprecations. The standard fatal-info check is not clean. Flutter 3.50.2 and Dart 3.14.2 were installed locally. The project README specifies Flutter 3.44.8. Tests used the locally resolved cache. No dependency or analyzer-setting changes were retained. |

- **BLOCKED** · Flutter discovered Windows and web targets only. No Android device or emulator was configured. iOS requires a Mac. Verify on-device scrolling, small-screen layouts, background/resume and push delivery with a worker-side test account.
- **PARTIAL** · The dev request exercised Interview. Trial, rescheduling, double taps, lost responses and forced conflicts were checked locally. A coordinated worker-side acceptance and a second customer attempting the same confirmed slot are still needed for live concurrency coverage.
- **PASS** · The new live test in `test/live/worker_interview_live_test.dart` uses the README's dev environment variables. It reads only after authentication by default. A separate `SEVANEST_CREATE_TEST_INTERVIEW=1` opt-in creates a real dev request. Only use it for approved sandbox accounts.
