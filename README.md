# feasar ++

A personal fork of [Feather](https://github.com/khcrysalis/Feather) (the open-source IPA signer) with many improvements on top of upstream.
All credit for the original app goes to the Feather developers (GPL-3.0).

Download: [feasar-plus.ipa](https://github.com/ishayiatiya-dev/feasar-plus/releases/latest/download/feasar-plus.ipa)

## What feasar ++ adds over stock Feather

### Language and comfort
- Full interface in Hebrew and 14 more languages, with an in-app language picker
- Opens straight to the Library tab
- Its own name and icon: feasar ++
- Storage page to view and clean the app's files
- Featured sources on the empty Sources screen and when adding a source
- Donation card replaced with version links; credits gathered in About

### Installing
- Defaults to local-server install (works on iOS 27), with a built-in explainer
- Clear install card: percentage, progress bar, summary and a collapsible technical log
- Downloads and installs keep running when the app is in the background
- Downloads appear in Library with live progress
- A hint appears when an install stalls (close the updated app from the app switcher)
- The feasar ++ logo on the local install page
- Missing pairing-file notice for idevice installs

### Signing
- AI advisor: a chat on the signing screen - ask questions or tell it what to change, attach any text file for it to read, and it applies the changes (files, tweaks, settings, name) with an undo button
- Built-in certificate guide, big import button, certificate file deletion
- Remembers the icon you picked per app and certificate
- App info page: clean read-only list instead of dead toggles, with a Sign button on top
- Translate button on app descriptions in repos

### Fixes
- Pasting a link in Hebrew/RTL no longer fails silently; clear errors for bad links and files
- File picker accepts more file types
- Game Mode off (prevents throttling)
- Crash log viewer
- Missing translations completed in all languages
- Stability fixes (progress card, installs not cut off when a background download finishes)
