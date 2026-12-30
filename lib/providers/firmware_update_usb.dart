import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:get_it/get_it.dart';
import '../models/hardware_variant.dart';
import '../others/app_logger.dart';
import '../others/localization_service.dart';

/// A reason why the firmware was not written that the user can understand.
class FirmwareFlashException implements Exception {
  final String message;
  const FirmwareFlashException(this.message);

  @override
  String toString() => message;
}

class WchUsbIspFlasher {
  static const MethodChannel _channel =
      MethodChannel('org.fossasia.badgemagic/wch_isp');
  static const String _apiLatestUrl =
      'https://api.github.com/repos/fossasia/badgemagic-firmware/releases/latest';

  AppLocalizations get l10n => GetIt.instance.get<LocalizationService>().l10n;

  Future<Map<String, dynamic>?> checkForUpdates(HardwareVariant variant) async {
    try {
      final response = await http.get(
        Uri.parse(_apiLatestUrl),
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'BadgeMagic-App',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final String version = data['tag_name'] ?? '';
        final String rawDate = data['published_at'] ?? '';
        final List<dynamic> assets = data['assets'] ?? [];

        if (version.isEmpty) return null;

        final asset = variant.findAsset(assets);
        if (asset == null) {
          logger.w('No firmware asset found for variant: ${variant.label}');
          return null;
        }

        String formattedDate = rawDate;
        if (rawDate.isNotEmpty) {
          try {
            final parsedDate = DateTime.parse(rawDate);
            formattedDate = DateFormat.yMMMd().format(parsedDate);
          } catch (_) {}
        }

        dynamic assetSlotA;
        dynamic assetSlotB;
        dynamic assetUsb;

        for (final asset in assets) {
          final String name = (asset['name'] as String? ?? '').toLowerCase();

          if (name == 'badgemagic-ch582-usb-c-4key_slota.bin') {
            assetSlotA = asset;
          } else if (name == 'badgemagic-ch582-usb-c-4key_slotb.bin') {
            assetSlotB = asset;
          } else if (name.endsWith('.bin')) {
            assetUsb = asset;
          }
        }

        final bool hasOtaFirmware = assetSlotA != null && assetSlotB != null;
        final bool hasUsbFirmware = assetUsb != null;

        return {
          'version': version,
          'date': formattedDate,
          'assets': assets,
          'hasOtaFirmware': hasOtaFirmware,
          'hasUsbFirmware': hasUsbFirmware,
          'assetSlotA': assetSlotA,
          'assetSlotB': assetSlotB,
          'assetUsb': assetUsb,
          'assetName': asset['name'],
          'downloadUrl': asset['browser_download_url'],
        };
      }
    } catch (_) {}
    return null;
  }

  Future<Uint8List> downloadFirmwareBinary(String downloadUrl) async {
    final response = await http.get(Uri.parse(downloadUrl));

    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw Exception(
          'Download failed from $downloadUrl (HTTP ${response.statusCode})');
    }

    return response.bodyBytes;
  }

  Future<void> flashMergedBinary({
    required Uint8List firmwareData,
    Function(double progress)? onProgress,
  }) async {
    final dynamic device = await _channel.invokeMethod('getIspDevice');
    if (device == null) {
      throw FirmwareFlashException(l10n.badgeIspNotFound);
    }
    final bool hasPermission = device['hasPermission'] ?? false;
    if (!hasPermission) {
      final bool granted =
          await _channel.invokeMethod('requestUsbPermission') ?? false;
      if (!granted) {
        throw FirmwareFlashException(l10n.usbPermissionDenied);
      }
    }

    await _channel.invokeMethod('flashFirmware', {
      'firmware': firmwareData,
    });

    onProgress?.call(1.0);
  }

  Future<String?> _findWchispBinary() async {
    final which = await Process.run('which', ['wchisp']);
    if (which.exitCode == 0) {
      final path = (which.stdout as String).trim();
      if (path.isNotEmpty) return path;
    }

    final home =
        Platform.environment['HOME'] ?? Platform.environment['XDG_HOME'] ?? '';

    final candidates = <String>[
      if (home.isNotEmpty) '$home/.cargo/bin/wchisp',
      if (home.isNotEmpty) '$home/.local/bin/wchisp',
      '/usr/local/bin/wchisp',
      '/usr/bin/wchisp',
      '/opt/wchisp/wchisp',
    ];

    for (final path in candidates) {
      if (await File(path).exists()) return path;
    }

    return null;
  }

  Future<void> flashMergedBinaryLinux({
    required Uint8List firmwareData,
    Function(double progress)? onProgress,
  }) async {
    final wchispPath = await _findWchispBinary();
    if (wchispPath == null) {
      throw FirmwareFlashException(l10n.wchispNotFound);
    }

    final tempDir = await Directory.systemTemp.createTemp('badgemagic_fw_');
    final fwFile = File('${tempDir.path}/merged.bin');
    await fwFile.writeAsBytes(firmwareData);

    try {
      final process = await Process.start(wchispPath, ['flash', fwFile.path]);

      final stderrBuf = StringBuffer();
      process.stdout.transform(const SystemEncoding().decoder).listen((line) {
        logger.i('wchisp: $line');
      });
      process.stderr.transform(const SystemEncoding().decoder).listen((line) {
        stderrBuf.writeln(line);
        logger.e('wchisp: $line');
      });

      final exitCode = await process.exitCode;

      if (exitCode != 0) {
        logger.e('wchisp flash failed (exit $exitCode): $stderrBuf');
        final err = stderrBuf.toString().toLowerCase();
        final isDenied = ['permission', 'access', 'udev'].any(err.contains);
        throw FirmwareFlashException(
            isDenied ? l10n.usbUdevRulesMissing : l10n.flashFailed);
      }

      onProgress?.call(1.0);
    } finally {
      if (await fwFile.exists()) await fwFile.delete();
      await tempDir.delete(recursive: true);
    }
  }
}
