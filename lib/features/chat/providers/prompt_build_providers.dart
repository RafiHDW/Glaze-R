import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/llm/prompt_builder.dart';
import '../../../core/llm/prompt_inputs_collector.dart';
import '../../../core/llm/prompt_payload_builder.dart';
import '../../../core/models/chat_message.dart';
import '../../settings/api_list_provider.dart';

Future<List<ChatMessage>> _passthroughHistory({
  required String sessionId,
  required List<ChatMessage> messages,
}) async => messages;

List<RuntimePromptBlock> _emptyRuntimePromptBlocks(String sessionId) =>
    const [];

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
