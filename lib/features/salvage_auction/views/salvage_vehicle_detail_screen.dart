import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../auction/widgets/auction_detail_blocks.dart';
import '../models/salvage_models.dart';
import '../services/salvage_actions.dart';
import '../services/salvage_api.dart';
import '../services/salvage_feed.dart';
import 'salvage_widgets.dart';

/// One salvage vehicle, laid out like the live auction vehicle page, with the salvage details.
/// Arguments: {'vehicle': SalvageVehicle} or {'vehicle_id': String}.
class SalvageVehicleDetailScreen extends StatefulWidget {
  final SalvageApi? api;
  final SalvageVehicle? vehicle;

  const SalvageVehicleDetailScreen({super.key, this.api, this.vehicle});

  @override
  State<SalvageVehicleDetailScreen> createState() =>
      _SalvageVehicleDetailScreenState();
}

class _SalvageVehicleDetailScreenState
    extends State<SalvageVehicleDetailScreen> {
  late final _actions = SalvageActions(widget.api ?? SalvageApi());
  late final String _vehicleId;

  /// A list of one: gets the same live refresh as the vehicle lists.
  late final SalvageFeed<SalvageVehicle> _feed;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments is Map ? Get.arguments as Map : const {};
    final given = widget.vehicle ?? args['vehicle'] as SalvageVehicle?;
    _vehicleId = given?.vehicleId ?? '${args['vehicle_id'] ?? ''}';
    _feed = SalvageFeed<SalvageVehicle>(
      idOf: (v) => v.vehicleId,
      fetch: (_) async => (
        items: [await _actions.api.vehicle(_vehicleId)],
        pagination: const SalvagePagination(),
      ),
      pollWhen: () =>
          mounted &&
          _feed.items.any((v) => v.isLive) &&
          (ModalRoute.of(context)?.isCurrent ?? true),
    );
    if (given != null) _feed.items = [given];
    _feed.load(silent: given != null);
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  void _showBidSheet(SalvageVehicle v) {
    final l = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BidAmountSheet(
        subtitle: '${v.name} · ${v.registrationNo}',
        minimumBid: v.nextBid,
        bidsLeft: v.bidsLeft,
        bidsReceived: v.bidderCount,
        bidsReceivedLabel: l.salvBidders,
        validate: (amount) => amount < v.nextBid
            ? appL10n.salvBidAtLeast(salvageRupees(v.nextBid))
            : null,
        // Why a bid was refused is shown by the action itself; the sheet then stays open.
        onSubmit: (amount) async =>
            (error: null, close: await _actions.placeBid(v, amount)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _feed,
    builder: (context, _) {
      final l = context.l10n;
      final v = _feed.items.firstOrNull;
      return AppLayout(
        title: l.placeBidTitle,
        subtitle: v == null ? null : '${l.auction_id}: ${v.auctionId}',
        showBack: true,
        body: _content(context, v),
      );
    },
  );

  Widget _content(BuildContext context, SalvageVehicle? v) {
    final l = context.l10n;
    if (_feed.loading) return const Center(child: CircularProgressIndicator());
    final err = _feed.error;
    // Past auctions (My Bids, My Wins) stay readable without the salvage add-on.
    if (err is SalvageApiException &&
        err.isAccessRequired &&
        (v == null || v.isLive || v.isUpcoming)) {
      return SalvageMessage.locked(context, onUnlocked: _feed.load);
    }
    if (v == null) {
      return SalvageMessage(
        icon: Icons.error_outline,
        message: err is SalvageApiException ? err.message : l.salvLoadFailed,
        actionLabel: l.retry,
        onAction: _feed.load,
      );
    }
    String or(String s) => s.isEmpty ? l.na : s;
    String two(int n) => '$n'.padLeft(2, '0');
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _feed.load(silent: true),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              children: [
                DetailPhotoHeader(
                  images: v.images,
                  endAt: v.endAtIso,
                  title: [
                    v.make,
                    v.model,
                  ].where((e) => e.isNotEmpty).join(' | '),
                  onShare: () => shareSalvageVehicle(v),
                ),
                _boxes(
                  DetailInfoBox(
                    icon: Icons.gavel_rounded,
                    label: l.auction_id,
                    value: or(v.auctionId),
                  ),
                  DetailInfoBox(
                    icon: Icons.shield_outlined,
                    label: l.salvInsurer,
                    value: or(v.insurerName),
                  ),
                ),
                SizedBox(height: 8.h),
                _boxes(
                  DetailInfoBox(
                    icon: Icons.app_registration_outlined,
                    label: l.registrationRto,
                    value: or(v.registeredRto),
                  ),
                  DetailInfoBox(
                    icon: Icons.badge_outlined,
                    label: l.regNumber,
                    value: or(v.registrationNo),
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                DetailSectionCard(
                  children: [
                    BidInfoRow(
                      label: l.your_bid,
                      value: _price(v.yourBid ?? 0),
                    ),
                    BidInfoRow(label: l.bids_left, value: two(v.bidsLeft)),
                    BidInfoRow(label: l.salvBidders, value: two(v.bidderCount)),
                    BidInfoRow(
                      label: l.availableBuyingLimit,
                      value: _price(v.availableBidLimit ?? 0),
                      isLast: true,
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.md),
                salvageReportBox(
                  v,
                  margin: EdgeInsets.only(bottom: AppSpacing.sm),
                ),
                DetailAccordion(
                  title: l.salvSalvageDetails,
                  icon: Icons.car_crash_outlined,
                  initiallyExpanded: true,
                  children: [
                    DetailRow(
                      icon: Icons.warning_amber_rounded,
                      label: l.salvLossType,
                      value: or(salvageLossLabel(l, v.lossType)),
                    ),
                    DetailRow(
                      icon: Icons.calendar_today_outlined,
                      label: l.salvAccidentDate,
                      value: or(salvageDay(v.accidentDate)),
                    ),
                    DetailRow(
                      icon: Icons.assignment_outlined,
                      label: l.salvRcStatus,
                      value: or(salvageRcLabel(l, v.rcStatus)),
                    ),
                    DetailRow(
                      icon: Icons.verified_outlined,
                      label: l.salvCertificate,
                      value: salvageYesNo(l, v.salvageCertificateAvailable),
                    ),
                    DetailRow(
                      icon: Icons.drive_eta_outlined,
                      label: l.salvDrivable,
                      value: salvageYesNo(l, v.isDrivable),
                    ),
                    DetailRow(
                      icon: Icons.receipt_long_outlined,
                      label: l.salvClaimNumber,
                      value: or(v.claimNumber),
                      isLast: v.damageDescription.isEmpty,
                    ),
                    if (v.damageDescription.isNotEmpty)
                      DetailRow(
                        icon: Icons.build_outlined,
                        label: l.salvDamage,
                        value: v.damageDescription,
                        isLast: true,
                      ),
                  ],
                ),
                SizedBox(height: AppSpacing.sm),
                DetailAccordion(
                  title: l.vehicleDetailsTitle,
                  children: [
                    for (final (icon, label, value) in [
                      (Icons.directions_car_outlined, l.makeAndModel, v.title),
                      (Icons.pin_outlined, l.chassis_no, v.chassisNo),
                      (Icons.settings_outlined, l.engine_no, v.engineNo),
                      (
                        Icons.local_gas_station_outlined,
                        l.fuel_type,
                        v.fuelType,
                      ),
                      (
                        Icons.swap_vert_circle_outlined,
                        l.transmission,
                        v.transmission,
                      ),
                      (Icons.palette_outlined, l.colour, v.colour),
                      (Icons.person_outline, l.owner, v.owner),
                      (
                        Icons.speed_outlined,
                        l.salvKms,
                        v.kilometers == null
                            ? ''
                            : formatIndianNumber(v.kilometers!),
                      ),
                      (
                        Icons.currency_rupee_rounded,
                        l.market_value,
                        v.marketValue == null
                            ? ''
                            : salvageRupees(v.marketValue),
                      ),
                      (Icons.notes_outlined, l.remarks, v.remarks),
                    ])
                      DetailRow(icon: icon, label: label, value: or(value)),
                    DetailSubHeader(
                      icon: Icons.warehouse_outlined,
                      title: l.salvYard,
                    ),
                    for (final (icon, label, value) in [
                      (Icons.home_work_outlined, l.yard_name, v.yardName),
                      (
                        Icons.location_on_outlined,
                        l.yard_location,
                        v.yardFullLocation,
                      ),
                      (
                        Icons.local_parking_rounded,
                        l.parking_charges,
                        v.parkingCharges,
                      ),
                      (
                        Icons.person_rounded,
                        l.contactName,
                        v.contactPersonName,
                      ),
                    ])
                      DetailRow(icon: icon, label: label, value: or(value)),
                    DetailRow(
                      icon: Icons.phone_outlined,
                      label: l.mobileNo,
                      value: or(v.contactPersonNumber),
                      isLast: true,
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: DetailBidBar(
            label: l.bidStartPrice,
            amount: _price(v.startPrice),
            buttonText: v.canBid
                ? l.bid_now
                : v.isUpcoming
                ? l.upcomingTab
                : salvageClosedLabel(l, v)!,
            onPressed: v.canBid ? () => _showBidSheet(v) : null,
          ),
        ),
      ],
    );
  }

  /// Written like the prices of the live auction page: ₹ 120,000.
  static String _price(num n) => '₹ ${NumberFormat('#,##0').format(n)}';

  Widget _boxes(Widget a, Widget b) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        Expanded(child: a),
        SizedBox(width: 8.w),
        Expanded(child: b),
      ],
    ),
  );
}
