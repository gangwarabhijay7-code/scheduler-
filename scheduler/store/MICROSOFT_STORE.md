# Publish Scheduler to the Microsoft Store

## 1. Create your developer account (free for individuals)
1. Go to partner.microsoft.com/dashboard and sign in with a Microsoft account.
2. Register as an **Individual** developer and complete the identity check.

## 2. Reserve the app and copy 3 values
1. Apps and games > New product > **MSIX or PWA app**, then reserve the name "Scheduler"
   (if taken, pick another, e.g. "Scheduler Planner").
2. Open the app > Product management > **Product identity**.
3. Copy these into `pubspec.yaml` under `msix_config:`:
   - Package/Identity/Name           -> `identity_name`
   - Package/Identity/Publisher      -> `publisher`  (looks like CN=XXXXXXXX-XXXX-...)
   - Package/Properties/PublisherDisplayName -> `publisher_display_name`

## 3. Build the package
Double-click `make_store_package.bat`. It prints the path of the `.msix` file.

## 4. Submit
1. Start a submission > **Packages**: upload the `.msix`.
2. **Pricing**: Free. **Properties**: category Productivity.
3. **Age ratings**: answer the questionnaire (no mature content).
4. **Store listing**: description, at least one screenshot of the app on your PC
   (Win+Shift+S, save as PNG), the icon `store/play_icon_512.png`, and your privacy policy link.
5. Submit for certification and wait for Microsoft's review.

## Updating later
Raise `msix_version` in `pubspec.yaml` (for example 1.0.1.0, keep the last number 0), run
`make_store_package.bat` again and submit the new file as an update.

## Suggested description
Scheduler is a clean calendar and time-blocking app. Plan events, block focused work
sessions, tick things off when you finish them, and see your progress. Your data stays on
your device. No account, no ads, no tracking.
