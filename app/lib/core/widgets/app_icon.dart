import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class AppIcon extends StatelessWidget {
  const AppIcon({
    super.key,
    this.url,
    this.bytes,
    required this.size,
    this.name,
    this.radius,
  });

  final String? url;
  final Uint8List? bytes;
  final double size;
  final String? name;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final trimmedName = (name ?? '').trim();
    final initial =
        trimmedName.isNotEmpty ? trimmedName.substring(0, 1).toUpperCase() : '?';
    final fallback = ColoredBox(
      color: scheme.secondaryContainer,
      child: Center(
        child: Text(
          initial,
          style: textTheme.titleLarge?.copyWith(
            color: scheme.onSecondaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    Widget child;
    if (bytes != null && bytes!.isNotEmpty) {
      child = Image.memory(
        bytes!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    } else if (url != null && url!.isNotEmpty) {
      child = Image.network(
        url!,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    } else {
      child = fallback;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size * 0.22),
      child: SizedBox(width: size, height: size, child: child),
    );
  }
}

class RatingRow extends StatelessWidget {
  const RatingRow({
    super.key,
    required this.rating,
    this.suffix,
    this.compact = false,
  });

  final double? rating;
  final String? suffix;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final value = rating;
    if (value == null || value <= 0) {
      return Text(
        suffix ?? 'Нет оценок',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: compact ? 15 : 18, color: Colors.amber.shade700),
        const SizedBox(width: 2),
        Flexible(
          child: Text(
            '${value.toStringAsFixed(1).replaceAll('.', ',')}${suffix != null ? ' · $suffix' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (compact ? textTheme.bodySmall : textTheme.bodyMedium)
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
