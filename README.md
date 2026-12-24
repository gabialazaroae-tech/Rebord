# Rebord

Les bords du trackpad transformés en curseurs, avec un indicateur à l'écran.
Open source (MIT).

| Bord | Par défaut |
| --- | --- |
| Droit | Volume |
| Gauche | Luminosité |
| Haut | Avance / retour vidéo (flèches, Accessibilité requise) |
| Bas | Éclairage du clavier |

Chaque bord est réglable dans le menu (micro, changement d'app, rien).

Un tap bref dans un coin déclenche une action, réglable elle aussi :
Mission Control (haut gauche), couper le son (haut droit), verrouiller (bas gauche),
capture d'écran (bas droit). Autres choix : micro,
lecture / pause, éteindre l'écran. Avec « toucher pour cliquer », un tap dans un
coin clique aussi à l'endroit du pointeur.

> Version en cours de test.

## Profils par application

Dans le menu, « Dans <app> » permet de garder les réglages généraux, de donner à
l'application au premier plan ses propres bords et coins, ou d'y désactiver Rebord.

## Autres réglages

- **Ouvrir au démarrage** : placez d'abord `Rebord.app` dans le dossier Applications.
- **Plafond de volume au casque** : limite les gestes de Rebord (pas les touches du
  clavier) sur la prise jack ou en Bluetooth. Les casques USB ne sont pas reconnus.
- **Raccourcis** : un coin peut lancer un raccourci de l'app Raccourcis.

## Construire

Il faut macOS 13 ou plus et les outils Xcode (`xcode-select --install`).

```bash
./scripts/build-app.sh
open dist/Rebord.app
```

Le pointeur reste immobile pendant un geste si vous accordez l'autorisation
Accessibilité (menu Rebord). Après une reconstruction, il peut falloir la
retirer puis l'accorder de nouveau.

## Feuille de route

- [x] Quatre bords réglables, indicateur à l'écran, retour haptique, rejet après frappe
- [x] Actions dans les coins
- [x] Lancer un Raccourci
- [ ] Touches personnalisées
- [x] Profils par application
- [x] Plafond de volume au casque, ouverture au démarrage
- [ ] Fenêtre de réglages

## Limites

Rebord utilise des frameworks privés d'Apple (`MultitouchSupport`, `DisplayServices`) :
pas de Mac App Store, et une mise à jour de macOS peut casser une fonction.
