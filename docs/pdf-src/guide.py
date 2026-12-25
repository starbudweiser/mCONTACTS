"""mCONTACTS, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-guide.jpg")
d.cover(("Le champ de commande, les fiches, les listes, le nettoyage et les réglages.",
         "The command field, contact cards, lists, cleanup and settings."))
d.toc()

# 1
d.opener("1", ("Premiers pas", "Getting started"),
         ("Autoriser l'accès, puis retrouver ses contacts.", "Allow access, then find your contacts."),
         "start.jpg", ("Démarrage", "Start"))

d.add(title(("Démarrage", "Start"), ("Premier lancement", "First launch")) +
      steps([("<b>Installer.</b> Téléchargez mCONTACTS.zip depuis les versions publiées sur GitHub, ouvrez-le et glissez l'appli dans Applications.",
              "<b>Install.</b> Download mCONTACTS.zip from the GitHub releases, open it and drag the app to Applications."),
             ("<b>Autoriser.</b> Cliquez « Autoriser l'accès aux contacts » et confirmez la demande de macOS. En cas de refus, l'accès se rétablit dans Réglages Système, Confidentialité et sécurité, Contacts.",
              "<b>Allow.</b> Click “Allow access to contacts” and confirm the macOS request. If you refused, turn access back on in System Settings, Privacy & Security, Contacts."),
             ("<b>Ouvrir.</b> La fenêtre s'ouvre depuis le Dock ou le volet. L'icône de la barre de menus ouvre le volet au clic et un menu au clic droit.",
              "<b>Open.</b> Open the window from the Dock or the panel. The menu bar icon opens the panel on click and a menu on right-click.")]) +
      shot("main", ("La fenêtre principale, avec un carnet fictif.", "The main window, with a fictional address book.")),
      ("Démarrage", "Start"))

d.add(title(("Barre de menus", "Menu bar"), ("Le volet", "The panel")) +
      shot_side("pop", "<p>Le volet montre jusqu'à huit favoris, les anniversaires des quatorze prochains jours et les trois derniers contacts consultés.</p><p>Son champ de commande fonctionne comme celui de la fenêtre.</p><p><kbd>⌃⌥C</kbd> l'ouvre depuis n'importe quelle appli. Le raccourci se change dans les réglages.</p>",
                "<p>The panel shows up to eight favorites, birthdays in the next fourteen days and the last three contacts you opened.</p><p>Its command field works like the one in the window.</p><p><kbd>⌃⌥C</kbd> opens it from any app. You can change the shortcut in Settings.</p>") +
      note(("Un clic sur une personne ouvre sa fiche dans le volet. La modification et la suppression se font dans la fenêtre.",
            "Click a person to open their card in the panel. Editing and deleting happen in the window.")),
      ("Barre de menus", "Menu bar"))

# 2
d.opener("2", ("Le champ de commande", "The command field"),
         ("Chercher, agir, créer ou compléter depuis le même champ.", "Find, act, create or complete from the same field."),
         "command.jpg", ("Commandes", "Commands"), right=True)

d.add(title(("Commandes", "Commands"), ("Les verbes", "The verbs")) +
      table((["Vous tapez", "Ce qui se passe"], ["You type", "What happens"]),
            [(["<code>appeler Camille</code>", "Appel par l'iPhone ou FaceTime audio"], ["<code>call Camille</code>", "Call through your iPhone or FaceTime audio"]),
             (["<code>message Léa je suis en route</code>", "Ouvre l'appli de messagerie"], ["<code>message Léa on my way</code>", "Opens your messaging app"]),
             (["<code>mail Hugo Devis</code>", "Nouvel e-mail, le texte devient l'objet"], ["<code>email Hugo Quote</code>", "New email, the text becomes the subject"]),
             (["<code>facetime Inès</code>", "Appel vidéo FaceTime"], ["<code>facetime Inès</code>", "FaceTime video call"]),
             (["<code>itinéraire Clara</code>", "Trajet dans Plans ou Google Maps"], ["<code>directions Clara</code>", "Route in Maps or Google Maps"]),
             (["<code>copier Marc</code>", "Copie le numéro, ou l'e-mail à défaut"], ["<code>copy Marc</code>", "Copies the number, or the email if there is none"]),
             (["<code>favori Nadia</code>", "Ajoute aux favoris"], ["<code>favorite Nadia</code>", "Adds to favorites"])]) +
      note(("Le texte d'un message est prérempli dans Messages, WhatsApp et Telegram. Signal ouvre la conversation sans le texte. L'envoi reste entre vos mains.",
            "Message text is filled in for Messages, WhatsApp and Telegram. Signal opens the conversation without it. You do the sending.")),
      ("Commandes", "Commands"))

d.add(title(("Commandes", "Commands"), ("Chercher, créer, compléter", "Find, create, complete")) +
      shot("command", ("La proposition sous le champ, avant validation.", "The suggestion under the field, before you confirm.")) +
      bullets([("Un mot cherche dans les noms, sociétés, fonctions, numéros, e-mails et adresses.", "A word searches names, companies, job titles, numbers, emails and addresses."),
               ("<code>Zoé Martin 06 39 98 55 10</code> crée une fiche.", "<code>Zoé Martin 06 39 98 55 10</code> creates a contact."),
               ("Le nom exact d'une fiche suivi d'un numéro ou d'un e-mail la complète.", "The exact name of a contact followed by a number or email adds it to that card."),
               ("<kbd>↑</kbd> <kbd>↓</kbd> changent de personne, <kbd>Échap</kbd> vide le champ.", "<kbd>↑</kbd> <kbd>↓</kbd> pick another person, <kbd>Esc</kbd> clears the field.")]),
      ("Commandes", "Commands"))

# 3
d.opener("3", ("Fiches et listes", "Cards and lists"),
         ("Modifier une fiche, ranger les contacts, filtrer par règles.", "Edit a card, sort contacts into lists, filter with rules."),
         "lists.jpg", ("Fiches", "Cards"))

d.add(title(("Fiches", "Cards"), ("Lire et modifier", "Read and edit")) +
      shot("edit", ("La feuille « Modifier la fiche ».", "The “Edit contact” sheet.")) +
      bullets([("La fiche propose appel, message, e-mail, FaceTime et itinéraire. Chaque ligne se copie.", "The card offers call, message, email, FaceTime and directions. Every line can be copied."),
               ("L'étoile gère les favoris, le crayon modifie, la corbeille supprime.", "The star handles favorites, the pencil edits, the trash button deletes."),
               ("Anniversaire : <code>jour/mois</code> ou <code>jour/mois/année</code>.", "Birthday: <code>day/month</code> or <code>day/month/year</code>.")]) +
      note(("Une suppression attend cinq secondes (le compte à rebours s'arrête au survol). <kbd>⌘Z</kbd> ou Annuler la retient. Elle efface la fiche de tous les comptes qu'elle réunit.",
            "A deletion waits five seconds (the countdown pauses on hover). <kbd>⌘Z</kbd> or Cancel stops it. It removes the card from every account it combines.")),
      ("Fiches", "Cards"))

d.add(title(("Listes", "Lists"), ("Ranger et filtrer", "Sort and filter")) +
      shot("smart", ("Une liste intelligente se remplit seule.", "A smart list fills itself.")) +
      bullets([("Le bouton + à côté de « Listes » crée une liste.", "The + button next to “Lists” creates a list."),
               ("Glissez un contact sur une liste. Depuis une liste, il change de liste ; avec <kbd>⌥</kbd>, il reste dans les deux.", "Drag a contact onto a list. From inside a list it moves; hold <kbd>⌥</kbd> to keep it in both."),
               ("Une liste n'accepte que les fiches de son compte.", "A list only takes contacts from its own account."),
               ("Clic droit sur une liste : « Fusionner avec » agit aussitôt et s'annule dans Nettoyage.", "Right-click a list: “Merge with” runs at once and can be undone in Cleanup."),
               ("Liste intelligente : jusqu'à huit règles (nom, société, e-mail, téléphone, adresse, notes, liste). Clic droit pour la supprimer.", "Smart list: up to eight rules (name, company, email, phone, address, notes, list). Right-click to delete it.")]),
      ("Listes", "Lists"))

d.add(title(("Notes", "Notes"), ("Deux sortes de notes", "Two kinds of notes")) +
      shot_side("popcard", "<p>Les notes écrites dans mCONTACTS restent dans mCONTACTS et ne vont pas sur l'iPhone. « Dater une note » ajoute la date du jour en tête.</p><p>Favoris et récents sont aussi propres à l'appli.</p>",
                "<p>Notes written in mCONTACTS stay in mCONTACTS and do not reach your iPhone. “Add dated note” puts today's date at the top.</p><p>Favorites and recents belong to the app too.</p>") +
      note(("macOS empêche une appli tierce de modifier une fiche qui porte une note Apple. mCONTACTS passe alors par l'app Contacts : il met la note de côté, modifie la fiche, remet la note et la relit. macOS demande l'autorisation la première fois.",
            "macOS stops third-party apps from changing a contact that has an Apple note. mCONTACTS then goes through the Contacts app: it sets the note aside, changes the card, puts the note back and checks it. macOS asks for permission the first time.")),
      ("Notes", "Notes"))

# 4
d.opener("4", ("Nettoyage", "Cleanup"),
         ("Réunir les doublons sans perdre d'information.", "Merge duplicates without losing information."),
         "clean.jpg", ("Nettoyage", "Cleanup"), right=True)

d.add(title(("Nettoyage", "Cleanup"), ("Ce qui est proposé", "What it offers")) +
      shot("clean", ("Ouvrez « Nettoyage » dans la barre latérale.", "Open “Cleanup” in the sidebar.")) +
      table((["Coché d'office", "À vérifier"], ["Ticked for you", "To review"]),
            [(["Groupes en double d'un même compte", "Même groupe dans deux comptes"], ["Duplicate groups in one account", "Same group in two accounts"]),
             (["Fiches en double sans contradiction", "Doublons possibles"], ["Duplicate contacts with no conflict", "Possible duplicates"]),
             (["Coordonnées répétées", "Fiches vides"], ["Repeated details", "Blank contacts"]),
             (["Numéros sans espaces, espaces en trop", "Groupes vides"], ["Unspaced numbers, extra spaces", "Empty groups"])]),
      ("Nettoyage", "Cleanup"))

d.add(title(("Nettoyage", "Cleanup"), ("Sauvegarde et annulation", "Backup and undo")) +
      steps([("<b>Sauvegarde.</b> Toutes les fiches et tous les groupes sont enregistrés puis relus. Si la relecture échoue, rien ne change.",
              "<b>Backup.</b> Every contact and group is saved, then read back. If that check fails, nothing changes."),
             ("<b>Corrections.</b> Deux fiches sont réunies d'office si elles sont dans le même compte, portent le même nom, partagent un numéro ou un e-mail et ne se contredisent pas.",
              "<b>Fixes.</b> Two cards are merged by default when they are in the same account, have the same name, share a number or email and do not contradict each other."),
             ("<b>Annulation.</b> « Annuler le dernier nettoyage » remet les fiches et les groupes touchés. Une fiche recréée reçoit un nouvel identifiant interne.",
              "<b>Undo.</b> “Undo last cleanup” restores the affected contacts and groups. A recreated contact gets a new internal identifier.")]) +
      note(("Les sauvegardes restent dans <code>~/Library/Application Support/mCONTACTS/Sauvegardes</code>, chacune avec un fichier <code>.vcf</code> que Contacts sait ouvrir.",
            "Backups stay in <code>~/Library/Application Support/mCONTACTS/Sauvegardes</code>, each with a <code>.vcf</code> file that Contacts can open.")),
      ("Nettoyage", "Cleanup"))

# 5
d.chapter("5", ("Réglages", "Settings"))
d.add(title(("Réglages", "Settings"), ("Les quatre onglets", "The four tabs")) +
      shot("settings", ("L'onglet « Actions ».", "The “Actions” tab."), width="88%") +
      table((["Onglet", "Réglages"], ["Tab", "Settings"]),
            [(["Général", "Barre de menus, Dock ou les deux ; raccourci ; ouverture de session ; compte des nouvelles fiches ; tri ; indicatif ; rappel d'anniversaire la veille ou le jour même à 9 h"],
              ["General", "Menu bar, Dock or both; shortcut; open at login; account for new contacts; sort order; country code; birthday reminder the day before or on the day at 9 am"]),
             (["Apparence", "Sombre, sable ou auto ; langue ; interface de 90 à 150 % ; police très lisible ; texte jusqu'à 150 % ; animations"],
              ["Appearance", "Dark, sand or auto; language; interface from 90 to 150 %; highly legible font; text up to 150 %; animations"]),
             (["Actions", "Appli d'appel et de message ; Plans ou Google Maps ; boutons rapides ; confirmation des appels au clavier"],
              ["Actions", "Calling and messaging apps; Maps or Google Maps; quick buttons; confirmation of keyboard calls"]),
             (["Mises à jour", "Recherche quotidienne, installation automatique, recherche immédiate"], ["Updates", "Daily check, automatic install, check now"])]),
      ("Réglages", "Settings"))

d.add(title(("Limites", "Limits"), ("Confidentialité et limites", "Privacy and limits")) +
      bullets([("L'appli n'envoie aucune fiche sur le réseau. Elle s'y connecte pour chercher ses mises à jour, et les actions que vous lancez passent par l'appli choisie.", "The app sends no contact over the network. It goes online to look for its own updates, and the actions you start go through the app you chose."),
               ("Les notes, favoris et récents de mCONTACTS restent sur ce Mac.", "mCONTACTS notes, favorites and recents stay on this Mac."),
               ("macOS ne donne pas accès aux favoris ni aux récents du téléphone.", "macOS gives no access to the phone's favorites or recents."),
               ("Licence MIT, fourni tel quel, sans garantie. Sans lien avec Flexibits.", "MIT License, provided as is, without warranty. Not affiliated with Flexibits.")]) +
      identity("mCONTACTS · DESKTOP MAC TOOLKIT", "mCONTACTS · DESKTOP MAC TOOLKIT"),
      ("Réglages", "Settings"))
