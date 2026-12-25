# mCONTACTS, guide utilisateur

mCONTACTS affiche et modifie les fiches de l'app Contacts, comptes iCloud et Google compris. Il demande macOS 14 ou plus récent. Les captures montrent des contacts fictifs.

![La fenêtre principale](img/main-fr.png)

## Installation et premier lancement

1. Téléchargez `mCONTACTS.zip` depuis les [versions publiées](https://github.com/starbudweiser/mCONTACTS/releases), ouvrez-le et glissez l'appli dans Applications.
2. Cliquez « Autoriser l'accès aux contacts » et confirmez la demande de macOS.
3. Si vous avez refusé, activez mCONTACTS dans Réglages Système, Confidentialité et sécurité, Contacts.

## Le champ de commande

Tapez, lisez la proposition sous le champ, puis validez avec ↩. Les verbes sont compris en français, anglais, espagnol et italien.

| Vous tapez | Ce qui se passe |
|---|---|
| `appeler Camille` | Appel par l'iPhone ou FaceTime audio |
| `message Léa je suis en route` | Ouvre l'appli de messagerie |
| `mail Hugo Devis` | Nouvel e-mail, le texte devient l'objet |
| `facetime Inès` | Appel vidéo FaceTime |
| `itinéraire Clara` | Trajet dans Plans ou Google Maps |
| `copier Marc` | Copie le numéro, ou l'e-mail à défaut |
| `favori Nadia` | Ajoute aux favoris |
| `Zoé Martin 06 39 98 55 10` | Crée une fiche |

- Le nom exact d'une fiche suivi d'un numéro ou d'un e-mail la complète.
- Un mot seul cherche dans les noms, sociétés, fonctions, numéros, e-mails et adresses.
- ↑ et ↓ changent de personne. Échap vide le champ.
- Un appel lancé au clavier demande une seconde validation (réglable).
- Le texte d'un message est prérempli dans Messages, WhatsApp et Telegram. Signal ouvre la conversation sans le texte. L'envoi reste manuel.

![Une commande avant validation](img/command-fr.png)

## Le volet de la barre de menus

Un clic sur l'icône ouvre le volet, un clic droit ouvre un menu. ⌃⌥C ouvre le volet depuis n'importe quelle appli. On y trouve le champ de commande, jusqu'à huit favoris, les anniversaires des quatorze prochains jours et les trois derniers contacts consultés.

<img src="img/pop-fr.png" width="360" alt="Le volet de la barre de menus">

## Fiches

La fiche propose appel, message, e-mail, FaceTime et itinéraire. Chaque ligne se copie. L'étoile gère les favoris, le crayon modifie, la corbeille supprime. L'anniversaire s'écrit `jour/mois` ou `jour/mois/année`.

Une suppression attend cinq secondes, et le compte à rebours s'arrête au survol. ⌘Z ou Annuler la retient. Elle efface la fiche de tous les comptes qu'elle réunit.

![Modifier une fiche](img/edit-fr.png)

## Listes

- Le bouton + à côté de « Listes » crée une liste.
- Glissez un contact sur une liste. Depuis une liste, il change de liste ; avec ⌥, il reste dans les deux.
- Une liste n'accepte que les fiches de son compte.
- Le clic droit sur un contact propose les mêmes gestes, la modification et la suppression.
- Le clic droit sur une liste propose « Fusionner avec ». La fusion démarre aussitôt et s'annule dans Nettoyage.
- Une liste intelligente se remplit seule d'après un maximum de huit règles (nom, société, e-mail, téléphone, adresse, notes, liste). On la supprime au clic droit.

![Nouvelle liste intelligente](img/smart-fr.png)

## Notes

Les notes écrites dans mCONTACTS restent dans mCONTACTS et ne vont pas sur l'iPhone. Les favoris et les récents sont aussi propres à l'appli.

macOS empêche une appli tierce de modifier une fiche qui porte une note Apple. mCONTACTS passe alors par l'app Contacts : il met la note de côté, modifie la fiche, remet la note et la relit. macOS demande l'autorisation la première fois. Si vous refusez, ces fiches ne peuvent pas être modifiées et leurs doublons sont conservés.

## Nettoyage

Ouvrez « Nettoyage » dans la barre latérale.

| Coché d'office | À vérifier |
|---|---|
| Groupes en double d'un même compte | Même groupe dans deux comptes |
| Fiches en double sans contradiction | Doublons possibles |
| Coordonnées répétées | Fiches vides |
| Numéros sans espaces, espaces en trop | Groupes vides |

Avant toute écriture, l'appli sauvegarde toutes les fiches et relit la sauvegarde. Si la relecture échoue, rien ne change. « Annuler le dernier nettoyage » remet les fiches et les groupes touchés ; une fiche recréée reçoit un nouvel identifiant interne. Les sauvegardes sont dans `~/Library/Application Support/mCONTACTS/Sauvegardes`, chacune avec un fichier `.vcf`.

![Le nettoyage](img/clean-fr.png)

## Réglages

| Onglet | Contenu |
|---|---|
| Général | Barre de menus, Dock ou les deux ; raccourci ; ouverture de session ; compte des nouvelles fiches ; tri ; indicatif ; rappel d'anniversaire la veille ou le jour même à 9 h |
| Apparence | Sombre, sable ou auto ; langue ; interface de 90 à 150 % ; police très lisible ; texte jusqu'à 150 % ; animations |
| Actions | Appli d'appel et de message ; Plans ou Google Maps ; boutons rapides ; confirmation des appels |
| Mises à jour | Recherche quotidienne, installation automatique, recherche immédiate |

## Confidentialité et limites

L'appli n'envoie aucune fiche sur le réseau. Elle s'y connecte pour chercher ses mises à jour, et les actions que vous lancez passent par l'appli choisie. macOS ne donne pas accès aux favoris ni aux récents du téléphone.

Licence MIT, fourni tel quel, sans garantie. Sans lien avec Flexibits.
