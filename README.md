# mCONTACTS

## About

mCONTACTS is a native macOS app for the contacts you already have in the Contacts app. Type what you want in one field ("call Camille", "message Léa on my way", "Zoé Martin 06 39 98 55 10") from a window or from the menu bar.

- Authors: Starbudweiser & Claude Code (Anthropic). MIT License, © 2026 Starbudweiser.
- Provided as is, without warranty. Part of the DESKTOP MAC TOOLKIT. The idea of a single command field comes from Cardhop; no code or artwork is shared, and the app is not affiliated with Flexibits.
- In the app: menu mCONTACTS > About mCONTACTS.

![The mCONTACTS window with the command field, the contact list and a contact card, filled with fictional people.](docs/screenshot.png)

## Features

- One field to find, act, create or complete a contact, with verbs in French, English, Spanish and Italian. A call started from the keyboard asks for a second press.
- Calls through your iPhone or FaceTime audio, messages through Messages, WhatsApp, Signal or Telegram, plus email, FaceTime and directions.
- Menu bar panel with favorites, upcoming birthdays and recent contacts. ⌃⌥C opens it from any app.
- Lists, smart lists with rules, birthday reminders, dated notes.
- Drag a contact onto a list to add it. When you are viewing a list, the contact moves to the new one; hold ⌥ to keep it in both. Right-click a contact for the same actions, or to delete it.
- Cleanup: merges duplicate groups and duplicate contacts, removes repeated details, spaces French phone numbers. Fixes that lose nothing are ticked; doubtful cases are left for you to review.
- French, English, Spanish, Italian. Dark and sand themes, a highly legible font, text up to 150 %, interface from 90 to 150 %.

### How cleanup protects your contacts

The app saves every contact and group, reads the backup again, and only then starts writing. If the backup cannot be verified, nothing is changed. "Undo last cleanup" puts the affected contacts and groups back. Backups stay in `~/Library/Application Support/mCONTACTS/Sauvegardes`, each with a `.vcf` file that Contacts can open.

macOS does not let other apps read contact notes, or change a contact that has one. mCONTACTS goes through the Contacts app for these: it puts the note aside on disk, changes the contact, then puts the note back and checks it. macOS shows an automation request the first time. If you refuse, contacts with a note cannot be edited and duplicates are kept.

### Limits

Notes written in mCONTACTS stay in mCONTACTS and do not reach your iPhone. Favorites and recents are its own too, since macOS gives no access to those of the phone. After an undo, contacts that had been deleted come back with a new internal identifier.

## Français

mCONTACTS affiche et modifie les fiches de l'app Contacts, comptes iCloud et Google compris. Un seul champ sert à chercher, appeler, écrire, créer ou compléter une fiche, dans la fenêtre ou depuis la barre de menus (⌃⌥C). Le nettoyage réunit les groupes et les fiches en double après une sauvegarde complète, et il s'annule d'un bouton. Les cas douteux ne sont jamais cochés d'office.

## Development

```
DEV=1 ./build_app.sh        # mCONTACTS DEV, in dev/work/build
./build_app.sh              # local version, installed in Applications Personnelles
mCONTACTS --selftest        # engine tests, no access to real contacts
mCONTACTS --storetest FILE  # real Contacts writes; virtual machine only, refuses a filled address book
```

## Support / Soutenir

[♥ GitHub Sponsors](https://github.com/sponsors/starbudweiser)
