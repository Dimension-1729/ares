import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/nextgen_theme.dart';

/// Resolves catalog aliases to the bundled brand used by the wheel picker.
/// Provider IDs stay untouched; this is presentation only.
String providerLogoKey(String provider, [String? model]) {
  final p = provider.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
  final m = (model ?? '').toLowerCase();
  bool hasAny(String value, List<String> values) => values.any(value.contains);

  // A known hosting provider wins over the model family it happens to serve.
  if (hasAny(p, const ['nous', 'hermes'])) return 'nous';
  if (hasAny(p, const ['openrouter'])) return 'openrouter';
  if (hasAny(p, const ['copilot', 'github'])) return 'copilot';
  if (hasAny(p, const ['anthropic', 'claude'])) return 'anthropic';
  if (hasAny(p, const ['openai', 'codex', 'gpt', 'azure'])) return 'openai';
  if (hasAny(p, const ['xai', 'cursor', 'grok'])) return 'xai';
  if (hasAny(p, const ['google', 'gemini', 'vertex'])) return 'google';
  if (hasAny(p, const ['moonshot', 'kimi'])) return 'moonshot';
  if (hasAny(p, const ['deepseek'])) return 'deepseek';
  if (hasAny(p, const ['qwen'])) return 'qwen';
  if (hasAny(p, const ['groq'])) return 'groq';
  if (hasAny(p, const ['mistral'])) return 'mistral';
  if (hasAny(p, const ['ollama'])) return 'ollama';
  if (hasAny(p, const ['together'])) return 'together';
  if (hasAny(p, const ['zhipu', 'zai'])) return 'zhipu';
  if (hasAny(p, const ['minimax'])) return 'minimax';
  if (hasAny(p, const ['perplexity'])) return 'perplexity';
  if (hasAny(p, const ['cohere'])) return 'cohere';
  if (hasAny(p, const ['fireworks'])) return 'fireworks';
  if (hasAny(p, const ['meta', 'llama'])) return 'meta';

  // Custom gateways often expose only a generic provider slug.
  if (m.contains('hermes')) return 'nous';
  if (m.contains('claude')) return 'anthropic';
  if (m.contains('gpt') || m.contains('codex')) return 'openai';
  if (m.contains('grok')) return 'xai';
  if (m.contains('gemini')) return 'google';
  if (m.contains('kimi')) return 'moonshot';
  if (m.contains('deepseek')) return 'deepseek';
  if (m.contains('qwen')) return 'qwen';
  if (m.contains('mistral')) return 'mistral';
  if (m.contains('ollama')) return 'ollama';
  if (m.contains('minimax')) return 'minimax';
  if (m.contains('llama')) return 'meta';
  return 'hermes';
}

const _monochromeLogos = {
  'openai',
  'xai',
  'moonshot',
  'openrouter',
  'nous',
  'copilot',
  'ollama',
  'fireworks',
  'hermes',
};

const _fallbackSwatches = [
  Color(0xFF0F766E),
  Color(0xFF4338CA),
  Color(0xFF047857),
  Color(0xFFB45309),
  Color(0xFFBE123C),
  Color(0xFF6D28D9),
  Color(0xFF1D4ED8),
  Color(0xFF9D174D),
];

int _fallbackSwatchIndex(String normalized) {
  var hash = 0x811C9DC5;
  for (final unit in normalized.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0x7FFFFFFF;
  }
  return hash % _fallbackSwatches.length;
}

/// Short badge text that disambiguates colliding brand aliases (e.g.
/// `openai-codex` vs `openai`) and fallback providers (`opencode-go` vs
/// `opencode-zen`, `local`). Returns `null` for unambiguous canonical marks.
String? providerLogoBadge(String provider, [String? model]) {
  final p = provider.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
  final key = providerLogoKey(provider, model);
  if (key == 'openai' && p.contains('codex')) return 'CX';
  if (key == 'openai' && p.contains('azure')) return 'AZ';
  if (key == 'xai' && p.contains('cursor')) return 'CR';
  if (key == 'anthropic' && p.contains('bedrock')) return 'BR';
  if (key == 'google' && p.contains('vertex')) return 'VX';
  if (key != 'hermes' || p.isEmpty || p == 'hermes' || p == 'ares') {
    return null;
  }
  final parts = RegExp(
    r'[A-Za-z0-9]+',
  ).allMatches(provider).map((m) => m[0]!).toList();
  if (parts.length >= 2) {
    final last = parts.last;
    if (RegExp(r'^\d{2,}$').hasMatch(last)) {
      return last.substring(last.length - 2);
    }
    return '${parts.first[0]}${last[0]}'.toUpperCase();
  }
  final word = parts.isEmpty ? p : parts.first;
  return (word.length >= 2 ? word.substring(0, 2) : word).toUpperCase();
}

class NgProviderLogo extends StatelessWidget {
  const NgProviderLogo({
    super.key,
    required this.provider,
    this.model,
    this.size = 28,
  });

  final String provider;
  final String? model;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = NgColors.of(context);
    final key = providerLogoKey(provider, model);
    final badge = providerLogoBadge(provider, model);
    final normalized = provider.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '',
    );
    if (key == 'hermes' && badge != null) {
      return Semantics(
        label: provider,
        image: true,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _fallbackSwatches[_fallbackSwatchIndex(normalized)],
            borderRadius: BorderRadius.circular(size * 0.28),
            border: Border.all(
              color: colors.strokeStrong,
              width: size >= 18 ? 1 : 0.6,
            ),
          ),
          child: Text(
            badge,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: NgType.family,
              color: Colors.white,
              fontSize: math.max(7.0, size * 0.43),
              fontWeight: FontWeight.w700,
              height: 1.0,
              letterSpacing: -0.3,
            ),
          ),
        ),
      );
    }
    final asset = key == 'hermes'
        ? 'assets/icon/ares_mark_white.png'
        : 'assets/providers/$key.png';
    Widget image = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) =>
          Icon(Icons.auto_awesome, size: size, color: colors.text3),
    );
    if (_monochromeLogos.contains(key)) {
      image = ColorFiltered(
        colorFilter: ColorFilter.mode(colors.text, BlendMode.srcIn),
        child: image,
      );
    }
    if (badge != null && size >= 15) {
      image = SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(child: image),
            Positioned(
              right: -2,
              bottom: -1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2.5,
                  vertical: 0.5,
                ),
                decoration: BoxDecoration(
                  color: colors.inverse,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.sheet, width: 1),
                ),
                child: Text(
                  badge,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: NgType.family,
                    color: colors.onInverse,
                    fontSize: math.max(6.5, size * 0.34),
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(label: provider, image: true, child: image);
  }
}
