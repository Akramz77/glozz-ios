# Glozz — Design contract

## Direction
Glozz is an "Uber for car care" iOS app (native SwiftUI): clients book washing, detailing, polish and ceramic services from nearby pros; pros manage missions; admins oversee pros, clients, bookings and a recruitment CRM. The look is a dark night-blue neon garage: deep navy canvas, cyan and pink neon glows, cinematic car photography, condensed italic uppercase titles. The user's brand charter (neon cyan/pink) REPLACES the black-and-yellow of the approved proposal screenshots; layouts and hierarchy follow the proposal.

## Palette & typography
- Canvas `#070A14` (night blue); cards `#0C1222`; raised card a touch lighter.
- Primary: neon cyan `#2EE6F6`. Accent: neon pink `#FF4FB0`.
- Text `#F4F6FB`; muted text `#A9B3C7`.
- Signature gradient: cyan → pink, left to right (buttons, card borders, big numbers).
- Atmosphere: cyan glow top-left and pink glow bottom-right on every screen background.
- Titles: Barlow Condensed, extra-bold italic, UPPERCASE. Body: Barlow. Tagline: Yellowtail in neon pink, on one or two words only.
- Neon halo only on titles and prices. Prices sit in a white tag with black extra-bold text.
- Cards: rounded (~16–20 pt), thin 1 pt gradient border. Icons: outline SF Symbols tinted cyan.
- Fonts are bundled TTFs registered at launch via CTFontManager (no Info.plist).

## Screens
- Client tabs: Accueil / Réserver / Agenda / Profil (shared tab bar); Messages opens from a button in the Agenda bar.
- Onboarding (full-screen, first launch): Glozzy mascot, Glow Score, held payment, parking choice, "Je suis un pro".
- Accueil (tab): wordmark + first name in script, at most one admin announcement, Glow Score ring card per vehicle (Scanner / Réserver), active booking, 3 service shortcuts ("dès X €"), one-line loyalty link.
- Scan IA (sheet opened from Scanner on the Accueil Glow card): AI consent → 4 guided photos → Glow Score, defects, recommended services → prefilled booking.
- Fidélité and Pass (pushed from Accueil/Profil): points, tiers Bronze/Silver/Gold/Diamond, badges; Pass monthly price and discount.
- Réserver (tab, catalogue): hero car photo, Glozz wordmark, big title, search field, tiles grouped Lavage / Detailing / Autres with photo, name and "dès X €" ("Conseillé en atelier" badge).
- Demande (pushed, steps 1–3): location & time, services, vehicle (size, condition, parking, photos when required).
- Pros autour de vous (pushed detail, tab bar hidden): map + list sorted Pertinence / Prix / Note, sponsored first with "Sponsorisé" label, Glozz and Google ratings shown separately.
- Fiche pro (pushed): Trust Score, Showroom before/after strip, offers with products/technique, reviews, cancellation policy → Paiement (sheet): date, recurrence, credit, 14-day withdrawal checkbox, held payment.
- Agenda: list (swipe a booking to add it to the iPhone calendar) → detail with timeline (incl. "arrivé"), Glow reveal before/after slider and 9:16 reel share, live tracking, supplements, photos before/after, validation (auto after 48 h), claim, invoice PDF, rebook, cancel/withdraw.
- Messages: thread list → chat with masked contact details.
- Profil: header and garage with Glow ring on the page; the rest is a short icon menu opening sub-pages: Fidélité, Glozz Pass, Parrainage, Factures / Mes informations, Compte entreprise (monthly statement), Confidentialité (AI consent), Aide et conditions; then "Devenir pro" (RC Pro + DAC7) and space switcher.
- Pro space tabs: Cockpit (announcements, dispo maintenant with end time, incoming mission full-screen with 30 s countdown and slide-to-accept, key figures, Trust Score), Radar (map of demand zones, "M'y placer"), Missions (Missions/Agenda segments, Messages button; accept/refuse, en route, arrivé, supplement, photos, report client), Showroom (posts with moderation status), Profil (offers & free prices, zone, waterless, policy, sponsored visibility info, RC Pro, DAC7, Revenus, suspension contest).
- Admin space tabs: Tableau (key figures, weekly chart, Gestion tiles: Réclamations, Signalements, Abonnements, Entreprises, Conformité, Modération, Annonces, Boost / Elite, Journal, Paramètres; pros awaiting validation), Pros, Clients, Réservations, Prospection (CRM: zone filter Paris & PC / IDF / France / Réseaux, statuses, owner Rayan or Claude (e-mail), call/email/Google links, phone pitch).

## Decisions
- Brand charter colors and fonts override the proposal's yellow/black ("le cahier des charges ya les couleurs").
- Local demo without backend: state is JSON in Documents, no authentication, space switching from Profile or the admin menu.
- Demo pros are real Paris pros from the user's spreadsheet; ratings, prices and coordinates are fictitious.
- Default platform commission 18 %, adjustable by admin.
- 4 service families at launch: exterior wash, interior, premium detailing, fleets.
- No permanent GPS; address entered/fixed instead.
- The dossier's light violet-cyan "Foodie" look is not applied: it breaks the charter (no purple, no light theme).
- Pass discount is financed by Glozz, never by the pro. Boost / Elite visibility is sold on Glozz Studio (web) and always labelled "Sponsorisé".
- Client space kept light ("trop chargé"): 4 tabs, short Accueil, Profil as menus and sub-pages.
- Radar shows aggregated demand only, never a client address. Showroom posts need client consent and admin moderation.
- 2026-11-08: Full base offer from the synthesis PDF: client booking in steps (request → pros → pro page → payment sheet), pro space gets 5 tabs (Missions / Agenda / Messages / Revenus / Profil), admin management lives as tiles on the dashboard (no 6th tab); catalogue families are now Lavage / Detailing / Autres.

## Out of scope
- Real payments (Stripe Connect planned later), real accounts, server sync, push notifications.
- Yellow accents, purple gradients, light theme.
- Neon glow on body text or ordinary controls.
