# OPEN_QUESTIONS.md (AGENTS §79)

Status: `OPEN` | `ANSWERED` | `ASSUMED(temporary)`. Update here; never bury in code.

| # | Question | Owner | Status | Temporary assumption / impact |
|---|---|---|---|---|
| 1 | Backend API contract (OpenAPI) | Backend | PARTIAL | Auth + customer-profile calls verified live (docs/05); Swagger has no success-response schemas - ask the backend team to publish them |
| 2 | Backend status enums (interview, booking, payment, replacement, ticket) | Backend | OPEN | mappers w/ unknown fallback |
| 3 | Payment provider | Product | ASSUMED | Razorpay adapter behind `PaymentService` |
| 4 | Booking/platform fee & trial pricing | Product | OPEN | from backend quote only |
| 5 | Refund and cancellation wording | Product/Legal | OPEN | Client approval pending. Hide policy links while `GET /app-config` has no approved policy text or links. |
| 6 | Replacement eligibility | Product | OPEN | `allowedActions` from backend |
| 7 | Trial rules (paid? duration?) | Product | OPEN | |
| 8 | Matching algorithm / sort order | Backend | OPEN | render backend order |
| 9 | Attendance statuses and monthly counts | Backend | ANSWERED | India calendar. Five statuses count toward `recorded` (present, absent, late, leave, exception). No half days. |
| 10 | Verification provider & what "verified" means to customers | Ops | OPEN | badge from backend; copy TBD |
| 11 | KYC info visible to customers | Legal | OPEN | none beyond badge |
| 12 | Rating scale & review constraints | Product | ASSUMED | 1–5 + optional text |
| 13 | Support SLA / categories | Ops | OPEN | backend-driven |
| 14 | Notification event catalog | Backend | OPEN | type+entityId payload assumed |
| 15 | Map provider | Product | OPEN | `LocationService` abstraction |
| 16 | V1 languages | Product | ASSUMED | English; i18n-ready |
| 17 | Consent/terms UX | Legal | OPEN | `GET /legal/current` returns null terms/privacy; the links say "not available yet" (`termsUrl` / `privacyUrl` in app_config.dart) |
| 18 | Data retention/deletion UX (account delete?) | Legal | OPEN | not in V1 until defined |
| 19 | Brand/design assets, colours, fonts | Design | OPEN | placeholder tokens `TBD-BRAND` |
| 20 | App name/ID availability (trademark, domain, bundle id) | Business | OPEN | `com.sevanest.customer` provisional |
| 21 | Bottom-nav tab set | Design | OPEN | Home/Bookings/Favourites/Account |
| 22 | OTP length, resend seconds, max attempts | Backend | PARTIAL | resend/expiry seconds come from the response; 5 attempts per code observed; OTP length is NOT in any response, so the app uses 6 (design) |
| 23 | Email required at profile setup? | Product | ANSWERED (by backend) | `POST /customers/me` requires `email`; the app enforces it (design shows Optional) |
| 24 | Draft requirement persistence | Product | OPEN | in-memory only |
| 25 | Idempotency-Key support | Backend | OPEN | header sent; harmless if ignored |
| 26 | iOS build infrastructure (Mac/CI) | DevOps | OPEN | needed by Week 1 |
| 27 | DLT / SMS provider registration | Ops/Backend | OPEN | Staging now runs `DEMO_OTP_ACCEPT_ANY` (no SMS; verify accepts any code, any number). App needs no change: it already sends the user-entered code to `/auth/otp/verify`. Real SMS still needed before real users; if `/auth/otp/request` still returns 503, the Render redeploy is pending. IT-003 (2026-12-11): wrong OTP accepted is expected on this dev host only. RELEASE CHECK (Backend owner): on the stg and prod hosts, `DEMO_OTP_ACCEPT_ANY` is unset and a wrong code returns 400 `OTP_INVALID`. The app cannot verify this; it only refuses to start stg/prod against the dev host |
| 28 | Error code when OTP attempts are exhausted | Backend | OPEN | Not observed live; the app maps any `OTP_*` code containing LOCK/ATTEMPT/MAX, and HTTP 429, to the "Too many attempts" state |
| 29 | 429 shape (`Retry-After` header vs `details[0].retryAfterSeconds`) | Backend | OPEN | Both are honoured; verified by mocked tests only |
| 30 | Force-update / maintenance (`GET /app-config` minVersion, maintenance) | Product | ASSUMED(temporary) | Built in module 11.1: blocking screens on launch and resume. Update button needs a store URL the backend does not send (BACKEND_REQUESTS 57); copy is placeholder; not run against staging |
| 31 | Support phone/email | Ops | OPEN | `GET /app-config` -> `support` is null today; the button explains support isn't available |
| 32 | Brand assets (logo, arch artwork, Inter font) for the auth screens | Design | OPEN | Placeholder house icon + painted arches; colours sampled from the mockups |
| 33 | Customer password / dev-login path | Backend | ANSWERED | Backend added static test numbers + OTP instead; there is no password login for customers |
| 34 | Success-response schemas for `/customers/me`, `/customers/me/addresses*`, `/service-areas` | Backend | OPEN | Swagger lists request DTOs only; parsers are defensive (extra/missing fields tolerated) and unverified live until test credentials are used |
| 35 | Customer profile photo upload endpoint | Backend | OPEN | Design 04 shows "Add a photo"; only `/workers/me/photo` exists. Not built |
| 36 | Address label (Home/Office/...), line 2, state | Backend/Design | OPEN | Designs show labels ("Home", "Parents' home"); API has none. Cards show area instead |
| 37 | Error codes: unsupported service area; address used by an active booking; whether the area must match `/service-areas` | Backend | OPEN | Handled generically (field error / 409 dialog) |
| 38 | Can a default address be deleted / unset? Does the first address auto-default? | Backend | PARTIAL | UI pre-selects "default" for the first address; switch is disabled on the current default . Backend dev (2026-11-30): deleting the default leaves none; unset still not offered |
| 39 | GPS "use current location", reverse geocoding and map pin | Product | OPEN | Needs a location + geocoding provider (#15). Not built |
| 40 | Rating scale and minimum rating | Backend | RESOLVED | GET /reference-data returned ratingScaleMax 5 on dev. Search supports minRating. |
| 41 | Customer reviews endpoint | Backend | RESOLVED | Verified GET /search/workers/{workerId}/ratings on dev on 14 December 2026. The selected worker had no reviews. |
| 42 | `GET /shortlist` entry shape (card inline vs wrapped) and whether `meta.total` is returned | Backend | OPEN | Parser accepts inline, `card` or `worker`; paging stops when `total` is missing |
| 43 | "Others" / custom service request (BUG-CUST-014) | Product / Backend | ANSWERED (backend dev, 2026-11-30; not verified against a live server) | Category code `OTHER`; description sent as `requirementNote`; no worker -> `canRequestAdminMatching` -> `POST /bookings` without `workerId`. Description is required in the app only (server optional) |
| 44 | How should a truly flexible service window be represented? | Backend | OPEN | Search now supports `weekdays` for recurring work. Creating a booking requires a time pair. The current flexible interview flow uses the worker's first returned window. |
| 45 | Same-day notice for interview slots | Backend | OPEN | At 15:31:23 IST on 14 December, GET /search/workers/{workerId}/slots returned 16:00 on that date. The published description specifies one hour of notice. Which behavior is intended? |
| 46 | Round 2 staging verification | Ops and backend | OPEN | Confirm the running staging revision and endpoint. Render and Supabase setup, Razorpay test mode and webhook, test bookings and admin access are pending. Keep credentials outside the customer app. |
| 47 | Can the delivery log link the reported December worker declines to their original matches and distinguish timeout from manual decline? | Backend | OPEN | The new wording is on main at `afc528a`. Staging delivery and the original event history remain unverified. Check the full booking ID, event ID and timestamps. Earlier customer app builds displayed the ID suffix, while new notifications use the prefix. |
| 48 | Reconcile approved Babysitter and Cleaning Helper choices with the dev catalog's allowedEngagements | Product and backend | OPEN | See [journey review](reports/WORKER_SEARCH_INTERVIEW_REVIEW.md). Existing approved overrides remain in place. |

## Worker search and interview audit (2026-12-14)

- How should night shifts be searched and booked? (BE-WS-3)
- Should a matched booking left by a failed interview request expire or be cancelled?
- Worker test login and a second customer test account are needed to verify responses and slot conflicts.
- R2-ADD-011 (2026-12-15): cancelling the only interview/trial request leaves its booking `MATCHED` (the contract cancels the session only), so the app shows "Worker matched" and offers to schedule again. Should that booking instead be cancelled, and if so by the backend? Applies to bookings made with `forInterview: true`.
- R2-ADD-012 (2026-12-15): should the "Confirmed" timeline step show when it was confirmed, or the interview time (current backend behaviour)?
