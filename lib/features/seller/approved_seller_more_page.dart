import 'package:hocalist/theme/adaptive_palette.dart';
import 'package:flutter/material.dart';

import '../../theme/seller_ui_foundation.dart';
import '../../components/hocalist_motion.dart';
import '../media/private_remote_image.dart';
import 'seller_app_shell.dart';

class ApprovedSellerMorePage extends StatelessWidget {
  const ApprovedSellerMorePage({
    this.onTrustedContacts,
    this.onLegalPrivacy,
    this.onViewPublicProfile,
    required this.sellerName,
    required this.onProfile,
    required this.onEditProfile,
    required this.onSettings,
    required this.onAccessibility,
    required this.onSafety,
    required this.onHelp,
    required this.onLogout,
    this.onOfferHistory,
    this.onCustomers,
    this.onBilling,
    this.sellerEmail = 'northside.tech@example.com',
    this.avatarMediaId,
    super.key,
  });

  final VoidCallback? onTrustedContacts;
  final VoidCallback? onLegalPrivacy;
  final VoidCallback? onViewPublicProfile;
  final String sellerName;
  final String sellerEmail;
  final String? avatarMediaId;
  final VoidCallback onProfile;
  final VoidCallback onEditProfile;
  final VoidCallback onSettings;
  final VoidCallback onAccessibility;
  final VoidCallback onSafety;
  final VoidCallback onHelp;
  final VoidCallback onLogout;
  final VoidCallback? onOfferHistory;
  final VoidCallback? onCustomers;
  final VoidCallback? onBilling;

  @override
  Widget build(BuildContext context) {
    return SellerResponsivePage(
      builder: (context, metrics) {
        return ListView(
          key: const Key('sellerMoreList'),
          padding: EdgeInsets.fromLTRB(
            metrics.pageHorizontalPadding(14),
            metrics.spacing(14),
            metrics.pageHorizontalPadding(14),
            metrics.spacing(18),
          ),
          children: [
            Row(
              children: [
                Expanded(child: Text('More', style: sellerText(metrics, 17, weight: FontWeight.w800))),
                SellerModeSwitch(metrics: metrics),
              ],
            ),
            SizedBox(height: metrics.spacing(10)),
            _ProfileCard(
              sellerName: sellerName,
              sellerEmail: sellerEmail,
              avatarMediaId: avatarMediaId,
              onProfile: onProfile,
              onEditProfile: onEditProfile,
            ),
            if (onOfferHistory != null || onBilling != null || onCustomers != null) ...[
              SizedBox(height: metrics.spacing(14)),
              _MoreSection(
                title: 'Seller tools',
                items: [
                  if (onCustomers != null)
                    _MoreItem(
                      keyName: 'sellerMoreCustomers',
                      icon: Icons.people_outline,
                      label: 'Customers',
                      onTap: onCustomers!,
                    ),
                  if (onOfferHistory != null)
                    _MoreItem(
                      keyName: 'sellerMoreOfferHistory',
                      icon: Icons.local_offer_outlined,
                      label: 'Offer history',
                      onTap: onOfferHistory!,
                    ),
                  if (onBilling != null)
                    _MoreItem(
                      keyName: 'sellerMoreBilling',
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'Plans & credits',
                      onTap: onBilling!,
                    ),
                ],
              ),
            ],
            SizedBox(height: metrics.spacing(14)),
            _MoreSection(
              title: 'Account',
              items: [
                if (onViewPublicProfile != null) _MoreItem(keyName: 'sellerMorePublicProfile', icon: Icons.visibility_outlined, label: 'View public profile', onTap: onViewPublicProfile!),
                _MoreItem(
                  keyName: 'sellerMoreSettings',
                  icon: Icons.settings_outlined,
                  label: 'Account settings',
                  onTap: onSettings,
                ),
                _MoreItem(
                  keyName: 'sellerMoreAccessibility',
                  icon: Icons.accessibility_new,
                  label: 'Accessibility',
                  onTap: onAccessibility,
                ),
              ],
            ),
            SizedBox(height: metrics.spacing(12)),
            _MoreSection(
              title: 'Support & Safety',
              items: [
                if (onTrustedContacts != null)
                  _MoreItem(
                    keyName: 'sellerMoreTrustedContacts',
                    icon: Icons.health_and_safety_outlined,
                    label: 'Trusted contacts',
                    onTap: onTrustedContacts!,
                  ),
                _MoreItem(
                  keyName: 'sellerMoreSafety',
                  icon: Icons.shield_outlined,
                  label: 'Safety guide',
                  onTap: onSafety,
                ),
                _MoreItem(
                  keyName: 'sellerMoreHelp',
                  icon: Icons.help_outline,
                  label: 'Help & feedback',
                  onTap: onHelp,
                ),
              ],
            ),
            if (onLegalPrivacy != null) ...[
              SizedBox(height: metrics.spacing(12)),
              _MoreSection(
                title: 'Legal & Privacy',
                items: [
                  _MoreItem(
                    keyName: 'sellerMoreLegalPrivacy',
                    icon: Icons.policy_outlined,
                    label: 'Legal & Privacy',
                    onTap: onLegalPrivacy!,
                  ),
                ],
              ),
            ],
            SizedBox(height: metrics.spacing(16)),
            OutlinedButton.icon(
              key: const Key('sellerMoreLogout'),
              onPressed: onLogout,
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: HocalistPalette.text(
                  context,
                  SellerUiColors.red,
                ),
                minimumSize: Size(0, metrics.geometry(50)),
                side: BorderSide(
                  color: HocalistPalette.border(context, SellerUiColors.red),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.sellerName,
    required this.sellerEmail,
    required this.onProfile,
    required this.onEditProfile,
    this.avatarMediaId,
  });

  final String sellerName;
  final String sellerEmail;
  final String? avatarMediaId;
  final VoidCallback onProfile;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final avatar = avatarMediaId != null
        ? ClipOval(
            child: PrivateRemoteImage(
              id: avatarMediaId!,
              size: metrics.artSize(44),
            ),
          )
        : CircleAvatar(
            radius: metrics.artSize(22),
            backgroundColor: HocalistPalette.surface(
              context,
              SellerUiColors.lavender,
            ),
            foregroundColor: HocalistPalette.text(
              context,
              SellerUiColors.primaryBright,
            ),
            child: Icon(Icons.person_outline, size: metrics.artSize(23)),
          );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          sellerName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: sellerText(metrics, 14, weight: FontWeight.w800),
        ),
        if (sellerEmail.isNotEmpty) ...[
          SizedBox(height: metrics.spacing(2)),
          Text(
            sellerEmail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: sellerText(metrics, 11, color: SellerUiColors.muted),
          ),
        ],
      ],
    );
    final identity = InkWell(
      key: const Key('sellerMoreProfile'),
      onTap: onProfile,
      borderRadius: BorderRadius.circular(metrics.geometry(9)),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: metrics.spacing(3)),
        child: Row(
          children: [
            avatar,
            SizedBox(width: metrics.spacing(11)),
            Expanded(child: details),
          ],
        ),
      ),
    );
    final edit = TextButton(
      key: const Key('sellerMoreEditProfile'),
      onPressed: onEditProfile,
      style: TextButton.styleFrom(
        minimumSize: Size(metrics.geometry(44), metrics.geometry(40)),
        foregroundColor: HocalistPalette.text(
          context,
          SellerUiColors.primaryBright,
        ),
        padding: EdgeInsets.symmetric(horizontal: metrics.spacing(8)),
      ),
      child: Text(
        'Edit profile',
        style: sellerText(
          metrics,
          12,
          weight: FontWeight.w800,
          color: SellerUiColors.primaryBright,
        ),
      ),
    );
    return HocalistEntrance(
      child: Container(
        key: const Key('sellerMoreIdentityCard'),
        decoration: BoxDecoration(
          color: HocalistPalette.surface(context, SellerUiColors.white),
          border: Border.all(
            color: HocalistPalette.border(context, SellerUiColors.line),
          ),
          borderRadius: BorderRadius.circular(metrics.geometry(10)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A101054),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: HocalistPalette.surface(context, Colors.transparent),
          borderRadius: BorderRadius.circular(metrics.geometry(10)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.all(metrics.spacing(13)),
            child: metrics.accessibilityReflow
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      identity,
                      SizedBox(height: metrics.spacing(6)),
                      Align(alignment: Alignment.centerRight, child: edit),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: identity),
                      SizedBox(width: metrics.spacing(8)),
                      edit,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _MoreSection extends StatelessWidget {
  const _MoreSection({required this.title, required this.items});
  final String title;
  final List<_MoreItem> items;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return HocalistEntrance(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: metrics.geometry(3)),
            child: Text(
              title,
              style: sellerText(metrics, 13, weight: FontWeight.w800),
            ),
          ),
          SizedBox(height: metrics.geometry(6)),
          Material(
            color: HocalistPalette.surface(context, SellerUiColors.white),
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: HocalistPalette.border(context, SellerUiColors.line),
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var index = 0; index < items.length; index++) ...[
                  items[index],
                  if (index != items.length - 1)
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: SellerUiColors.line,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreItem extends StatelessWidget {
  const _MoreItem({
    required this.keyName,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String keyName;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return HocalistPressFeedback(
      child: ListTile(
        key: Key(keyName),
        onTap: onTap,
        minTileHeight: metrics.geometry(54),
        leading: Icon(
          icon,
          color: HocalistPalette.text(context, SellerUiColors.primaryBright),
        ),
        title: Text(
          label,
          style: sellerText(metrics, 13, weight: FontWeight.w700),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: HocalistPalette.text(context, SellerUiColors.muted),
        ),
      ),
    );
  }
}

class SellerEditProfileMenu extends StatelessWidget {
  const SellerEditProfileMenu({super.key, required this.onDetails, required this.onVisibility, this.onCategories, this.onVehicle, this.onAddresses, this.onLiveSharing});
  final VoidCallback onDetails, onVisibility;
  final VoidCallback? onCategories, onVehicle, onAddresses, onLiveSharing;
  @override
  Widget build(BuildContext context) => _MoreSection(title: 'Profile', items: [
    _MoreItem(keyName: 'sellerEditBusiness', icon: Icons.storefront_outlined, label: 'Business profile', onTap: onDetails),
    if (onCategories != null) _MoreItem(keyName: 'sellerEditCategories', icon: Icons.category_outlined, label: 'Categories', onTap: onCategories!),
    _MoreItem(keyName: 'sellerEditVisibility', icon: Icons.visibility_outlined, label: 'Contact & visibility', onTap: onVisibility),
    if (onVehicle != null) _MoreItem(keyName: 'sellerEditVehicle', icon: Icons.directions_car_outlined, label: 'Vehicle details', onTap: onVehicle!),
    if (onAddresses != null) _MoreItem(keyName: 'sellerEditAddresses', icon: Icons.place_outlined, label: 'Locations & addresses', onTap: onAddresses!),
    if (onLiveSharing != null) _MoreItem(keyName: 'sellerEditLiveSharing', icon: Icons.location_on_outlined, label: 'Live meetup sharing', onTap: onLiveSharing!),
  ]);
}
