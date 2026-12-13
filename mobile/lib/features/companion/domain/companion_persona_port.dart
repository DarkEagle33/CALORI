import 'companion_models.dart';

/// Lightweight port for future AI/persona integration.
///
/// Keeps future LLM/persona message synthesis decoupled from Kibo's UI widget
/// and state-machine policy.
abstract interface class KiboPersonaServicePort {
  Future<KiboCompanionState> resolveContextualPrompt({
    required KiboCompanionContext context,
    required KiboCompanionState currentState,
  });
}
