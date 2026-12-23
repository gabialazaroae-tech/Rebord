# Rebord

Les bords du trackpad transformés en curseurs : glissez un doigt le long du bord
droit pour le volume, le long du bord gauche pour la luminosité. Open source (MIT).

> Version 0.1, pas encore essayée sur un vrai Mac.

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

- [x] Volume et luminosité sur les bords, retour haptique, rejet après frappe
- [ ] Rétroéclairage du clavier, niveau du micro, avance dans les médias, changement d'app
- [ ] Actions dans les coins (muet, Mission Control, capture, verrouillage, veille, raccourcis)
- [ ] Profils par application, plafond de volume au casque, fenêtre de réglages

## Limites

Rebord utilise des frameworks privés d'Apple (`MultitouchSupport`, `DisplayServices`) :
pas de Mac App Store, et une mise à jour de macOS peut casser une fonction.
