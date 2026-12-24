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

> Version en cours de test.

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
- [ ] Actions dans les coins (muet, Mission Control, capture, verrouillage, veille, raccourcis)
- [ ] Profils par application, plafond de volume au casque, fenêtre de réglages

## Limites

Rebord utilise des frameworks privés d'Apple (`MultitouchSupport`, `DisplayServices`) :
pas de Mac App Store, et une mise à jour de macOS peut casser une fonction.
