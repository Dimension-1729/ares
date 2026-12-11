import 'dart:convert';

/// Same 3,000-entry strict shape as discover_processing_responsiveness_test.
/// Generated at runtime; no catalogue download or bundled giant JSON fixture.
String discoverProfileFixture() => jsonEncode({
  'generated_at': '2026-12-12T00:00:00Z',
  'entries': List.generate(
    3000,
    (i) => {
      'name': 'realistic-$i',
      'title': 'Catalogue integration $i',
      'description': List.filled(
        3,
        'Integrates repository automation, browser research and data workflows. '
        'Supports authenticated tooling, documentation and project operations. ',
      ).join(),
      'repo': 'https://github.com/example/integration-$i',
      'sha': '1111111111111111111111111111111111111111',
      'tier': i.isEven ? 'official' : 'community',
      'category': 'tools',
      'tags': ['integration', 'automation'],
      'capabilities': {
        'provides_tools': ['integration_${i}_run'],
      },
      'screenshots': ['https://example.invalid/screenshot-$i.png'],
    },
  ),
});
