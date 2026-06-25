import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class PKCEPair {
  final String codeVerifier;
  final String codeChallenge;

  PKCEPair({required this.codeVerifier, required this.codeChallenge});
}

class UserProfile {
  final String id;
  final String name;
  final String email;
  final String? displayPhotoUrl;
  final List<String> roles;

  UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.displayPhotoUrl,
    required this.roles,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      displayPhotoUrl: json['display_photo_url'] as String?,
      roles: List<String>.from(json['roles'] ?? []),
    );
  }
}

class KunciSSOClient {
  final String clientId;
  final String redirectUri;
  final String centralUrl;
  final String portalUrl;

  KunciSSOClient({
    required this.clientId,
    required this.redirectUri,
    String? centralUrl,
    String? portalUrl,
  })  : centralUrl = (centralUrl ?? 'https://kunci.co.id').replaceAll(RegExp(r'/+$'), ''),
        portalUrl = (portalUrl ?? 'https://kunci.co.id/portal').replaceAll(RegExp(r'/+$'), '');

  /// Generate code_verifier and code_challenge for PKCE S256
  PKCEPair generatePKCE() {
    final random = Random.secure();
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    
    // Generate code_verifier (random 64-char string)
    final verifier = List.generate(64, (index) => chars[random.nextInt(chars.length)]).join();

    // Compute SHA-256 hash of verifier
    final bytes = utf8.encode(verifier);
    final digest = sha256.convert(bytes);
    
    // Encode challenge in base64url format
    final challenge = base64Url.encode(digest.bytes).replaceAll('=', '');

    return PKCEPair(codeVerifier: verifier, codeChallenge: challenge);
  }

  /// Get authorization URL for redirecting users
  String getAuthorizationUrl(
    String state,
    String codeChallenge, {
    List<String> scopes = const ['profile', 'email'],
  }) {
    final queryParams = {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': scopes.join(' '),
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'state': state,
    };

    final uri = Uri.parse('$portalUrl/oauth/authorize').replace(queryParameters: queryParams);
    return uri.toString();
  }

  /// Exchange auth code and verifier for user profile (server-to-server / proxy)
  Future<UserProfile> exchangeCodeForUser({
    required String code,
    required String codeVerifier,
    required String clientSecret,
  }) async {
    final url = Uri.parse('$centralUrl/sso/exchange');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'client_id': clientId,
        'client_secret': clientSecret,
        'code': code,
        'code_verifier': codeVerifier,
        'redirect_uri': redirectUri,
      }),
    );

    final responseData = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(responseData['message'] ?? 'Failed to exchange authorization code');
    }

    if (responseData['user'] == null) {
      throw Exception('Invalid response format: user profile missing');
    }

    return UserProfile.fromJson(responseData['user']);
  }

  /// Validate state parameter to prevent CSRF
  bool validateState(String? sessionState, String? receivedState) {
    if (sessionState == null || receivedState == null) return false;
    return sessionState == receivedState;
  }
}
