# Courier Desk - one app for Windows and Android

One Flutter codebase builds both apps, so the look (Samsung One UI style, rounded icons) and behaviour are identical.

- **Windows app** = the main program. Holds all data, reads invoices, and talks to the phone.
- **Android app** = same screens. Scans parcels and shows/searches couriers live from the PC.
- They connect over the **same Wi-Fi**. The PC app must be open for the phone to work.

## Daily use
1. PC: **New courier** -> *Upload invoice PDFs* (several at once is fine) or *No invoice*.
   The firm (from seller GSTIN), customer, billing address and invoice details fill in automatically.
2. **Deliver to**: *Same as billing*, a saved address, or *Different address*.
   Keep "Save this address for this customer" on and it appears as a chip next time.
3. Press **Save & wait for scan**.
4. Phone: **Scan** tab -> scan the courier barcode/QR. The tracking number appears on the PC instantly.
   Scans made when nothing is waiting go to an inbox on the Couriers screen, where you tap **Attach**.

## Get the apps (no Android Studio / Visual Studio needed)
The apps are built free in GitHub's cloud:
1. Create a free GitHub account and a new **private** repository.
2. Upload everything in this folder (keep the hidden `.github` folder).
3. Repo -> **Actions** -> *Build apps (Windows + Android)* -> wait about 10 minutes.
4. Download the two artifacts: `CourierDesk-Windows` (zip) and `CourierDesk-Android-apk`.

## First-time connection
1. Unzip the Windows app anywhere, run `courier_desk.exe`. Allow it through the firewall on **Private networks**.
2. PC: **Settings** shows a pairing QR code.
3. Phone: install the APK (allow "install unknown apps"), open it, scan that QR. Done.
   If the PC's IP changes later, the phone finds it again by itself.

## Notes
- Data is stored on the PC in the app data folder (path shown in Settings). Back it up.
- Export to Excel/CSV: Couriers screen -> download icon (PC) - saves to your Downloads folder.
- Not built yet: printing an address slip (use *Copy address* instead).

## v4 additions
- Courier companies directory (contact person, phone, email, website, tracking URL; use `{no}` in the tracking URL to insert the tracking number).
- Contact persons per customer company; pick them when filling the delivery contact.
- Full-width responsive layout: grids and two-column pages on wide windows, single column on phones.
- New dependency: url_launcher.
