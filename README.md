# Kunci SSO Dart/Flutter SDK

Official Dart/Flutter SDK for integrating with Kunci Single Sign-On (SSO) (OAuth 2.0 PKCE).

## Features

- Generates cryptographically secure PKCE pairs (`code_verifier` and `code_challenge`).
- Generates authorization redirection URL.
- Validates state parameter to prevent CSRF attacks.
- Performs backend-to-backend token/profile exchange.

## Installation

Add this package to your `pubspec.yaml` dependencies:

```yaml
dependencies:
  kunci_sso_sdk:
    git:
      url: https://github.com/Kunci-Transformasi-Digital/kunci-sso-sdk-dart.git
      ref: main
```

Or when published to pub.dev:

```bash
flutter pub add kunci_sso_sdk
```

## Usage

### 1. Initialization

Initialize the `KunciSSOClient` with your application credentials:

```dart
import 'package:kunci_sso_sdk/kunci_sso_sdk.dart';

final ssoClient = KunciSSOClient(
  clientId: 'your-client-id',
  redirectUri: 'your-app-scheme://oauth/callback',
  centralUrl: 'https://kunci.co.id',
  portalUrl: 'https://kunci.co.id/portal',
);
```

### 2. Initiate SSO Login Flow

Generate the PKCE parameters and build the authorization redirect URL. Then use a package like `url_launcher` or `flutter_web_auth_2` to open the URL:

```dart
// 1. Generate PKCE pair
final pkce = ssoClient.generatePKCE();

// Save state and verifier locally (e.g., via flutter_secure_storage)
await secureStorage.write(key: 'sso_code_verifier', value: pkce.codeVerifier);
final state = generateRandomState(); 
await secureStorage.write(key: 'sso_state', value: state);

// 2. Build redirect URL
final authUrl = ssoClient.getAuthorizationUrl(state, pkce.codeChallenge);

// 3. Open authUrl in browser
// (Example using flutter_web_auth_2)
final resultUri = await FlutterWebAuth2.authenticate(
  url: authUrl,
  callbackUrlScheme: 'your-app-scheme',
);
```

### 3. Handle Callback & Token Exchange

Once redirected back, extract the `code` and `state`, validate the state, and call `exchangeCodeForUser` via a secure backend proxy or directly:

```dart
final code = Uri.parse(resultUri).queryParameters['code'];
final receivedState = Uri.parse(resultUri).queryParameters['state'];

final savedState = await secureStorage.read(key: 'sso_state');
final savedVerifier = await secureStorage.read(key: 'sso_code_verifier');

// Validate State
if (!ssoClient.validateState(savedState, receivedState)) {
  throw Exception('State mismatch');
}

// Exchange Code for Profile (recommended to do via secure backend server proxy)
final userProfile = await ssoClient.exchangeCodeForUser(
  code: code!,
  codeVerifier: savedVerifier!,
  clientSecret: 'your-client-secret', // Warn: avoid storing clientSecret directly in native apps
);

print('Logged in user: ${userProfile.name}');
```

## License

MIT License.
