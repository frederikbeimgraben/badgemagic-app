import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/qr_scan_screen.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/badge_slot_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/providers/saved_badge_provider.dart';
import 'package:badgemagic/view/widgets/badge_action_buttons.dart';
import 'package:badgemagic/view/widgets/save_badge_card.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/saved_badge_listview.dart';
import 'package:badgemagic/view/widgets/send_target.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';

class SaveBadgeScreen extends StatefulWidget {
  /// The tabs of the Library, which this screen is a part of.
  final PreferredSizeWidget? tabs;

  const SaveBadgeScreen({super.key, this.tabs});

  @override
  State<SaveBadgeScreen> createState() => _SaveBadgeScreenState();
}

class _SaveBadgeScreenState extends State<SaveBadgeScreen> {
  ToastUtils toastUtils = ToastUtils();
  FileHelper fileHelper = FileHelper();
  SavedBadgeProvider savedBadgeProvider = SavedBadgeProvider();

  @override
  void initState() {
    _setOrientation();
    super.initState();
  }

  void _setOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  void _showImportOptions(BuildContext context, AppLocalizations l10n) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.insert_drive_file),
                title: Text(l10n.importFromFile),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _importFromFile(l10n);
                },
              ),
              ListTile(
                leading: const Icon(Icons.qr_code_scanner),
                title: Text(l10n.scanQrCode),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _importFromQr(l10n);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _importFromFile(AppLocalizations l10n) async {
    final value = await fileHelper.importBadgeData(context);
    if (value) {
      toastUtils.showToast(l10n.badgeImportedSuccessfully);
      await fileHelper.getBadgeDataFiles();
      if (mounted) setState(() {});
    }
  }

  Future<void> _importFromQr(AppLocalizations l10n) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const QrScanScreen()),
    );
    if (result == null) return;
    final success = await fileHelper.importBadgeFromJson(result);
    if (success) {
      toastUtils.showToast(l10n.badgeImportedSuccessfully);
      await fileHelper.getBadgeDataFiles();
      if (mounted) setState(() {});
    } else {
      toastUtils.showToast(l10n.couldNotImportBadgeFromQr);
    }
  }

  Future<void> _deleteSelected(
      BuildContext context, BadgeSlotProvider slots) async {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteSelectedBadges),
        content: Text(l10n.deleteBadgesConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              l10n.delete,
              style: const TextStyle(color: colorError),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    final cache = context.read<InlineImageProvider>().savedBadgeCache;
    for (final badgeKey in slots.selectedBadges.toList()) {
      await fileHelper.deleteFile(badgeKey);
      cache.removeWhere((entry) => entry.key == badgeKey);
    }
    toastUtils.showToast(l10n.badgesDeletedSuccessfully);
    if (!mounted) return;
    slots.clearSelections();
    setState(() {});
  }

  /// Sends the selected badges as one set, in the order they were selected.
  Future<void> _sendSelected(BuildContext context, BadgeSlotProvider slots) {
    final cache = context.read<InlineImageProvider>().savedBadgeCache;
    final messages = [
      for (final badgeKey in slots.selectedBadges)
        Message.fromJson(cache
            .firstWhere((entry) => entry.key == badgeKey)
            .value['messages'][0]),
    ];
    while (messages.length < BadgeSlotProvider.maxSelectedBadges) {
      messages.add(Message(text: []));
    }
    return sendSavedBadge(context, Data(messages: messages).toJson());
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SavedBadgeProvider>.value(
          value: savedBadgeProvider,
        ),
        ChangeNotifierProvider(create: (_) => BadgeSlotProvider()),
      ],
      child: Consumer2<BadgeSlotProvider, InlineImageProvider>(
        builder: (context, slots, images, _) => PopScope(
          canPop: slots.selectedBadges.isEmpty && widget.tabs == null,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (slots.selectedBadges.isNotEmpty) {
              slots.clearSelections();
            } else {
              GetIt.instance<MainNavigation>().open(AppPage.create);
            }
          },
          child: _buildScreen(context, slots, images),
        ),
      ),
    );
  }

  Widget _buildScreen(BuildContext context, BadgeSlotProvider slots,
      InlineImageProvider images) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final selected = slots.selectedBadges.length;
    final isSelecting = selected > 0;
    return CommonScaffold(
      key: const Key(savedBadgeScreen),
      title: isSelecting ? l10n.badgesSelected(selected) : l10n.library,
      bottom: widget.tabs,
      leading: isSelecting
          ? CloseButton(
              color: drawerHeaderTitle, onPressed: slots.clearSelections)
          : null,
      actions: [
        if (isSelecting)
          IconButton(
            icon: const Icon(Icons.delete, color: drawerHeaderTitle),
            tooltip: l10n.deleteSelected,
            onPressed: () => _deleteSelected(context, slots),
          )
        else
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 8.w),
            child: TextButton(
              onPressed: () => _showImportOptions(context, l10n),
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.small.r),
                  side: const BorderSide(color: drawerHeaderTitle),
                ),
              ),
              child: Text(
                l10n.import,
                style: const TextStyle(color: drawerHeaderTitle),
              ),
            ),
          ),
      ],
      bottomNavigationBar: isSelecting
          ? SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
                child: BadgeActionButtons(
                  sendLabel: l10n.sendCount(selected),
                  onSend: () => _sendSelected(context, slots),
                ),
              ),
            )
          : null,
      body: images.savedBadgeCache.isEmpty
          ? _buildEmptyMessage(l10n)
          : Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 4.h, 8.w, 0),
                  child: const SendTargetLine(),
                ),
                Expanded(
                  child: BadgeListView(
                    badges: images.savedBadgeCache,
                    refreshBadgesCallback: (value) async {
                      images.savedBadgeCache.remove(value);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyMessage(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(left: 50.0.w),
            child: SvgPicture.asset(
              'assets/icons/empty_badge.svg',
              height: 200.h,
            ),
          ),
          SizedBox(height: 20.h),
          Text(
            l10n.noSavedBadges,
            style: TextStyle(color: colorOnSurface, fontSize: 20.sp),
          ),
          Text(
            l10n.noSavedBadgesMessage,
            style: TextStyle(color: colorOnSurface, fontSize: 14.sp),
          ),
        ],
      ),
    );
  }
}
