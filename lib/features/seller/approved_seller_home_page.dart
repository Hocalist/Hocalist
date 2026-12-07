import 'dart:async';

import '../../components/pull_refresh.dart';
import 'package:hocalist/theme/adaptive_palette.dart';
import 'package:flutter/material.dart';
import '../approved/home_startup_snapshot.dart';
import '../../components/hocalist_motion.dart';
import '../../components/hocalist_status_fact.dart';

import '../../domain/phase2/discovery.dart';
import '../../domain/phase2/requests.dart';
import '../../domain/phase2/offers.dart';
import '../../theme/marketplace_ui_foundation.dart';
import '../../theme/seller_ui_foundation.dart';
import '../../theme/accessibility_visuals.dart';
import 'approved_seller_leads_page.dart';
import '../../domain/phase2/commercial/commercial.dart';
import '../media/private_remote_image.dart';

class ApprovedSellerHomePage extends StatefulWidget {
  final List<List<String>>? startupSnapshot;
  const ApprovedSellerHomePage({
    required this.onLeads,
    this.onOpenLead,
    this.onOpenRecentOffer,
    this.onRefresh,
    required this.onBrowseRequests,
    this.onOfferHistory,
    this.onSetupBusiness,
    this.sellerName,
    this.avatarMediaId,
    this.startupSnapshot,
    this.loadSummary,
    this.loadPlan,
    this.realLeads,
    this.sellerOffers = const [],
    this.leadsLoading = false,
    this.leadsError,
    this.onRefreshLeads,
    this.offersCount,
    this.offersLoading = false,
    this.offersError,
    this.onRefreshOffers,
    this.recommendedLeads,
    this.recommendationsLocked = false,
    this.recommendedLoading = false,
    this.recommendedError,
    this.onRefreshRecommended,
    this.accountHealth,
    this.serviceAreaSaved = false,
    this.accountHealthLoading = false,
    this.accountHealthError,
    this.onRefreshAccountHealth,
    this.onOpenVerification,
    this.onAppealRestriction,
    this.todayMeetup,
    this.dealsInProgress,
    this.upcomingMeetings,
    super.key,
  });

  final VoidCallback onLeads;
  final ValueChanged<SellerLeadView>? onOpenLead;
  final ValueChanged<Offer>? onOpenRecentOffer;
  final VoidCallback onBrowseRequests;
  final VoidCallback? onOfferHistory;
  final VoidCallback? onSetupBusiness;
  final String? sellerName;
  final String? avatarMediaId;
  final Future<SellerHomeSummaryView> Function()? loadSummary;
  final Future<PlanCode?> Function()? loadPlan;
  final List<SellerLeadView>? realLeads;
  final List<Offer> sellerOffers;
  final Future<void> Function()? onRefresh;
  final bool leadsLoading;
  final String? leadsError;
  final VoidCallback? onRefreshLeads;

  /// Authoritative seller offer count when the offers backend is configured.
  final int? offersCount;
  final bool offersLoading;
  final String? offersError;
  final VoidCallback? onRefreshOffers;

  /// Real recommended leads with their declared matching basis. Null keeps the
  /// prototype cards; a view with items renders real cards and a designed
  /// empty state keeps the section visible when nothing matches.
  final RecommendedLeadsView? recommendedLeads;
  final bool recommendationsLocked;
  final bool recommendedLoading;
  final String? recommendedError;
  final VoidCallback? onRefreshRecommended;

  /// Manual review status mapped from the trust projection. Null keeps the
  /// honest "Not available yet" slot.
  final SellerAccountHealthView? accountHealth;
  final bool serviceAreaSaved;
  final bool accountHealthLoading;
  final String? accountHealthError;
  final VoidCallback? onRefreshAccountHealth;
  final VoidCallback? onOpenVerification;
  final ValueChanged<SellerHealthRestriction>? onAppealRestriction;
  final Widget? todayMeetup;
  final Widget? dealsInProgress;
  final Widget? upcomingMeetings;

  bool get usesRealLeads => realLeads != null;

  @override
  State<ApprovedSellerHomePage> createState() => _ApprovedSellerHomePageState();
}

class _ApprovedSellerHomePageState extends State<ApprovedSellerHomePage>
    with WidgetsBindingObserver {
  PlanCode? _plan;
  Future<void>? _planRead;

  Future<void> _loadPlan() async {
    final load = widget.loadPlan;
    if (load == null) return;
    final pending = _planRead;
    if (pending != null) {
      await pending;
      return;
    }
    final read = _readPlan(load);
    _planRead = read;
    try {
      await read;
    } finally {
      if (_planRead == read) _planRead = null;
    }
  }

  Future<void> _readPlan(Future<PlanCode?> Function() load) async {
    PlanCode? plan;
    try {
      plan = await load();
    } catch (_) {
      // A plan badge requires a successful entitlement read.
    }
    if (mounted && widget.loadPlan == load && _plan != plan) {
      setState(() => _plan = plan);
    }
  }

  SellerHomeSummaryView? _summary;
  bool _summaryLoading=false;
  bool _summaryFailed=false;
  int _summaryEpoch=0;
  Future<void> _loadSummary() async {
    final loader=widget.loadSummary;
    if (loader==null) return;
    final epoch=++_summaryEpoch;
    setState(() { _summaryLoading=true; _summaryFailed=false; });
    try {
      final summary=await loader();
      if (mounted && epoch==_summaryEpoch) setState(()=>_summary=summary);
    } catch (_) {
      if (mounted && epoch==_summaryEpoch) setState(()=>_summaryFailed=true);
    } finally {
      if (mounted && epoch==_summaryEpoch) setState(()=>_summaryLoading=false);
    }
  }
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPlan());
    if (widget.usesRealLeads) _loadSummary();
    final refresh = widget.onRefreshOffers;
    if (refresh != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.offersLoading) refresh();
      });
    }
  }

  @override
  void didUpdateWidget(ApprovedSellerHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadPlan != widget.loadPlan) {
      _plan = null;
      _planRead = null;
      unawaited(_loadPlan());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_loadPlan());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final realLeads = widget.realLeads;
    return SellerResponsivePage(
      builder: (context, metrics) {
        final content = SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          key: const Key('sellerHomeScroll'),
          padding: EdgeInsets.fromLTRB(
            metrics.pageHorizontalPadding(14),
            metrics.spacing(14),
            metrics.pageHorizontalPadding(14),
            metrics.spacing(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SellerHero(
                realName: realLeads == null ? null : widget.sellerName ?? '',
                avatarMediaId: widget.avatarMediaId,
                plan: _plan,
                accountHealth: widget.accountHealth,
                serviceAreaSaved: widget.serviceAreaSaved,
                accountHealthLoading: widget.accountHealthLoading,
                accountHealthError: widget.accountHealthError,
                onRefreshAccountHealth: widget.onRefreshAccountHealth,
                onOpenVerification: widget.onOpenVerification,
                onAppealRestriction: widget.onAppealRestriction,
              ),
              const SizedBox(height: homeSectionSpacing),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _SellerMetricCard(
                      title: 'Leads targeted',
                      value: realLeads == null ? '56' : _summary?.leadsTargeted.toString() ?? '—',
                      periodLabel: realLeads == null
                          ? 'This month'
                          : (_summaryLoading ? 'Loading…' : _summaryFailed || _summary==null ? 'Unavailable' : _summary!.timezone=='UTC' ? 'This month (UTC)' : 'This month'),
                      actionLabel: realLeads == null
                          ? 'View all leads'
                          : 'Browse leads',
                      asset: SellerAssets.homeTarget,
                      valueColor: SellerUiColors.primaryBright,
                      onTap: widget.onLeads,
                    ),
                  ),
                  SizedBox(width: metrics.spacing(10)),
                  Expanded(
                    child: _SellerMetricCard(
                      title: 'Deals closed',
                      value: realLeads == null
                          ? '12'
                          : _summary?.dealsClosed.toString() ?? '—',
                      periodLabel: realLeads == null
                          ? 'This month'
                          : _summaryLoading
                          ? 'Loading…'
                          : _summaryFailed || _summary==null
                          ? 'Unavailable'
                          : _summary!.timezone=='UTC' ? 'This month (UTC)' : 'This month',
                      actionLabel: 'View offers',
                      asset: SellerAssets.homeDeals,
                      valueColor: SellerUiColors.green,
                      onTap: widget.onOfferHistory ?? widget.onLeads,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: homeSectionSpacing),
              _FindBuyersBanner(onTap: widget.onBrowseRequests),
              if (widget.startupSnapshot case final rows? when rows.isNotEmpty)
                HomeStartupSnapshot(rows),
              if (widget.todayMeetup != null) ...[
                const SizedBox(height: homeSectionSpacing),
                widget.todayMeetup!,
              ],
              if (widget.dealsInProgress != null) ...[
                const SizedBox(height: homeSectionSpacing),
                widget.dealsInProgress!,
              ],
              if (widget.upcomingMeetings != null) ...[
                const SizedBox(height: homeSectionSpacing),
                widget.upcomingMeetings!,
              ],
              const SizedBox(height: homeSectionSpacing),
              if (realLeads == null) ...[
                _SectionTitle(
                  title: 'Recent leads',
                  action: 'View all',
                  onAction: widget.onLeads,
                ),
                SizedBox(height: metrics.spacing(8)),
                _RecentLeadsCard(onTap: widget.onLeads),
                const SizedBox(height: homeSectionSpacing),
                _SectionTitle(
                  title: 'Recommended leads for you',
                  subtitle: 'Suggested requests based on your seller setup',
                  action: 'Browse leads',
                  onAction: widget.onLeads,
                ),
                SizedBox(height: metrics.spacing(8)),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _RecommendedLeadCard(
                        image: SellerAssets.homePressureWashing,
                        title: 'Pressure Washing',
                        location: 'Yonkers, NY  •  1.5 mi',
                        match: '95% Match',
                        budget: r'Budget: $250 - $400',
                        onTap: widget.onBrowseRequests,
                      ),
                    ),
                    SizedBox(width: metrics.spacing(8)),
                    Expanded(
                      child: _RecommendedLeadCard(
                        image: SellerAssets.homeRoofRepair,
                        title: 'Roof Repair',
                        location: 'Bronx, NY  •  2.1 mi',
                        match: '92% Match',
                        budget: r'Budget: $900 - $1,500',
                        onTap: widget.onBrowseRequests,
                      ),
                    ),
                    SizedBox(width: metrics.spacing(8)),
                    Expanded(
                      child: _RecommendedLeadCard(
                        image: SellerAssets.homeGamingPc,
                        title: 'Gaming PC',
                        location: 'Queens, NY  •  3.6 mi',
                        match: '90% Match',
                        budget: r'Budget: $1,200 - $1,800',
                        onTap: widget.onBrowseRequests,
                      ),
                    ),
                  ],
                ),
              ] else ...[
                _SectionTitle(
                  title: 'Recent leads',
                  action: 'View all',
                  onAction: widget.onLeads,
                ),
                SizedBox(height: metrics.spacing(8)),
                if (widget.leadsLoading && realLeads.isEmpty)
                  const _RealSellerHomeNotice('Loading requests…')
                else if (widget.leadsError != null && realLeads.isEmpty)
                  _RealSellerHomeNotice(
                    widget.leadsError!,
                    onRetry: widget.onRefreshLeads,
                  )
                else if (realLeads.isEmpty)
                  _SellerHomeEmptyCard(
                    key: const Key('sellerHomeRecentLeadsEmpty'),
                    icon: Icons.inbox_outlined,
                    title: 'No recent leads yet',
                    body:
                        'Leads you open or send an offer on appear here.',
                    actionLabel: 'Browse requests',
                    onAction: widget.onBrowseRequests,
                  )
                else
                  _RealRecentLeadsCard(
                    leads: realLeads.take(3).toList(growable: false),
                    offers: widget.sellerOffers,
                    onOpenOffer: widget.onOpenRecentOffer,
                    onTap: (lead) => widget.onOpenLead != null
                        ? widget.onOpenLead!(lead)
                        : widget.onLeads(),
                  ),
                const SizedBox(height: homeSectionSpacing),
                _SectionTitle(
                  title: 'Recommended leads for you',
                  subtitle: 'Suggested requests based on your seller setup',
                  benefit: SellerPlanBadge(label: 'Pro & Elite benefit', locked: widget.recommendationsLocked),
                  action: 'Browse leads',
                  onAction: widget.onLeads,
                ),
                SizedBox(height: metrics.spacing(8)),
                if (widget.recommendationsLocked)
                  _SellerHomeEmptyCard(icon: Icons.lock_outline, title: 'Pro and Elite recommendations',
                    body: 'Browse all leads with your Free plan.', actionLabel: 'Browse leads', onAction: widget.onBrowseRequests)
                else _RealRecommendedSection(
                  view: widget.recommendedLeads,
                  loading: widget.recommendedLoading,
                  error: widget.recommendedError,
                  onRetry: widget.onRefreshRecommended,
                  onBrowseRequests: widget.onBrowseRequests,
                  onOpenLeads: widget.onLeads,
                  onOpenLead: widget.onOpenLead,
                  onSetupBusiness:widget.onSetupBusiness,
                ),
              ],
            ],
          ),
        );
        return Align(alignment:Alignment.topCenter,child:widget.onRefresh == null ? content : PullRefreshAction(onRefresh: () async {
          await Future.wait([widget.onRefresh!(),_loadSummary(),_loadPlan()]);
        }, child: content));
      },
    );
  }
}

/// Real recommended-leads section. Keeps the approved three-card geometry with
/// the buyer initials variant, and shows the declared matching basis or a
/// designed empty state instead of a permanently blank section.
class _RealRecommendedSection extends StatelessWidget {
  const _RealRecommendedSection({
    required this.view,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onBrowseRequests,
    required this.onOpenLeads,
    this.onOpenLead,
    this.onSetupBusiness,
  });

  final RecommendedLeadsView? view;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback onBrowseRequests;
  final VoidCallback onOpenLeads;
  final ValueChanged<SellerLeadView>? onOpenLead;
  final VoidCallback? onSetupBusiness;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final data = view;
    if (loading && (data == null || data.items.isEmpty)) {
      return const _RealSellerHomeNotice('Finding matching requests…');
    }
    if (error != null && (data == null || data.items.isEmpty)) {
      return _RealSellerHomeNotice(error!, onRetry: onRetry);
    }
    if (data == null || data.items.isEmpty) {
      final basis = data?.basis;
      final hasBasis = basis?.declaredCategoryLabels.isNotEmpty ?? false;
      return _SellerHomeEmptyCard(
        key: const Key('sellerHomeRecommendedEmpty'),
        icon: Icons.recommend_outlined,
        title: hasBasis
            ? 'No matching requests right now'
            : 'Choose your seller categories',
        body: hasBasis
            ? 'Your recommendations are based on '
                  '${_basisLabel(basis)}. New matching buyer requests '
                  'appear here as they are posted.'
            : 'Choose what you sell in your profile to see matching buyer requests.',
        actionLabel: hasBasis ? 'Browse requests' : onSetupBusiness==null ? null : 'Edit seller categories',
        onAction: hasBasis ? onBrowseRequests : onSetupBusiness,
      );
    }
    final leads = data.items.take(3).toList(growable: false);
    final reasons = data.matchReasons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var index = 0; index < leads.length; index++) ...[
              if (index > 0) SizedBox(width: metrics.spacing(8)),
              Flexible(
                child: SizedBox(
                  width: leads.length == 1 ? metrics.geometry(174) : null,
                  child: _RecommendedLeadCard(
                    initial: _sellerInitials(leads[index].buyerDisplayName),
                    title: leads[index].title,
                    location: _leadLocationLabel(leads[index]),
                    match: (leads[index].matchPercent ?? 0) > 0
                        ? '${leads[index].matchPercent}% Match'
                        : SellerLeadView.postedLabel(context, leads[index].publishedAt),
                    budget: _leadBudgetLabel(leads[index]),
                    onTap: onOpenLead == null ? onOpenLeads : () => onOpenLead!(SellerLeadView.fromProjection(leads[index])),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (leads.length > 1 && reasons.any((row) => row.isNotEmpty)) ...[
          SizedBox(height: metrics.spacing(6)),
          Text(
            'Matched on your declared categories and service area.',
            key: const Key('sellerHomeRecommendedBasis'),
            style: sellerText(metrics, 10.5, color: SellerUiColors.body),
          ),
        ],
      ],
    );
  }

  String _basisLabel(RecommendedLeadsBasis? basis) {
    if (basis == null) return 'your declared business details';
    final parts = <String>[
      if (basis.declaredCategoryLabels.isNotEmpty)
        basis.declaredCategoryLabels.join(', '),
      if ((basis.areaLabel ?? '').trim().isNotEmpty) basis.areaLabel!,
      if (basis.radiusMiles != null) '${basis.radiusMiles} mi radius',
    ];
    return parts.isEmpty ? 'your declared business details' : parts.join(' • ');
  }
}

String _sellerInitials(String displayName) {
  final parts = displayName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final single = parts.first;
    return (single.length >= 2 ? single.substring(0, 2) : single).toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

String _leadLocationLabel(SellerLeadProjection lead) {
  final area = lead.areaLabel ?? 'Area not shared';
  final distance = lead.distanceMiles;
  if (distance == null) return area;
  return '$area  •  ${distance.toStringAsFixed(1)} mi';
}

String _leadBudgetLabel(SellerLeadProjection lead) {
  final minimum = lead.budget.minimum;
  final maximum = lead.budget.maximum;
  if (minimum == null && maximum == null) return 'Budget not set';
  String format(int minor) {
    final major = minor ~/ 100;
    final cents = minor % 100;
    return cents == 0
        ? '\$$major'
        : '\$$major.${cents.toString().padLeft(2, '0')}';
  }

  if (minimum != null && maximum != null) {
    return 'Budget: ${format(minimum.minorUnits)} - ${format(maximum.minorUnits)}';
  }
  if (minimum != null) return 'Budget: from ${format(minimum.minorUnits)}';
  return 'Budget: up to ${format(maximum!.minorUnits)}';
}

class _SellerHero extends StatelessWidget {
  const _SellerHero({
    this.realName,
    this.avatarMediaId,
    this.plan,
    this.accountHealth,
    this.serviceAreaSaved = false,
    this.accountHealthLoading = false,
    this.accountHealthError,
    this.onRefreshAccountHealth,
    this.onOpenVerification,
    this.onAppealRestriction,
  });

  final String? realName;
  final String? avatarMediaId;
  final PlanCode? plan;
  final SellerAccountHealthView? accountHealth;
  final bool serviceAreaSaved;
  final bool accountHealthLoading;
  final String? accountHealthError;
  final VoidCallback? onRefreshAccountHealth;
  final VoidCallback? onOpenVerification;
  final ValueChanged<SellerHealthRestriction>? onAppealRestriction;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final name = realName?.trim() ?? 'Alex';
    final portraitSize=realName==null ? metrics.artSize(62) : (metrics.availableWidth*0.155).clamp(48.0,62.0);
    final heroSize=realName==null ? metrics.artSize(104) : (metrics.availableWidth*0.20).clamp(62.0,90.0);
    final nameHeading = Text(
      name.isEmpty ? 'Seller' : name,
      key: const Key('sellerHomeName'),
      maxLines: realName!=null || metrics.accessibilityReflow ? null : 1,
      style: sellerText(metrics, 17, weight: FontWeight.w800),
    );
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        realName!=null || metrics.accessibilityReflow
            ? nameHeading
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: nameHeading,
              ),
        SizedBox(height: metrics.geometry(3)),
        Wrap(
          spacing: metrics.geometry(6),
          runSpacing: metrics.geometry(2),
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Account health',
              style: sellerText(metrics, 11.5, color: SellerUiColors.body),
            ),
            if (plan == PlanCode.pro || plan == PlanCode.elite)
              _SellerHomePlanBadge(key: ValueKey(plan), elite: plan == PlanCode.elite),
          ],
        ),
        SizedBox(height: metrics.geometry(2)),
        if (realName==null) const _AccountHealthBar()
        else _AccountHealthSlot(
          health:accountHealth,serviceAreaSaved:serviceAreaSaved,loading:accountHealthLoading,error:accountHealthError,
          onRetry:onRefreshAccountHealth,onOpenVerification:onOpenVerification,
          onAppealRestriction:onAppealRestriction,
        ),
      ],
    );
    final portrait = ClipOval(
      key:const Key('sellerHomeAvatar'),
      child: realName!=null ? (avatarMediaId?.isNotEmpty==true
        ? PrivateRemoteImage(id:avatarMediaId!,size:portraitSize,dashboardThumbnail:true)
        : Container(width:portraitSize,height:portraitSize,
            color:HocalistPalette.surface(context,SellerUiColors.lavender),
            alignment:Alignment.center,child:Text(_sellerInitials(name),style:sellerText(metrics,24,weight:FontWeight.w800)))) : Image.asset(
        SellerAssets.homeAvatar,
        width: portraitSize,
        height: portraitSize,
        fit: BoxFit.cover,
        semanticLabel: 'Alex seller portrait',
      ),
    );
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(Theme.of(context).brightness == Brightness.dark ? 20 : 0),
      child: Image.asset(
      SellerAssets.homeHero,
      width: heroSize,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      ),
    );
    if (metrics.accessibilityReflow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [portrait, art],
          ),
          SizedBox(height: metrics.spacing(10)),
          copy,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        portrait,
        SizedBox(width: metrics.spacing(10)),
        Expanded(child: copy),
        SizedBox(width: metrics.geometry(4)),
        art,
      ],
    );
  }
}

class _SellerHomePlanBadge extends StatelessWidget {
  const _SellerHomePlanBadge({required this.elite, super.key});

  final bool elite;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final radius = metrics.geometry(20);
    return _SellerShimmer(
      key: const Key('sellerHomePlanShimmer'),
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          color: elite
              ? const Color(0xfff3c451)
              : MarketplaceColors.of(context, surface: MarketplaceSurface.meetup)
                  .primary,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.geometry(6),
            vertical: metrics.geometry(2),
          ),
          child: Text(
            elite ? 'Elite' : 'Pro',
            semanticsLabel: elite ? 'Elite Seller' : 'Pro Seller',
            style: sellerText(
              metrics,
              10,
              weight: FontWeight.w800,
              color: elite ? const Color(0xff362502) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _RealSellerHomeNotice extends StatelessWidget {
  const _RealSellerHomeNotice(this.message, {this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return Container(
      padding: EdgeInsets.all(metrics.spacing(14)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, SellerUiColors.white),
        border: Border.all(
          color: HocalistPalette.border(context, SellerUiColors.line),
        ),
        borderRadius: BorderRadius.circular(metrics.geometry(11)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: sellerText(metrics, 12)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Account health slot. When the trust projection is available it shows the
/// manual review state and recorded restriction reasons with the appeal path;
/// otherwise it keeps the placeholder. Verification and conduct are shown
/// together while each retains its own meaning.
class _AccountHealthSlot extends StatefulWidget {
  const _AccountHealthSlot({
    this.health,
    this.serviceAreaSaved = false,
    this.loading = false,
    this.error,
    this.onRetry,
    this.onOpenVerification,
    this.onAppealRestriction,
  });

  final SellerAccountHealthView? health;
  final bool serviceAreaSaved;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onOpenVerification;
  final ValueChanged<SellerHealthRestriction>? onAppealRestriction;

  @override
  State<_AccountHealthSlot> createState() => _AccountHealthSlotState();
}

class _AccountHealthSlotState extends State<_AccountHealthSlot> {
  final _sheetRevision = ValueNotifier<int>(0);
  SellerAccountHealthView? get health => widget.health;
  bool get loading => widget.loading;
  String? get error => widget.error;
  VoidCallback? get onRetry => widget.onRetry;
  VoidCallback? get onOpenVerification => widget.onOpenVerification;
  ValueChanged<SellerHealthRestriction>? get onAppealRestriction =>
      widget.onAppealRestriction;

  @override
  void didUpdateWidget(covariant _AccountHealthSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sheetRevision.value++;
    });
  }

  @override
  void dispose() {
    _sheetRevision.dispose();
    super.dispose();
  }

  String get _headline {
    if (loading) return 'Checking account health…';
    if (error != null) return 'Account health could not be loaded';
    final value = health;
    if (value == null) return 'Not available yet';
    if (value.hasActiveRestriction) return _restrictionHeadline(value);
    return switch (value.reviewStatus) {
      'approved' => 'Identity review approved',
      'pending' => 'Review in progress',
      'rejected' => 'Review declined · appeal available',
      _ => 'No review submitted',
    };
  }

  String _restrictionHeadline(SellerAccountHealthView value) =>
      value.restrictions.any((restriction) => restriction.appealStatus == 'submitted')
          ? 'Restricted · Appeal pending'
          : 'Restricted · review required';

  IconData get _icon {
    final value = health;
    if (value == null) return Icons.info_outline;
    if (value.hasActiveRestriction) return Icons.report_gmailerrorred_outlined;
    return switch (value.reviewStatus) {
      'approved' => Icons.verified_outlined,
      'pending' => Icons.hourglass_top_outlined,
      'rejected' => Icons.error_outline,
      _ => Icons.info_outline,
    };
  }

  Future<void> _showDetail(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: HocalistMotion.sheetStyle(context),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: HocalistPalette.surface(context, Colors.transparent),
      barrierColor: const Color(0x990B1231),
      builder: (sheetContext) => ValueListenableBuilder<int>(
        valueListenable: _sheetRevision,
        builder: (context, _, _) {
          final value = health;
          return SellerModalSheet(
            key: const Key('sellerAccountHealthSheet'),
            icon: Icons.monitor_heart_outlined,
            title: 'Account health',
            subtitle: 'Manual review status and recorded decisions.',
            onClose: () => Navigator.of(sheetContext).pop(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loading)
                  const SellerProgressStrip(label: 'Checking your account…'),
                if (error != null || value == null) ...[
                  SellerStateNotice(
                    key: const Key('sellerAccountHealthNotice'),
                    icon: error != null
                        ? Icons.error_outline
                        : Icons.info_outline,
                    title: error != null
                        ? 'Account health could not be loaded'
                        : loading
                        ? 'Checking account health…'
                        : 'Not available yet',
                    body:
                        error ??
                        (loading
                            ? 'Your verification and review status will appear here.'
                            : 'Account review is currently unavailable.'),
                    tone: error != null
                        ? SellerNoticeTone.error
                        : SellerNoticeTone.brand,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Hocalist reviews verification evidence and account reports '
                    'manually. A single report never changes your status '
                    'automatically. This indicator shows the review state, the '
                    'recorded reason for any restriction and the appeal path.',
                    style: sellerText(
                      metrics,
                      12,
                      color: SellerUiColors.body,
                      height: 1.4,
                    ),
                  ),
                ],
                if (value != null) ...[
                  SellerStateNotice(
                    icon: _icon,
                    title: _headline,
                    body: value.hasActiveRestriction
                        ? 'Read the recorded decision below. You can appeal a decision that has no appeal yet.'
                        : 'Your contact verification and evidence review are separate. Each status below comes from your account record.',
                    tone: value.hasActiveRestriction
                        ? SellerNoticeTone.error
                        : SellerNoticeTone.brand,
                  ),
                  if (value.conductScore case final score?) ...[
                    const SizedBox(height: 10),
                    SellerStateNotice(
                      icon: Icons.fact_check_outlined,
                      title: 'Conduct score · $score/100',
                      body: value.confirmedIncidents == 0
                          ? 'No confirmed conduct violations in the past six months.'
                          : '${value.confirmedIncidents} confirmed ${value.confirmedIncidents == 1 ? 'incident' : 'incidents'} in the past six months. Only recorded findings affect this score.',
                    ),
                  ],
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = (constraints.maxWidth - 10) / 2;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: width,
                            child: HocalistStatusFact(
                              seller: true,
                              icon: Icons.alternate_email_rounded,
                              label:
                                  'Email ${value.emailVerified ? 'verified' : 'not verified'}',
                              confirmed: value.emailVerified,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: width,
                            child: HocalistStatusFact(
                              seller: true,
                              icon: Icons.phone_outlined,
                              label:
                                  'Phone ${value.phoneVerified ? 'verified' : 'not verified'}',
                              confirmed: value.phoneVerified,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: HocalistStatusFact(
                        seller: true, icon: Icons.location_on_outlined,
                        label: widget.serviceAreaSaved ? 'Service area saved' : 'Service area not saved',
                        confirmed: widget.serviceAreaSaved,
                      )),
                      const SizedBox(width: 10),
                      Expanded(child: HocalistStatusFact(
                        seller: true, icon: Icons.badge_outlined,
                        label: switch (value.reviewStatus) {
                          'approved' => 'Identity approved',
                          'pending' => 'Identity under review',
                          'rejected' => 'Identity not approved',
                          _ => 'Identity not submitted',
                        },
                        confirmed: value.reviewStatus == 'approved',
                      )),
                    ],
                  ),
                  if (value.restrictions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (final restriction in value.restrictions) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: HocalistPalette.surface(
                            context,
                            SellerUiColors.white,
                          ),
                          border: Border.all(
                            color: HocalistPalette.border(
                              context,
                              SellerUiColors.line,
                            ),
                          ),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${restriction.scope} restriction',
                              style: sellerText(
                                metrics,
                                12,
                                weight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              restriction.reason,
                              style: sellerText(
                                metrics,
                                11.5,
                                color: SellerUiColors.body,
                                height: 1.35,
                              ),
                            ),
                            if (restriction.appealStatus != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Appeal: ${restriction.appealStatus}',
                                  style: sellerText(
                                    metrics,
                                    11,
                                    color: SellerUiColors.body,
                                  ),
                                ),
                              )
                            else if (onAppealRestriction != null)
                              TextButton(
                                key: Key(
                                  'sellerAccountAppeal${restriction.id}',
                                ),
                                onPressed: () {
                                  Navigator.of(sheetContext).pop();
                                  onAppealRestriction!(restriction);
                                },
                                child: const Text('Appeal this decision'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                  if (onOpenVerification != null) ...[
                    const SizedBox(height: 4),
                    SellerPrimaryButton(
                      key: const Key('sellerAccountVerificationAction'),
                      label: 'Manage verification evidence',
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        onOpenVerification!();
                      },
                    ),
                  ],
                ],
                if (onRetry != null) ...[
                  const SizedBox(height: 12),
                  PullRefreshAction(
                    key: const Key('sellerAccountHealthRefresh'),
                    onRefresh: loading ? null : onRetry,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final value = health;
    final score = value?.conductScore;
    final completed = value == null || !value.loaded
        ? null
        : (value.emailVerified ? 1 : 0) +
              (value.phoneVerified ? 1 : 0) +
              (value.reviewStatus == 'approved' ? 1 : 0) +
              (widget.serviceAreaSaved ? 1 : 0);
    final unavailableLabel = loading
        ? 'Checking account health…'
        : error != null
        ? 'Could not load · Tap to retry'
        : 'Not available yet';
    return Semantics(
      label: score != null ? 'Conduct score $score of 100. $completed of 4 verification steps complete.' : completed == null
          ? unavailableLabel
          : '$completed of 4 verification steps complete',
      child: Material(
        color: HocalistPalette.surface(context, Colors.transparent),
        child: InkWell(
          key: const Key('sellerAccountHealth'),
          onTap: () => _showDetail(context),
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              end: metrics.spacing(8),
              bottom: metrics.spacing(8),
            ),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (score == null)
                _AccountHealthBar(
                  steps: [value?.emailVerified == true && value?.loaded == true, value?.phoneVerified == true && value?.loaded == true, value?.reviewStatus == 'approved' && value?.loaded == true, widget.serviceAreaSaved && value?.loaded == true],
                )
              else ...[
                Text(value!.hasActiveRestriction ? 'Conduct score · $score/100'
                    : '${score == 100 ? 'Good standing' : 'Needs attention'} · $score/100',
                  style: sellerText(ApprovedReplicaScope.of(context), 11, weight: FontWeight.w800)),
                SizedBox(height: metrics.geometry(3)),
                LinearProgressIndicator(
                  value: score / 100,
                  backgroundColor: HocalistPalette.surface(context, SellerUiColors.line),
                  color: value.hasActiveRestriction ? SellerUiColors.red : score == 100 ? SellerUiColors.green : SellerUiColors.amber,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
              if (completed != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '$completed of 4 verification steps complete · View steps',
                    style: sellerText(
                      ApprovedReplicaScope.of(context),
                      11,
                      color: SellerUiColors.body,
                    ),
                  ),
                ),
              if (value?.hasActiveRestriction == true)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _restrictionHeadline(value!),
                    style: sellerText(
                      ApprovedReplicaScope.of(context),
                      11,
                      weight: FontWeight.w800,
                      color: const Color(0xFFB42318),
                    ),
                  ),
                ),
              if (completed == null)
                Text(
                  unavailableLabel,
                  style: sellerText(
                    ApprovedReplicaScope.of(context),
                    10,
                    color: SellerUiColors.body,
                  ),
                ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Seller-role empty card used when an approved section has no records.
class _SellerHomeEmptyCard extends StatelessWidget {
  const _SellerHomeEmptyCard({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return HocalistEntrance(
      child: HocalistPressFeedback(
        child: Container(
          padding: EdgeInsets.all(metrics.spacing(14)),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, SellerUiColors.white),
            border: Border.all(
              color: HocalistPalette.border(context, SellerUiColors.line),
            ),
            borderRadius: BorderRadius.circular(metrics.geometry(11)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    size: metrics.artSize(28),
                    color: HocalistPalette.text(
                      context,
                      SellerUiColors.primaryBright,
                    ),
                  ),
                  SizedBox(width: metrics.geometry(9)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: sellerText(
                            metrics,
                            13,
                            weight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: metrics.geometry(3)),
                        Text(
                          body,
                          style: sellerText(
                            metrics,
                            11.5,
                            color: SellerUiColors.body,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (actionLabel != null && onAction != null) ...[
                SizedBox(height: metrics.geometry(8)),
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: HocalistPalette.text(
                      context,
                      SellerUiColors.primaryBright,
                    ),
                    backgroundColor: HocalistPalette.surface(
                      context,
                      SellerUiColors.lavender,
                    ),
                    minimumSize: Size(0, metrics.geometry(34)),
                    padding: EdgeInsets.symmetric(
                      horizontal: metrics.geometry(10),
                      vertical: metrics.geometry(4),
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    actionLabel!,
                    style: sellerText(
                      metrics,
                      11,
                      weight: FontWeight.w700,
                      color: SellerUiColors.primaryBright,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Real recent leads rendered with the approved recent-lead row geometry.
class _RealRecentLeadsCard extends StatelessWidget {
  const _RealRecentLeadsCard({required this.leads, required this.offers, required this.onTap, this.onOpenOffer});

  final List<Offer> offers;
  final ValueChanged<Offer>? onOpenOffer;

  final List<SellerLeadView> leads;
  final ValueChanged<SellerLeadView> onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final byRequest = <String, Offer>{};
    for (final offer in offers) {
      final previous = byRequest[offer.requestId];
      if (previous == null || offer.stamp.createdAt.isAfter(previous.stamp.createdAt)) {
        byRequest[offer.requestId] = offer;
      }
    }
    return Container(
      key: const Key('sellerHomeRealRecentLeads'),
      padding: EdgeInsets.symmetric(horizontal: metrics.geometry(11)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, SellerUiColors.white),
        border: Border.all(
          color: HocalistPalette.border(context, SellerUiColors.line),
        ),
        borderRadius: BorderRadius.circular(metrics.geometry(11)),
        boxShadow: const [BoxShadow(color: Color(0x080A0D38), blurRadius: 14)],
      ),
      child: Column(
        children: [
          for (var index = 0; index < leads.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: SellerUiColors.line),
            _realRow(leads[index], byRequest[leads[index].requestId]),
          ],
        ],
      ),
    );
  }

  Widget _realRow(SellerLeadView lead, Offer? offer) {
    final (label, ink, surface) = switch (offer?.status) {
      OfferStatus.submitted => ('Pending', SellerUiColors.amber, SellerUiColors.amberSurface),
      OfferStatus.selected => ('Offer Accepted', SellerUiColors.green, SellerUiColors.greenSurface),
      OfferStatus.completed => ('Completed', SellerUiColors.green, SellerUiColors.greenSurface),
      OfferStatus.declined => ('Declined', SellerUiColors.red, SellerUiColors.redSurface),
      OfferStatus.cancelled => ('Cancelled', SellerUiColors.red, SellerUiColors.redSurface),
      OfferStatus.withdrawn => ('Withdrawn', SellerUiColors.body, SellerUiColors.lavender),
      OfferStatus.expired => ('Expired', SellerUiColors.body, SellerUiColors.lavender),
      null => ('', SellerUiColors.body, SellerUiColors.lavender),
    };
    return _RecentLeadRow(
      initialColor: SellerUiColors.primaryBright,
      data: (
        lead.initials,
        lead.request, lead.city, lead.budget, label,
        offer == null ? '' : _offerAge(offer.stamp.updatedAt),
        ink, surface, const Color(0xFFF2EFFF),
      ),
      onTap: () {
        if (offer != null && onOpenOffer != null) {
          onOpenOffer!(offer);
        } else {
          onTap(lead);
        }
      },
    );
  }

  String _offerAge(DateTime updatedAt) {
    final age = DateTime.now().toUtc().difference(updatedAt);
    if (age.inMinutes < 1) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes}m ago';
    if (age.inDays < 1) return '${age.inHours}h ago';
    return '${age.inDays}d ago';
  }
}

class _AccountHealthBar extends StatelessWidget {
  const _AccountHealthBar({this.steps = const [false, false, false, false]});

  final List<bool> steps;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    const colors = [
      SellerUiColors.red, SellerUiColors.red, SellerUiColors.red,
      SellerUiColors.amber, SellerUiColors.amber,
      Color(0xFFE4D700), Color(0xFFE4D700),
      Color(0xFF82D51B), Color(0xFF82D51B), Color(0xFF82D51B),
      SellerUiColors.green, SellerUiColors.green, SellerUiColors.green,
      SellerUiColors.green, SellerUiColors.green, SellerUiColors.green, SellerUiColors.green,
    ];
    final filled = (steps.where((step) => step).length / 4 * colors.length).ceil();
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  for (var index = 0; index < colors.length; index++)
                    Expanded(
                      child: AnimatedContainer(
                        key: ValueKey('sellerVerificationStep-$index-${index < filled ? "complete" : "incomplete"}'),
                        duration: HocalistMotion.duration(context, 350),
                        height: metrics.geometry(8),
                        margin: EdgeInsets.only(right: metrics.geometry(2)),
                        decoration: BoxDecoration(
                          color: HocalistPalette.surface(
                            context,
                            index < filled
                                ? colors[index]
                                : const Color(0xFFE8E9F3),
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: metrics.geometry(7)),
            Icon(
              Icons.info_outline,
              size: metrics.geometry(18),
              color: HocalistPalette.text(context, SellerUiColors.ink),
            ),
          ],
        );
      },
    );
  }
}

class _SellerMetricCard extends StatelessWidget {
  const _SellerMetricCard({
    required this.title,
    required this.value,
    required this.asset,
    required this.valueColor,
    required this.onTap,
    this.periodLabel = 'This month',
    this.actionLabel = 'View all leads',
  });

  final String title;
  final String value;
  final String asset;
  final Color valueColor;
  final VoidCallback onTap;
  final String? periodLabel;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return HocalistEntrance(
      child: HocalistPressFeedback(
        child: Container(
          constraints: BoxConstraints(minHeight: metrics.geometry(130)),
          padding: EdgeInsets.all(metrics.geometry(13)),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, SellerUiColors.white),
            border: Border.all(
              color: HocalistPalette.border(context, SellerUiColors.line),
            ),
            borderRadius: BorderRadius.circular(metrics.geometry(11)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0A0D38),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: metrics.accessibilityReflow ? null : 1,
                      overflow: metrics.accessibilityReflow
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                      style: sellerText(metrics, 12.5, weight: FontWeight.w700),
                    ),
                  ),
                  Icon(
                    Icons.info_outline,
                    size: metrics.geometry(16),
                    color: HocalistPalette.text(context, SellerUiColors.muted),
                  ),
                ],
              ),
              SizedBox(height: metrics.geometry(5)),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value,
                          style: sellerText(
                            metrics,
                            24,
                            weight: FontWeight.w800,
                            color: valueColor,
                          ),
                        ),
                        if (periodLabel != null)
                          Text(
                            periodLabel!,
                            style: sellerText(
                              metrics,
                              11,
                              color: SellerUiColors.body,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ClipOval(
                    child: FractionalTranslation(
                      // Center the original artwork's horizontally offset badge.
                      translation: Offset(
                        asset == SellerAssets.homeDeals ? -9 / 109 * 1.24 : 0,
                        0,
                      ),
                      child: Transform.scale(
                        scale: asset == SellerAssets.homeDeals ? 1.24 : 1,
                        child: Image.asset(
                          asset,
                          width: metrics.artSize(48),
                          height: metrics.artSize(48),
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: metrics.geometry(8)),
              TextButton.icon(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: HocalistPalette.text(
                    context,
                    SellerUiColors.primaryBright,
                  ),
                  backgroundColor: HocalistPalette.surface(
                    context,
                    SellerUiColors.lavender,
                  ),
                  minimumSize: Size(0, metrics.geometry(32)),
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.geometry(8),
                    vertical: metrics.geometry(3),
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(metrics.geometry(8)),
                  ),
                ),
                label: Text(
                  actionLabel,
                  maxLines: metrics.accessibilityReflow ? null : 1,
                  style: sellerText(
                    metrics,
                    10.5,
                    weight: FontWeight.w700,
                    color: SellerUiColors.primaryBright,
                  ),
                ),
                iconAlignment: IconAlignment.end,
                icon: Icon(Icons.chevron_right, size: metrics.geometry(16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SellerShimmer extends StatefulWidget {
  const _SellerShimmer({required this.child, required this.radius, super.key});

  final Widget child;
  final double radius;

  @override
  State<_SellerShimmer> createState() => _SellerShimmerState();
}

class _SellerShimmerState extends State<_SellerShimmer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  Timer? _entrance;
  Timer? _followUp;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HocalistMotion.reduced(context)) {
      _entrance?.cancel();
      _followUp?.cancel();
      _shine.reset();
      _scheduled = false;
    } else if (!_scheduled) {
      _scheduled = true;
      _entrance = Timer(const Duration(milliseconds: 350), _playShine);
      _followUp = Timer(const Duration(seconds: 12), _playShine);
    }
  }

  void _playShine() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (mounted &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        ModalRoute.isCurrentOf(context) != false &&
        TickerMode.of(context) &&
        !HocalistMotion.reduced(context)) {
      _shine.forward(from: 0);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _shine.reset();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _entrance?.cancel();
    _followUp?.cancel();
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: HocalistMotion.reduced(context)
        ? null
        : _SellerShimmerPainter(_shine, widget.radius),
    child: widget.child,
  );
}

class _FindBuyersBanner extends StatelessWidget {
  const _FindBuyersBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return HocalistEntrance(
      child: HocalistPressFeedback(
        child: Container(
          key: const Key('seller-find-buyers'),
          constraints: BoxConstraints(minHeight: metrics.geometry(84)),
          padding: EdgeInsets.fromLTRB(
            metrics.geometry(17),
            metrics.geometry(13),
            metrics.geometry(7),
            metrics.geometry(13),
          ),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, const Color(0xFFF8F7FF)),
            border: Border.all(
              color: HocalistPalette.border(
                context,
                SellerUiColors.lavenderBorder,
              ),
            ),
            borderRadius: BorderRadius.circular(metrics.geometry(10)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Find more buyers',
                      style: sellerText(
                        metrics,
                        14,
                        weight: FontWeight.w800,
                        color: SellerUiColors.primaryBright,
                      ),
                    ),
                    SizedBox(height: metrics.geometry(5)),
                    Text(
                      'Browse new buyer requests\nand target more leads.',
                      style: sellerText(
                        metrics,
                        11,
                        color: SellerUiColors.body,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: metrics.geometry(8)),
              SizedBox(
                width: metrics.artSize(112),
                child: _SellerShimmer(
                  radius: hocalistAccessibilityVisualsOf(context)
                      .radiusOr(metrics.geometry(13)),
                  child: SellerPrimaryButton(
                    label: 'Browse requests',
                    onPressed: onTap,
                    fontSize: 10,
                    compact: true,
                    trailing: Icon(
                      Icons.chevron_right,
                      size: metrics.geometry(12),
                      color: HocalistPalette.text(context, SellerUiColors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SellerShimmerPainter extends CustomPainter {
  _SellerShimmerPainter(this.progress, this.radius) : super(repaint: progress);

  final Animation<double> progress;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress.value <= 0 || progress.value >= 1) return;
    final bounds = Offset.zero & size;
    final band = size.width * .24;
    final center = (size.width + 2 * band) * progress.value - band;
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [Colors.transparent, Color(0x42FFFFFF), Colors.transparent],
      ).createShader(Rect.fromLTWH(center - band, 0, band * 2, size.height));
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(bounds, Radius.circular(radius)));
    canvas.drawRect(bounds, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SellerShimmerPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.progress != progress;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.action,
    required this.onAction,
    this.subtitle,
    this.benefit,
  });

  final String title;
  final String? subtitle;
  final Widget? benefit;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: sellerText(metrics, 15, weight: FontWeight.w800),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: sellerText(metrics, 10.5, color: SellerUiColors.body),
                ),
              if (benefit != null) ...[
                const SizedBox(height: 4),
                benefit!,
              ],
            ],
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: HocalistPalette.text(
              context,
              SellerUiColors.primaryBright,
            ),
            padding: EdgeInsets.symmetric(horizontal: metrics.geometry(3)),
            minimumSize: Size(0, metrics.geometry(36)),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            action,
            style: sellerText(
              metrics,
              11.5,
              weight: FontWeight.w700,
              color: SellerUiColors.primaryBright,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentLeadsCard extends StatelessWidget {
  const _RecentLeadsCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    const leads = [
      (
        'HP',
        'iPad Air 5, 256GB',
        'Yonkers, NY  •  1.2 mi away',
        r'Budget: $500 - $700',
        'Offer Accepted',
        '12m ago',
        SellerUiColors.green,
        SellerUiColors.greenSurface,
        Color(0xFFF2EFFF),
      ),
      (
        'JM',
        'PS5 Console',
        'Brooklyn, NY  •  2.3 mi away',
        r'Budget: $450 - $550',
        'Pending',
        '25m ago',
        SellerUiColors.amber,
        SellerUiColors.amberSurface,
        Color(0xFFECF8EE),
      ),
      (
        'SL',
        'iPhone 15 Pro Max',
        'Staten Island, NY  •  5.7 mi away',
        r'Budget: $800 - $1,000',
        'Declined',
        '1h ago',
        SellerUiColors.red,
        SellerUiColors.redSurface,
        Color(0xFFFFEFE6),
      ),
    ];
    return Container(
      padding: EdgeInsets.symmetric(horizontal: metrics.geometry(11)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, SellerUiColors.white),
        border: Border.all(
          color: HocalistPalette.border(context, SellerUiColors.line),
        ),
        borderRadius: BorderRadius.circular(metrics.geometry(11)),
        boxShadow: const [BoxShadow(color: Color(0x080A0D38), blurRadius: 14)],
      ),
      child: Column(
        children: [
          for (var index = 0; index < leads.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: SellerUiColors.line),
            _RecentLeadRow(data: leads[index], onTap: onTap),
          ],
        ],
      ),
    );
  }
}

class _RecentLeadRow extends StatelessWidget {
  const _RecentLeadRow({required this.data, required this.onTap, this.initialColor});
  final Color? initialColor;

  final (String, String, String, String, String, String, Color, Color, Color)
  data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final (
      initials,
      title,
      location,
      budget,
      status,
      time,
      statusColor,
      statusSurface,
      avatarSurface,
    ) = data;
    return HocalistEntrance(
      child: HocalistPressFeedback(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: metrics.geometry(10)),
            child: Row(
              children: [
                Container(
                  width: metrics.geometry(42),
                  height: metrics.geometry(42),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: HocalistPalette.surface(context, avatarSurface),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initials,
                    style: sellerText(metrics, 17, color: initialColor ?? statusColor),
                  ),
                ),
                SizedBox(width: metrics.geometry(10)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: metrics.accessibilityReflow ? null : 1,
                        overflow: metrics.accessibilityReflow
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: sellerText(
                          metrics,
                          12.5,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (location.isNotEmpty) Text(
                        location,
                        maxLines: metrics.accessibilityReflow ? null : 1,
                        overflow: metrics.accessibilityReflow
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: sellerText(
                          metrics,
                          10.5,
                          color: SellerUiColors.body,
                        ),
                      ),
                      Text(
                        budget,
                        maxLines: metrics.accessibilityReflow ? null : 1,
                        overflow: metrics.accessibilityReflow
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: sellerText(
                          metrics,
                          10.5,
                          color: SellerUiColors.body,
                        ),
                      ),
                    ],
                  ),
                ),
                if (status.isNotEmpty) ...[
                SizedBox(width: metrics.geometry(5)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.geometry(7),
                        vertical: metrics.geometry(3),
                      ),
                      decoration: BoxDecoration(
                        color: HocalistPalette.surface(context, statusSurface),
                        borderRadius: BorderRadius.circular(
                          metrics.geometry(6),
                        ),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.circle, size: metrics.geometry(6),
                          color: HocalistPalette.text(context, statusColor)),
                        SizedBox(width: metrics.geometry(5)),
                        Text(status, style: sellerText(
                          metrics,
                          9.5,
                          color: statusColor,
                          weight: FontWeight.w600,
                        )),
                      ]),
                    ),
                    SizedBox(height: metrics.geometry(5)),
                    Text(
                      time,
                      style: sellerText(
                        metrics,
                        9.5,
                        color: SellerUiColors.body,
                      ),
                    ),
                  ],
                ),
                ],
                Icon(
                  Icons.chevron_right,
                  size: metrics.geometry(20),
                  color: HocalistPalette.text(context, SellerUiColors.body),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecommendedLeadCard extends StatelessWidget {
  const _RecommendedLeadCard({
    this.image,
    this.initial,
    required this.title,
    required this.location,
    required this.match,
    required this.budget,
    required this.onTap,
  });

  final String? image;

  /// Buyer initials variant used by real recommended leads. Supplied artwork is
  /// never substituted; real cards keep the approved geometry with the buyer
  /// initials circle instead of a prototype product photo.
  final String? initial;
  final String title;
  final String location;
  final String match;
  final String budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaScope.of(context);
    final photo = initial != null
        ? Container(
            width: metrics.artSize(36),
            height: metrics.artSize(36),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, Color(0xFFF2EFFF)),
              shape: BoxShape.circle,
            ),
            child: Text(
              initial!,
              style: sellerText(
                metrics,
                13,
                weight: FontWeight.w800,
                color: SellerUiColors.primaryBright,
              ),
            ),
          )
        : ClipOval(
            child: Image.asset(
              image!,
              width: metrics.artSize(36),
              height: metrics.artSize(36),
              fit: BoxFit.cover,
            ),
          );
    final titleText = Text(
      title,
      maxLines: metrics.accessibilityReflow ? null : 2,
      overflow: metrics.accessibilityReflow
          ? TextOverflow.visible
          : TextOverflow.ellipsis,
      style: sellerText(metrics, 10, weight: FontWeight.w700, height: 1.15),
    );
    final hotBadge = Container(
      margin: EdgeInsets.only(top: metrics.geometry(2)),
      padding: EdgeInsets.symmetric(
        horizontal: metrics.geometry(4),
        vertical: metrics.geometry(1),
      ),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, SellerUiColors.lavender),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: metrics.geometry(1),
        children: [
          Icon(
            Icons.local_fire_department_outlined,
            size: metrics.geometry(9),
            color: HocalistPalette.text(context, SellerUiColors.primaryBright),
          ),
          Text(
            'Hot',
            style: sellerText(
              metrics,
              8.5,
              color: SellerUiColors.primaryBright,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    return HocalistEntrance(
      child: HocalistPressFeedback(
        child: Container(
          constraints: BoxConstraints(minHeight: metrics.geometry(145)),
          padding: EdgeInsets.all(metrics.geometry(9)),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, SellerUiColors.white),
            border: Border.all(
              color: HocalistPalette.border(context, SellerUiColors.line),
            ),
            borderRadius: BorderRadius.circular(metrics.geometry(10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (metrics.accessibilityReflow) ...[
                photo,
                SizedBox(height: metrics.geometry(5)),
                titleText,
                if (initial == null) hotBadge,
              ] else
                Row(
                  children: [
                    photo,
                    SizedBox(width: metrics.geometry(6)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [titleText, if (initial == null) hotBadge],
                      ),
                    ),
                  ],
                ),
              SizedBox(height: metrics.geometry(8)),
              Text(
                location,
                maxLines: metrics.accessibilityReflow ? null : 1,
                overflow: metrics.accessibilityReflow
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                style: sellerText(metrics, 9.5, color: SellerUiColors.body),
              ),
              SizedBox(height: metrics.geometry(6)),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: metrics.geometry(5),
                  vertical: metrics.geometry(2),
                ),
                decoration: BoxDecoration(
                  color: HocalistPalette.surface(
                    context,
                    SellerUiColors.greenSurface,
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  match,
                  style: sellerText(
                    metrics,
                    9,
                    color: SellerUiColors.green,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(height: metrics.geometry(6)),
              Text(
                budget,
                maxLines: metrics.accessibilityReflow ? null : 1,
                overflow: metrics.accessibilityReflow
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                style: sellerText(metrics, 9.3, color: SellerUiColors.body),
              ),
              SizedBox(height: metrics.geometry(6)),
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.only(top: metrics.geometry(6)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Prepare offer',
                          maxLines: metrics.accessibilityReflow ? null : 1,
                          style: sellerText(
                            metrics,
                            10.5,
                            color: SellerUiColors.primaryBright,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: metrics.geometry(17),
                        color: HocalistPalette.text(
                          context,
                          SellerUiColors.primaryBright,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
