import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

class _FakeAiTestApiClient extends AdminApiClient {
  _FakeAiTestApiClient();

  bool? lastEnableDeepThinking;
  String? lastReasoningEffort;
  Stream<String> Function()? streamBuilder;

  @override
  Future<List<AiProviderConfig>> listAiProviders() async {
    return [
      AiProviderConfig(
        id: 1,
        type: 'PROVIDER',
        name: 'Test OpenAI',
        provider: 'OPENAI',
        enabled: true,
        model: 'o3-mini',
      ),
    ];
  }

  @override
  Stream<String> testAiStream(
    int id, {
    required String prompt,
    String? systemPrompt,
    bool stream = true,
    bool? enableDeepThinking,
    String? reasoningEffort,
  }) {
    lastEnableDeepThinking = enableDeepThinking;
    lastReasoningEffort = reasoningEffort;
    return streamBuilder != null ? streamBuilder!() : const Stream.empty();
  }
}

void main() {
  testWidgets(
    'AiProvidersPage test tab sends deep thinking + reasoning effort and renders errors',
    (tester) async {
      final api = _FakeAiTestApiClient();
      api.streamBuilder = () => Stream.fromIterable([
        jsonEncode({'type': 'reasoning', 'content': 'thinking trace'}),
        jsonEncode({'type': 'content', 'content': 'final answer'}),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiProvidersPage(api: api, onAuthError: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Test API tab (index 2)
      await tester.tap(find.byType(Tab).at(2));
      await tester.pumpAndSettle();

      // Fill user prompt
      await tester.enterText(find.byType(TextField).at(1), 'Explain FLIP');

      // Enable deep thinking switch (second SwitchListTile)
      await tester.tap(find.byType(SwitchListTile).at(1));
      await tester.pumpAndSettle();

      // Select reasoning effort = high
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ai_reasoning_effort_high').last);
      await tester.pumpAndSettle();

      // Send request
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(api.lastEnableDeepThinking, isTrue);
      expect(api.lastReasoningEffort, 'high');
      expect(find.text('thinking trace'), findsOneWidget);
      expect(find.text('final answer'), findsOneWidget);

      // Now verify SSE error event renders clearly
      api.streamBuilder = () => Stream.fromIterable([
        jsonEncode({
          'type': 'error',
          'content': '上游返回 HTTP 401: invalid api key',
        }),
      ]);
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(find.text('上游返回 HTTP 401: invalid api key'), findsOneWidget);
    },
  );
}
