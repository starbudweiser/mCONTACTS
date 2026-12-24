# mCONTACTS : architecture proposée

Appli macOS native en Swift (SwiftUI et AppKit), sans dépendance externe. Design Flat Round, arrondi 14, thèmes sombre et sable.

## Où vont les données

| Donnée | Emplacement |
|---|---|
| Fiches, listes, comptes | L'app Contacts de macOS, par le framework `Contacts`. iCloud et Google suivent par les comptes du Mac. |
| Favoris, récents, listes intelligentes, notes | Un fichier JSON dans `~/Library/Application Support/mCONTACTS` |
| Réglages | `UserDefaults` |

L'appli n'envoie aucune fiche sur le réseau. Seule la recherche de mises à jour s'y connecte.

## Fichiers

| Fichier | Rôle |
|---|---|
| `App.swift`, `main.swift` | Démarrage, fenêtre, menus |
| `Presence.swift` | Icône en couleur, volet, raccourci global |
| `Model.swift` | Fiches, groupes, numéros, règles des listes intelligentes |
| `Backend.swift` | Lecture et écriture dans Contacts, sauvegarde, fusion, annulation ; carnet fictif pour les essais |
| `Cleaner.swift` | Cherche les problèmes et prépare les corrections, sans rien écrire |
| `CommandParser.swift` | Comprend la saisie, dans les 4 langues |
| `AppModel.swift` | État de l'appli, actions, rappels |
| `LocalStore.swift` | Favoris, récents, notes, listes intelligentes, réglages |
| `Views.swift`, `Sheets.swift`, `Theme.swift` | Interface |
| `SelfTest.swift`, `StoreTest.swift` | Essais du moteur ; essai d'écriture réelle, en machine virtuelle seulement |
| Modules Socle et `Updater*.swift` | Recopiés à chaque build |

## Nettoyage

1. Recherche dans les fiches brutes, une par compte.
2. Sauvegarde complète (`fiches.archive`, `fiches.vcf`, `etat.json`), relue avant de continuer.
3. Corrections une par une. Ce qui va changer est noté avant chaque écriture.
4. Pour une fusion de fiches : lecture des notes par l'app Contacts, ajout des informations à la fiche gardée, contrôle de la note, puis suppression des doublons.
5. Pour une fusion de groupes : ajout des membres, contrôle qu'aucun ne manque, puis suppression des groupes en trop. Entre deux comptes, les fiches absentes sont copiées.
6. Annulation à partir de la sauvegarde.

Deux fiches sont réunies d'office si elles sont dans le même compte, portent le même nom, partagent un numéro ou un e-mail, et ne se contredisent sur aucun champ.

## Trajet d'une commande

Saisie → `CommandParser` → proposition affichée sous le champ → ↩ → `Actions` ou `ContactStore` → retour à l'écran.

Rien ne part pendant la frappe. Une fiche existante n'est complétée qu'après validation.

### Fiches annotées

macOS refuse (erreur 134092, constatée sous 15.6.1) qu'une appli sans droit sur les notes modifie une fiche qui en porte une, ou l'ajoute à un groupe. `run(touching:)` met alors la note de côté dans `notes-en-cours.json`, modifie la fiche, puis remet la note et la relit. Au démarrage, `restoreNotes()` termine une reprise interrompue.

## Effets sHADEX retenus

- **Pastille glissante** : la sélection glisse d'une liste à l'autre.
- **Coche dessinée** : confirme un enregistrement.
- **Annulation différée** : cinq secondes pour récupérer une fiche supprimée. La suppression réelle a lieu ensuite.

Tous respectent « Réduire les animations ».

## Limites de macOS

- **Notes** : Apple réserve l'accès aux notes de Contacts aux applis qui ont son autorisation. Les notes de mCONTACTS restent donc dans l'appli, sans synchronisation avec l'iPhone.
- **Favoris et récents** : macOS ne donne pas accès à ceux du téléphone. L'appli tient les siens.
- **Messages** : l'appli ouvre Messages avec le texte prêt ; l'envoi reste manuel.
- **Appels** : ils passent par l'iPhone (Continuité), et macOS peut demander une confirmation.

## Hors de la première version

Annuaires Google Workspace et Exchange, impression d'étiquettes, widgets, graphe des relations, Fantastical, Teams et RingCentral.
