// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/main.dart';
import 'package:badgemagic/view/widgets/app_links.dart';
import 'package:badgemagic/view/widgets/badge_picker.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/setting_option.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';
import 'package:url_launcher/url_launcher.dart';

import '../communication/connect_state.dart';
import '../models/hardware_variant.dart';
import '../others/byte_array_utils.dart';
import '../others/globals.dart';
import '../others/localization_service.dart';
import '../others/toast_utils.dart';
import '../providers/animation_badge_provider.dart';
import '../providers/badge_scan_provider.dart';
import '../providers/firmware_flash_state.dart';
import '../providers/firmware_update_usb.dart';
import '../providers/firmware_update_ble.dart';
import '../providers/usb_transfer_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  SettingsScreenState createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> {
  String selectedLanguage = 'en';
  final List<String> languages = ['en', 'hi', 'it', 'ru', 'bn'];

  late BadgeScanMode _scanMode;
  late List<TextEditingController> _controllers;
  final Set<TextEditingController> _selectedNames = {};
  bool _isStreamingEnabled = false;
  late SharedPreferences prefs;
  bool autoCheck = false;
  bool _initialized = false;
  final FirmwareUpdateService _updateService = FirmwareUpdateService();
  bool _isUsbTransferEnabled = false;
  AppLocalizations get l10n => GetIt.instance.get<LocalizationService>().l10n;
  bool _isSecureConnectionEnabled = false;
  bool _foregroundTaskInitialized = false;
  bool _testerBleMode = false;
  bool _developerMode = false;

  static const _testerBleModeKey = 'tester_ble_mode';
  static const _developerModeKey = 'developer_mode';

  final WchUsbIspFlasher _flasher = WchUsbIspFlasher();

  bool _isCheckingUpdate = false;
  String? _updateStatusMessage;

  /// Kept while other pages are open, unlike this screen.
  final _flash = GetIt.instance<FirmwareFlashState>();
  Map<String, dynamic>? get _availableUpdate => _flash.availableUpdate;
  final _updateKey = GlobalKey();

  HardwareVariant? _selectedHardwareVariant;

  static const _hardwareVariantKey = 'firmware_hardware_variant';

  @override
  void initState() {
    super.initState();
    _flash.addListener(_rebuild);
    _setOrientation();
    _loadSecureConnectionSetting();
    _loadUsbSetting();
    _loadDeveloperSettings();
    _loadHardwareVariant();
    initAutocheckFirmwareUpdate();
    _initForegroundTask();
  }

  void _rebuild() {
    setState(() {});
    _scrollToUpdate();
  }

  /// Whether the found update can be written over USB from this device.
  bool get viaUSB =>
      (Platform.isAndroid || Platform.isLinux) &&
      (_developerMode || _availableUpdate?['hasUsbFirmware'] == true);

  /// Whether the found update can be written over Bluetooth.
  // COMMENT THIS LINE TO TEST HARDCODED FIRMWARE ^._.^
  bool get viaBLE =>
      _developerMode ||
      _testerBleMode ||
      _availableUpdate?['hasOtaFirmware'] == true;

  /// Scrolls to the found update if the update dialog has asked for it.
  void _scrollToUpdate() {
    if (!_flash.showUpdate) return;
    _flash.showUpdate = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final update = _updateKey.currentContext;
      if (update != null) Scrollable.ensureVisible(update, alignment: 0.5);
    });
  }

  void _initForegroundTask() {
    if (_foregroundTaskInitialized ||
        Platform.isLinux ||
        Platform.isMacOS ||
        Platform.isWindows) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ota_update_channel',
        channelName: 'Firmware update',
        channelDescription: 'Badge firmware update in progress',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
    _foregroundTaskInitialized = true;
  }

  Future<void> _loadHardwareVariant() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _selectedHardwareVariant =
          HardwareVariantX.fromName(prefs.getString(_hardwareVariantKey));
    });
  }

  Future<void> _saveHardwareVariant(HardwareVariant variant) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_hardwareVariantKey, variant.name);
  }

  void initAutocheckFirmwareUpdate() async {
    prefs = await SharedPreferences.getInstance();
    bool checkResult = await autocheckFirmwareUpdates();
    if (mounted) {
      setState(() {
        autoCheck = checkResult;
      });
    }
  }

  void _setOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  Future<void> _loadSecureConnectionSetting() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isSecureConnectionEnabled =
          prefs.getBool('secure_connection_pin') ?? false;
    });
  }

  Future<void> _loadUsbSetting() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isUsbTransferEnabled = prefs.getBool('usb_transfer_enabled') ?? false;
    });
  }

  Future<void> _loadDeveloperSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _testerBleMode = prefs.getBool(_testerBleModeKey) ?? false;
      _developerMode = prefs.getBool(_developerModeKey) ?? false;
    });
    // Developer mode adds entries above the update.
    _scrollToUpdate();
  }

  Future<void> _saveSecureConnectionSetting(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('secure_connection_pin', value);
  }

  void _setScanMode(BadgeScanProvider provider, BadgeScanMode mode) {
    setState(() => _scanMode = mode);
    provider.setMode(mode);
  }

  void _saveBadgeNames(BadgeScanProvider provider) {
    provider.setBadgeNames(_controllers.map((c) => c.text).toList());
  }

  void _removeSelectedNames(BadgeScanProvider provider) {
    setState(() {
      _controllers.removeWhere(_selectedNames.contains);
      for (final controller in _selectedNames) {
        controller.dispose();
      }
      _selectedNames.clear();
    });
    _saveBadgeNames(provider);
  }

  Future<void> _saveUsbSetting(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('usb_transfer_enabled', value);
  }

  Future<void> _saveTesterBleMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_testerBleModeKey, value);
  }

  Future<void> _saveDeveloperMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_developerModeKey, value);
  }

  Future<void> _handleManualUpdateCheck() async {
    if (_selectedHardwareVariant == null) {
      _showSelectBadgeDialog();
      return;
    }

    setState(() {
      _isCheckingUpdate = true;
      _updateStatusMessage = null;
    });
    _flash.setAvailableUpdate(null);

    final updateInfo =
        await _flasher.checkForUpdates(_selectedHardwareVariant!);

    _flash.setAvailableUpdate(updateInfo);
    if (mounted) {
      setState(() {
        _isCheckingUpdate = false;
        if (updateInfo != null) {
        } else {
          _updateStatusMessage = l10n.alreadyUpdatedStatusMessage;
        }
      });
    }
  }

  void _showSelectBadgeDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.selectYourBadge),
        content: Text(l10n.selectBadgeModelFirst),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _handleStartUsbFirmwareUpdate() async {
    if (_availableUpdate == null) return;
    await _showFlashInstructionsDialog();
  }

  Future<void> _showFlashInstructionsDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.integration_instructions_outlined,
                  color: Colors.red),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.flashUsbConfirmationTitle)),
            ],
          ),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                Text(l10n.flashUsbInstructions),
                const SizedBox(height: 16),
                Text(
                  l10n.batteryDesolderedWarning,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.red),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final url = Uri.parse(
                        'https://github.com/fossasia/badgemagic-firmware');
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url);
                    }
                  },
                  child: Text(
                    l10n.batteryDesolderedLink,
                    style: const TextStyle(
                      color: Colors.blue,
                      decoration: TextDecoration.underline,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.doneButton),
              onPressed: () {
                Navigator.of(context).pop();
                _performUsbFirmwareUpdate();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _performUsbFirmwareUpdate() async {
    // This screen may be gone before the badge is written.
    final l10n = this.l10n;
    _flash.report(l10n.firmwareDownloadProgress);

    try {
      final Uint8List firmwareData = await _flasher
          .downloadFirmwareBinary(_availableUpdate!['downloadUrl']);
      _flash.report(l10n.writingOnUsbIsp);

      void onProgress(double progress) => _flash
          .report(l10n.flashUsbProgress((progress * 100).toStringAsFixed(0)));
      if (Platform.isAndroid) {
        await _flasher.flashMergedBinary(
            firmwareData: firmwareData, onProgress: onProgress);
      } else if (Platform.isLinux) {
        await _flasher.flashMergedBinaryLinux(
            firmwareData: firmwareData, onProgress: onProgress);
      }
      _flash.setAvailableUpdate(null);
      ToastUtils().showToast(l10n.firmwareUpdateSuccessShort);
    } catch (e) {
      logger.e('Flash USB error: $e');
      ToastUtils().showErrorToast(
          e is FirmwareFlashException ? e.message : l10n.flashFailed);
    } finally {
      _flash.finish();
    }
  }

  @override
  void dispose() {
    if (_initialized) {
      for (final controller in _controllers) {
        controller.dispose();
      }
    }
    _flash.removeListener(_rebuild);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Consumer<BadgeScanProvider>(
      builder: (context, provider, child) {
        if (!provider.isLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!_initialized) {
          _scanMode = provider.mode;
          _isStreamingEnabled = provider.isStreamingEnabled;
          _controllers = provider.badgeNames
              .map((name) => TextEditingController(text: name))
              .toList();
          _initialized = true;
        }

        return CommonScaffold(
          title: l10n.settings,
          body: Padding(
            padding: const EdgeInsets.all(16.0),
            // Not a ListView, which would not know where the update is.
            child: SingleChildScrollView(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.language,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue:
                          Localizations.localeOf(context).languageCode,
                      items: [
                        DropdownMenuItem(
                            value: 'en', child: Text(l10n.english)),
                        DropdownMenuItem(value: 'hi', child: Text(l10n.hindi)),
                        DropdownMenuItem(
                            value: 'it', child: Text(l10n.italian)),
                        DropdownMenuItem(
                            value: 'ru', child: Text(l10n.russian)),
                        DropdownMenuItem(
                            value: 'bn', child: Text(l10n.bengali)),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => selectedLanguage = value);
                          final newLocale = Locale(value);
                          appLocale.value = newLocale;
                          GetIt.instance
                              .get<LocalizationService>()
                              .saveLocale(newLocale);
                        }
                      },
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(l10n.appFeaturesTitle,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    buildSwitchCard(
                      title: l10n.requestPinBeforeSending,
                      subtitle: l10n.secureConnectionDescription,
                      icon: Icons.lock_outline,
                      value: _isSecureConnectionEnabled,
                      onChanged: (bool value) {
                        setState(() {
                          _isSecureConnectionEnabled = value;
                        });
                        _saveSecureConnectionSetting(value);
                      },
                    ),
                    const SizedBox(height: 8),
                    buildSwitchCard(
                      title: l10n.enableBadheStreaming,
                      subtitle: l10n.enableBadheStreamingWarning,
                      icon: Icons.sensors,
                      activeColor: colorAccent,
                      value: _isStreamingEnabled,
                      onChanged: (bool value) {
                        setState(() {
                          _isStreamingEnabled = value;
                        });
                        provider.setStreamingEnabled(value);
                      },
                    ),
                    const SizedBox(height: 8),
                    buildSwitchCard(
                      title: l10n.enableUsbTransfers,
                      subtitle: l10n.usbTransferDescription,
                      icon: Icons.usb,
                      activeColor: colorAccent,
                      value: _isUsbTransferEnabled,
                      onChanged: (bool value) {
                        setState(() {
                          _isUsbTransferEnabled = value;
                        });
                        _saveUsbSetting(value);
                        final usbProvider = context.read<UsbTransferProvider>();
                        if (value) {
                          usbProvider.startUsbMonitoring();
                        } else {
                          usbProvider.stopUsbMonitoring();
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      l10n.badgeScanMode,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      title: Text(l10n.connectToAnyBadge),
                      leading: Radio<BadgeScanMode>(
                        value: BadgeScanMode.any,
                        groupValue: _scanMode,
                        activeColor: colorPrimary,
                        onChanged: (value) => _setScanMode(provider, value!),
                      ),
                      onTap: () => _setScanMode(provider, BadgeScanMode.any),
                    ),
                    ListTile(
                      title: Text(l10n.connectToBadgesWithNames),
                      leading: Radio<BadgeScanMode>(
                        value: BadgeScanMode.specific,
                        groupValue: _scanMode,
                        activeColor: colorPrimary,
                        onChanged: (value) => _setScanMode(provider, value!),
                      ),
                      onTap: () =>
                          _setScanMode(provider, BadgeScanMode.specific),
                    ),
                    if (_scanMode == BadgeScanMode.specific) ...[
                      if (_controllers.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: () => setState(() =>
                                        _selectedNames.addAll(_controllers)),
                                    child: Text(l10n.selectAll),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        setState(_selectedNames.clear),
                                    child: Text(l10n.clearAll),
                                  ),
                                ],
                              ),
                              if (_selectedNames.isNotEmpty)
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      _removeSelectedNames(provider),
                                  icon: const Icon(Icons.delete, size: 18),
                                  label: Text(l10n.removeWithCount(
                                      _selectedNames.length.toString())),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colorError,
                                    foregroundColor: colorOnPrimary,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ..._controllers.map((controller) {
                        final isSelected = _selectedNames.contains(controller);

                        return Container(
                          key: ObjectKey(controller),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isSelected
                                  ? colorPrimary
                                  : Colors.grey.shade300,
                              width: isSelected ? 2 : 1,
                            ),
                            borderRadius:
                                BorderRadius.circular(AppRadius.medium),
                            color: isSelected
                                ? colorSelectedSurface
                                : colorTransparent,
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: isSelected,
                                onChanged: (selected) => setState(() =>
                                    selected!
                                        ? _selectedNames.add(controller)
                                        : _selectedNames.remove(controller)),
                                activeColor: colorPrimary,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: TextField(
                                    controller: controller,
                                    decoration: InputDecoration(
                                      hintText: l10n.badgeNameHint,
                                      border: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              vertical: 12),
                                    ),
                                    onChanged: (_) => _saveBadgeNames(provider),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _controllers.add(TextEditingController());
                        }),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.addMore),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      l10n.firmwareUpdate,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    buildSwitchCard(
                      title: l10n.developerMode,
                      subtitle: l10n.developerModeDescription,
                      icon: Icons.developer_mode,
                      activeColor: Colors.red,
                      value: _developerMode,
                      onChanged: (bool value) {
                        setState(() {
                          _developerMode = value;
                        });
                        _saveDeveloperMode(value);
                        ToastUtils().showToast(
                          value ? l10n.developerModeOn : l10n.developerModeOff,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    if (_developerMode) ...[
                      DropdownButtonFormField<HardwareVariant>(
                        initialValue: _selectedHardwareVariant,
                        isExpanded: true,
                        hint: Text(l10n.selectBadgeModel),
                        items: HardwareVariant.values.map((v) {
                          return DropdownMenuItem(
                              value: v, child: Text(v.label));
                        }).toList(),
                        onChanged: _flash.isFlashing
                            ? null
                            : (value) {
                                if (value == null) return;
                                _saveHardwareVariant(value);
                                setState(() {
                                  _selectedHardwareVariant = value;
                                  _updateStatusMessage = null;
                                });
                                _flash.setAvailableUpdate(null);
                              },
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // ^._.^
                      buildSwitchCard(
                        title: l10n.testBleFirmwareUpdate,
                        subtitle: l10n.testBleFirmwareDescription,
                        icon: Icons.bug_report_outlined,
                        activeColor: Colors.red,
                        value: _testerBleMode,
                        onChanged: (bool value) {
                          setState(() {
                            _testerBleMode = value;
                          });
                          _saveTesterBleMode(value);
                        },
                      ),

                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: ElevatedButton.icon(
                          onPressed: _isCheckingUpdate || _flash.isFlashing
                              ? null
                              : _handleManualUpdateCheck,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: indicatorColor,
                            elevation: 0,
                          ),
                          icon: _isCheckingUpdate
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.red),
                                )
                              : const Icon(Icons.refresh),
                          label: Text(l10n.checkFirmwareUpdateButton),
                        ),
                      ),
                      if (_updateStatusMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _updateStatusMessage!,
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 14),
                        ),
                      ],
                    ],
                    if (_availableUpdate != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        key: _updateKey,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          border: Border.all(color: Colors.red.shade200),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.new_releases_sharp,
                                    color: Colors.red),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.newFirmwareVersionFound,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                        fontSize: 15),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                                l10n.versionLabel(_availableUpdate!['version']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            Text(l10n.releasedLabel(_availableUpdate!['date']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            if (_flash.isFlashing) ...[
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: _flash.progress,
                                color: Colors.red,
                                backgroundColor: Colors.red.shade100,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _flash.status,
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey.shade700),
                              ),
                            ] else ...[
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                children: [
                                  if (viaUSB)
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(Icons.usb, size: 18),
                                      onPressed: _handleStartUsbFirmwareUpdate,
                                      label: Text(l10n.flashViaUsb),
                                    ),
                                  if (viaBLE)
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon:
                                          const Icon(Icons.flash_on, size: 18),
                                      onPressed: _handleStartFirmwareUpdate,
                                      label: Text(l10n.flashViaBLE),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const SizedBox(width: 8),
                        Expanded(child: Text(l10n.checkUpdateStartup)),
                        Checkbox(
                          activeColor: colorPrimary,
                          value: autoCheck,
                          onChanged: (value) async {
                            if (value == null) return;
                            setState(() => autoCheck = value);
                            await prefs.setBool('auto_check_updates', value);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 12),
                    const AppLinks(),
                  ],
                )),
          ),
        );
      },
    );
  }

  Future<void> _handleStartFirmwareUpdate() async {
    if (_availableUpdate == null) return;

    await AnimationBadgeProvider.releaseConnectedBadge();
    if (!mounted) return;
    final device = await showBadgePickerDialog(
      context,
      mode: _scanMode,
      allowedNames: _controllers.map((c) => c.text.trim()).toList(),
    );
    if (device == null || !mounted) return;

    // This screen may be gone before the badge is written.
    final l10n = this.l10n;
    void reportProgress(double progress) => _flash.report(
        l10n.flashingFirmwareProgress((progress * 100).toStringAsFixed(0)),
        progress: progress);
    reportProgress(0);

    bool isCancelled = false;
    final dialogFuture = showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BleProgressDialog(
        status: BleDialogStatus.connecting,
        progress: 0.0,
        message: l10n.deviceFound,
      ),
    );

    dialogFuture.then((result) {
      if (result == false) {
        isCancelled = true;
        ConnectState.stopAllBleOperations();
        _flash.finish();
      }
    });
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await _startForegroundService();
      }

      if (isCancelled) return;

      await UniversalBle.connect(device.deviceId);

      if (isCancelled) {
        await UniversalBle.disconnect(device.deviceId);
        return;
      }

      await UniversalBle.discoverServices(
        device.deviceId,
        timeout: const Duration(seconds: 10),
      );

      if (isCancelled) {
        await UniversalBle.disconnect(device.deviceId);
        return;
      }

      if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop(true);
      }

      await _updateService.executeFirmwareUpdate(
        deviceId: device.deviceId,
        releaseAssets: _availableUpdate!['assets'] ?? [],
        hardwareVariant: 'usb-c_4key',
        isTest: _testerBleMode,
        onProgress: (progress) {
          if (isCancelled) return;
          reportProgress(progress);
          if (Platform.isAndroid || Platform.isIOS) {
            final pct = (progress * 100).toInt();
            FlutterForegroundTask.updateService(
              notificationTitle: l10n.firmwareUpdate,
              notificationText: l10n.writingInProgress(pct.toString()),
            );
          }
        },
      );

      if (!isCancelled) {
        ToastUtils().showToast(l10n.firmwareUpdateSuccessShort);
        _flash.setAvailableUpdate(null);
      }
    } catch (e) {
      if (!isCancelled) {
        logger.e('Flash BLE error: $e');
        ToastUtils().showErrorToast(l10n.flashFailed);
      }
    } finally {
      // After a cancel, the next update may already be running.
      if (!isCancelled) _flash.finish();
      if (Platform.isAndroid || Platform.isIOS) {
        await _stopForegroundService();
      }
    }
  }

  Future<void> _startForegroundService() async {
    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    _initForegroundTask();

    await FlutterForegroundTask.startService(
      notificationTitle: l10n.firmwareUpdate,
      notificationText: l10n.preparing,
    );
  }

  Future<void> _stopForegroundService() async {
    await FlutterForegroundTask.stopService();
  }
}
