# Stockpot

A meal planner with a pantry and a shopping list, built with Flutter and Firebase for CSC 4330 (Android).

Stockpot answers one question: **"What can I cook with what I already have?"**

## Features

- **Recipes**: save your own recipes or browse online recipes (TheMealDB) and add them with one tap. Search by name or tag, filter by ingredients, and sort by best match, ready to cook, or A to Z.
- **Pantry matching**: each recipe shows how much of it your pantry covers and what is missing. Matching understands plural and prepared names ("tomatoes" vs "tomato, diced") and converts units (grams, kilograms, cups, pieces).
- **Pantry**: track what you have with quantities and expiry dates. Cards turn green, yellow or red as food gets close to expiring.
- **Start a recipe**: marks the recipe as in progress and takes the ingredients out of your pantry.
- **Shopping list**: add everything a recipe is missing in one tap. Check items off, enter what you bought, and they move into your pantry. Buying less than needed keeps the shortfall on the list.
- **Offline friendly**: the online recipe catalog is cached on the device, and Firestore queues changes made offline.

## Tech

- Flutter (Material 3), Dart
- Firebase: `firebase_auth` (anonymous sign-in), `cloud_firestore`
- `intl` for dates
- No other packages. State is plain `StatefulWidget` and `StreamBuilder`.

## Architecture

```
Screens (lib/screens)  ->  FirestoreService / MealApi (lib/services)  ->  Firestore + TheMealDB
        |
Widgets + theme (lib/widgets, lib/theme)
```

- Screens never call Firestore directly; they go through `FirestoreService`.
- Data lives under `users/{uid}/recipes`, `users/{uid}/pantry` and `users/{uid}/shoppingList`.
- `ingredient_match.dart` holds the name and unit matching; `shopping_list_service.dart` works out what is missing.

## Run it

1. Install Flutter and an Android emulator or phone.
2. Add your own `android/app/google-services.json` from a Firebase project with Anonymous Auth and Firestore enabled (package name `com.example.project6`).
3. Run:

```
flutter pub get
flutter run
```

## Tests

```
flutter analyze
flutter test
```

Tests cover ingredient matching, unit conversion, recipe ranking, the shopping list, expiry, instruction formatting, the catalog cache and the models. GitHub Actions runs analyze, tests and a debug APK build on every push.

## Recipe data

Online recipes come from [TheMealDB](https://www.themealdb.com), used with its free test key for this educational project.

## Icon

The app icon is based on the "stockpot" glyph from [Material Symbols](https://fonts.google.com/icons) by Google (Apache License 2.0), recolored with steam added.

## Loading screen

The launch screen and the sign-in screen show the Stockpot name set in [Gloock](https://fonts.google.com/specimen/Gloock) (SIL Open Font License), saved as an image so both screens match exactly.
