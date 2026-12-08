import 'package:flutter/material.dart' hide CardTheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/config/theme/card_filters.dart';
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/ui/core/widgets/app_switch.dart';

import '../../view_models/card_generator_view_model.dart';
import '../background_picker.dart';

// Background panel v2 (template-minimization next batch): four live surface
// thumbnails replace the legacy enum dropdowns/sliders. The legacy controls
// (PhotoFilter/ImagePosition dropdowns, opacity/blur sliders, preset and
// backgroundType chips, picker scrim slider) are retired — surfaces, scrim
// steps and duotone strength now own photo treatment. Badge text and the
// safe-zone guide are always visible (previously hidden whenever an image
// was present). Grain is an independent texture toggle usable on any surface.
class BackgroundPanel extends ConsumerStatefulWidget {
  const BackgroundPanel({super.key});

  @override
  ConsumerState<BackgroundPanel> createState() => _BackgroundPanelState();
}

class _BackgroundPanelState extends ConsumerState<BackgroundPanel> {
  late TextEditingController _badgeCtrl;

  @override
  void initState() {
    super.initState();
    final badge = ref.read(
      cardGeneratorViewModelProvider.select((s) => s.badgeText),
    );
    _badgeCtrl = TextEditingController(text: badge ?? '');
  }

  @override
  void dispose() {
    _badgeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Only these slices matter here. Selecting them keeps badge/slider edits
    // and unrelated state changes (e.g. watermark drags) from rebuilding the
    // whole panel.
    final state = ref.watch(
      cardGeneratorViewModelProvider.select(
        (s) => (
          backgroundImage: s.backgroundImage,
          badgeText: s.badgeText,
          extractedPalette: s.extractedPalette,
          hasImage: s.hasImage,
          useAutoPalette: s.useAutoPalette,
          surfaceMode: s.surfaceMode,
          cropMatrix: s.cropMatrix,
          focalPoint: s.focalPoint,
          isPickingFocalPoint: s.isPickingFocalPoint,
          scrimStep: s.scrimStep,
          duotoneStrength: s.duotoneStrength,
          bandPosition: s.bandPosition,
          showGrainOverlay: s.showGrainOverlay,
          showSafeZone: s.showSafeZone,
          accentColor: s.accentColor,
        ),
      ),
    );
    final notifier = ref.read(cardGeneratorViewModelProvider.notifier);

    // Keep badge controller in sync if modified outside
    if (_badgeCtrl.text != (state.badgeText ?? '') &&
        !FocusScope.of(context).hasFocus) {
      _badgeCtrl.text = state.badgeText ?? '';
    }

    Widget chipRow<T>(
      List<(T, String, bool)> options,
      T selected,
      ValueChanged<T> onPick,
    ) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (value, label, enabled) in options)
            ChoiceChip(
              label: Text(label),
              selected: value == selected,
              onSelected: enabled ? (_) => onPick(value) : null,
            ),
        ],
      );
    }

    final isPhotoMode =
        state.surfaceMode == SurfaceMode.duotone ||
        state.surfaceMode == SurfaceMode.photoBand;

    // Live thumbnail ingredients (existing renderers supply the looks).
    final gradientColors =
        state.extractedPalette != null && state.extractedPalette!.length >= 2
        ? [state.extractedPalette!.first, state.extractedPalette!.last]
        : const [Color(0xFF1A237E), Color(0xFF0D47A1)];
    final thumbAccent = CardTheme.from(
      colorPair: state.extractedPalette ?? gradientColors,
      accentOverride: state.accentColor,
    ).accent;
    final image = state.backgroundImage;
    Widget photoPlaceholder() => Container(
      color: CardTheme.surface1,
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: Colors.white24, size: 20),
    );

    return Column(
      children: [
        // Surface thumbnails (live previews of the Broadcast Minimal modes).
        Text('Surface', style: theme.textTheme.labelMedium),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SurfaceThumb(
              label: 'Clean',
              selected: state.surfaceMode == SurfaceMode.solid,
              enabled: true,
              onTap: () => notifier.setSurfaceMode(SurfaceMode.solid),
              preview: Container(
                color: CardTheme.surface0,
                alignment: Alignment.center,
                child: const Text(
                  'Aa',
                  style: TextStyle(
                    color: Colors.white24,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _SurfaceThumb(
              label: 'Gradient',
              selected: state.surfaceMode == SurfaceMode.gradient,
              enabled: true,
              onTap: () => notifier.setSurfaceMode(SurfaceMode.gradient),
              preview: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradientColors,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _SurfaceThumb(
              label: 'Duotone',
              selected: state.surfaceMode == SurfaceMode.duotone,
              enabled: state.hasImage,
              onTap: () => notifier.setSurfaceMode(SurfaceMode.duotone),
              preview: image == null
                  ? photoPlaceholder()
                  : ColorFiltered(
                      colorFilter: ColorFilter.matrix(
                        CardFilters.duotoneWithStrength(
                          CardTheme.surface0,
                          thumbAccent,
                          state.duotoneStrength.factor,
                        ),
                      ),
                      child: Image.file(image, fit: BoxFit.cover),
                    ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _SurfaceThumb(
              label: 'Photo band',
              selected: state.surfaceMode == SurfaceMode.photoBand,
              enabled: state.hasImage,
              onTap: () => notifier.setSurfaceMode(SurfaceMode.photoBand),
              preview: image == null
                  ? photoPlaceholder()
                  : Column(
                      children: [
                        Expanded(
                          flex: 38,
                          child: Image.file(image, fit: BoxFit.cover),
                        ),
                        Expanded(
                          flex: 62,
                          child: Container(color: CardTheme.surface0),
                        ),
                      ],
                    ),
            ),
          ],
        ),
        if (state.surfaceMode == SurfaceMode.duotone) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Duotone strength', style: theme.textTheme.labelSmall),
          const SizedBox(height: 4),
          chipRow<DuotoneStrength>(
            [
              (DuotoneStrength.soft, 'Soft', true),
              (DuotoneStrength.medium, 'Medium', true),
              (DuotoneStrength.strong, 'Strong', true),
            ],
            state.duotoneStrength,
            notifier.setDuotoneStrength,
          ),
        ],
        if (state.surfaceMode == SurfaceMode.photoBand) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Band position', style: theme.textTheme.labelSmall),
          const SizedBox(height: 4),
          chipRow<BandPosition>(
            [
              (BandPosition.topBand, 'Top', true),
              (BandPosition.bottomBand, 'Bottom', true),
              (BandPosition.leftHalf, 'Left', true),
              (BandPosition.rightHalf, 'Right', true),
            ],
            state.bandPosition,
            notifier.setBandPosition,
          ),
        ],
        if (isPhotoMode) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Scrim', style: theme.textTheme.labelSmall),
          const SizedBox(height: 4),
          chipRow<ScrimStep>(
            [
              (ScrimStep.soft, 'Soft', true),
              (ScrimStep.medium, 'Medium', true),
              (ScrimStep.strong, 'Strong', true),
            ],
            state.scrimStep,
            notifier.setScrimStep,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        BackgroundPicker(
          image: state.backgroundImage,
          onPick: notifier.pickImage,
          onRemove: notifier.removeImage,
        ),
        if (state.hasImage) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.palette_outlined, size: 16),
              const SizedBox(width: 6),
              Text('Auto-Extract Palette', style: theme.textTheme.labelMedium),
              const SizedBox(width: 16),
              AppSwitch(
                value: state.useAutoPalette,
                onChanged: (v) => notifier.setAutoPalette(v),
              ),
            ],
          ),
        ],
        if (state.hasImage) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.crop_outlined, size: 16),
                label: const Text('Reset crop'),
                onPressed: state.cropMatrix == null && state.focalPoint == null
                    ? null
                    : () => notifier.resetCrop(),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.center_focus_strong_outlined, size: 16),
                label: Text(
                  state.isPickingFocalPoint
                      ? 'Tap photo to set focal point'
                      : 'Set focal point',
                ),
                onPressed: () =>
                    notifier.setPickingFocalPoint(!state.isPickingFocalPoint),
              ),
            ],
          ),
          if (state.focalPoint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Focal point set',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.md),
        // Texture + badge + safe-zone are always available (previously gated
        // behind the no-image branch). Grain overlays any surface except the
        // dedicated grain surface, which already includes it.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.grain_rounded, size: 16),
            const SizedBox(width: 6),
            Text('Grain texture', style: theme.textTheme.labelMedium),
            const SizedBox(width: 16),
            AppSwitch(
              value: state.showGrainOverlay,
              onChanged: (v) => notifier.setShowGrainOverlay(v),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          decoration: InputDecoration(
            labelText: 'Badge Text',
            hintText: 'e.g. LIVE, NEW',
            border: OutlineInputBorder(borderRadius: AppSpacing.borderRadiusSm),
            isDense: true,
          ),
          controller: _badgeCtrl,
          onChanged: notifier.setBadgeText,
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchListTile(
          dense: true,
          title: const Text('Safe-zone guide'),
          subtitle: const Text('Editor only — not exported'),
          value: state.showSafeZone,
          onChanged: (v) => notifier.setShowSafeZone(v),
        ),
        if (!state.hasImage) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Solid Background', style: theme.textTheme.labelMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children:
                [
                  theme.colorScheme.primary,
                  theme.colorScheme.secondary,
                  theme.colorScheme.tertiary,
                  theme.colorScheme.error,
                  theme.colorScheme.surface,
                  theme.colorScheme.onSurface,
                  Colors.black,
                  Colors.white,
                ].map((color) {
                  final isSelected = state.extractedPalette?.first == color;
                  return GestureDetector(
                    onTap: () => notifier.setSolidBackgroundColor(color),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? Colors.amberAccent
                              : Colors.white24,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                    ),
                  );
                }).toList(),
          ),
        ],
      ],
    );
  }
}

/// One live surface thumbnail in the Background panel v2 selector.
class _SurfaceThumb extends StatelessWidget {
  const _SurfaceThumb({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.preview,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected
                      ? Colors.amberAccent
                      : theme.colorScheme.outlineVariant,
                  width: selected ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Opacity(opacity: enabled ? 1 : 0.45, child: preview),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: enabled ? null : theme.colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w800 : null,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
