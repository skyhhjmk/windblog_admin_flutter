import 'dart:async';
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

class _ControlledUploadApi extends AdminApiClient {
  _ControlledUploadApi(this.completer);

  final Completer<MediaItem> completer;

  @override
  Future<MediaItem> uploadMediaResumable({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) {
    onProgress?.call(0.5);
    return completer.future;
  }
}

MediaItem _completedImage({
  int id = 1,
  String fileName = 'photo.png',
  String url = '/uploads/photo.png',
}) {
  return MediaItem(
    id: id,
    storageKey: 'stored-$id',
    url: url,
    requiresManualOriginal: false,
    fileName: fileName,
    mimeType: 'image/png',
    size: 256,
    mediaType: 0,
    processingStatus: 'COMPLETED',
    createdAt: DateTime(2026, 1, 1),
    referenced: false,
    references: const [],
  );
}

List<TextSpan> _flattenSpans(InlineSpan span) {
  final result = <TextSpan>[];
  span.visitChildren((child) {
    if (child is TextSpan && (child.text?.isNotEmpty ?? false)) {
      result.add(child);
    }
    return true;
  });
  return result;
}

void main() {
  group('EditorAnchorReplacementQueue', () {
    test(
      'defers replacement while IME composing and flushes after idle',
      () async {
        var now = DateTime(2026, 1, 1, 12, 0, 0);
        var focused = true;
        var changedCalls = 0;
        const anchor = '\u2063\u200C\u2063（图片上传处理中：a.png）';
        final controller = TextEditingController(text: '前文\n$anchor\n后文');
        final queue = EditorAnchorReplacementQueue(
          controller: controller,
          isFocused: () => focused,
          onChanged: () => changedCalls++,
          idleDelay: const Duration(milliseconds: 200),
          now: () => now,
        );
        controller.addListener(queue.onControllerValueChanged);

        // Enter active IME composing state on the line below the placeholder.
        final textWithPinyin = '前文\n$anchor\n后文nihao';
        controller.value = TextEditingValue(
          text: textWithPinyin,
          selection: TextSelection.collapsed(offset: textWithPinyin.length),
          composing: TextRange(
            start: textWithPinyin.length - 5,
            end: textWithPinyin.length,
          ),
        );

        final queued = queue.enqueueOrApply(
          const PendingAnchorReplacement(
            anchor: anchor,
            replacement: '![a.png](/uploads/a.png)',
          ),
        );

        expect(queued, isTrue);
        expect(queue.hasPending, isTrue);
        expect(controller.text, textWithPinyin);
        expect(
          controller.value.composing,
          TextRange(
            start: textWithPinyin.length - 5,
            end: textWithPinyin.length,
          ),
        );
        expect(changedCalls, 0);

        // Even after waiting beyond idleDelay, active composing blocks replacement.
        await Future<void>.delayed(const Duration(milliseconds: 240));
        expect(queue.hasPending, isTrue);
        expect(controller.text, textWithPinyin);

        // Commit the Chinese word and simulate passage of idleDelay.
        now = now.add(const Duration(milliseconds: 250));
        const committed = '前文\n$anchor\n后文你好';
        controller.value = const TextEditingValue(
          text: committed,
          selection: TextSelection.collapsed(offset: committed.length),
          composing: TextRange.empty,
        );

        // Immediately after commit, cooldown still defers replacement.
        expect(queue.hasPending, isTrue);
        expect(controller.text, committed);

        now = now.add(const Duration(milliseconds: 220));
        await Future<void>.delayed(const Duration(milliseconds: 240));

        expect(queue.hasPending, isFalse);
        expect(controller.text, '前文\n![a.png](/uploads/a.png)\n后文你好');
        expect(
          controller.selection,
          TextSelection.collapsed(offset: controller.text.length),
        );
        expect(controller.value.composing, TextRange.empty);
        expect(changedCalls, 1);

        queue.dispose();
        controller.dispose();
      },
    );

    test('continuous typing bursts delay replacement until idle', () async {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      const anchor = '\u2063\u200B\u2063（图片上传处理中：b.png）';
      final controller = TextEditingController(text: '$anchor\n');
      final queue = EditorAnchorReplacementQueue(
        controller: controller,
        isFocused: () => true,
        idleDelay: const Duration(milliseconds: 120),
        now: () => now,
      );
      controller.addListener(queue.onControllerValueChanged);

      // Simulate keystrokes without inline composing (e.g. non-inline preedit IME).
      queue.noteTypingActivity();
      final queued = queue.enqueueOrApply(
        const PendingAnchorReplacement(
          anchor: anchor,
          replacement: '![b.png](/uploads/b.png)',
        ),
      );
      expect(queued, isTrue);
      expect(queue.hasPending, isTrue);
      expect(controller.text, '$anchor\n');

      // Burst of typing keeps pushing the timer back.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      now = now.add(const Duration(milliseconds: 60));
      controller.value = const TextEditingValue(
        text: '$anchor\n你',
        selection: TextSelection.collapsed(offset: anchor.length + 2),
      );

      await Future<void>.delayed(const Duration(milliseconds: 80));
      now = now.add(const Duration(milliseconds: 80));
      expect(queue.hasPending, isTrue);
      expect(controller.text, '$anchor\n你');

      // Let idle cooldown elapse.
      now = now.add(const Duration(milliseconds: 140));
      await Future<void>.delayed(const Duration(milliseconds: 160));

      expect(queue.hasPending, isFalse);
      expect(controller.text, '![b.png](/uploads/b.png)\n你');
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );

      queue.dispose();
      controller.dispose();
    });

    test('batches multiple concurrent replacements in FIFO order', () {
      const a1 = '[[A1]]';
      const a2 = '[[A2]]';
      var valueChanges = 0;
      final controller = TextEditingController(text: '$a1\n$a2\n正文');
      controller.addListener(() => valueChanges++);

      final queue = EditorAnchorReplacementQueue(
        controller: controller,
        isFocused: () => true,
        idleDelay: const Duration(milliseconds: 300),
      );
      controller.addListener(queue.onControllerValueChanged);

      // Hold composing active while both uploads complete.
      controller.value = const TextEditingValue(
        text: '$a1\n$a2\n正文pin',
        selection: TextSelection.collapsed(offset: 19),
        composing: TextRange(start: 16, end: 19),
      );
      final beforeEnqueue = valueChanges;

      expect(
        queue.enqueueOrApply(
          const PendingAnchorReplacement(
            anchor: a1,
            replacement: '![1](/1.png)',
          ),
        ),
        isTrue,
      );
      expect(
        queue.enqueueOrApply(
          const PendingAnchorReplacement(
            anchor: a2,
            replacement: '![2](/2.png)',
          ),
        ),
        isTrue,
      );
      expect(valueChanges, beforeEnqueue);

      // Resolve text without mutating controller.value (draft save path).
      expect(
        queue.resolveText(controller.text),
        '![1](/1.png)\n![2](/2.png)\n正文pin',
      );
      expect(controller.text, '$a1\n$a2\n正文pin');

      // Explicit force flush applies both replacements in a single mutation.
      expect(queue.flush(force: true), isTrue);
      expect(valueChanges, beforeEnqueue + 1);
      expect(controller.text, '![1](/1.png)\n![2](/2.png)\n正文pin');
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );
      expect(
        controller.value.composing,
        TextRange(
          start: controller.text.length - 3,
          end: controller.text.length,
        ),
      );

      queue.dispose();
      controller.dispose();
    });

    test('uses fallbackAnchor when trailing newline was removed', () {
      const token = '[[TOK]]';
      const fullAnchor = '$token\n';
      final result = EditorAnchorReplacementQueue.applyReplacementsToValue(
        const TextEditingValue(
          text: '开头$token结尾',
          selection: TextSelection.collapsed(offset: 11),
        ),
        const [
          PendingAnchorReplacement(
            anchor: fullAnchor,
            fallbackAnchor: token,
            replacement: '',
          ),
        ],
      );

      expect(result.text, '开头结尾');
      expect(result.selection, const TextSelection.collapsed(offset: 4));
    });

    test('focus loss flushes queued replacement via microtask', () async {
      var focused = true;
      const anchor = '[[IMG]]';
      final controller = TextEditingController(text: '$anchor\n文字');
      final queue = EditorAnchorReplacementQueue(
        controller: controller,
        isFocused: () => focused,
        idleDelay: const Duration(seconds: 5),
      );
      controller.addListener(queue.onControllerValueChanged);

      controller.value = const TextEditingValue(
        text: '$anchor\n文字abc',
        selection: TextSelection.collapsed(offset: 13),
        composing: TextRange(start: 10, end: 13),
      );
      queue.enqueueOrApply(
        const PendingAnchorReplacement(
          anchor: anchor,
          replacement: '![img](/uploads/img.png)',
        ),
      );
      expect(queue.hasPending, isTrue);

      // Composing ends and editor loses focus.
      controller.value = const TextEditingValue(
        text: '$anchor\n文字你好',
        selection: TextSelection.collapsed(offset: 12),
        composing: TextRange.empty,
      );
      focused = false;
      queue.onFocusChanged();

      // Synchronous check: still pending until microtask runs.
      expect(queue.hasPending, isTrue);

      await Future<void>.delayed(Duration.zero);
      expect(queue.hasPending, isFalse);
      expect(controller.text, '![img](/uploads/img.png)\n文字你好');

      queue.dispose();
      controller.dispose();
    });

    test(
      'applyReplacementsToValue shifts selection and composing accurately',
      () {
        const anchor = '[[PLACEHOLDER]]';

        // Cursor before anchor stays unchanged.
        final before = EditorAnchorReplacementQueue.applyReplacementsToValue(
          const TextEditingValue(
            text: 'ab$anchor cd',
            selection: TextSelection.collapsed(offset: 1),
          ),
          const [PendingAnchorReplacement(anchor: anchor, replacement: 'X')],
        );
        expect(before.text, 'abX cd');
        expect(before.selection, const TextSelection.collapsed(offset: 1));

        // Cursor inside anchor moves to end of replacement.
        final inside = EditorAnchorReplacementQueue.applyReplacementsToValue(
          const TextEditingValue(
            text: 'ab$anchor cd',
            selection: TextSelection.collapsed(offset: 6),
          ),
          const [PendingAnchorReplacement(anchor: anchor, replacement: 'XYZ')],
        );
        expect(inside.text, 'abXYZ cd');
        expect(inside.selection, const TextSelection.collapsed(offset: 5));

        // Non-collapsed selection spanning after anchor shifts both endpoints.
        final after = EditorAnchorReplacementQueue.applyReplacementsToValue(
          const TextEditingValue(
            text: 'ab$anchor cd',
            selection: TextSelection(baseOffset: 18, extentOffset: 20),
          ),
          const [PendingAnchorReplacement(anchor: anchor, replacement: 'X')],
        );
        expect(after.text, 'abX cd');
        expect(
          after.selection,
          const TextSelection(baseOffset: 4, extentOffset: 6),
        );

        // Composing range overlapping anchor is cleared.
        final overlapping =
            EditorAnchorReplacementQueue.applyReplacementsToValue(
              const TextEditingValue(
                text: 'ab$anchor cd',
                selection: TextSelection.collapsed(offset: 10),
                composing: TextRange(start: 1, end: 5),
              ),
              const [
                PendingAnchorReplacement(anchor: anchor, replacement: 'X'),
              ],
            );
        expect(overlapping.composing, TextRange.empty);
      },
    );
  });

  group('MarkdownSyntaxController.buildTextSpan', () {
    testWidgets(
      'applies underline to active composing range without losing highlights',
      (tester) async {
        final controller = MarkdownSyntaxController(
          text: '![pic](/a.png) 正在输入',
        );
        controller.value = controller.value.copyWith(
          composing: const TextRange(start: 15, end: 19),
        );

        late TextSpan builtSpan;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                builtSpan = controller.buildTextSpan(
                  context: context,
                  style: const TextStyle(fontSize: 15),
                  withComposing: true,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(builtSpan.toPlainText(), controller.text);
        final leaves = _flattenSpans(builtSpan);
        final composingLeaf = leaves.firstWhere((s) => s.text == '正在输入');
        expect(composingLeaf.style?.decoration, TextDecoration.underline);
        final imageLeaf = leaves.firstWhere((s) => s.text == '![pic](/a.png)');
        expect(imageLeaf.style?.decoration, TextDecoration.underline);
        expect(imageLeaf.style?.color, isNotNull);

        controller.dispose();
      },
    );

    testWidgets('omits composing underline when withComposing is false', (
      tester,
    ) async {
      final controller = MarkdownSyntaxController(text: '正在输入');
      controller.value = controller.value.copyWith(
        composing: const TextRange(start: 0, end: 4),
      );

      late TextSpan builtSpan;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              builtSpan = controller.buildTextSpan(
                context: context,
                style: const TextStyle(fontSize: 15),
                withComposing: false,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final leaves = _flattenSpans(builtSpan);
      expect(leaves.single.style?.decoration, isNull);

      controller.dispose();
    });
  });

  group('MarkdownPlusEditor IME safety', () {
    testWidgets(
      'defers image placeholder replacement during active IME composing and preserves newline',
      (tester) async {
        final uploadCompleter = Completer<MediaItem>();
        final api = _ControlledUploadApi(uploadCompleter);
        final notifications = AdminNotificationController();
        final controller = MarkdownSyntaxController();

        await tester.pumpWidget(
          MaterialApp(
            home: AdminNotificationScope(
              controller: notifications,
              child: Scaffold(
                body: SizedBox(
                  width: 1200,
                  height: 800,
                  child: MarkdownPlusEditor(controller: controller, api: api),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Focus the editor and trigger a dropped image upload.
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editable.widget.focusNode.requestFocus();
        await tester.pump();

        final dropTarget = tester.widget<DropTarget>(find.byType(DropTarget));
        dropTarget.onDragDone?.call(
          DropDoneDetails(
            files: [
              DropItemFile.fromData(
                Uint8List.fromList([1, 2, 3, 4]),
                path: 'photo.png',
                name: 'photo.png',
                mimeType: 'image/png',
              ),
            ],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(controller.text, contains('（图片上传处理中：photo.png）\n'));
        final placeholderText = controller.text;

        // Simulate user actively composing Chinese with IME on the line below.
        final composingText = '${placeholderText}zhongwen';
        controller.value = TextEditingValue(
          text: composingText,
          selection: TextSelection.collapsed(offset: composingText.length),
          composing: TextRange(
            start: composingText.length - 8,
            end: composingText.length,
          ),
        );
        await tester.pump();

        // Upload finishes right in the middle of IME composing.
        uploadCompleter.complete(_completedImage(fileName: 'photo.png'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Placeholder must NOT be replaced while composing is active.
        expect(controller.hasPendingReplacements, isTrue);
        expect(controller.text, composingText);
        expect(
          controller.value.composing,
          TextRange(start: composingText.length - 8, end: composingText.length),
        );

        // User commits the Chinese word.
        final committedText = '$placeholderText中文';
        controller.value = TextEditingValue(
          text: committedText,
          selection: TextSelection.collapsed(offset: committedText.length),
          composing: TextRange.empty,
        );

        // Before idleDelay (450ms) elapses, replacement stays deferred.
        await tester.pump(const Duration(milliseconds: 200));
        expect(controller.hasPendingReplacements, isTrue);
        expect(controller.text, committedText);

        // Once idleDelay passes, placeholder is replaced cleanly, newline preserved.
        await tester.pump(const Duration(milliseconds: 350));
        expect(controller.hasPendingReplacements, isFalse);
        expect(controller.text, '![photo.png](/uploads/photo.png)\n中文');
        expect(
          controller.selection,
          TextSelection.collapsed(offset: controller.text.length),
        );

        // Wait out any document-analysis debounce timer and cleanly dispose.
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        notifications.dispose();
      },
    );

    testWidgets(
      'flushPendingReplacements applies deferred replacement immediately for save',
      (tester) async {
        final uploadCompleter = Completer<MediaItem>();
        final api = _ControlledUploadApi(uploadCompleter);
        final notifications = AdminNotificationController();
        final controller = MarkdownSyntaxController();

        await tester.pumpWidget(
          MaterialApp(
            home: AdminNotificationScope(
              controller: notifications,
              child: Scaffold(
                body: SizedBox(
                  width: 1200,
                  height: 800,
                  child: MarkdownPlusEditor(controller: controller, api: api),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editable.widget.focusNode.requestFocus();
        await tester.pump();

        final dropTarget = tester.widget<DropTarget>(find.byType(DropTarget));
        dropTarget.onDragDone?.call(
          DropDoneDetails(
            files: [
              DropItemFile.fromData(
                Uint8List.fromList([1, 2, 3, 4]),
                path: 'pic.png',
                name: 'pic.png',
                mimeType: 'image/png',
              ),
            ],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final placeholderText = controller.text;
        final composingText = '${placeholderText}abc';
        controller.value = TextEditingValue(
          text: composingText,
          selection: TextSelection.collapsed(offset: composingText.length),
          composing: TextRange(
            start: composingText.length - 3,
            end: composingText.length,
          ),
        );
        uploadCompleter.complete(
          _completedImage(fileName: 'pic.png', url: '/uploads/pic.png'),
        );
        await tester.pump();
        expect(controller.hasPendingReplacements, isTrue);

        expect(controller.flushPendingReplacements(), isTrue);
        expect(controller.hasPendingReplacements, isFalse);
        expect(controller.text, '![pic.png](/uploads/pic.png)\nabc');

        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        notifications.dispose();
      },
    );
  });
}
