import 'dart:async';
import 'dart:typed_data';
import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/others/globals.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/next_gen_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/badge_animation/ani_splitting.dart';
import 'package:badgemagic/badge_animation/ani_down.dart';
import 'package:badgemagic/badge_animation/ani_fixed.dart';
import 'package:badgemagic/badge_animation/ani_laser.dart';
import 'package:badgemagic/badge_animation/ani_left.dart';
import 'package:badgemagic/badge_animation/ani_picture.dart';
import 'package:badgemagic/badge_animation/ani_right.dart';
import 'package:badgemagic/badge_animation/ani_snowflake.dart';
import 'package:badgemagic/badge_animation/ani_up.dart';
import 'package:badgemagic/badge_animation/ani_pacman.dart';
import 'package:badgemagic/badge_animation/ani_chevron_left.dart';
import 'package:badgemagic/badge_animation/ani_diamond.dart';
import 'package:badgemagic/badge_animation/ani_broken_hearts.dart';
import 'package:badgemagic/badge_animation/ani_cupid.dart';
import 'package:badgemagic/badge_animation/ani_feet.dart';
import 'package:badgemagic/badge_animation/ani_fish.dart';
import 'package:badgemagic/badge_animation/ani_diagonal.dart';
import 'package:badgemagic/badge_animation/ani_emergency.dart';
import 'package:badgemagic/badge_animation/ani_beating_hearts.dart';
import 'package:badgemagic/badge_animation/ani_fireworks.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/badge_animation/loop/ani_charging.dart';
import 'package:badgemagic/badge_animation/loop/ani_digital_rain.dart';
import 'package:badgemagic/badge_animation/loop/ani_dna.dart';
import 'package:badgemagic/badge_animation/loop/ani_fire.dart';
import 'package:badgemagic/badge_animation/loop/ani_heartbeat.dart';
import 'package:badgemagic/badge_animation/loop/ani_pong.dart';
import 'package:badgemagic/badge_animation/loop/ani_snake.dart';
import 'package:badgemagic/badge_animation/loop/ani_starfield.dart';
import 'package:badgemagic/badge_animation/loop/loop_animation.dart';
import 'package:badgemagic/badge_effect/badge_effect_abstract.dart';
import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/badge_effect/invert_led_effect.dart';
import 'package:badgemagic/badge_effect/marquee_effect.dart';
import 'package:badgemagic/others/badge_firmware.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:badgemagic/badge_animation/ani_equalizer.dart';
import 'package:badgemagic/badge_animation/ani_cycle.dart';
import 'package:universal_ble/universal_ble.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/badge_animation/ani_gif.dart';
import 'package:badgemagic/others/custom_transfers/badge_frames.dart';
import 'package:badgemagic/others/custom_transfers/frame_transfer.dart';

Map<int, BadgeAnimation?> animationMap = {
  0: LeftAnimation(),
  1: RightAnimation(),
  2: UpAnimation(),
  3: DownAnimation(),
  4: FixedAnimation(),
  5: SplittingAnimation(),
  6: SnowFlakeAnimation(),
  7: PictureAnimation(),
  8: LaserAnimation(),
  9: PacmanClassicAnimation(),
  10: LeftChevronAnimation(),
  11: DiamondAnimation(),
  12: BrokenHeartsAnimation(),
  13: CupidAnimation(),
  14: FeetAnimation(),
  15: FishAnimation(),
  16: DiagonalAnimation(),
  17: EmergencyAnimation(),
  18: BeatingHeartsAnimation(),
  19: FireworksAnimation(),
  20: EqualizerAnimation(),
  21: CycleAnimation(),
  22: HeartbeatAnimation(),
  23: StarfieldAnimation(),
  24: FireAnimation(),
  25: DnaAnimation(),
  26: SnakeAnimation(),
  27: PongAnimation(),
  28: DigitalRainAnimation(),
  29: ChargingAnimation(),
};

Map<int, BadgeEffect> effectMap = {
  0: InvertLEDEffect(),
  1: FlashEffect(),
  2: MarqueeEffect(),
};

enum EffectType { flash, invert, marquee }

class AnimationBadgeProvider extends ChangeNotifier {
  bool _disposed = false;
  int _animationIndex = 0;
  int _speedLevel = 1;
  Timer? _timer;

  /// Runs while an effect moves, at its own speed like on the badge.
  Timer? _effectTimer;
  int _effectTick = 0;
  Duration? _timerDuration;

  /// The current frame without effects.
  List<List<bool>> _frame = blankFrame();

  AnimationBadgeProvider() {
    lastBadgeFirmware.addListener(_onFirmwareChanged);
  }

  List<List<bool>> _paintGrid =
      List.generate(11, (i) => List.generate(44, (j) => false));

  BadgeAnimation _currentAnimation = LeftAnimation();

  bool _isGif = false;
  List<List<List<bool>>>? _gifFrames;

  bool get isGifActive => _isGif;
  List<List<List<bool>>>? get gifFrames => _gifFrames;

  final Set<BadgeEffect?> _currentEffect = {};

  void playGif(List<List<List<bool>>> frames) {
    _gifFrames = frames;
    _isGif = true;
    _animationIndex = 0;
    _currentAnimation = GifBadgeAnimation(limitFrames(frames));
    _timer?.cancel();
    startTimer();
    notifyListeners();
  }

  void clearGif() {
    _isGif = false;
    _gifFrames = null;
  }

  List<List<bool>> getPaintGrid() => _paintGrid;

  bool isSpecialAnimationSelected() {
    if (_currentAnimation is LoopAnimation) return true;
    int idx = getAnimationIndex() ?? 0;
    return [9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21].contains(idx);
  }

  /// Whether a full-screen animation or GIF plays instead of the text.
  bool get isSceneActive => isSpecialAnimationSelected() || isGifActive;

  /// Whether the app draws the frames that the badge shows, instead of the
  /// firmware drawing them from a text.
  bool get _isDrawnByApp => isGifActive || isSpecialAnimationSelected();

  void calculateDuration(int speed) {
    _speedLevel = speed;
    if (_frameDuration != _timerDuration) startTimer();
    notifyListeners();
  }

  void _onFirmwareChanged() {
    if ((_timer?.isActive ?? false) && _frameDuration != _timerDuration) {
      startTimer();
    }
    notifyListeners();
  }

  /// Time for which the badge shows each frame of a scene.
  Duration get sceneFrameDuration =>
      lastBadgeFirmware.value.frameDuration(_speedLevel);

  Duration get _frameDuration =>
      _isDrawnByApp || _currentAnimation is SplittingAnimation
          ? sceneFrameDuration
          : BadgeFirmware.stepDuration(_speedLevel);

  List<List<bool>> _newGrid =
      List.generate(11, (i) => List.generate(44, (j) => false));

  List<List<bool>> getNewGrid() => _newGrid;

  void setNewGrid(List<List<bool>> grid) {
    _newGrid = grid;
    _animationIndex = 0;
    notifyListeners();
  }

  Set<BadgeEffect?> get getCurrentEffect => _currentEffect;

  /// Clears all currently active effects
  void clearAllEffects() {
    _currentEffect.clear();
    _updateEffectTimer();
    notifyListeners();
  }

  void addEffect(BadgeEffect? effect) {
    _currentEffect.add(effect);
    _updateEffectTimer();
    logger.i("Effect Added: $effect : $_currentEffect");
    notifyListeners();
  }

  void removeEffect(BadgeEffect? effect) {
    _currentEffect.remove(effect);
    _updateEffectTimer();
    notifyListeners();
  }

  bool isEffectActive(BadgeEffect? effect) {
    return _currentEffect.contains(effect);
  }

  void initializeAnimation() {
    if (_timer == null) {
      startTimer();
    }
  }

  void stopAnimation() {
    logger.d("Timer stopped  ${_timer?.tick.toString()}");
    _timer?.cancel();
    _effectTimer?.cancel();

    _animationIndex = 0;
  }

  void stopAllAnimations() {
    stopAnimation();
    clearGif();
    _currentAnimation = LeftAnimation();
    _frame = blankFrame();
    _paintGrid = List.generate(11, (i) => List.generate(44, (j) => false));
    _newGrid = List.generate(11, (i) => List.generate(44, (j) => false));
    logger.d("All animations stopped");
    notifyListeners();
  }

  Future<void> _releaseConnection(BleDevice? device) async {
    await stopLiveStreaming();
    if (device == null || device.deviceId.isEmpty) return;
    try {
      await UniversalBle.disconnect(device.deviceId)
          .timeout(const Duration(seconds: 2));
    } catch (e) {
      logger.w('Could not disconnect the badge: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (identical(_holder, this)) _holder = null;
    unawaited(_releaseConnection(_ngDevice));
    lastBadgeFirmware.removeListener(_onFirmwareChanged);
    _timer?.cancel();
    _effectTimer?.cancel();
    _cancelNgConnectionSubscription();
    _ngNotifySubscription?.cancel();
    _ngNotifySubscription = null;
    if (_frameAckCompleter != null && !_frameAckCompleter!.isCompleted) {
      _frameAckCompleter!.completeError("Provider disposed");
    }
    super.dispose();
  }

  void startTimer() {
    _timer?.cancel();
    _timerDuration = _frameDuration;
    int lastTick = 0;
    _timer = Timer.periodic(_timerDuration!, (Timer timer) {
      // A slow phone misses ticks. Leaving out frames keeps the speed.
      _animationIndex += timer.tick - lastTick - 1;
      lastTick = timer.tick;
      renderGrid(getNewGrid());
      if (_currentAnimation is CupidAnimation) {
        int frameLimit =
            CupidAnimation.frameCount(_paintGrid[0].length, _paintGrid.length);
        _animationIndex = (_animationIndex + 1) % frameLimit;
      } else {
        _animationIndex++;
      }
    });
    _updateEffectTimer();
  }

  void _updateEffectTimer() {
    final isNeeded = (_timer?.isActive ?? false) &&
        _currentEffect
            .any((effect) => effect is FlashEffect || effect is MarqueeEffect);
    if (!isNeeded) {
      _effectTimer?.cancel();
    } else if (!(_effectTimer?.isActive ?? false)) {
      _effectTimer = Timer.periodic(BadgeEffect.tickDuration, (timer) {
        _effectTick = timer.tick;
        _paintFrame();
      });
    }
  }

  void setAnimationMode(BadgeAnimation? animation) {
    if (animation is! GifBadgeAnimation) {
      clearGif();
    }

    _animationIndex = 0;
    _currentAnimation = animation ?? LeftAnimation();
    _timer?.cancel();
    startTimer();
    notifyListeners();
    logger.i("Animation Mode set to: $_currentAnimation and timer restarted");
  }

  int? getAnimationIndex() {
    for (var animation in animationMap.entries) {
      if (animation.value != null && animation.value == _currentAnimation) {
        return animation.key;
      }
    }
    return null;
  }

  bool isAnimationActive(BadgeAnimation? badgeAnimation) {
    bool isActive = _currentAnimation == badgeAnimation;
    return isActive;
  }

  StreamSubscription<Uint8List>? _ngNotifySubscription;
  StreamSubscription<dynamic>? _ngConnectionSubscription;
  Completer<void>? _frameAckCompleter;

  bool _isNgConnected = false;
  bool get isNgConnected => _isNgConnected;

  String _ngDeviceName = "LED Badge Magic";
  String get ngDeviceName => _ngDeviceName;

  int _ngBrightness = 1;
  int get ngBrightness => _ngBrightness;

  BleDevice? _ngDevice;
  BleDevice? get ngDevice => _ngDevice;

  bool _isStreaming = false;
  bool get isStreaming => _isStreaming;

  void _cancelNgConnectionSubscription() {
    _ngConnectionSubscription?.cancel();
    _ngConnectionSubscription = null;
  }

  void _handleUnexpectedNgDisconnect() {
    logger.w("Next-Gen device disconnected unexpectedly.");
    _cancelNgConnectionSubscription();

    _ngNotifySubscription?.cancel();
    _ngNotifySubscription = null;

    if (_frameAckCompleter != null && !_frameAckCompleter!.isCompleted) {
      _frameAckCompleter!.completeError("Device disconnected");
    }

    _isStreaming = false;
    _isNgConnected = false;
    _ngDevice = null;

    notifyListeners();
  }

  /// The editor that keeps a badge connected. There is one at most.
  static AnimationBadgeProvider? _holder;

  /// Ends the connection to the badge that an editor keeps, if there is one.
  ///
  /// A connected badge does not show up in a search, so this has to come first.
  static Future<void> releaseConnectedBadge() async {
    final holder = _holder;
    if (holder != null) await holder.disconnectBadge();
  }

  Future<void> disconnectBadge() async {
    final device = _ngDevice;
    await stopLiveStreaming();
    setNgConnected(false);
    await _releaseConnection(device);
  }

  void setNgConnected(bool connected, {BleDevice? device}) {
    if (_disposed) {
      // The transfer dialog can finish after the editor has closed.
      if (connected) unawaited(_releaseConnection(device));
      return;
    }
    if (!connected) {
      _cancelNgConnectionSubscription();
      _ngNotifySubscription?.cancel();
      _ngNotifySubscription = null;
      if (_frameAckCompleter != null && !_frameAckCompleter!.isCompleted) {
        _frameAckCompleter!.completeError("Connection closed");
      }
      _isStreaming = false;
      _isNgConnected = false;
      _ngDevice = null;
      if (identical(_holder, this)) _holder = null;
      notifyListeners();
      return;
    }

    _holder = this;
    _isNgConnected = true;
    _ngDevice = device;
    if (device != null && device.name != null && device.name!.isNotEmpty) {
      _ngDeviceName = device.name!;
    }

    _cancelNgConnectionSubscription();

    if (device != null && device.deviceId.isNotEmpty) {
      _ngConnectionSubscription =
          UniversalBle.connectionStream(device.deviceId).listen(
        (event) {
          final bool isDisconnected =
              (event == false) || (event.toString().contains('disconnected'));

          if (isDisconnected) {
            _handleUnexpectedNgDisconnect();
          }
        },
        onError: (e) {
          logger.w("Error on connection stream: $e");
          _handleUnexpectedNgDisconnect();
        },
      );
    }

    notifyListeners();
  }

  void setNgDeviceName(String newName) {
    _ngDeviceName = newName;
    notifyListeners();
  }

  void setNgBrightness(int level) {
    _ngBrightness = level;
    notifyListeners();
  }

  /// Counts the calls of [badgeAnimation], so that an older text which takes
  /// longer to draw does not replace a newer one.
  int _latestDrawing = 0;

  void badgeAnimation(
      String message, Converters converters, bool isInverted) async {
    final drawing = ++_latestDrawing;
    if (message.isNotEmpty) {
      clearGif();
    } else if (_isGif) {
      if (!(_timer?.isActive ?? false)) startTimer();
      return;
    }
    bool isSpecial = isSpecialAnimationSelected();
    if (message.isEmpty && !isSpecial) {
      stopAllAnimations();
      return;
    }
    if (_timer == null || !_timer!.isActive) {
      startTimer();
    }
    // Special animations draw themselves.
    if (message.isEmpty) return;
    List<String> hexString = await converters.messageTohex(message, isInverted);
    if (_disposed || drawing != _latestDrawing) return;
    List<List<bool>> binaryArray = hexStringToBool(hexString.join());
    setNewGrid(binaryArray);
  }

  void renderGrid(List<List<bool>> newGrid) {
    int badgeWidth = _paintGrid[0].length;
    int badgeHeight = _paintGrid.length;

    var canvas = List.generate(
        badgeHeight, (i) => List.generate(badgeWidth, (j) => false));

    _currentAnimation.processAnimation(
        badgeHeight, badgeWidth, _animationIndex, newGrid, canvas);
    // The text of the other animations is already inverted in newGrid.
    if (_isDrawnByApp && isEffectActive(InvertLEDEffect())) {
      LoopAnimation.invert(canvas);
    }

    _frame = canvas;
    _paintFrame();
  }

  /// Shows the current frame with the effects.
  void _paintFrame() {
    final canvas = [
      for (final row in _frame) [...row]
    ];
    for (var effect in _currentEffect) {
      effect?.processEffect(
          _effectTick, canvas, canvas.length, canvas[0].length);
    }

    _paintGrid = canvas;
    notifyListeners();
  }

  /// Handles animation transfer selection logic for the current animation index.
  Future<CompletedState?> handleAnimationTransfer({
    required BadgeMessageProvider badgeData,
    required InlineImageProvider inlineImageProvider,
    required SpeedDialProvider speedDialProvider,
    required bool flash,
    required bool marquee,
    required bool invert,
    required BuildContext context,
  }) async {
    final int selectedSpeed = speedDialProvider.getOuterValue();
    final frames = _framesForBadge();
    if (frames != null) {
      final message = framesToMessage(
          frames, speedMap[selectedSpeed] ?? Speed.one,
          frameWidth: manufacturerFrameWidth,
          flash: flash,
          marquee: marquee,
          invert: invert);
      return badgeData.checkAndTransfer(null, null, null, null, null, null,
          Data(messages: [message]).toJson(), true, context);
    }
    final int aniIndex = getAnimationIndex() ?? 0;
    return badgeData.checkAndTransfer(
      inlineImageProvider.getController().text,
      flash,
      marquee,
      invert,
      selectedSpeed,
      modeValueMap[aniIndex],
      null,
      false,
      context,
    );
  }

  /// The frames to send, or null if the firmware draws the animation itself.
  List<List<List<bool>>>? _framesForBadge() =>
      isGifActive ? limitFrames(_gifFrames!) : badgeFrames(_currentAnimation);

  Future<void>? _directUpdates;
  Future<void> Function()? _nextDirectUpdate;

  /// Writes the text to the connected badge, without a new search.
  ///
  /// Updates never overlap. Of those that come in while one is written, only
  /// the latest follows.
  Future<void> sendDirectLegacyUpdate({
    required String text,
    required BadgeMessageProvider badgeData,
    required bool flash,
    required bool marquee,
    required bool invert,
    required int speed,
  }) async {
    _nextDirectUpdate = () => _writeDirectUpdate(
        text: text,
        badgeData: badgeData,
        flash: flash,
        marquee: marquee,
        invert: invert,
        speed: speed);
    return _directUpdates ??= _writeDirectUpdates();
  }

  Future<void> _writeDirectUpdates() async {
    while (_nextDirectUpdate != null) {
      final update = _nextDirectUpdate!;
      _nextDirectUpdate = null;
      await update();
    }
    _directUpdates = null;
  }

  Future<void> _writeDirectUpdate({
    required String text,
    required BadgeMessageProvider badgeData,
    required bool flash,
    required bool marquee,
    required bool invert,
    required int speed,
  }) async {
    // A scene empties the text field, but must not empty the badge.
    if (!_isNgConnected || _ngDevice == null || text.isEmpty) return;

    final String? deviceId = _ngDevice?.deviceId;

    try {
      final data = await badgeData.generateData(
        text,
        flash,
        marquee,
        invert,
        speedMap[speed],
        modeValueMap[getAnimationIndex() ?? 0],
        null,
      );

      final DataTransferManager temporaryManager = DataTransferManager(data)
        ..isNextGenBadge = true;
      List<List<int>> dataChunks = await temporaryManager.generateDataChunk();

      logger.d(
          "Next-Gen Channel: Starting writing legacy packets on active link");

      for (List<int> chunk in dataChunks) {
        if (!_isNgConnected) break;
        await UniversalBle.write(
          deviceId!,
          serviceUuid, // 0xFEE0
          characteristicUuid, // 0xFEE1
          Uint8List.fromList(chunk),
          withoutResponse: false,
        );
        await Future.delayed(const Duration(milliseconds: 50));
      }

      logger.i("Next-Gen Channel: Badge updated successfully via direct flow!");
    } catch (e) {
      logger.e("Error during direct Next-Gen update: $e");
    }
  }

  Uint8List encodeGridToNgFrame(List<List<bool>> grid) {
    final Uint8List packet = Uint8List(89);
    packet[0] = 0x03;

    final int rows = grid.length; // 11
    final int cols = grid[0].length; // 44

    for (int c = 0; c < cols; c++) {
      int columnWord = 0;
      for (int r = 0; r < rows; r++) {
        if (grid[r][c]) {
          columnWord |= (1 << r);
        }
      }

      int byteOffset = 1 + (c * 2);
      packet[byteOffset] = columnWord & 0xFF; // LSB
      packet[byteOffset + 1] = (columnWord >> 8) & 0xFF; // MSB
    }

    return packet;
  }

  /// Starts the real-time streaming session on the badge
  Future<void> startLiveStreaming() async {
    if (!_isNgConnected || _ngDevice == null || _isStreaming) return;

    final String? deviceId = _ngDevice?.deviceId;
    _isStreaming = true;
    notifyListeners();

    try {
      await UniversalBle.subscribeNotifications(
          deviceId!, ngServiceUuid, ngNotifyCharUuid);

      if (!_isStreaming || _disposed) {
        await UniversalBle.unsubscribe(
            deviceId, ngServiceUuid, ngNotifyCharUuid);
        return;
      }
      _ngNotifySubscription =
          UniversalBle.characteristicValueStream(deviceId, ngNotifyCharUuid)
              .listen(
        (Uint8List value) {
          if (value.isNotEmpty && value[0] == 0x00) {
            if (_frameAckCompleter != null &&
                !_frameAckCompleter!.isCompleted) {
              _frameAckCompleter!.complete();
            }
          } else if (value.isNotEmpty) {
            logger.w(
                "Next-Gen Badge returned an error or warning code: 0x${value[0].toRadixString(16)}");
          }
        },
      );

      await UniversalBle.write(
        deviceId,
        ngServiceUuid,
        ngWriteCharUuid,
        Uint8List.fromList(NgCommand.enterStreaming()),
        withoutResponse: false,
      );

      logger.i("Live Streaming mode activated on the badge.");

      _runStreamingLoop();
    } catch (e) {
      logger.e("Unable to activate Live Streaming: $e");
      stopLiveStreaming();
    }
  }

  /// Internal asynchronous loop throttled at ~25-30 FPS with GATT backpressure control
  void _runStreamingLoop() async {
    final String? deviceId = _ngDevice?.deviceId;
    final Duration frameDuration = const Duration(milliseconds: 40);

    while (_isStreaming && _isNgConnected) {
      final DateTime frameStartTime = DateTime.now();
      _frameAckCompleter = Completer<void>();

      try {
        final Uint8List framePayload = encodeGridToNgFrame(_paintGrid);

        await UniversalBle.write(
          deviceId!,
          ngServiceUuid,
          ngWriteCharUuid,
          framePayload,
          withoutResponse: false,
        );

        await _frameAckCompleter!.future
            .timeout(const Duration(milliseconds: 150));
      } catch (e) {
        if (!_isStreaming || !_isNgConnected) break;
        logger.w("Slow frame or missed notification timeout: $e");
      }

      final Duration elapsed = DateTime.now().difference(frameStartTime);
      if (elapsed < frameDuration) {
        await Future.delayed(frameDuration - elapsed);
      }
    }
  }

  /// Safely deactivates streaming and restores the badge memory
  Future<void> stopLiveStreaming() async {
    if (!_isStreaming) return;
    _isStreaming = false;

    _ngNotifySubscription?.cancel();
    _ngNotifySubscription = null;

    if (_frameAckCompleter != null && !_frameAckCompleter!.isCompleted) {
      _frameAckCompleter!.completeError("Live streaming stopped");
    }

    if (_ngDevice != null && _isNgConnected) {
      try {
        await UniversalBle.write(
          _ngDevice!.deviceId,
          ngServiceUuid,
          ngWriteCharUuid,
          Uint8List.fromList(NgCommand.leaveStreaming()),
          withoutResponse: false,
        );

        await UniversalBle.unsubscribe(
            _ngDevice!.deviceId, ngServiceUuid, ngNotifyCharUuid);
        logger.i(
            "Live Streaming stopped. The badge has returned to standard mode.");
      } catch (e) {
        logger.e("Error during streaming channel deactivation: $e");
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<List<int>?> generateLegacyPayload({
    required String text,
    required bool flash,
    required bool marquee,
    required bool invert,
    required int speed,
    required BadgeMessageProvider badgeData,
  }) async {
    if (text.trim().isEmpty) return null;

    try {
      final dataObj = await badgeData.generateData(
        text,
        flash,
        marquee,
        invert,
        speedMap[speed],
        _currentAnimation == LeftAnimation()
            ? Mode.left
            : modeValueMap[getAnimationIndex() ?? 0],
        null,
      );

      final transferManager = DataTransferManager(dataObj);

      final List<List<int>> chunks = await transferManager.generateDataChunk();

      if (chunks.isEmpty) {
        debugPrint("Error: Native converter returned empty chunks.");
        return null;
      }

      final List<int> flatPayload = chunks.expand((chunk) => chunk).toList();

      debugPrint(
          "USB payload generated via native converter. Size: ${flatPayload.length} bytes.");
      return flatPayload;
    } catch (e, stack) {
      debugPrint(
          "Error during payload generation with native converter: $e\n$stack");
      return null;
    }
  }

  Future<List<int>?> generateAnimationUsbPayload(int speedLevel) async {
    final frames = _framesForBadge();
    if (frames == null) return null;
    final message = framesToMessage(frames, speedMap[speedLevel] ?? Speed.one,
        frameWidth: manufacturerFrameWidth,
        flash: isEffectActive(FlashEffect()),
        marquee: isEffectActive(MarqueeEffect()),
        invert: isEffectActive(InvertLEDEffect()));
    final chunks = await DataTransferManager(Data(messages: [message]))
        .generateDataChunk();
    return [for (final chunk in chunks) ...chunk];
  }
}
