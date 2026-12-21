import 'package:flutter/material.dart';

class BrandHomeScope extends InheritedWidget {
  const BrandHomeScope({
    required this.onHome,
    this.onMore,
    this.onFeed,
    required super.child,
    super.key,
  });
  final VoidCallback? onHome;
  final VoidCallback? onMore;
  final VoidCallback? onFeed;

  static BrandHomeScope? navigationOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BrandHomeScope>();

  static VoidCallback? of(BuildContext context) =>
      navigationOf(context)?.onHome;

  @override
  bool updateShouldNotify(BrandHomeScope oldWidget) =>
      oldWidget.onHome != onHome ||
      oldWidget.onMore != onMore ||
      oldWidget.onFeed != onFeed;
}

class BrandMoreButton extends StatelessWidget {
  const BrandMoreButton({super.key});

  @override
  Widget build(BuildContext context) {
    final onMore = BrandHomeScope.navigationOf(context)?.onMore;
    if (onMore == null) return const SizedBox.shrink();
    return IconButton(
      key: const Key('brand-more'),
      tooltip: 'More',
      onPressed: onMore,
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsetsDirectional.only(start: 4),
      icon: const Icon(Icons.menu_rounded),
    );
  }
}

/// Primary tabs use one fixed header above their screen content.
class FixedBrandHeaderScope extends InheritedWidget {
  const FixedBrandHeaderScope({required super.child, super.key});

  static bool replacesPageHeader(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FixedBrandHeaderScope>() != null;

  @override
  bool updateShouldNotify(FixedBrandHeaderScope oldWidget) => false;
}

class BrandHomeLink extends StatelessWidget {
  const BrandHomeLink({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onHome = BrandHomeScope.of(context);
    if (onHome == null) return child;
    return Semantics(
      container: true,
      button: true,
      label: 'Hocalist home',
      onTap: onHome,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onHome,
        child: child,
      ),
    );
  }
}
