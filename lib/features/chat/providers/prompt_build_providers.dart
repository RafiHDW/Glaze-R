import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/llm/prompt_builder.dart';
import '../../../core/llm/prompt_inputs_collector.dart';
import '../../../core/llm/prompt_payload_builder.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/plugins/plugin_hooks.dart';
import '../../settings/api_list_provider.dart';

Future<List<ChatMessage>> _passthroughHistory({
  required String sessionId,
  required List<ChatMessage> messages,
}) async => messages;

List<RuntimePromptBlock> _emptyRuntimePromptBlocks(String sessionId) =>
    const [];

/// The messages plugins added with `event.addContext` as prompt blocks for
/// the request being built. They are handed to that request's
/// `collectGenerationContext` and kept nowhere else, so a preview or the
/// next turn never sees them.
List<RuntimePromptBlock> pluginContextBlocks(
  List<PluginPromptContext> contexts,
) => List.unmodifiable([
  for (var i = 0; i < contexts.length; i++)
    RuntimePromptBlock(
      id: 'plugin:${contexts[i].pluginId}:$i',
      content: contexts[i].text,
      // Depth 0: right after the last message of the history, where Tavo's
      // `afterChatHistory` puts it.
      depth: 0,
      role: contexts[i].role,
    ),
]);

final promptInputsCollectorProvider = Provider<PromptInputsCollector>((ref) {
  return PromptInputsCollector(
    ref,
    initializeApiConfigs: () async {
      await ref.read(apiListProvider.future);
    },
    readActiveApiConfig: () => ref.read(activeApiConfigProvider),
    injectHistory: _passthroughHistory,
    readRuntimePromptBlocks: _emptyRuntimePromptBlocks,
  );
});

final promptPayloadBuilderProvider = Provider<PromptPayloadBuilder>((ref) {
  Future<void> initializeApiConfigs() async {
    await ref.read(apiListProvider.future);
  }

  return PromptPayloadBuilder(
    ref,
    inputsCollector: ref.watch(promptInputsCollectorProvider),
    initializeApiConfigs: initializeApiConfigs,
    readActiveApiConfig: () => ref.read(activeApiConfigProvider),
    injectHistory: _passthroughHistory,
    readRuntimePromptBlocks: _emptyRuntimePromptBlocks,
  );
});
