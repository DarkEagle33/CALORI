import '../../../core/network/api_exceptions.dart';
import '../../../core/network/calori_api_client.dart';
import 'companion_models.dart';
import 'kibo_chat_models.dart';

/// Production remote implementation of [KiboConversationEnginePort] backed by
/// `/api/v1/kibo/conversations`.
///
/// Persists conversation history on the backend and uses the server-configured
/// Kibo LLM provider (e.g. Google Gemini) with server-assembled confirmed context.
class RemoteKiboConversationEngine implements KiboConversationEnginePort {
  RemoteKiboConversationEngine(this._apiClient);

  final CaloriApiClient _apiClient;
  String? _activeConversationId;

  String? get activeConversationId => _activeConversationId;

  /// Loads the user's most recent active conversation from the backend, if any.
  Future<List<KiboChatMessage>> loadLatestConversation() async {
    final listResp = await _apiClient.get(
      '/kibo/conversations',
      queryParameters: const {'limit': 1, 'include_archived': false},
    );

    if (listResp is! List || listResp.isEmpty) {
      return const [];
    }

    final first = listResp.first;
    if (first is! Map<String, dynamic>) {
      return const [];
    }
    final convId = first['id']?.toString();
    if (convId == null || convId.isEmpty) {
      return const [];
    }

    _activeConversationId = convId;

    final detailResp = await _apiClient.get('/kibo/conversations/$convId');
    if (detailResp is! Map<String, dynamic>) {
      return const [];
    }

    final rawMessages = detailResp['messages'];
    if (rawMessages is! List) {
      return const [];
    }

    final restored = <KiboChatMessage>[];
    for (final raw in rawMessages.whereType<Map<String, dynamic>>()) {
      final roleStr = (raw['role'] as String? ?? '').toLowerCase();
      final role =
          roleStr == 'user' ? KiboChatRole.user : KiboChatRole.assistant;
      final createdAt =
          DateTime.tryParse(raw['created_at']?.toString() ?? '') ??
              DateTime.now();
      final meta = raw['metadata_json'];
      final isMock = meta is Map<String, dynamic> && meta['is_mock'] == true;

      restored.add(
        KiboChatMessage(
          id: raw['id']?.toString() ?? 'msg_${restored.length}',
          role: role,
          content: raw['content']?.toString() ?? '',
          createdAt: createdAt,
          isMockResponse: isMock,
        ),
      );
    }

    return restored;
  }

  static const Duration _remoteTimeout = Duration(seconds: 45);

  Future<String> _ensureConversationId() async {
    if (_activeConversationId != null && _activeConversationId!.isNotEmpty) {
      return _activeConversationId!;
    }

    final created = await _apiClient.post(
      '/kibo/conversations',
      body: const {'context_type': 'kibo_companion'},
      timeout: _remoteTimeout,
    );
    if (created is! Map<String, dynamic> || created['id'] == null) {
      throw const CaloriNetworkException(
        'Failed to initialize Kibo conversation on backend.',
      );
    }
    _activeConversationId = created['id'].toString();
    return _activeConversationId!;
  }

  @override
  Future<KiboEngineResponse> generateReply({
    required String userMessage,
    required KiboUserContextSnapshot context,
    required List<KiboChatMessage> history,
  }) async {
    var convId = await _ensureConversationId();

    dynamic resp;
    try {
      resp = await _apiClient.post(
        '/kibo/conversations/$convId/messages',
        body: {'content': userMessage},
        timeout: _remoteTimeout,
      );
    } on CaloriHttpException catch (err) {
      // If the cached conversation was deleted or expired (404), recreate once.
      if (err.statusCode == 404) {
        _activeConversationId = null;
        convId = await _ensureConversationId();
        resp = await _apiClient.post(
          '/kibo/conversations/$convId/messages',
          body: {'content': userMessage},
          timeout: _remoteTimeout,
        );
      } else {
        rethrow;
      }
    }

    if (resp is! Map<String, dynamic>) {
      throw const CaloriNetworkException(
        'Invalid response received from Kibo backend.',
      );
    }

    final assistantMsg = resp['assistant_message'];
    if (assistantMsg is! Map<String, dynamic>) {
      throw const CaloriNetworkException(
        'Missing assistant message in Kibo backend response.',
      );
    }

    final content = (assistantMsg['content'] as String? ?? '').trim();
    final isMock = resp['is_mock_response'] == true;

    return KiboEngineResponse(
      content: content,
      intent: KiboIntent.generalFitness,
      languageCode: context.languageCode,
      recommendedAnimationState: KiboAnimationState.happy,
      recommendedExpression: KiboFacialExpression.cheerful,
      isMockResponse: isMock,
    );
  }

  /// Deletes the active remote conversation so the next message starts fresh.
  Future<void> clearRemoteConversation() async {
    final convId = _activeConversationId;
    _activeConversationId = null;
    if (convId == null || convId.isEmpty) return;
    try {
      await _apiClient.delete('/kibo/conversations/$convId');
    } catch (_) {
      // Best-effort cleanup; local state still resets cleanly.
    }
  }
}
