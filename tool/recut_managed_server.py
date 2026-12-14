#!/usr/bin/env python3
"""One-shot private 6044 recut; retains historical 6042/6043 store notes."""
from pathlib import Path


def main():
    paths = ['pubspec.yaml', '.github/workflows/release.yml', '.github/workflows/pr-quality.yml',
             'test/release_identity_test.dart', 'README.md', 'docs/releases/5.3.1.md', 'docs/store-5.3-policy.md']
    for name in paths:
        path = Path(name)
        text = path.read_text()
        if '6043' not in text:
            raise ValueError('already recut or unexpected source: ' + name)
        text = text.replace('6043', '6044')
        if name == 'test/release_identity_test.dart':
            text = text.replace('greaterThan(6042)', 'greaterThan(6043)').replace('60424', '60434')
        path.write_text(text)
    notes = ('Optional separate Ares-managed shared-context server installer over verified SSH. '
             'Existing servers, provider credentials and history are not migrated. '
             'Installation and authenticated loopback start require separate consent. '
             'Includes the 5.3.1 inline-bot, group and Discover improvements.\n')
    for code in [6044, 60441, 60442, 60443, 60444]:
        path = Path(f'fastlane/metadata/android/en-US/changelogs/{code}.txt')
        with path.open('x') as stream:
            stream.write(notes)
    path = Path('CHANGELOG.md')
    original = path.read_text()
    addition = ('## 5.3.1 private recut — 6044\n\n'
        'Optional separate Ares-managed shared-context server installation over pinned, verified SSH. '
        'Stage and authenticated loopback activation have separate consent. Existing origins, homes, '
        'providers, services and history are not migrated. No automatic connection or public listener. '
        'Server publication is separate from Android releases; parent owns publication and private signing.\n\n'
        'Source identity `5.3.1+6044`: full-private ARM64 `60444`, splits `60441`/`60442`/`60443`, '
        'above delivered `60434`. Windows remains `5.3.1.0`. Prior 6043/6042 notes below are retained.\n\n')
    path.write_text(addition + original)


if __name__ == '__main__':
    main()
