import 'package:flutter/material.dart';
import 'adaptive_palette.dart';

import 'buyer_ui_foundation.dart';
import 'seller_ui_foundation.dart';

enum HocalistControlRole { buyer, seller }

ApprovedReplicaMetrics _controlMetrics(BuildContext context) {
  final media = MediaQuery.of(context);
  return ApprovedReplicaScope.maybeOf(context) ??
      ApprovedReplicaMetrics.resolve(
        availableWidth: media.size.width,
        textScaler: media.textScaler,
        brightness: Theme.of(context).brightness,
      );
}

Color _controlAccent(HocalistControlRole role) =>
    role == HocalistControlRole.buyer
    ? BuyerUiTokens.action
    : SellerUiColors.primaryBright;

Color _controlText(HocalistControlRole role) =>
    role == HocalistControlRole.buyer ? BuyerUiTokens.text : SellerUiColors.ink;

Color _controlMuted(HocalistControlRole role) =>
    role == HocalistControlRole.buyer
    ? BuyerUiTokens.muted
    : SellerUiColors.muted;

Color _controlBorder(HocalistControlRole role) =>
    role == HocalistControlRole.buyer
    ? BuyerUiTokens.border
    : SellerUiColors.line;

Color _controlSurface(HocalistControlRole role) =>
    role == HocalistControlRole.buyer
    ? const Color(0xfffbfcff)
    : SellerUiColors.lavender;

TextStyle _controlTextStyle(
  BuildContext context,
  ApprovedReplicaMetrics metrics,
  HocalistControlRole role, {
  double size = 12.5,
  FontWeight weight = FontWeight.w700,
  Color? color,
}) {
  if (role == HocalistControlRole.seller) {
    return sellerText(
      metrics,
      size,
      weight: weight,
      color: color ?? SellerUiColors.ink,
    );
  }
  return BuyerTypography.style(
    context,
    metrics,
    BuyerTextRole.primaryBody,
    weight: weight,
    color: color ?? BuyerUiTokens.text,
  ).copyWith(fontSize: metrics.fontSize(size));
}

/// Shared searchable field for Buyer and Seller lists.
class HocalistSearchField extends StatelessWidget {
  const HocalistSearchField({
    required this.role,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onClear,
    this.onSubmitted,
    this.autofocus = false,
    super.key,
  });

  final HocalistControlRole role;
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final metrics = _controlMetrics(context);
    final accent = _controlAccent(role);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(metrics.geometry(12)),
      borderSide: BorderSide(color: HocalistPalette.border(context, _controlBorder(role))),
    );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: onSubmitted == null ? null : TextInputAction.search,
      style: _controlTextStyle(
        context,
        metrics,
        role,
        size: 12.5,
        weight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        isDense: true,
        constraints: BoxConstraints(minHeight: metrics.geometry(44)),
        hintText: hintText,
        hintStyle: _controlTextStyle(
          context,
          metrics,
          role,
          size: 12,
          weight: FontWeight.w500,
          color: _controlMuted(role),
        ),
        filled: true,
        fillColor: HocalistPalette.surface(context, _controlSurface(role)),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: metrics.artSize(19),
          color: HocalistPalette.text(context, _controlMuted(role)),
        ),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: onClear,
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.close_rounded,
                  size: metrics.artSize(18),
                  color: HocalistPalette.text(context, accent),
                ),
              ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: metrics.spacing(12),
          vertical: metrics.spacing(10),
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(metrics.geometry(12)),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }
}

/// Shared popup selection control with explicit Buyer/Seller visual variants.
class HocalistSelectMenu<T> extends StatelessWidget {
  const HocalistSelectMenu({
    required this.role,
    required this.value,
    required this.options,
    required this.labelBuilder,
    required this.onSelected,
    this.selectedLabelBuilder,
    this.trigger,
    this.leading,
    this.expanded = false,
    this.compact = false,
    this.semanticLabel,
    super.key,
  });

  final HocalistControlRole role;
  final T value;
  final List<T> options;
  final String Function(T value) labelBuilder;
  final String Function(T value)? selectedLabelBuilder;
  /// Keeps the approved artwork or compact label of an existing trigger.
  final Widget? trigger;
  final ValueChanged<T>? onSelected;
  final IconData? leading;
  final bool expanded;
  final bool compact;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final metrics = _controlMetrics(context);
    final accent = HocalistPalette.text(context, _controlAccent(role));
    final radius = metrics.geometry(11);
    final control = trigger ?? Container(
      width: expanded ? double.infinity : null,
      constraints: BoxConstraints(
        minHeight: metrics.geometry(compact ? 38 : 44),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: metrics.spacing(compact ? 9 : 11),
      ),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, _controlSurface(role)),
        border: Border.all(color: HocalistPalette.border(context, _controlBorder(role))),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (leading != null) ...[
            Icon(leading, size: metrics.artSize(18), color: accent),
            SizedBox(width: metrics.spacing(7)),
          ],
          if (expanded)
            Expanded(child: _label(context, metrics))
          else
            _label(context, metrics),
          SizedBox(width: metrics.spacing(7)),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: metrics.artSize(18),
            color: accent,
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label:
          semanticLabel ??
          'Select ${(selectedLabelBuilder ?? labelBuilder)(value)}',
      child: PopupMenuButton<T>(
        enabled: onSelected != null,
        tooltip: semanticLabel,
        initialValue: value,
        position: PopupMenuPosition.under,
        color: HocalistPalette.surface(context, Colors.white),
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        constraints: const BoxConstraints(minWidth: 190, maxWidth: 300),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(metrics.geometry(14)),
          side: BorderSide(color: HocalistPalette.border(context, _controlBorder(role))),
        ),
        onSelected: onSelected,
        itemBuilder: (context) => [
          for (final option in options)
            PopupMenuItem<T>(
              value: option,
              height: metrics.geometry(44),
              child: Row(
                children: [
                  SizedBox(
                    width: metrics.artSize(22),
                    child: option == value
                        ? Icon(
                            Icons.check_circle_rounded,
                            size: metrics.artSize(18),
                            color: accent,
                          )
                        : null,
                  ),
                  SizedBox(width: metrics.spacing(7)),
                  Expanded(
                    child: Text(
                      labelBuilder(option),
                      style: _controlTextStyle(
                        context,
                        metrics,
                        role,
                        size: 12.5,
                        weight: option == value
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: option == value ? accent : _controlText(role),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: control,
      ),
    );
  }

  Widget _label(BuildContext context, ApprovedReplicaMetrics metrics) {
    return Text(
      (selectedLabelBuilder ?? labelBuilder)(value),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _controlTextStyle(context, metrics, role),
    );
  }
}

class HocalistFilterChip extends StatelessWidget {
  const HocalistFilterChip({
    required this.role,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    super.key,
  });

  final HocalistControlRole role;
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final metrics = _controlMetrics(context);
    final accent = _controlAccent(role);
    return FilterChip(
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      avatar: icon == null
          ? null
          : Icon(icon, size: metrics.artSize(16), color: HocalistPalette.text(context, accent)),
      label: Text(label),
      labelStyle: _controlTextStyle(
        context,
        metrics,
        role,
        size: 11.5,
        color: HocalistPalette.text(context, selected ? accent : _controlText(role)),
      ),
      selectedColor: HocalistPalette.surface(context,
        Theme.of(context).brightness == Brightness.dark
            ? const Color(0xffe7e5ff) : _controlSurface(role)),
      backgroundColor: HocalistPalette.surface(context, Colors.white),
      side: BorderSide(color: HocalistPalette.border(context, selected ? accent : _controlBorder(role))),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(metrics.geometry(10)),
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
