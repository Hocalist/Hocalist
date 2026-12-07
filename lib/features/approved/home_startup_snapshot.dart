import 'package:flutter/material.dart';
import '../media/private_remote_image.dart';

/// Read-only content during startup. Interactive cards come from fresh data.
class HomeStartupSnapshot extends StatelessWidget {
  const HomeStartupSnapshot(this.rows, {super.key});
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Updating Home…'),
        for (final row in rows)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(row[1], maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(row[0]),
            leading: row[2].isEmpty
                ? null
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: PrivateRemoteImage(
                      id: row[2],
                      size: 40,
                      dashboardThumbnail: true,
                    ),
                  ),
          ),
      ],
    ),
  );
}
