// Shared Discover display helpers, deterministic monogram tiles, privacy-gated
// raster artwork/screenshots, and locked-down demo video controls.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../nextgen/data/discover/discover_models.dart' as ng_discover;
import '../../nextgen/nextgen_preferences.dart';
import '../../nextgen/theme/nextgen_theme.dart';
import '../../nextgen/ui/discover_video_player.dart';
import '../../nextgen/ui/widgets.dart';
import '../l10n/l10n.dart';

/// Localised directory name.
String discoverDirectoryLabel(
  BuildContext context,
  ng_discover.DiscoverDirectory directory,
) {
  final l = context.sharedL10n;
  return switch (directory) {
    ng_discover.DiscoverDirectory.hermesCatalogue =>
      l.ng_discover_dir_hermes_catalogue,
    ng_discover.DiscoverDirectory.clawhub => l.ng_discover_dir_clawhub,
    ng_discover.DiscoverDirectory.browseSh => l.ng_discover_dir_browse_sh,
    ng_discover.DiscoverDirectory.hermesHub => l.ng_discover_dir_hermes_hub,
  };
}

/// Localised tier badge label.
String discoverTierLabel(BuildContext context, ng_discover.DiscoverTier tier) {
  final l = context.sharedL10n;
  return switch (tier) {
    ng_discover.DiscoverTier.official => l.ng_discover_tier_official,
    ng_discover.DiscoverTier.verified => l.ng_discover_tier_verified,
    ng_discover.DiscoverTier.community => l.ng_discover_tier_community,
    ng_discover.DiscoverTier.unknown => l.ng_discover_tier_unknown,
  };
}

/// One-line explanation shown beside the tier badge on the detail view.
String discoverTierDescription(
  BuildContext context,
  ng_discover.DiscoverTier tier,
) {
  final l = context.sharedL10n;
  return switch (tier) {
    ng_discover.DiscoverTier.official => l.ng_discover_tier_official_desc,
    ng_discover.DiscoverTier.verified => l.ng_discover_tier_verified_desc,
    ng_discover.DiscoverTier.community => l.ng_discover_tier_community_desc,
    ng_discover.DiscoverTier.unknown => l.ng_discover_tier_unknown_desc,
  };
}

/// Semantic pill tone for a provenance tier.
NgTone discoverTierTone(ng_discover.DiscoverTier tier) => switch (tier) {
  ng_discover.DiscoverTier.official => NgTone.accent,
  ng_discover.DiscoverTier.verified => NgTone.success,
  ng_discover.DiscoverTier.community => NgTone.warning,
  ng_discover.DiscoverTier.unknown => NgTone.neutral,
};

/// Localised singular kind label.
String discoverKindSingularLabel(
  BuildContext context,
  ng_discover.DiscoverKind kind,
) {
  final l = context.sharedL10n;
  return switch (kind) {
    ng_discover.DiscoverKind.plugin => l.ng_discover_kind_plugin_singular,
    ng_discover.DiscoverKind.tool => l.ng_discover_kind_tool_singular,
    ng_discover.DiscoverKind.skill => l.ng_discover_kind_skill_singular,
  };
}

/// Localised label for each of the 14 category chips.
String discoverCategoryLabel(
  BuildContext context,
  ng_discover.DiscoverCategory category,
) {
  final l = context.sharedL10n;
  return switch (category) {
    ng_discover.DiscoverCategory.browser => l.ng_discover_cat_browser,
    ng_discover.DiscoverCategory.writing => l.ng_discover_cat_writing,
    ng_discover.DiscoverCategory.design => l.ng_discover_cat_design,
    ng_discover.DiscoverCategory.coding => l.ng_discover_cat_coding,
    ng_discover.DiscoverCategory.research => l.ng_discover_cat_research,
    ng_discover.DiscoverCategory.data => l.ng_discover_cat_data,
    ng_discover.DiscoverCategory.productivity => l.ng_discover_cat_productivity,
    ng_discover.DiscoverCategory.media => l.ng_discover_cat_media,
    ng_discover.DiscoverCategory.voice => l.ng_discover_cat_voice,
    ng_discover.DiscoverCategory.memory => l.ng_discover_cat_memory,
    ng_discover.DiscoverCategory.automation => l.ng_discover_cat_automation,
    ng_discover.DiscoverCategory.models => l.ng_discover_cat_models,
    ng_discover.DiscoverCategory.messaging => l.ng_discover_cat_messaging,
    ng_discover.DiscoverCategory.desktop => l.ng_discover_cat_desktop,
  };
}

/// Compact human-readable stat label (or null when no stat is published).
String? discoverPrimaryStatLabel(
  BuildContext context,
  ng_discover.DiscoverStats? stats,
) {
  if (stats == null || stats.isEmpty) return null;
  final l = context.sharedL10n;
  if (stats.downloads != null) {
    return l.ng_discover_stat_downloads(_compactCount(stats.downloads!));
  }
  if (stats.installs != null) {
    return l.ng_discover_stat_installs(_compactCount(stats.installs!));
  }
  if (stats.stars != null) {
    return l.ng_discover_stat_stars(_compactCount(stats.stars!));
  }
  return null;
}

String _compactCount(int value) {
  if (value >= 1000000) {
    final m = value / 1000000;
    return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
  }
  if (value >= 1000) {
    final k = value / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
  }
  return '$value';
}

/// Deterministic monogram tile drawn purely from [NgColors] tokens.
class DiscoverMonogram extends StatelessWidget {
  const DiscoverMonogram({
    super.key,
    required this.name,
    required this.size,
    this.radius = NgRadii.md,
  });

  final String name;
  final double size;
  final double radius;

  static String initialsOf(String raw) {
    final words = raw
        .trim()
        .split(RegExp(r'[\s\-_/]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      final w = words.first;
      return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final swatches = <(Color bg, Color fg)>[
      (c.accentSoft, c.accentText),
      (c.successSoft, c.success),
      (c.warningSoft, c.warning),
      (c.surface2, c.text),
    ];
    final hash = name.codeUnits.fold<int>(
      0,
      (acc, u) => (acc * 31 + u) & 0x7fffffff,
    );
    final swatch = swatches[hash % swatches.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: swatch.$1,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.stroke),
      ),
      alignment: Alignment.center,
      child: Text(
        initialsOf(name),
        style: NgType.label.copyWith(
          color: swatch.$2,
          fontSize: (size * 0.36).clamp(11.0, 24.0),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Privacy-gated artwork box: renders [DiscoverMonogram] unless
/// [allowNetworkImages] is true AND [imageUrl] is a safe raster HTTPS URL.
class DiscoverArtwork extends StatelessWidget {
  const DiscoverArtwork({
    super.key,
    required this.name,
    required this.imageUrl,
    required this.width,
    required this.height,
    this.cacheWidth,
    this.radius = NgRadii.md,
    this.allowNetworkImages = false,
  });

  final String name;
  final String? imageUrl;
  final double width;
  final double height;
  final int? cacheWidth;
  final double radius;
  final bool allowNetworkImages;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    if (!allowNetworkImages || !ng_discover.isSafeRasterImageUrl(imageUrl)) {
      return DiscoverMonogram(name: name, size: width, radius: radius);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        color: c.well,
        child: Image.network(
          imageUrl!,
          width: width,
          height: height,
          cacheWidth: cacheWidth,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              DiscoverMonogram(name: name, size: width, radius: radius),
        ),
      ),
    );
  }
}

/// Horizontal raster screenshot gallery with lightbox dialog, gated on
/// [allowNetworkImages].
class DiscoverScreenshotsStrip extends StatelessWidget {
  const DiscoverScreenshotsStrip({
    super.key,
    required this.title,
    required this.screenshots,
    required this.allowNetworkImages,
  });

  final String title;
  final List<String> screenshots;
  final bool allowNetworkImages;

  void _openLightbox(BuildContext context, String url) {
    if (!allowNetworkImages ||
        !nextGenDiscoverNoticeAccepted.value ||
        !ng_discover.isSafeRasterImageUrl(url)) {
      return;
    }
    final c = NgColors.of(context);
    final l = context.sharedL10n;
    unawaited(
      showDialog<void>(
        context: context,
        useRootNavigator: false,
        builder: (dialogContext) => Dialog(
          backgroundColor: c.sheet,
          insetPadding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  tooltip: l.ng_discover_close,
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: Icon(Icons.close, color: c.text2),
                ),
              ),
              Flexible(
                child: ValueListenableBuilder<bool>(
                  valueListenable: nextGenDiscoverNoticeAccepted,
                  builder: (context, consent, _) => consent
                      ? InteractiveViewer(
                          child: Image.network(
                            url,
                            cacheWidth: 1400,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Padding(
                              padding: const EdgeInsets.all(24),
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: c.text3,
                                size: 40,
                              ),
                            ),
                          ),
                        )
                      : DiscoverMonogram(name: title, size: 160),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.sharedL10n;
    final safeUrls = [
      for (final s in screenshots)
        if (ng_discover.isSafeRasterImageUrl(s)) s,
    ];
    if (!allowNetworkImages || safeUrls.isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 150,
      child: ListView.separated(
        key: const Key('discover-screenshots-strip'),
        scrollDirection: Axis.horizontal,
        itemCount: safeUrls.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final url = safeUrls[index];
          return Semantics(
            button: true,
            label: '${l.ng_discover_screenshots} ${index + 1}',
            child: InkWell(
              borderRadius: BorderRadius.circular(NgRadii.md),
              onTap: () => _openLightbox(context, url),
              child: DiscoverArtwork(
                name: title,
                imageUrl: url,
                width: 220,
                height: 150,
                cacheWidth: 480,
                radius: NgRadii.md,
                allowNetworkImages: allowNetworkImages,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// User-triggered demo video preview section, gated on [allowNetworkMedia].
class DiscoverDemoVideoSection extends StatefulWidget {
  const DiscoverDemoVideoSection({
    super.key,
    required this.videoUrls,
    required this.allowNetworkMedia,
    this.onLaunchUrl,
    this.debugInlineVideoSupported,
  });

  final List<String> videoUrls;
  final bool allowNetworkMedia;
  final Future<bool> Function(Uri uri)? onLaunchUrl;
  final bool? debugInlineVideoSupported;

  @override
  State<DiscoverDemoVideoSection> createState() =>
      _DiscoverDemoVideoSectionState();
}

class _DiscoverDemoVideoSectionState extends State<DiscoverDemoVideoSection> {
  bool _playingDemo = false;
  bool _videoUnavailable = false;
  int _selectedVideoIndex = 0;

  @override
  void didUpdateWidget(covariant DiscoverDemoVideoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.allowNetworkMedia && _playingDemo) {
      _playingDemo = false;
    }
  }

  Future<void> _openExternal(String rawUrl) async {
    if (!mounted ||
        !widget.allowNetworkMedia ||
        !nextGenDiscoverNoticeAccepted.value) {
      return;
    }
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return;
    if (widget.onLaunchUrl != null) {
      await widget.onLaunchUrl!(uri);
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _handlePlayDemo() {
    if (!widget.allowNetworkMedia) return;
    final videoUrl = widget.videoUrls[_selectedVideoIndex];
    final canStreamInline =
        widget.debugInlineVideoSupported ?? DiscoverVideoPlayer.inlineSupported;
    if (!canStreamInline || _videoUnavailable) {
      unawaited(_openExternal(videoUrl));
      return;
    }
    setState(() => _playingDemo = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowNetworkMedia || widget.videoUrls.isEmpty) {
      return const SizedBox.shrink();
    }
    final l = context.sharedL10n;
    final canStreamInline =
        widget.debugInlineVideoSupported ?? DiscoverVideoPlayer.inlineSupported;
    final videoUrl = widget.videoUrls[_selectedVideoIndex];
    return NgCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_playingDemo && canStreamInline && !_videoUnavailable)
            ClipRRect(
              borderRadius: BorderRadius.circular(NgRadii.md),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: DiscoverVideoPlayer(
                  key: ValueKey('discover-video-$videoUrl'),
                  videoUrl: videoUrl,
                  onUnavailable: () {
                    if (!mounted) return;
                    setState(() {
                      _videoUnavailable = true;
                      _playingDemo = false;
                    });
                    unawaited(_openExternal(videoUrl));
                  },
                ),
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  key: const ValueKey('discover-play-demo'),
                  onPressed: _handlePlayDemo,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    canStreamInline
                        ? l.ng_discover_play_demo
                        : l.ng_discover_open_external_video,
                  ),
                ),
                if (canStreamInline)
                  TextButton.icon(
                    onPressed: () => _openExternal(videoUrl),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text(l.ng_discover_open_external_video),
                  ),
              ],
            ),
          if (widget.videoUrls.length > 1) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < widget.videoUrls.length; i++)
                  ChoiceChip(
                    label: Text('${l.ng_discover_demo} ${i + 1}'),
                    selected: i == _selectedVideoIndex,
                    onSelected: (_) => setState(() {
                      _selectedVideoIndex = i;
                    }),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
