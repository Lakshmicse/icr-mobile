# Work email: proven by a code, for an enquiry sent for no company

Folder: `lib/features/work_email/`. Built 11 Dec 2026 (flows round 1, packet P10, gap MART-2) from the website's
`WorkEmailField` (`frontend/src/components/forms/fields/WorkEmailField.tsx` on `main`) and the API's rule in
`rfq.service.ts`: someone acting for no company (not staff) may send an enquiry only with a work email they proved
with a code, on a company's own domain. The API refuses without it (`403`, `code: 'WORK_EMAIL_NEEDED'`) and writes the
proven address over the request's `contactEmail`.

It is not a page of its own: it is a field that two forms mount.

- The requirement composer (`post_rfq_screen.dart`), in Buyer Details in place of the locked Business Email, for a new
  requirement or an edit, while the poster acts for no company (`docs/screens/rfq.md`).
- The quote sheet (`request_quote_sheet.dart`): the profile's card and a product's form, under Requested for Company
  (`docs/screens/marketplace.md`, "Request a quote").

A company's buyer never sees it: their requirement carries the account's own address, as before.

## Files

| File | What it holds |
|---|---|
| `work_email_repository.dart` | `SenderProfile` (role, company, name, phone, work email and whether it is proven; `needsWorkEmail` is "no company and not staff") and the `WorkEmailRepository` port: `sender()`, `sendCode(email)`, `verifyCode(email, code)` |
| `api_work_email_repository.dart` | the API: `GET /auth/me` (then `GET /me/companies` for the company's name, only when a company is set; a failure there leaves the name out), `POST /users/me/work-email/send-code {email}` (returns the code on a test server, null when mailed), `POST /users/me/work-email/verify-code {email, code}` (sent with `extra['retried']`, so a wrong code's 401 is the API's sentence and never a sign-out) |
| `demo_work_email_repository.dart` | the demo build's sample sender (a buyer at a company, address proven) and code `123456`; a free provider's address and a wrong code are refused as the API refuses them |
| `work_email_scope.dart` | `workEmailRepositoryOf(context)`: one provided above (`Provider<WorkEmailRepository>`), else the demo's in a demo build, else one per signed-in `ApiClient`; with none of these, a fresh sample (what widget tests reach) |
| `work_email_controller.dart` | the field's state: the address on file and whether it is proven, the box being typed, the code sent (and the test code shown), Send, Verify, Change, Cancel, and `markUnverified(sentence)` for the API's refusal |
| `work_email_field.dart` | `WorkEmailField`: the field, drawn as words and hairlines on white. No star (the forms mark no required field); a host passes its own `labelStyle`, `inputStyle` and `decoration`, so the field reads like the fields around it (the quote sheet's Work Sans labels and outlined boxes, the composer's `FieldLabel` and `rfqInputDecoration`) |

## What it does

| State | Shows | Test |
|---|---|---|
| Proven address on file | "Work Email", the address and a green **Verified** chip, Change | `work_email_field_test`: `a verified address shows with its chip and Change...` |
| Address on file, not proven | the address, **Not Verified**, Verify (a code to that address) and Change | `a saved address not yet proven: Not Verified, and Verify sends to it`; `rfq_post_work_email_test` (first case) |
| Nothing on file, or Change | the box ("you@yourcompany.com"), Send Code; a free or throwaway provider is refused as you type (the company rules' `workEmailMessage`) and Send Code stays off | `...and Change opens the box on it`, `a free provider is refused before anything is sent...` |
| Code sent | "We sent a 6-digit code to x@acme.in.", the 6-Digit Code box with its Verify, Send Again; on a test server the code shows under it with Use Code | `Send Code, then the code from the test note verifies...` |
| Verified | the chip reads Verified; the form's own sentence goes; the form may send | `Send Code, then the code from the test note verifies, and the chip reads Verified` |
| A wrong code | the API's sentence under the box; the address is kept | `a wrong code shows the API's sentence under the box...`; `a failure the API did not word gets the field's own sentence` |
| The API says WORK_EMAIL_NEEDED | the field comes back Not Verified with the API's sentence, and the form goes to it | `the form's sentence shows under an unproven address; the API's refusal replaces it`; `rfq_post_work_email_test`: `the API's WORK_EMAIL_NEEDED puts its sentence under the field...`; `marketplace_quote_card_test`: `the API's WORK_EMAIL_NEEDED brings the field up...` |

The forms add their own sentence while the address is not proven: "Confirm your business email with the code we send
to it" (the composer lists it as "Business Email: …" in its items to fix).

## Tests

`test/work_email_repository_test.dart` (13, the API calls over a small Dio adapter, the demo and the scope),
`test/work_email_field_test.dart` (9), and the forms' own: `test/rfq_post_work_email_test.dart` (6),
`test/marketplace_quote_card_test.dart` and `test/marketplace_quote_item_test.dart`. Fakes: `test/work_email_fakes.dart`
(`FakeWorkEmailRepository` and made-up personas). No golden shows the field.

## Words

Work Email · Send Code · Send Again · 6-Digit Code · Verify · Change · Cancel · Verified · Not Verified · "We sent a
6-digit code to {address}." · "Could not send the code. Please try again." · "Could not check the code. Please try
again." Button and chip words are Title Case; sentences are the website's or the API's.

## Left

- The profile has no place to see or change the work email yet (the website's account page has one); P07/P50 may mount
  the same field there.
