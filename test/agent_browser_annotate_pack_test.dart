import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_models.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/attachment_draft_service.dart';

// 1x1 valid PNG (same fixture as hermes-agent/apps/desktop/src/lib/preview-annotate/pack.test.ts).
final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

AnnotatePin _pin({
  int number = 1,
  AnnotatePinKind kind = AnnotatePinKind.element,
  String note = 'This button overflows on mobile.',
  AnnotateIdentity? identity,
  bool includeIdentity = true,
  Uint8List? pngBytes,
  AnnotateScreenshotStatus screenshotStatus = AnnotateScreenshotStatus.captured,
}) {
  return AnnotatePin(
    id: 'annotate-$number',
    number: number,
    kind: kind,
    rect: const AnnotateRect(x: 8, y: 8, width: 120, height: 40),
    pageUrl: 'http://127.0.0.1:4173/',
    pageTitle: 'Pricing',
    note: note,
    identity: includeIdentity
        ? (identity ??
              const AnnotateIdentity(
                tag: 'button',
                selector: 'button.plan',
                text: 'Select plan',
                html: '<button class="plan">Select plan</button>',
                css: <String, String>{
                  'color': 'rgb(24, 24, 24)',
                  'font-size': '14px',
                },
              ))
        : null,
    pngBytes: screenshotStatus == AnnotateScreenshotStatus.captured
        ? (pngBytes ?? _samplePng)
        : null,
    screenshotStatus: screenshotStatus,
  );
}

void main() {
  group(
    'Hermes Desktop wire/prompt parity (apps/desktop/src/lib/preview-annotate/)',
    () {
      // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/tokens.ts
      test('records the exact 27 computed CSS keys from Desktop tokens.ts', () {
        expect(annotateCssKeys, const <String>[
          'color',
          'background-color',
          'font-size',
          'font-family',
          'font-weight',
          'line-height',
          'letter-spacing',
          'text-align',
          'display',
          'position',
          'width',
          'height',
          'max-width',
          'padding',
          'margin',
          'border',
          'border-radius',
          'box-shadow',
          'opacity',
          'overflow',
          'z-index',
          'transform',
          'flex-direction',
          'gap',
          'grid-template-columns',
          'justify-content',
          'align-items',
        ]);
        expect(annotateCropPad, 12.0);
        expect(annotateHtmlBudget, 600);
      });

      // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/identity.ts
      test(
        'compactAnnotateIdentity clips text/html/selector and filters default CSS',
        () {
          final compact = compactAnnotateIdentity(
            tag: 'BUTTON',
            selector: 'html>body>div>div>button.submit',
            text: 'x' * 200,
            html: '<section>${'<p>filler</p>' * 400}</section>',
            css: const <String, String>{
              'color': 'red',
              'display': 'none',
              'margin': '0px',
              'font-weight': 'normal',
              'width': 'auto',
              'fontSize': '16px',
              'cursor': 'pointer', // not in ANNOTATE_CSS_KEYS
            },
          );

          expect(compact.tag, 'button');
          expect(compact.text.length, lessThanOrEqualTo(80));
          expect(compact.text.endsWith('…'), isTrue);
          expect(compact.html.length, lessThanOrEqualTo(annotateHtmlBudget));
          expect(compact.html.startsWith('<section>'), isTrue);
          expect(compact.html.endsWith('…'), isTrue);
          expect(compact.css.containsKey('display'), isFalse);
          expect(compact.css.containsKey('margin'), isFalse);
          expect(compact.css.containsKey('font-weight'), isFalse);
          expect(compact.css.containsKey('width'), isFalse);
          expect(compact.css.containsKey('cursor'), isFalse);
          expect(compact.css['color'], 'red');
          expect(compact.css['font-size'], '16px');
        },
      );

      // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/pack.ts
      test(
        'packageAnnotatePin matches Desktop prompt shape for element and area pins',
        () {
          final packed = packageAnnotatePin(_pin());
          expect(
            packed.prompt,
            <String>[
              'Comment 1',
              'Target: button "Select plan"',
              'Selector: button.plan',
              'HTML: <button class="plan">Select plan</button>',
              'Styles: color: rgb(24, 24, 24); font-size: 14px',
              'Note: This button overflows on mobile.',
              'Image 1 marks the target in blue.',
            ].join('\n'),
          );

          final nonSemantic = packageAnnotatePin(
            _pin(
              identity: const AnnotateIdentity(
                tag: 'div',
                selector: 'div.hero>div.copy',
                text: 'Hero copy',
                html: '<div class="copy">Hero copy</div>',
                css: <String, String>{},
              ),
              note: '',
            ),
          );
          expect(nonSemantic.prompt, contains('Target: "Hero copy"'));
          expect(nonSemantic.prompt, isNot(contains('Target: div')));

          final noText = packageAnnotatePin(
            _pin(
              identity: const AnnotateIdentity(
                tag: 'div',
                selector: '#sales-chart',
                text: '',
                html: '<div id="sales-chart"></div>',
                css: <String, String>{'display': 'block'},
              ),
            ),
          );
          expect(noText.prompt, contains('Target: #sales-chart'));

          final area = packageAnnotatePin(
            _pin(
              kind: AnnotatePinKind.area,
              includeIdentity: false,
              note: 'too tight',
            ),
          );
          expect(area.prompt, contains('Target: area on the page (120×40px)'));
          expect(area.prompt, contains('Note: too tight'));
          expect(area.prompt, isNot(contains('Selector:')));
          expect(area.prompt, isNot(contains('HTML:')));
          expect(area.prompt, isNot(contains('Styles:')));
        },
      );

      // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/stack.ts
      test(
        'AnnotateStack keeps pin numbers steady on remove and clearPins',
        () {
          var stack = AnnotateStack.empty;
          stack = stack.addPin(
            const AnnotatePinDraft(
              kind: AnnotatePinKind.area,
              rect: AnnotateRect(x: 1, y: 2, width: 20, height: 20),
              pageUrl: 'https://example.com',
              pageTitle: 'Ex',
            ),
          );
          stack = stack.addPin(
            const AnnotatePinDraft(
              kind: AnnotatePinKind.area,
              rect: AnnotateRect(x: 10, y: 20, width: 30, height: 30),
              pageUrl: 'https://example.com',
              pageTitle: 'Ex',
            ),
          );
          expect(stack.pins.map((p) => p.number), [1, 2]);

          stack = stack.removePin('annotate-1');
          expect(stack.pins.map((p) => p.number), [2]);

          stack = stack.addPin(
            const AnnotatePinDraft(
              kind: AnnotatePinKind.area,
              rect: AnnotateRect(x: 20, y: 20, width: 30, height: 30),
              pageUrl: 'https://example.com',
              pageTitle: 'Ex',
            ),
          );
          expect(stack.pins.map((p) => p.number), [2, 3]);

          stack = stack.clearPins();
          expect(stack.pins, isEmpty);
          expect(stack.nextNumber, 4);
        },
      );

      // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/group.ts & pack.ts
      test(
        'annotateFlushPrompt groups larger batches by DOM subtree like Desktop',
        () {
          AnnotatePin at(int n, String selector) => _pin(
            number: n,
            identity: AnnotateIdentity(
              tag: 'div',
              selector: selector,
              text: '',
              html: '',
              css: const <String, String>{},
            ),
          );

          final batch = packageAnnotateStack(<AnnotatePin>[
            at(1, 'body>main>section.hero>h1'),
            at(2, 'body>main>section.hero>p'),
            at(3, 'body>main>section.pricing>button'),
            at(4, 'body>main>section.pricing>span'),
            at(5, 'body>main>section.faq>li'),
          ]);

          final prompt = annotateFlushPrompt(
            batch,
            pageUrl: 'http://localhost:5173/',
          );
          expect(
            prompt,
            startsWith(
              'I left 5 comments on http://localhost:5173/ in the in-app browser. Address them and keep the scope narrow.',
            ),
          );
          expect(prompt, contains('Group 1 — `section.hero` (2 comments)'));
          expect(prompt, contains('Group 2 — `section.pricing` (2 comments)'));
          expect(prompt, contains('Group 3 — `section.faq` (1 comment)'));
          expect(prompt, contains('Work them as 3 pieces of work, not 5.'));

          // Short batch (< 4) stays flat.
          final flat = annotateFlushPrompt(batch.take(2).toList());
          expect(flat, isNot(contains('Group 1')));
          expect(flat, isNot(contains('pieces of work')));

          // Dragged areas collect into trailing Unanchored group.
          final withArea = annotateFlushPrompt(
            packageAnnotateStack(<AnnotatePin>[
              at(1, 'body>main>section.hero>h1'),
              at(2, 'body>main>section.pricing>button'),
              _pin(
                number: 3,
                kind: AnnotatePinKind.area,
                includeIdentity: false,
              ),
              at(4, 'body>main>section.faq>li'),
            ]),
          );
          expect(withArea, contains('Unanchored (dragged areas) (1 comment)'));

          // Nested container ownership flattens into one group.
          final nested = annotateFlushPrompt(
            packageAnnotateStack(<AnnotatePin>[
              at(1, 'body>main'),
              at(2, 'body>main>section.hero>h1'),
              at(3, 'body>main>section.pricing>button'),
              at(4, 'body>main>section.faq>li'),
            ]),
          );
          expect(nested, isNot(contains('Group 1')));
        },
      );

      // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/flush.ts
      test(
        'stageAgentBrowserAnnotations attaches Comment_N.png crops and never sends',
        () async {
          final tmp = await Directory.systemTemp.createTemp(
            'ares_annotate_test_',
          );
          addTearDown(() async {
            if (await tmp.exists()) await tmp.delete(recursive: true);
          });
          final service = AttachmentDraftService(
            cacheDirectoryProvider: () async => tmp,
          );

          String? committedPrompt;
          List<AttachmentDraft>? committedCrops;
          final result = await stageAgentBrowserAnnotations(
            pins: <AnnotatePin>[
              _pin(number: 1),
              _pin(
                number: 2,
                kind: AnnotatePinKind.area,
                includeIdentity: false,
                note: 'align chart',
              ),
            ],
            pageUrl: 'http://127.0.0.1:4173/',
            service: service,
            existing: const <AttachmentDraft>[],
            commit: (prompt, crops) {
              committedPrompt = prompt;
              committedCrops = crops;
            },
          );

          expect(result.sent, isFalse);
          expect(result.count, 2);
          expect(result.attachedImages, 2);
          expect(committedCrops, hasLength(2));
          expect(committedCrops![0].name, 'Comment_1.png');
          expect(committedCrops![1].name, 'Comment_2.png');
          expect(committedPrompt, contains('I left 2 comments'));
          expect(committedPrompt, contains('Comment 1'));
          expect(committedPrompt, contains('Comment 2'));
          expect(
            committedPrompt,
            contains('Image 1 marks the target in blue.'),
          );
          expect(
            committedPrompt,
            contains('Image 2 marks the target in blue.'),
          );
        },
      );

      test(
        'stageAgentBrowserAnnotations degrades overflow screenshots beyond composer cap without throwing',
        () async {
          final tmp = await Directory.systemTemp.createTemp(
            'ares_annotate_cap_',
          );
          addTearDown(() async {
            if (await tmp.exists()) await tmp.delete(recursive: true);
          });
          final service = AttachmentDraftService(
            cacheDirectoryProvider: () async => tmp,
          );

          final pins = <AnnotatePin>[
            for (var i = 1; i <= 12; i++) _pin(number: i, note: 'note $i'),
          ];
          late String committedPrompt;
          late List<AttachmentDraft> committedCrops;

          final result = await stageAgentBrowserAnnotations(
            pins: pins,
            pageUrl: 'https://example.com',
            service: service,
            existing: const <AttachmentDraft>[],
            commit: (prompt, crops) {
              committedPrompt = prompt;
              committedCrops = crops;
            },
          );

          expect(result.count, 12);
          expect(result.attachedImages, maxRemoteAttachmentDrafts);
          expect(committedCrops, hasLength(maxRemoteAttachmentDrafts));
          expect(
            committedPrompt,
            contains('Image 10 marks the target in blue.'),
          );
          expect(committedPrompt, isNot(contains('Image 11 marks the target')));
          expect(
            committedPrompt,
            contains('Screenshot: omitted (attachment limit reached).'),
          );
        },
      );
    },
  );
}
