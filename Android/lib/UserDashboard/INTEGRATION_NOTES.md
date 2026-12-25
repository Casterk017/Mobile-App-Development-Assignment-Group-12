# Student integration setup and device checks

## Password recovery

The Android callback URL is `campussafe://auth/recovery`.
The Supabase project owner must add this exact URL under Authentication > URL Configuration > Redirect URLs.
The app uses the existing public client key, never a service-role key.
Verify the project's recovery email template retains its confirmation/recovery link and email delivery is configured.
Request an email from a disposable student testing account, open its link on the Android device, choose a new password, and sign in again.
Check expired links, denied delivery/rate limits, cancellation and restarting the app before finishing recovery.
Only Android recovery intent filters have been configured; iOS/web require their own approved platform configuration.
No real recovery emails or password updates are sent by automated tests.

## Photos and GPS

Up to five JPEG, PNG or WebP images, each at most 10 MiB; the existing private report-attachments bucket and RLS policies must be deployed.
Test gallery cancellation, unsupported/oversized files, removals, upload failure, authorized download and signed-link refresh.
Photos are uploaded with their original bytes; choose evidence that does not expose unnecessary personal information or location metadata.
GPS capture is opt-in and distinct from the selected incident pin. Denied permission, unavailable GPS and out-of-campus position do not prevent submission without GPS.
Simulated GPS is not accepted as genuine evidence. A position older than five minutes must be recaptured or removed.

## Contacts

999 is listed by Education Malaysia Global Services for police/fire/medical emergencies:
https://educationmalaysia.gov.my/living-in-malaysia/tips-on-everyday-life/safety-and-security

UTS office rows currently display clearly labelled, non-callable demo numbers. Replace them with verified contacts before release.
The UI asks for confirmation and opens the dialer; it never places a call automatically. Do not place test emergency calls.

## Git

The Database merge is still pending. Review and stage all intended integration files before committing.
Do not stage `.env`, `android/local.properties`, generated build files or real private credentials.
