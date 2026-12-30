import 'dart:async';
import 'dart:math' as math;

import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/ng_command_state.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/storage/badge_loader_helper.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/globals.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/badge_effect/invert_led_effect.dart';
import 'package:badgemagic/badge_effect/marquee_effect.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/main.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart'
    hide modeValueMap, speedMap;
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/firmware_update_usb.dart';
import 'package:badgemagic/providers/firmware_flash_state.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/next_gen_provider.dart';
import 'package:badgemagic/providers/saved_badge_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/view/widgets/badge_action_buttons.dart';
import 'package:badgemagic/view/widgets/badge_clipart_picker.dart';
import 'package:badgemagic/view/widgets/send_target.dart';
import 'package:badgemagic/view/widgets/send_to_badge.dart';
import 'package:badgemagic/view/widgets/badge_control_tab_bar.dart';
import 'package:badgemagic/view/widgets/badge_control_tab_view.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:badgemagic/view/widgets/firmware_update_dialog.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/save_badge_dialog.dart';
import 'package:badgemagic/view/widgets/animated_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';
import '../providers/firmware_update_ble.dart';

import '../models/hardware_variant.dart';
import '../providers/usb_transfer_provider.dart';

class HomeScreen extends StatelessWidget {
  final String? savedBadgeFilename;

  const HomeScreen({super.key, this.savedBadgeFilename});

  @override
  Widget build(BuildContext context) {
    final editor = _BadgeEditor(savedBadgeFilename: savedBadgeFilename);
    if (savedBadgeFilename == null) return editor;

    // Saved badges have their own draft and preview for the life of this route.
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => InlineImageProvider.forEditor(
              context.read<InlineImageProvider>()),
        ),
        ChangeNotifierProvider(create: (_) => AnimationBadgeProvider()),
        ChangeNotifierProvider(
          create: (ctx) =>
              SpeedDialProvider(ctx.read<AnimationBadgeProvider>()),
        ),
      ],
      child: editor,
    );
  }
}

typedef _EditorSnapshot = ({
  String text,
  bool flash,
  bool marquee,
  bool invert,
  int speed,
  int? animation,
  String? font,
  BadgeTextSize textSize,
});

class _BadgeEditor extends StatefulWidget {
  final String? savedBadgeFilename;

  const _BadgeEditor({this.savedBadgeFilename});

  @override
  State<_BadgeEditor> createState() => _BadgeEditorState();
}

class _BadgeEditorState extends State<_BadgeEditor>
    with
        TickerProviderStateMixin,
        AutomaticKeepAliveClientMixin,
        WidgetsBindingObserver {
  static const double _badgePreviewMaxWidth = 560;

  late final TabController _tabController;
  late final AnimationBadgeProvider animationProvider;
  late final SpeedDialProvider speedDialProvider;
  final BadgeMessageProvider badgeData = BadgeMessageProvider();
  final ImageUtils imageUtils = ImageUtils();
  final sharedImages = GetIt.instance<InlineImageProvider>();
  final FontProvider _fontProvider = GetIt.instance<FontProvider>();

  /// Font and size of the other editors, while a saved badge uses its own.
  late final Map<String, String?> _outerBadgeStyle;

  /// Holds the text of this editor, unlike [sharedImages].
  late final InlineImageProvider _editorImages;
  late final TextEditingController inlineImageController;

  /// Read anew each time, because the editor outlives a change of language.
  AppLocalizations get l10n => GetIt.instance.get<LocalizationService>().l10n;

  final Converters _converters = Converters();
  final GlobalKey _textFieldKey = GlobalKey();

  String? _selectedGifPath;
  String previousText = '';
  String _cachedText = '';
  String errorVal = "";
  final FirmwareUpdateService _updateService = FirmwareUpdateService();

  static const _textKey = 'badge_text';
  static const _speedKey = 'badge_speed';
  static const _transitionKey = 'badge_transition';
  static const _effectsKey = 'badge_effects';
  static const _hiddenTextKey = 'badge_hidden_text';
  static const _hiddenMotionKey = 'badge_hidden_motion';

  /// State of the saved badge as last loaded, to notice unsaved changes.
  _EditorSnapshot? _savedSnapshot;

  final _isSaving = ValueNotifier(false);

  Timer? _debounceTimer;
  Timer? _saveTimer;
  Object? _lastDraft;

  static const _hardwareVariantKey = 'firmware_hardware_variant';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _outerBadgeStyle = _fontProvider.badgeStyle;
    _editorImages = context.read<InlineImageProvider>();
    inlineImageController = _editorImages.getController();
    inlineImageController.addListener(handleTextChange);
    _setPortraitOrientation();
    animationProvider = context.read<AnimationBadgeProvider>();
    speedDialProvider = context.read<SpeedDialProvider>();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _startImageCaching();
      if (!mounted) return;
      if (widget.savedBadgeFilename != null) {
        await _loadBadgeDataFromDisk(widget.savedBadgeFilename!);
        return;
      }
      await loadPreferences();

      final usbPrefs = await SharedPreferences.getInstance();
      if ((usbPrefs.getBool('usb_transfer_enabled') ?? false) && mounted) {
        await context.read<UsbTransferProvider>().startUsbMonitoring();
      }

      if (!mounted) return;
      sharedImages.setContext(context);

      inlineImageController.addListener(_debouncedSavePreferences);
      animationProvider.addListener(_debouncedSavePreferences);
      speedDialProvider.addListener(_debouncedSavePreferences);
    });
    _tabController = TabController(length: 4, vsync: this);

    // Once per start, not again for every saved badge.
    if (widget.savedBadgeFilename == null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _initiateFirmwareCheck());
    }
  }

  Future<void> _initiateFirmwareCheck() async {
    final prefs = await SharedPreferences.getInstance();
    final variant =
        HardwareVariantX.fromName(prefs.getString(_hardwareVariantKey));
    if (variant == null) return;
    final bool autoCheck = await autocheckFirmwareUpdates();
    if (!autoCheck) return;
    final flasher = WchUsbIspFlasher();
    final updateInfo = await flasher.checkForUpdates(variant);
    if (updateInfo == null) return;
    final String? version = updateInfo['version'] as String?;
    if (version == null) return;
    final bool shouldSkip =
        prefs.getBool('skip_firmware_version_$version') ?? false;

    if (mounted && !shouldSkip) {
      GetIt.instance<FirmwareFlashState>().setAvailableUpdate(updateInfo);
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return FirmwareUpdateDialog(
            releaseAssets: updateInfo['assets'] ?? [],
            service: _updateService,
            version: version,
            date: updateInfo['date'] as String? ?? '',
            downloadUrl: updateInfo['downloadUrl'] as String? ?? '',
            // The same rule as in the settings, where the update starts.
            offersBluetooth: updateInfo['hasOtaFirmware'] == true ||
                prefs.getBool('developer_mode') == true ||
                prefs.getBool('tester_ble_mode') == true,
          );
        },
      );
    }
  }

  Future<void> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();

    final text = prefs.getString(_textKey);
    final speed = prefs.getInt(_speedKey);
    final transition = prefs.getInt(_transitionKey);
    final effects = prefs.getStringList(_effectsKey);
    if (text != null) {
      inlineImageController.text = text;
    }
    final hiddenText = prefs.getString(_hiddenTextKey);
    _editorImages.hiddenText = hiddenText == null
        ? null
        : (text: hiddenText, motion: prefs.getInt(_hiddenMotionKey) ?? 0);
    if (speed != null) {
      speedDialProvider.setDialValue(speed);
    }
    if (transition != null) {
      animationProvider.setAnimationMode(animationMap[transition]);
    }
    if (!animationProvider.isSceneActive) {
      final hidden = _editorImages.hiddenText;
      if (hidden != null && inlineImageController.text.isEmpty) {
        _editorImages.restoreText();
        animationProvider.setAnimationMode(animationMap[hidden.motion]);
      }
      _editorImages.hiddenText = null;
    }
    if (effects != null) {
      animationProvider.removeEffect(effectMap[0]);
      animationProvider.removeEffect(effectMap[1]);
      animationProvider.removeEffect(effectMap[2]);
      for (final effect in effects) {
        switch (effect) {
          case 'invert':
            animationProvider.addEffect(effectMap[0]);
            break;
          case 'flash':
            animationProvider.addEffect(effectMap[1]);
            break;
          case 'marquee':
            animationProvider.addEffect(effectMap[2]);
            break;
        }
      }
    }
    animationProvider.badgeAnimation(
      inlineImageController.text,
      _converters,
      animationProvider.isEffectActive(InvertLEDEffect()),
    );
  }

  Future<void> savePreferences() async {
    // Collected before the first await, because the editor may be closing.
    var text = inlineImageController.text;
    var motion = animationProvider.getAnimationIndex() ?? 0;
    var hidden =
        animationProvider.isSceneActive ? _editorImages.hiddenText : null;
    if (hidden != null && animationProvider.isGifActive) {
      // GIFs are not stored, so the text comes back with the next start.
      (:text, :motion) = hidden;
      hidden = null;
    }
    final speed = speedDialProvider.getOuterValue();
    final effects = [
      if (animationProvider.isEffectActive(InvertLEDEffect())) 'invert',
      if (animationProvider.isEffectActive(FlashEffect())) 'flash',
      if (animationProvider.isEffectActive(MarqueeEffect())) 'marquee',
    ];

    final prefs = await SharedPreferences.getInstance();
    // The hidden text is stored first and removed last, so that it cannot get
    // lost if the app ends in between.
    if (hidden != null) {
      await prefs.setString(_hiddenTextKey, hidden.text);
      await prefs.setInt(_hiddenMotionKey, hidden.motion);
    }
    await prefs.setString(_textKey, text);
    await prefs.setInt(_speedKey, speed);
    await prefs.setInt(_transitionKey, motion);
    await prefs.setStringList(_effectsKey, effects);
    if (hidden == null) {
      await prefs.remove(_hiddenTextKey);
      await prefs.remove(_hiddenMotionKey);
    }
  }

  Future<void> _loadBadgeDataFromDisk(String badgeFilename) async {
    try {
      final (badgeText, badgeData, savedData) =
          await BadgeLoaderHelper.loadBadgeDataAndText(badgeFilename);
      if (!mounted) return;

      animationProvider.removeEffect(effectMap[0]);
      animationProvider.removeEffect(effectMap[1]);
      animationProvider.removeEffect(effectMap[2]);

      final message = badgeData.messages[0];
      if (message.flash) {
        animationProvider.addEffect(effectMap[1]);
      }
      if (message.marquee) {
        animationProvider.addEffect(effectMap[2]);
      }
      if (savedData != null &&
          savedData['messages'] is List &&
          (savedData['messages'] as List).isNotEmpty &&
          savedData['messages'][0]['invert'] == true) {
        animationProvider.addEffect(effectMap[0]);
      }

      _fontProvider.applyBadgeStyle(
          savedData?['messages'][0] as Map<String, dynamic>? ?? const {});
      inlineImageController.text = badgeText;
      int modeValue = BadgeLoaderHelper.parseAnimationMode(message.mode);
      animationProvider.setAnimationMode(animationMap[modeValue]);

      try {
        int speedDialValue = Speed.getIntValue(message.speed);
        speedDialProvider.setDialValue(speedDialValue);
      } catch (e) {
        speedDialProvider.setDialValue(1);
      }

      _savedSnapshot = _currentSnapshot();

      ToastUtils().showToast(
          "${l10n.editingBadge}: ${badgeFilename.substring(0, badgeFilename.length - 5)}");
    } catch (e, st) {
      debugPrint("Failed to load badge data: $e\n$st");
      if (!mounted) return;
      ToastUtils().showToast(l10n.failedToLoadBadgeData);
    }
  }

  _EditorSnapshot _currentSnapshot() => (
        text: inlineImageController.text,
        flash: animationProvider.isEffectActive(FlashEffect()),
        marquee: animationProvider.isEffectActive(MarqueeEffect()),
        invert: animationProvider.isEffectActive(InvertLEDEffect()),
        speed: speedDialProvider.getOuterValue(),
        animation: animationProvider.getAnimationIndex(),
        font: _fontProvider.selectedFont,
        textSize: _fontProvider.textSize,
      );

  bool get _hasUnsavedChanges =>
      _savedSnapshot != null && _savedSnapshot != _currentSnapshot();

  Future<void> _confirmLeavingEditor() async {
    if (_isSaving.value) return;
    final hasText = inlineImageController.text.trim().isNotEmpty;
    final canSave = hasText && !animationProvider.isSceneActive;
    final message = animationProvider.isSceneActive
        ? l10n.unsavedChangesSpecialAnimation
        : hasText
            ? l10n.unsavedChangesMessage
            : l10n.unsavedChangesNoText;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.unsavedChanges),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.discard),
          ),
          if (canSave)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.save),
            ),
        ],
      ),
    );
    if (save == null || !mounted) return;
    if (save) {
      await _handleSave();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  Future<void> _startImageCaching() async {
    if (!sharedImages.isCacheInitialized) {
      await sharedImages.generateImageCache();
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _isSaving.dispose();
    _debounceTimer?.cancel();
    _saveDraftNow();
    WidgetsBinding.instance.removeObserver(this);
    inlineImageController.removeListener(handleTextChange);
    inlineImageController.removeListener(_debouncedSavePreferences);
    if (widget.savedBadgeFilename != null) inlineImageController.dispose();
    animationProvider.removeListener(_debouncedSavePreferences);
    speedDialProvider.removeListener(_debouncedSavePreferences);
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      if (!animationProvider.isSceneActive &&
          inlineImageController.text.trim().isEmpty &&
          _cachedText.trim().isNotEmpty) {
        inlineImageController.text = _cachedText;
      }
      _cachedText = '';
      animationProvider.badgeAnimation(
        inlineImageController.text,
        _converters,
        animationProvider.isEffectActive(InvertLEDEffect()),
      );
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.paused) {
      _cachedText = inlineImageController.text;
      _saveDraftNow();
      animationProvider.stopAnimation();
    } else if (state == AppLifecycleState.inactive) {
      animationProvider.stopAnimation();
    }
  }

  Future<void> _handleGifSelected(String assetPath) async {
    if (_selectedGifPath == assetPath && animationProvider.isGifActive) {
      _stopScene();
      return;
    }
    try {
      final ByteData bytes = await rootBundle.load(assetPath);
      final frames = imageUtils.decodeGifFramesToBool(
        bytes.buffer.asUint8List(),
      );
      if (frames.isEmpty || !mounted) return;
      _hideTextForScene();
      animationProvider.playGif(frames);
      setState(() => _selectedGifPath = assetPath);
    } catch (e) {
      debugPrint('Failed to load GIF: $assetPath -> $e');
    }
  }

  void _handleSceneSelected(int index) {
    final scene = animationMap[index];
    if (animationProvider.isAnimationActive(scene)) {
      _stopScene();
      return;
    }
    _hideTextForScene();
    animationProvider.setAnimationMode(scene);
    setState(() => _selectedGifPath = null);
  }

  void _hideTextForScene() {
    // Another scene already hides the text.
    if (animationProvider.isSceneActive) return;
    _editorImages.hideText(motion: animationProvider.getAnimationIndex() ?? 0);
  }

  void _stopScene() {
    if (!_editorImages.restoreText()) animationProvider.stopAllAnimations();
    setState(() => _selectedGifPath = null);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    InlineImageProvider inlineImageProvider =
        Provider.of<InlineImageProvider>(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        inlineImageController,
        animationProvider,
        speedDialProvider,
        _fontProvider,
        _isSaving,
      ]),
      builder: (context, child) => PopScope(
        // The finished save closes the editor, so nothing else may do so.
        canPop: !_isSaving.value && !_hasUnsavedChanges,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            // Another page of the bottom bar may have refused to close.
            if (_hasUnsavedChanges) _confirmLeavingEditor();
          } else if (widget.savedBadgeFilename != null) {
            _fontProvider.applyBadgeStyle(_outerBadgeStyle);
          }
        },
        child: child!,
      ),
      child: _buildEditor(inlineImageProvider),
    );
  }

  Widget _buildEditor(InlineImageProvider inlineImageProvider) {
    return ValueListenableBuilder<Locale?>(
      valueListenable: appLocale,
      builder: (context, _, __) {
        return DefaultTabController(
          length: 4,
          child: CommonScaffold(
            title: widget.savedBadgeFilename == null
                ? l10n.appTitle
                : l10n.editBadge,
            scaffoldKey: const Key(homeScreenTitleKey),
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, layoutConstraints) {
                  final bool isPhone = layoutConstraints.maxWidth < 600;
                  // The controls of a connected badge take more space.
                  final isNgConnected =
                      context.select<AnimationBadgeProvider, bool>(
                          (provider) => provider.isNgConnected);
                  final canStream = context.select<BadgeScanProvider, bool>(
                      (settings) => settings.isStreamingEnabled);
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(10) / 10;
                  final minHeight = (!isNgConnected
                          ? 560
                          : canStream
                              ? 930
                              : 760) *
                      math.max(1, textScale);
                  final bool isHeightConstrained =
                      layoutConstraints.maxHeight < minHeight;

                  final badgePreview = Center(
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: _badgePreviewMaxWidth),
                      child: const AnimationBadge(),
                    ),
                  );
                  final textField = BadgeTextInputField(
                    key: _textFieldKey,
                    controller: inlineImageController,
                    onPrefixTap: () => showBadgeClipartPicker(
                      context,
                      anchorKey: _textFieldKey,
                    ),
                  );
                  final tabBar = BadgeControlTabBar(
                    controller: _tabController,
                  );
                  final tabView = BadgeControlTabView(
                    controller: _tabController,
                    onTextStyleChanged: () {
                      animationProvider.badgeAnimation(
                        inlineImageController.text,
                        _converters,
                        animationProvider.isEffectActive(InvertLEDEffect()),
                      );
                    },
                    onSceneSelected: _handleSceneSelected,
                    onSceneStopped: _stopScene,
                    onGifSelected: _handleGifSelected,
                    selectedGifPath: _selectedGifPath,
                  );
                  // Shown while a Next-Gen badge stays connected.
                  final connectedControls = Consumer<AnimationBadgeProvider>(
                      builder: (context, animationProvider, _) {
                    final device = animationProvider.ngDevice;
                    if (!animationProvider.isNgConnected || device == null) {
                      return const SizedBox.shrink();
                    }
                    final isStreamingFeatureEnabled =
                        context.watch<BadgeScanProvider>().isStreamingEnabled;

                    // Whether the badge confirmed the command.
                    Future<bool> sendNgCmd(List<int> cmd, String msg) async {
                      final state =
                          await NgCommandState(device: device, command: cmd)
                              .process();
                      debugPrint(msg);
                      return state is CompletedState && state.isSuccess;
                    }

                    return Card(
                        elevation: 8,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r)),
                        color: Colors.white,
                        child: Padding(
                          padding: EdgeInsets.all(12.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isStreamingFeatureEnabled)
                                Card(
                                  color: animationProvider.isStreaming
                                      ? colorPrimary.withOpacity(0.05)
                                      : Colors.grey[100],
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(10.r)),
                                  child: SwitchListTile(
                                    secondary: Icon(
                                      animationProvider.isStreaming
                                          ? Icons.live_tv
                                          : Icons.tv_off,
                                      color: animationProvider.isStreaming
                                          ? colorPrimary
                                          : mdGrey400,
                                    ),
                                    title: Text(
                                      l10n.liveMirroring,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    subtitle: Text(
                                      l10n.liveMirroringSubtitle,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                    value: animationProvider.isStreaming,
                                    activeColor: colorPrimary,
                                    onChanged: (bool value) async {
                                      if (value) {
                                        await animationProvider
                                            .startLiveStreaming();
                                      } else {
                                        await animationProvider
                                            .stopLiveStreaming();
                                      }
                                    },
                                  ),
                                ),
                              SizedBox(height: 8.h),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: l10n.powerOff,
                                          style: IconButton.styleFrom(
                                            backgroundColor: Colors.red[400],
                                            foregroundColor: Colors.white,
                                            padding: EdgeInsets.all(12.w),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        12.r)),
                                          ),
                                          onPressed: () async {
                                            await animationProvider
                                                .stopLiveStreaming();
                                            await sendNgCmd(
                                                NgCommand.powerOff(),
                                                "Power Off sent");
                                            await animationProvider
                                                .disconnectBadge();
                                          },
                                          icon: const Icon(
                                              Icons.power_settings_new),
                                        ),
                                        SizedBox(height: 4.h),
                                        Text(
                                          textAlign: TextAlign.center,
                                          l10n.powerOff,
                                          style: TextStyle(
                                              fontSize: 11.sp,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.red[400]),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: l10n.disconnect,
                                          style: IconButton.styleFrom(
                                            backgroundColor: mdGrey400,
                                            foregroundColor: Colors.black,
                                            padding: EdgeInsets.all(12.w),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        12.r)),
                                          ),
                                          onPressed: () async {
                                            await animationProvider
                                                .disconnectBadge();
                                            ToastUtils()
                                                .showToast(l10n.disconnected);
                                          },
                                          icon: const Icon(
                                              Icons.bluetooth_disabled),
                                        ),
                                        SizedBox(height: 4.h),
                                        Text(
                                          textAlign: TextAlign.center,
                                          l10n.disconnect,
                                          style: TextStyle(
                                              fontSize: 11.sp,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black87),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: l10n.renameBadge,
                                          style: IconButton.styleFrom(
                                            foregroundColor:
                                                animationProvider.isStreaming
                                                    ? Colors.red
                                                    : colorAccent,
                                            padding: EdgeInsets.all(12.w),
                                            side: BorderSide(
                                              color:
                                                  animationProvider.isStreaming
                                                      ? Colors.red
                                                      : colorAccent,
                                              width: 1.5.w,
                                            ),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        12.r)),
                                          ),
                                          onPressed: () =>
                                              _showMoreOptionsBottomSheet(
                                                  context, device, sendNgCmd),
                                          icon: const Icon(
                                              Icons.drive_file_rename_outline),
                                        ),
                                        SizedBox(height: 4.h),
                                        Text(
                                          textAlign: TextAlign.center,
                                          l10n.renameBadge,
                                          style: TextStyle(
                                            fontSize: 11.sp,
                                            fontWeight: FontWeight.w500,
                                            color: animationProvider.isStreaming
                                                ? Colors.red
                                                : colorAccent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8.h),
                              StatefulBuilder(
                                builder: (context, setSliderState) {
                                  return Row(
                                    children: [
                                      SizedBox(width: 8.w),
                                      Icon(Icons.wb_sunny,
                                          color: colorPrimary, size: 18.sp),
                                      SizedBox(width: 8.w),
                                      Expanded(
                                        child: Slider(
                                          value: animationProvider.ngBrightness
                                              .toDouble(),
                                          min: 0,
                                          max: 3,
                                          divisions: 3,
                                          activeColor: colorPrimary,
                                          onChanged: (double newValue) {
                                            setSliderState(() {
                                              animationProvider.setNgBrightness(
                                                  newValue.toInt());
                                            });
                                          },
                                          onChangeEnd: (double finalValue) =>
                                              sendNgCmd(
                                                  NgCommand.setBrightness(
                                                      finalValue.toInt()),
                                                  "Brightness updated"),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ));
                  });
                  final actionButtons = Consumer<AnimationBadgeProvider>(
                    builder: (context, animationProvider, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SendTargetLine(),
                        BadgeActionButtons(
                          onSave: animationProvider.isSceneActive
                              ? null
                              : _handleSave,
                          onSend: () =>
                              _sendToBadge(context, inlineImageProvider),
                        ),
                      ],
                    ),
                  );

                  final buttonBar = Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 12.h),
                    child: actionButtons,
                  );

                  final controls = Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: connectedControls,
                  );

                  if (isPhone && !isHeightConstrained) {
                    return Column(
                      children: [
                        badgePreview,
                        textField,
                        tabBar,
                        Expanded(child: tabView),
                        controls,
                        buttonBar,
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              badgePreview,
                              textField,
                              controls,
                              tabBar,
                              SizedBox(
                                height: (ScreenUtil().screenHeight * 0.33)
                                    .clamp(240.0, 380.0),
                                child: tabView,
                              ),
                            ],
                          ),
                        ),
                      ),
                      buttonBar,
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleSave() async {
    // A second tap would close one screen too many.
    if (_isSaving.value) return;
    _isSaving.value = true;
    try {
      await _saveBadge();
    } catch (e, st) {
      debugPrint('Failed to save badge: $e\n$st');
      ToastUtils().showToast(l10n.couldNotSaveBadge);
    } finally {
      if (mounted) _isSaving.value = false;
    }
  }

  Future<void> _saveBadge() async {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    if (inlineImageController.text.trim().isEmpty) {
      ToastUtils().showToast(l10n.pleaseEnterMessage);
      return;
    }

    if (widget.savedBadgeFilename != null) {
      SavedBadgeProvider savedBadgeProvider = SavedBadgeProvider();
      String baseFilename = widget.savedBadgeFilename!;
      if (baseFilename.endsWith('.json')) {
        baseFilename = baseFilename.substring(0, baseFilename.length - 5);
      }

      final saved = await savedBadgeProvider.updateBadgeData(
        baseFilename,
        inlineImageController.text,
        animationProvider.isEffectActive(FlashEffect()),
        animationProvider.isEffectActive(MarqueeEffect()),
        animationProvider.isEffectActive(InvertLEDEffect()),
        speedDialProvider.getOuterValue(),
        animationProvider.getAnimationIndex() ?? 1,
      );

      if (!saved) {
        ToastUtils().showToast(l10n.couldNotSaveBadge);
        return;
      }
      ToastUtils().showToast(l10n.badgeUpdatedSuccessfully);
      if (!mounted) return;
      Navigator.of(context).pop();
    } else {
      showDialog(
        context: context,
        builder: (context) {
          return SaveBadgeDialog(
            speed: speedDialProvider,
            animationProvider: animationProvider,
            textController: inlineImageController,
            isInverse: animationProvider.isEffectActive(InvertLEDEffect()),
          );
        },
      );
    }
  }

  Future<void> _sendToBadge(
      BuildContext context, InlineImageProvider inlineImageProvider) {
    final isAnimation = animationProvider.isGifActive ||
        (animationProvider.getAnimationIndex() ?? 0) >= 9;
    return sendToBadge(
      context,
      viaBluetooth: () => _transferViaBluetooth(context, inlineImageProvider),
      usbPayload: isAnimation ? _animationPayload : _textPayload,
      usbPayloadError: isAnimation
          ? l10n.couldNotGenerateAnimationData
          : l10n.pleaseEnterMessage,
    );
  }

  Future<CompletedState?> _transferViaBluetooth(
          BuildContext context, InlineImageProvider inlineImageProvider) =>
      animationProvider.handleAnimationTransfer(
        badgeData: badgeData,
        inlineImageProvider: inlineImageProvider,
        speedDialProvider: speedDialProvider,
        flash: animationProvider.isEffectActive(FlashEffect()),
        marquee: animationProvider.isEffectActive(MarqueeEffect()),
        invert: animationProvider.isEffectActive(InvertLEDEffect()),
        context: context,
      );

  Future<List<int>?> _animationPayload() => animationProvider
      .generateAnimationUsbPayload(speedDialProvider.getOuterValue());

  Future<List<int>?> _textPayload() => animationProvider.generateLegacyPayload(
        text: inlineImageController.text,
        flash: animationProvider.isEffectActive(FlashEffect()),
        marquee: animationProvider.isEffectActive(MarqueeEffect()),
        invert: animationProvider.isEffectActive(InvertLEDEffect()),
        speed: speedDialProvider.getOuterValue(),
        badgeData: badgeData,
      );

  void _debouncedSavePreferences() {
    // The animation also reports every frame, which must not delay the save.
    final draft = (
      _currentSnapshot(),
      _editorImages.hiddenText,
      animationProvider.isGifActive,
    );
    if (draft == _lastDraft) return;
    _lastDraft = draft;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), savePreferences);
  }

  /// Stores a waiting change at once, because the editor may be gone soon.
  void _saveDraftNow() {
    if (!(_saveTimer?.isActive ?? false)) return;
    _saveTimer!.cancel();
    savePreferences();
  }

  void _showMoreOptionsBottomSheet(BuildContext context, BleDevice device,
      Future<bool> Function(List<int>, String) sendCmd) {
    final animProvider =
        Provider.of<AnimationBadgeProvider>(context, listen: false);
    final badgeScanProvider =
        Provider.of<BadgeScanProvider>(context, listen: false);
    final TextEditingController nameController =
        TextEditingController(text: animProvider.ngDeviceName);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r))),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 16.w,
              right: 16.w,
              top: 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.renameBadge,
                  style:
                      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 16.h),
              Text.rich(
                TextSpan(
                  text: l10n.currentName,
                  style: TextStyle(fontSize: 11.sp, color: Colors.black),
                  children: [
                    TextSpan(
                      text: animProvider.ngDeviceName,
                      style: TextStyle(
                          fontSize: 11.sp,
                          color: Colors.red,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: nameController,
                maxLength: 20,
                decoration: InputDecoration(
                  labelText: l10n.renameBadge,
                ),
              ),
              SizedBox(height: 24.h),
              Center(
                child: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.7,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: colorPrimary,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r))),
                    onPressed: () async {
                      final newName = nameController.text.trim();
                      FocusScope.of(context).unfocus();

                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (BuildContext dialogContext) {
                          return PopScope(
                            canPop: false,
                            child: AlertDialog(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.r)),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(4.w),
                                    child: SizedBox(
                                      width: 40.w,
                                      height: 40.w,
                                      child: CircularProgressIndicator(
                                        color: colorPrimary,
                                        strokeWidth: 3.5.w,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 20.h),
                                  Text(
                                    l10n.savingAndRebooting,
                                    style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );

                      try {
                        if (newName.isNotEmpty &&
                            newName != animProvider.ngDeviceName) {
                          if (!await sendCmd(NgCommand.setBleName(newName),
                              l10n.nameApplied)) {
                            ToastUtils().showErrorToast(l10n.transferFailed);
                            return;
                          }
                          if (!await sendCmd(
                              NgCommand.saveCfg(), l10n.savedToFlash)) {
                            ToastUtils().showErrorToast(l10n.transferFailed);
                            return;
                          }
                          animProvider.setNgDeviceName(newName);
                          await sendCmd(NgCommand.powerOff(), l10n.turnOff);
                          await animProvider.disconnectBadge();

                          badgeScanProvider.addBadgeName(newName);
                          badgeScanProvider.renameTargetBadge(
                              device.deviceId, newName);
                        }
                      } catch (e) {
                        debugPrint("Error during save sequence: $e");
                      } finally {
                        if (context.mounted) {
                          Navigator.of(context, rootNavigator: true).pop();
                          Navigator.pop(context);
                        }
                      }
                    },
                    icon: const Icon(Icons.save),
                    label: Text(l10n.saveFlashAndReboot),
                  ),
                ),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        );
      },
    );
  }

  void handleTextChange() {
    if (inlineImageController.text.isNotEmpty &&
        animationProvider.isSceneActive) {
      final motion = _editorImages.hiddenText?.motion ?? 0;
      _editorImages.hiddenText = null;
      _selectedGifPath = null;
      animationProvider.setAnimationMode(animationMap[motion]);
    }

    if (animationProvider.isStreaming) {
      animationProvider.badgeAnimation(
        inlineImageController.text,
        _converters,
        animationProvider.isEffectActive(InvertLEDEffect()),
      );
      setState(() {});
      return;
    }

    if (animationProvider.isNgConnected) {
      _debounceTimer?.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
        await animationProvider.sendDirectLegacyUpdate(
          text: inlineImageController.text,
          badgeData: badgeData,
          flash: animationProvider.isEffectActive(FlashEffect()),
          marquee: animationProvider.isEffectActive(MarqueeEffect()),
          invert: animationProvider.isEffectActive(InvertLEDEffect()),
          speed: speedDialProvider.getOuterValue(),
        );
      });
    }

    final currentText = inlineImageController.text;

    if (currentText != previousText) {
      final selection = inlineImageController.selection;
      if (previousText.length > currentText.length) {
        final deletionIndex = selection.baseOffset;
        final regex = RegExp(r'<<\d+>>');
        final matches = regex.allMatches(previousText);

        bool placeholderDeleted = false;
        for (final match in matches) {
          if (deletionIndex > match.start && deletionIndex < match.end) {
            inlineImageController.text =
                previousText.replaceRange(match.start, match.end, '');
            inlineImageController.selection =
                TextSelection.collapsed(offset: match.start);
            placeholderDeleted = true;
            break;
          }
        }
        if (!placeholderDeleted) {
          previousText = inlineImageController.text;
        }
      } else {
        previousText = currentText;
      }

      animationProvider.badgeAnimation(
        inlineImageController.text,
        _converters,
        animationProvider.isEffectActive(InvertLEDEffect()),
      );

      setState(() {});
    }
  }

  @override
  bool get wantKeepAlive => true;
}
