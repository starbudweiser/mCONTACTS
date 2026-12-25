"""mCONTACTS, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Vos contacts du Mac, au clavier et depuis la barre de menus.",
         "Your Mac contacts, from the keyboard and the menu bar."))
d.toc()

d.opener("1", ("Pourquoi mCONTACTS", "Why mCONTACTS"),
         ("Pour appeler quelqu'un ou noter un nouveau numéro, un seul champ suffit.",
          "Calling someone or saving a new number takes a single field."),
         "why.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait l'appli", "What the app does")) +
      cards([("Un champ de commande", "Tapez « appeler Camille », « message Léa je suis en route » ou un nom suivi d'un numéro. Les verbes sont compris en français, anglais, espagnol et italien.",
              "One command field", "Type “call Camille”, “message Léa on my way” or a name followed by a number. Verbs work in French, English, Spanish and Italian."),
             ("Les fiches de l'app Contacts", "mCONTACTS affiche et modifie vos fiches existantes, comptes iCloud et Google compris. Il n'y a rien à importer.",
              "Your Contacts app cards", "mCONTACTS shows and edits the contacts you already have, iCloud and Google accounts included. There is nothing to import."),
             ("Barre de menus", "Un volet réunit favoris, anniversaires proches et contacts récents. ⌃⌥C l'ouvre depuis n'importe quelle appli.",
              "Menu bar", "A panel gathers favorites, upcoming birthdays and recent contacts. ⌃⌥C opens it from any app."),
             ("Nettoyage annulable", "Les groupes et les fiches en double sont réunis après une sauvegarde complète. Un bouton annule le dernier nettoyage.",
              "Cleanup you can undo", "Duplicate groups and contacts are merged after a full backup. One button undoes the last cleanup.")]),
      ("Présentation", "Overview"))

d.add(title(("Fenêtre", "Window"), ("Listes, contacts et fiche", "Lists, contacts and card")) +
      shot("main", ("La barre latérale, le champ de commande, la liste et la fiche ouverte. Les contacts montrés sont fictifs.",
                    "The sidebar, the command field, the list and the open card. The contacts shown are fictional.")),
      ("Présentation", "Overview"))

d.opener("2", ("Comment ça marche", "How it works"),
         ("On tape, on lit la proposition sous le champ, on valide.",
          "Type, read the suggestion under the field, confirm."),
         "how.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En trois temps", "Three moves")) +
      shot("command", ("La proposition dit ce qui va se passer. Rien ne part pendant la frappe.",
                       "The suggestion says what will happen. Nothing is sent while you type.")) +
      steps([("<b>Écrire.</b> Un nom, un verbe suivi d'un nom, ou un nom avec un numéro ou un e-mail.",
              "<b>Write.</b> A name, a verb followed by a name, or a name with a number or email."),
             ("<b>Vérifier.</b> La ligne sous le champ montre l'action et la fiche visée. ↑ et ↓ changent de personne.",
              "<b>Check.</b> The line under the field shows the action and the contact. ↑ and ↓ pick someone else."),
             ("<b>Valider avec ↩.</b> Un appel lancé au clavier demande une seconde validation.",
              "<b>Press ↩.</b> A call started from the keyboard asks for a second press.")]),
      ("Fonctionnement", "How it works"))

d.chapter("3", ("Nettoyage et confidentialité", "Cleanup and privacy"))
d.add(title(("Nettoyage", "Cleanup"), ("Sauvegarder d'abord", "Back up first")) +
      shot("clean", ("Les corrections sûres sont cochées. Les cas douteux attendent votre choix.",
                     "Safe fixes are ticked. Doubtful cases wait for your decision.")) +
      note(("Les fiches restent sur votre Mac et dans vos comptes. L'appli n'envoie aucune fiche sur le réseau. Elle s'y connecte pour chercher ses mises à jour, et les actions que vous lancez passent par l'appli choisie.",
            "Your contacts stay on your Mac and in your accounts. The app sends no contact over the network. It goes online to look for its own updates, and the actions you start go through the app you chose.")),
      ("Nettoyage", "Cleanup"))

d.add(title(("Installation", "Install"), ("Ce qu'il faut", "What you need")) +
      table((["Élément", "Détail"], ["Item", "Detail"]),
            [(["Système", "macOS 14 ou plus récent"], ["System", "macOS 14 or later"]),
             (["Langues", "Français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Autorisations", "Contacts. Automatisation de l'app Contacts pour les fiches qui portent une note. Notifications pour les rappels d'anniversaire."],
              ["Permissions", "Contacts. Automation of the Contacts app for cards that carry a note. Notifications for birthday reminders."]),
             (["Licence", "MIT, fourni tel quel, sans garantie"], ["License", "MIT, provided as is, without warranty"])]) +
      identity("mCONTACTS · DESKTOP MAC TOOLKIT", "mCONTACTS · DESKTOP MAC TOOLKIT") +
      note(("L'idée d'un champ de commande unique vient de Cardhop. L'appli n'en reprend ni code ni illustration et n'a aucun lien avec Flexibits.",
            "The idea of a single command field comes from Cardhop. The app shares no code or artwork with it and is not affiliated with Flexibits.")),
      ("Installation", "Install"))
