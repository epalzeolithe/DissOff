# DissOff

Application macOS moderne (SwiftUI, Liquid Glass) pour **connecter / déconnecter un écran du bureau**, dans l’esprit de BetterDisplay.

## Fonctionnalités

- Liste de tous les écrans (nom, résolution, fréquence, principal, miroir).
- Interrupteur par écran pour le déconnecter ou le rebrancher sans toucher au câble.
- Icône dans la barre des menus avec les mêmes commandes, plus « Tout reconnecter ».
- Garde-fou : le dernier écran actif ne peut pas être déconnecté.
- Option « Reconnecter les écrans en quittant » (activée par défaut).
- Changement appliqué pour la session seulement : un redémarrage rétablit tous les écrans.
- Version et numéro de build affichés dans la fenêtre et le menu.
- Raccourcis clavier globaux par écran (⌘, ⌃ ou ⌥ requis ; enregistrés par identité matérielle de l’écran).
- Icône du Dock masquée quand la fenêtre est fermée (l’app reste dans la barre des menus).
- Démarrage à l’ouverture de session (SMAppService), boutons Fermer/Quitter dans la fenêtre.
- Icône générée par `swift Scripts/make-icon.swift`.
- Schéma d’URL `dissoff://` : ouvre la fenêtre principale (chemin et paramètres facultatifs).

## Numéro de build

`Scripts/build-number.sh` (phase post-build) incrémente `CFBundleVersion` quand les sources ont changé ; le compteur est dans `.build-number`.

## Compilation

```sh
xcodegen generate
xcodebuild -project DissOff.xcodeproj -scheme DissOff -allowProvisioningUpdates build
```

macOS 26+, signature automatique (équipe JY24347UPR), bundle `com.epalzeolithe.DissOff`.

## Remarque

L’activation/désactivation d’un écran repose sur `CGSConfigureDisplayEnabled`, une API privée de CoreGraphics : l’app n’est donc pas destinée au Mac App Store (sandbox désactivée).
