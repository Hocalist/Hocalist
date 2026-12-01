import 'package:flutter/material.dart';

import '../../components/hocalist_motion.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../../theme/control_foundation.dart';

Future<String?> showMarketplaceSearch(
  BuildContext context, {
  required bool seller,
  required Future<List<String>> suggestions,
}) => showModalBottomSheet<String>(
  context: context,
  sheetAnimationStyle: HocalistMotion.sheetStyle(context),
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (context) =>
      _MarketplaceSearchSheet(seller: seller, suggestions: suggestions),
);

class _MarketplaceSearchSheet extends StatefulWidget {
  const _MarketplaceSearchSheet({
    required this.seller,
    required this.suggestions,
  });

  final bool seller;
  final Future<List<String>> suggestions;

  @override
  State<_MarketplaceSearchSheet> createState() =>
      _MarketplaceSearchSheetState();
}

class _MarketplaceSearchSheetState extends State<_MarketplaceSearchSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String value) {
    final query = value.trim();
    if (query.isNotEmpty) Navigator.of(context).pop(query);
  }

  Iterable<String> _matches(List<String> suggestions, String query) sync* {
    final normalized = query.toLowerCase();
    final seen = <String>{normalized};
    for (final prefix in [true, false]) {
      for (final suggestion in suggestions) {
        final label = suggestion.trim();
        final key = label.toLowerCase();
        if (key.startsWith(normalized) == prefix &&
            key.contains(normalized) &&
            seen.add(key)) {
          yield label;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim();
    final seller = widget.seller;
    return BuyerModalSheet(
      title: seller ? 'Search buyer requests' : 'Search Hocatrends',
      icon: Icons.search_rounded,
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HocalistSearchField(
            key: const ValueKey('marketplace-search-input'),
            role: seller
                ? HocalistControlRole.seller
                : HocalistControlRole.buyer,
            controller: _controller,
            hintText: seller
                ? 'Product, service, or keyword'
                : 'Product or service',
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onClear: () => setState(_controller.clear),
            onSubmitted: _submit,
          ),
          FutureBuilder<List<String>>(
            future: widget.suggestions,
            builder: (context, snapshot) => query.length < 2
                ? const SizedBox.shrink()
                : Column(
                    children: [
                      for (final suggestion in _matches(
                        snapshot.data ?? const [],
                        query,
                      ).take(5))
                        ListTile(
                          leading: const Icon(Icons.search_rounded),
                          title: Text(suggestion),
                          onTap: () => _submit(suggestion),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          BuyerPrimaryButton(
            label: 'Show results',
            onPressed: query.isEmpty ? null : () => _submit(query),
          ),
        ],
      ),
    );
  }
}
