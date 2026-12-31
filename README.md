# Glozz — app iPhone de detailing automobile

Application iOS native (Swift, SwiftUI) de mise en relation pour le detailing automobile à domicile : côté client (catalogue de prestations, Scan IA du véhicule avec « Glow Score », réservations, agenda, profil), côté pro (cockpit, missions, radar, showroom avant/après), et côté admin (gestion, prospection, croissance).

Développée dans Rork ; projet Xcode ouvrable tel quel dans Xcode (iOS 18+, Swift 5, injection de dépendances manuelle, données de démo locales — pas de backend).

## Ouvrir le projet

1. Cloner ce dépôt, lancer `./scripts/restore-binaries.sh` (les images et polices sont stockées en base64 `.b64`, le script les remet à leur place), puis ouvrir `ios-glozz/Glozz.xcodeproj` dans Xcode.
2. Choisir la cible `Glozz`, une équipe de signature, et lancer sur simulateur ou appareil.

## Configuration (clés API)

`ios-glozz/Glozz/Config.swift` est régénéré par Rork à chaque compilation avec des valeurs vides dans le code source. Hors Rork, renseignez localement (sans jamais commiter les vraies valeurs) :

- `EXPO_PUBLIC_GOOGLE_AI_API_KEY` : votre clé Google AI Studio (aistudio.google.com → « Get API key »). Toute l'IA de l'app (Scan IA, légendes avant/après) appelle directement Gemini (`gemini-3-flash-preview`, secours `gemini-2.5-flash`) avec cette clé.
- Secours si la clé Google est absente : la passerelle IA Rork (`EXPO_PUBLIC_TOOLKIT_URL` + `EXPO_PUBLIC_RORK_TOOLKIT_SECRET_KEY`).

Sans clé, le Scan IA affiche « L'IA n'est pas encore configurée » et le reste de l'app fonctionne.

## Notes

- Design : voir `DESIGN.md` (fond `#070A14`, cyan `#2EE6F6`, rose `#FF4FB0`, Barlow Condensed / Yellowtail).
- Photos des services : vraies photos Unsplash (licence Unsplash, usage commercial autorisé).
- Bundle ID : `app.rork.tkqtt17x6jf7kxduvxdhf`. Version 1.0.0, builds TestFlight jusqu'à la n°7.
- Pas de Stripe : les paiements ne sont pas intégrés dans cette version démo locale.
