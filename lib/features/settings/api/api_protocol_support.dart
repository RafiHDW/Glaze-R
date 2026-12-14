import '../../../core/llm/transport/llm_protocol.dart';
import '../../../core/models/api_config.dart';

/// Which controls a connection's protocol has a use for. A control the
/// protocol would ignore or reject is hidden rather than shown.
extension ApiProtocolSupport on ApiConfig {
  bool get _isCustom => protocol == LlmProtocol.customChatCompletion;
  bool get _isOpenRouter => protocol == LlmProtocol.openrouter;

  /// OpenRouter's URL is fixed; every other protocol needs one typed in.
  bool get needsEndpoint => !_isOpenRouter;

  bool get supportsTopK =>
      _isCustom ||
      _isOpenRouter ||
      protocol == LlmProtocol.anthropic ||
      protocol == LlmProtocol.gemini;

  /// The Responses API, Anthropic and Gemini have no penalties.
  bool get supportsPenalties =>
      _isCustom || _isOpenRouter || protocol == LlmProtocol.openai;

  /// OpenRouter included: `buildRouterRequest` needs a live TTL to place
  /// `cache_control` markers for Claude-through-OR.
  bool get supportsPromptCache =>
      _isCustom || _isOpenRouter || protocol == LlmProtocol.anthropic;

  /// Only a custom endpoint has an unknown message shape. Every first-party
  /// protocol already normalizes what its format needs in its own converter.
  bool get supportsPromptPostProcessing => _isCustom;

  /// Custom endpoints keep a switch between the two OpenAI-style routes.
  bool get offersResponsesSwitch => _isCustom;

  /// Protocols with a field of their own for the leading system block, under
  /// the provider's name for it.
  String? get systemInstructionField => switch (protocol) {
    LlmProtocol.anthropic => 'system',
    LlmProtocol.gemini => 'system_instruction',
    _ => null,
  };

  /// The official Responses API is a protocol; a custom endpoint keeps the
  /// switch.
  bool get sendsToResponsesApi =>
      protocol == LlmProtocol.openaiResponses || (_isCustom && useResponsesApi);

  /// Anthropic rejects temperature, top-p and top-k while thinking is on.
  bool get hidesSampling =>
      protocol == LlmProtocol.anthropic && requestReasoning;
}
