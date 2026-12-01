import 'package:flutter/material.dart';

class MarketplaceSearchScope extends InheritedWidget {
  const MarketplaceSearchScope({
    required this.onSearch,
    required super.child,
    super.key,
  });

  final VoidCallback? onSearch;

  static VoidCallback? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MarketplaceSearchScope>()
      ?.onSearch;

  @override
  bool updateShouldNotify(MarketplaceSearchScope oldWidget) =>
      oldWidget.onSearch != onSearch;
}

class MarketplaceSearchButton extends StatelessWidget {
  const MarketplaceSearchButton({
    required this.size,
    required this.color,
    super.key,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final onSearch = MarketplaceSearchScope.of(context);
    if (onSearch == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('marketplace-header-search'),
      tooltip: 'Search Hocalist',
      onPressed: onSearch,
      color: color,
      iconSize: size,
      icon: const Icon(Icons.search_rounded),
    );
  }
}
