import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists an optional user-supplied Gemini API key on-device (BYOK) so
/// testers and multi-user deployments can use their own AI quota instead of
/// sharing the developer's backend API key.
///
/// The raw key is never logged and is forwarded only over HTTPS in the
/// `X-User-Gemini-Api-Key` request header.
class UserApiKeyStorage {
  static const String _storageKey = 'calori_user_gemini_api_key_v1';

  static Future<String?> loadKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey)?.trim();
      return (raw == null || raw.isEmpty) ? null : raw;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_storageKey);
    } else {
      await prefs.setString(_storageKey, trimmed);
    }
  }

  static Future<void> clearKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}

@immutable
class UserApiKeyState {
  const UserApiKeyState({
    this.apiKey,
    this.isLoaded = false,
  });

  final String? apiKey;
  final bool isLoaded;

  bool get hasCustomKey => apiKey != null && apiKey!.trim().isNotEmpty;

  /// Safe masked display string (e.g. `AIza••••9xQ2`) for UI badges.
  String get maskedKey {
    final key = apiKey?.trim() ?? '';
    if (key.isEmpty) return '';
    if (key.length <= 8) return '••••••••';
    return '${key.substring(0, 4)}••••${key.substring(key.length - 4)}';
  }
}

class UserApiKeyController extends StateNotifier<UserApiKeyState> {
  UserApiKeyController() : super(const UserApiKeyState()) {
    _restore();
  }

  Future<void> _restore() async {
    final loaded = await UserApiKeyStorage.loadKey();
    if (!mounted) return;
    state = UserApiKeyState(apiKey: loaded, isLoaded: true);
  }

  Future<void> saveApiKey(String rawKey) async {
    final trimmed = rawKey.trim();
    await UserApiKeyStorage.saveKey(trimmed);
    if (!mounted) return;
    state = UserApiKeyState(
      apiKey: trimmed.isEmpty ? null : trimmed,
      isLoaded: true,
    );
  }

  Future<void> clearApiKey() async {
    await UserApiKeyStorage.clearKey();
    if (!mounted) return;
    state = const UserApiKeyState(apiKey: null, isLoaded: true);
  }
}

final userApiKeyProvider =
    StateNotifierProvider<UserApiKeyController, UserApiKeyState>(
  (ref) => UserApiKeyController(),
);
