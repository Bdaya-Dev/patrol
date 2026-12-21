<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
> **⚠️ Independent fork** — `patrol_plus example` is an independent fork of [Patrol](https://github.com/leancodepl/patrol), originally created by LeanCode. It is maintained by [Bdaya-Dev](https://github.com/Bdaya-Dev/patrol) and is **not maintained, supported, or endorsed by LeanCode**. Please report issues at <https://github.com/Bdaya-Dev/patrol/issues>, not to LeanCode. Both the original and this fork are licensed under the Apache License 2.0 (see LICENSE and NOTICE.md).

# patrol_challenge

App with the quiz for Fluttercon

### Set up

This project is a simple quiz Flutter app. It uses flavors.

To run tests:

```
dart run patrol test
```

### Google credentials

This app allows the user to sign in with Google. This requires some
configuration, but it's not needed if you don't plan on using this feature.

Firebase is configured in `lib/firebase_options.dart` and is initialized only
when the app is built with `--dart-define=FIREBASE_ENABLED=true`. Google sign-in
also needs OAuth client IDs from your own Firebase project (`serverClientId` on
Android, `clientId` and the reversed client ID URL scheme on iOS).
