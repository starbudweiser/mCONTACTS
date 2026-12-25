# mCONTACTS user guide

mCONTACTS shows and edits the contacts in the Contacts app, iCloud and Google accounts included. It needs macOS 14 or later. The screenshots show fictional contacts.

![The main window](img/main-en.png)

## Install and first launch

1. Download `mCONTACTS.zip` from the [releases](https://github.com/starbudweiser/mCONTACTS/releases), open it and drag the app to Applications.
2. Click "Allow access to contacts" and confirm the macOS request.
3. If you refused, turn mCONTACTS on in System Settings, Privacy & Security, Contacts.

## The command field

Type, read the suggestion under the field, then press ↩. Verbs work in French, English, Spanish and Italian.

| You type | What happens |
|---|---|
| `call Camille` | Call through your iPhone or FaceTime audio |
| `message Léa on my way` | Opens your messaging app |
| `email Hugo Quote` | New email, the text becomes the subject |
| `facetime Inès` | FaceTime video call |
| `directions Clara` | Route in Maps or Google Maps |
| `copy Marc` | Copies the number, or the email if there is none |
| `favorite Nadia` | Adds to favorites |
| `Zoé Martin 06 39 98 55 10` | Creates a contact |

- The exact name of a contact followed by a number or email adds it to that card.
- A single word searches names, companies, job titles, numbers, emails and addresses.
- ↑ and ↓ pick another person. Esc clears the field.
- A call started from the keyboard asks for a second press (you can turn this off).
- Message text is filled in for Messages, WhatsApp and Telegram. Signal opens the conversation without it. You do the sending.

![A command before confirming](img/command-en.png)

## The menu bar panel

Click the icon to open the panel, right-click it for a menu. ⌃⌥C opens the panel from any app. It holds the command field, up to eight favorites, birthdays in the next fourteen days and the last three contacts you opened.

<img src="img/pop-en.png" width="360" alt="The menu bar panel">

## Contact cards

The card offers call, message, email, FaceTime and directions. Every line can be copied. The star handles favorites, the pencil edits, the trash button deletes. Write birthdays as `day/month` or `day/month/year`.

A deletion waits five seconds, and the countdown pauses on hover. ⌘Z or Cancel stops it. It removes the card from every account it combines.

![Editing a contact](img/edit-en.png)

## Lists

- The + button next to "Lists" creates a list.
- Drag a contact onto a list. From inside a list it moves; hold ⌥ to keep it in both.
- A list only takes contacts from its own account.
- Right-click a contact for the same actions, to edit it or to delete it.
- Right-click a list for "Merge with". The merge starts at once and can be undone in Cleanup.
- A smart list fills itself from up to eight rules (name, company, email, phone, address, notes, list). Right-click to delete it.

![New smart list](img/smart-en.png)

## Notes

Notes written in mCONTACTS stay in mCONTACTS and do not reach your iPhone. Favorites and recents belong to the app too.

macOS stops third-party apps from changing a contact that has an Apple note. mCONTACTS then goes through the Contacts app: it sets the note aside, changes the card, puts the note back and checks it. macOS asks for permission the first time. If you refuse, those contacts cannot be edited and their duplicates are kept.

## Cleanup

Open "Cleanup" in the sidebar.

| Ticked for you | To review |
|---|---|
| Duplicate groups in one account | Same group in two accounts |
| Duplicate contacts with no conflict | Possible duplicates |
| Repeated details | Blank contacts |
| Unspaced numbers, extra spaces | Empty groups |

Before writing anything, the app backs up every contact and reads the backup again. If that check fails, nothing changes. "Undo last cleanup" restores the affected contacts and groups; a recreated contact gets a new internal identifier. Backups are in `~/Library/Application Support/mCONTACTS/Sauvegardes`, each with a `.vcf` file.

![Cleanup](img/clean-en.png)

## Settings

| Tab | What it holds |
|---|---|
| General | Menu bar, Dock or both; shortcut; open at login; account for new contacts; sort order; country code; birthday reminder the day before or on the day at 9 am |
| Appearance | Dark, sand or auto; language; interface from 90 to 150 %; highly legible font; text up to 150 %; animations |
| Actions | Calling and messaging apps; Maps or Google Maps; quick buttons; call confirmation |
| Updates | Daily check, automatic install, check now |

## Privacy and limits

The app sends no contact over the network. It goes online to look for its own updates, and the actions you start go through the app you chose. macOS gives no access to the phone's favorites or recents.

MIT License, provided as is, without warranty. Not affiliated with Flexibits.
