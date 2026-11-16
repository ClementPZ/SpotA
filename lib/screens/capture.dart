import 'package:app_settings/app_settings.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../main.dart';
import '../member_spot.dart';
import '../notifications.dart';
import '../photo.dart';
import '../prompt_text.dart';
import '../theme.dart';

// How dark the round buttons on the camera stages are: close, back and
// flash. 55 percent and not 45, chosen 23 Aug off the measurements in
// DESIGN.md: on a white photo white reaches 4.74:1 there. One constant, the
// buttons sit on the same screen and a scrim that drifts between them reads
// as a rendering bug.
const double _kCameraScrim = 0.55;

// The round buttons of the top bar, Mix 3.
const double _kTopButton = 44;

// Capturing today's spot (Capture / Selfy / Success selfy / Combo success
// mockups).
// The flow: full-screen rear camera with the dare on a mission card and lime
// aiming brackets, then the front camera straight away ("Now, you."), then
// "Spotted!" shows the selfie with Validate / Retake, then review holding
// both, the other photo tilted over the corner, tap to swap.
// THE SELFIE IS NOT OPTIONAL. Two images is the concept (SPEC section 4), and
// an Add selfy button on the review made half of it skippable. So the front
// camera is the next step rather than an offer, the review is only ever
// reached with both photos in hand, and Share cannot fire without them.
// On the review, Retake always applies to whichever photo is large.
// Mix 3, Oct 2026: the step pill says which camera is open, not a colour.
// The simulator has no camera, so it generates sample photos.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, this.prompt});

  // Today's prompts row (id, text), or null for a FREE SPOT, meaning a
  // capture started from the crew page with no prompt attached.
  final Map<String, dynamic>? prompt;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

enum _Stage { rear, review, selfie, selfieReview, sharing }

class _CaptureScreenState extends State<CaptureScreen>
    with WidgetsBindingObserver {
  _Stage _stage = _Stage.rear;
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  bool _ready = false;
  bool _noCamera = false;
  // Camera refused, or broken. Without this the screen sat on "Starting
  // camera..." for good, the iOS swipe being the only way out.
  String? _cameraError;
  // The error above is a REFUSAL and not a breakage, which is the only case
  // the player can act on and the only one that earns a Settings button. iOS
  // asks once and never again, so without a way into Settings a player who
  // tapped No the first day has no route back into the game at all.
  bool _cameraDenied = false;
  // Flash, on both stages, and OFF on both every time one opens. Reset in
  // _startCamera rather than only here: the two stages share this state and
  // arming the target shot must not arm the selfie behind your back.
  FlashMode _flash = FlashMode.off;
  // Pinch zoom. The bounds come off the camera once it is up, and collapse
  // to 1 on a lens that cannot zoom, which is what disables the gesture.
  double _zoom = 1;
  double _zoomBase = 1;
  double _minZoom = 1;
  double _maxZoom = 1;
  Uint8List? _rear;
  Uint8List? _selfie;
  // The selfie just taken, waiting on Validate / Retake / Back.
  Uint8List? _pendingSelfie;
  // Review state: the selfie is the large one, after tapping the inset.
  bool _showSelfieBig = false;
  // Optional spot location, set through "Add location" on the review.
  String? _location;
  // A shot or a camera roll pick is under way, from the tap until the next
  // camera is up or the next screen shows. A second tap in that window used
  // to start a second shot racing the first, or reach a camera already shut.
  bool _busy = false;
  // The spot shown full screen from its thumbnail, on the selfie camera or
  // the selfie just taken. The camera keeps running behind it, so going back
  // to the selfie is instant.
  bool _peekSpot = false;
  // The camera was shut because the app went to the background, and is owed
  // back on return.
  bool _suspended = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  // The app left the screen with a camera open: the system takes the camera
  // away in the background, so it is shut here and opened again on the way
  // back. `paused` and not `inactive`: the permission sheet, the control
  // centre and the photo picker only make the app inactive, and shutting the
  // camera under them would race the screen's own opens. Not during a shot.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (_busy || _controller == null) return;
      _suspended = true;
      _releaseCamera();
    } else if (state == AppLifecycleState.resumed) {
      _resumeCamera();
    }
  }

  Future<void> _resumeCamera() async {
    if (!_suspended) return;
    _suspended = false;
    if (!mounted || _busy || _controller != null || _cameras.isEmpty) return;
    if (_stage != _Stage.rear && _stage != _Stage.selfie) return;
    await _startCamera(
      _stage == _Stage.selfie
          ? CameraLensDirection.front
          : CameraLensDirection.back,
    );
  }

  Future<void> _init() async {
    // The reason is kept, not swallowed. This catch used to drop every error
    // on the floor and fall through to the empty-list branch below, so a
    // phone that refused the camera was told it had none and offered the
    // demo photos. The player was never asked for anything and never told
    // why.
    Object? failure;
    try {
      _cameras = await availableCameras();
    } catch (e) {
      debugPrint('[capture] listing cameras failed: $e');
      failure = e;
      _cameras = const [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
      // A phone always has one, so in a shipped build an empty list is a
      // refusal or a breakage, never "simulator". The sample path stays for
      // debug builds, which is where it is actually used.
      if (kReleaseMode) {
        final message = failure == null
            ? _l10n.captureCameraDenied
            : _cameraMessage(_l10n, failure);
        setState(() {
          _cameraError = message;
          _cameraDenied = failure == null || _isDenied(failure);
        });
        return;
      }
      setState(() => _noCamera = true); // simulator, no camera
      return;
    }
    await _startCamera(CameraLensDirection.back);
  }

  Future<void> _startCamera(CameraLensDirection dir) async {
    final cam = _cameras.firstWhere(
      (c) => c.lensDirection == dir,
      orElse: () => _cameras.first,
    );
    await _releaseCamera();
    final controller = CameraController(
      cam,
      ResolutionPreset.high,
      enableAudio: false,
    );
    _controller = controller;
    try {
      await controller.initialize();
      // AVFoundation follows the physical device, not the locked interface,
      // so the preview and the shot rotate unless we pin them.
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } catch (e) {
      if (!mounted) return;
      debugPrint('[capture] camera init failed: $e');
      setState(() {
        _cameraError = _cameraMessage(_l10n, e);
        _cameraDenied = _isDenied(e);
      });
      return;
    }
    // Flash off and no zoom, on every open of either camera.
    // The plugin does NOT start there: it opens at FlashMode.auto on any
    // camera reporting a flash, and on an iPhone the FRONT one does, iOS
    // counting its screen-based Retina Flash as one. That is why the selfie
    // stage was lighting the room on its own with nothing in this file
    // asking for it.
    // Their own try, deliberately, and not folded into the one above:
    // setFlashMode throws on a camera with no flash and on a mode the photo
    // output does not list, and neither is a reason to fail a camera the
    // player is standing in front of. A refused reset leaves the plugin
    // default armed, so it is logged rather than swallowed.
    _flash = FlashMode.off;
    _zoom = 1;
    _zoomBase = 1;
    try {
      await controller.setFlashMode(_flash);
    } catch (e) {
      debugPrint('[capture] flash reset refused: $e');
    }
    try {
      _minZoom = await controller.getMinZoomLevel();
      _maxZoom = await controller.getMaxZoomLevel();
      await controller.setZoomLevel(_zoom);
    } catch (e) {
      // Equal bounds, so _onZoomUpdate leaves the camera alone.
      debugPrint('[capture] zoom unavailable: $e');
      _minZoom = 1;
      _maxZoom = 1;
    }
    if (!mounted) return;
    setState(() {
      _ready = true;
      _cameraError = null;
    });
  }

  // On or off, nothing between. No auto on purpose: a flash deciding for
  // itself is exactly what was firing here unasked, and a player aiming at a
  // target should always know what the next shot will do.
  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final next = _flash == FlashMode.off ? FlashMode.always : FlashMode.off;
    try {
      await controller.setFlashMode(next);
    } catch (e) {
      // Say so rather than flipping an icon that would then lie about the
      // next shot.
      debugPrint('[capture] flash $next refused: $e');
      _snack(_l10n.captureFlashUnavailable);
      return;
    }
    if (!mounted) return;
    setState(() => _flash = next);
  }

  // Pinch to zoom. The camera does the zooming, not the layout, so the
  // preview and the photo stay the same frame and the cover-crop above needs
  // no arithmetic. Scale arrives relative to the pinch that began it, hence
  // the base captured on start.
  // No setState: nothing on screen is driven by _zoom, the preview comes
  // from the camera, and rebuilding on every pinch frame would only cost.
  void _onZoomStart(ScaleStartDetails details) => _zoomBase = _zoom;

  Future<void> _onZoomUpdate(ScaleUpdateDetails details) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_maxZoom <= _minZoom) return; // fixed lens, nothing to drive
    final next = (_zoomBase * details.scale).clamp(_minZoom, _maxZoom);
    // A pinch fires a stream of updates and most move the level by nothing.
    if ((next - _zoom).abs() < 0.01) return;
    _zoom = next;
    try {
      await controller.setZoomLevel(next);
    } catch (e) {
      debugPrint('[capture] zoom refused: $e');
    }
  }

  // A refused permission reads differently from a camera that merely failed:
  // one is fixed in Settings, the other by trying again.
  static bool _isDenied(Object e) =>
      e is CameraException && e.code.toLowerCase().contains('accessdenied');

  static String _cameraMessage(AppLocalizations l10n, Object e) =>
      _isDenied(e) ? l10n.captureCameraDenied : l10n.captureCameraFailed;

  // Read through a getter rather than captured up front: most of these run
  // after an await, and State.context stays valid while mounted.
  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  Future<void> _retryCamera() async {
    setState(() {
      _cameraError = null;
      _cameraDenied = false;
    });
    await _startCamera(
      _stage == _Stage.selfie
          ? CameraLensDirection.front
          : CameraLensDirection.back,
    );
  }

  // Release the camera while the review screens are up.
  Future<void> _stopCamera() => _releaseCamera();

  // The camera is forgotten BEFORE it is shut, never after. Shutting it takes
  // a moment, and while it ran the screen still held it: a tap on the shutter
  // in that moment reached a disposed camera and showed its raw error.
  Future<void> _releaseCamera() async {
    final old = _controller;
    _controller = null;
    if (mounted) setState(() => _ready = false);
    await old?.dispose();
  }

  Future<void> _shutter() async {
    if (_busy) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isTakingPicture) return;
    _busy = true;
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      final wasRear = _stage == _Stage.rear;
      await _stopCamera();
      if (!mounted) return;
      if (wasRear) {
        setState(() {
          _rear = bytes;
          _showSelfieBig = false;
        });
        await _openSelfieCam();
        return;
      }
      // Mirrored before it is ever shown, so the review screen carries the
      // face the preview showed and the upload carries the image that was
      // validated. photo.dart says why the flip lives at capture time.
      final mirrored = await compute(mirrorPhoto, bytes);
      if (!mounted) return;
      setState(() {
        _pendingSelfie = mirrored;
        _stage = _Stage.selfieReview;
      });
    } catch (e) {
      // The player gets a plain line, the reason goes to the log.
      debugPrint('[capture] shot failed: $e');
      if (mounted) _snack(_l10n.captureFailed);
    } finally {
      _busy = false;
    }
  }

  // The camera roll, for the spot and never for the selfie, Clement's call
  // 19 Oct 2026. It lifts the in-session rule of SPEC section 4 for the
  // target alone: some dares cannot be shot on the spot (a song on repeat, a
  // photo of yesterday). The face stays live, it is what the dare did to you.
  // The system picker needs no photo permission, requestFullMetadata false
  // keeps it that way, and the size cap makes iOS hand back a JPEG rather
  // than a HEIC the image package cannot decode.
  Future<void> _pickSpot() async {
    if (_busy) return;
    _busy = true;
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: kMaxUploadEdge.toDouble(),
        maxHeight: kMaxUploadEdge.toDouble(),
        imageQuality: kMirrorJpegQuality,
        requestFullMetadata: false,
      );
      // Cancelled: the rear camera is still up, nothing to undo.
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      await _stopCamera();
      if (!mounted) return;
      setState(() {
        _rear = bytes;
        _showSelfieBig = false;
      });
      await _openSelfieCam();
    } catch (e) {
      debugPrint('[capture] camera roll pick failed: $e');
      if (mounted) _snack(_l10n.captureFailed);
    } finally {
      _busy = false;
    }
  }

  // Simulator: generate a sample photo.
  Future<void> _useSample() async {
    setState(() {
      _rear = _sampleImage();
      _showSelfieBig = false;
    });
    await _openSelfieCam();
  }

  Future<void> _retakeSpot() async {
    setState(() => _stage = _Stage.rear);
    if (_noCamera) return; // the sample screen simply redraws
    await _startCamera(CameraLensDirection.back);
  }

  void _openSpotPeek() {
    if (_busy || _rear == null) return;
    setState(() => _peekSpot = true);
  }

  void _closeSpotPeek() => setState(() => _peekSpot = false);

  // Retake spot from the spot view. A selfie taken and not validated goes:
  // a new spot always leads to a new selfie, as from the final review.
  Future<void> _retakeSpotFromPeek() async {
    setState(() {
      _peekSpot = false;
      _pendingSelfie = null;
    });
    await _retakeSpot();
  }

  // Open the selfie camera, for both Add selfy and Retake selfy.
  Future<void> _openSelfieCam() async {
    if (_noCamera) {
      // Simulator: a sample selfie, routed through the same Success screen.
      setState(() {
        _pendingSelfie = _sampleImage();
        _stage = _Stage.selfieReview;
      });
      return;
    }
    setState(() => _stage = _Stage.selfie);
    await _startCamera(CameraLensDirection.front);
  }

  // Back from the selfie camera. While the selfie is still missing there is
  // no shareable review to return to, so this reopens the rear camera.
  Future<void> _backFromSelfieCam() async {
    if (_selfie == null) {
      await _retakeSpot();
      return;
    }
    await _stopCamera();
    if (!mounted) return;
    setState(() => _stage = _Stage.review);
  }

  // Success selfy: Add keeps the selfie, Back throws it away.
  void _acceptSelfie() {
    setState(() {
      _selfie = _pendingSelfie;
      _pendingSelfie = null;
      _showSelfieBig = false;
      _stage = _Stage.review;
    });
  }

  Future<void> _discardSelfie() async {
    _pendingSelfie = null;
    if (_selfie == null) {
      // Same reasoning as _backFromSelfieCam: a review without a selfie
      // cannot be shared, so the camera comes back instead.
      await _openSelfieCam();
      return;
    }
    setState(() => _stage = _Stage.review);
  }

  // Upload one JPEG to the private bucket and hand back its path.
  Future<String> _upload(String path, Uint8List bytes) async {
    await supabase.storage.from('spots').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
    return path;
  }

  Future<void> _finish() async {
    setState(() => _stage = _Stage.sharing);
    try {
      final uid = supabase.auth.currentUser!.id;
      final promptId = widget.prompt?['id'] as String?;
      // Free spot: no prompt, so a timestamped freestyle folder. A player
      // can post several, and none of them overwrite each other.
      final slot = promptId ??
          'freestyle-${DateTime.now().millisecondsSinceEpoch}';
      // The player's own folder first: the storage policy lets a player write
      // only there, and readers find the file through the spots row, not the
      // path (migration 20261011140000).
      final base = '$uid/$slot/$uid';

      // Target and selfie upload as TWO files. The member page swaps them,
      // so they cannot be merged. The inset is drawn Flutter-side at
      // display time. Each is baked in its own isolate and sent as soon as it
      // is ready, the two side by side: one after the other, the wait was
      // two decodes and two uploads end to end.
      //
      // Beside each photo goes its small copy for the team page cards, and
      // beside a dare spot its teaser, the few pixels Today shows blurred to a
      // friend who has not posted (photo.dart). Extras: one that fails is
      // logged and the spot posts without it, the cards fall back to the
      // photo. They are up before the row is written, so nobody reads a spot
      // whose small copies are still on their way.
      Future<void> small(
        String path,
        Uint8List? Function(Uint8List) make,
        Uint8List baked,
      ) async {
        try {
          final bytes = await compute(make, baked);
          if (bytes != null) await _upload(path, bytes);
        } catch (e) {
          debugPrint('[capture] small copy $path failed: $e');
        }
      }

      Future<String> bakeAndUpload(Uint8List raw, String name) async {
        final baked = await compute(bakePhoto, raw);
        final path = '${base}_$name.jpg';
        await Future.wait<void>([
          _upload(path, baked),
          small(thumbPathOf(path), bakeThumb, baked),
          if (name == 'spot' && promptId != null)
            small('${base}_teaser.jpg', bakeTeaser, baked),
        ]);
        return path;
      }
      final selfie = _selfie;
      final paths = await Future.wait<String>([
        bakeAndUpload(_rear!, 'spot'),
        if (selfie != null) bakeAndUpload(selfie, 'selfie'),
      ]);
      final spotPath = paths[0];
      final selfiePath = paths.length > 1 ? paths[1] : null;

      await supabase.from('spots').insert({
        'player_id': uid,
        'prompt_id': promptId,
        'photo_url': spotPath,
        'selfie_url': selfiePath,
        'location': _location,
      });
      // The spot is in, so the 19h reminder has nothing left to remind. It is
      // cancelled here rather than on the next Today load, which may not come
      // before 19h.
      await cancelTodayReminder();
      if (!mounted) return;
      // Pop rather than push the feed: whoever opened the camera reopens it.
      // Pushing here stacked a second crew page on the first, so the swipe
      // back landed on a stale one.
      Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      // One spot per dare (23505, the unique index): a second try after an
      // insert that went through and whose answer was lost. The spot is in.
      if (e.code == '23505') {
        await cancelTodayReminder();
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      _shareFailed(e);
    } catch (e) {
      _shareFailed(e);
    }
  }

  // Back to the review with both photos in hand, Share tries again. The
  // player gets a plain line, the reason goes to the log.
  void _shareFailed(Object e) {
    debugPrint('[capture] share failed: $e');
    if (!mounted) return;
    _snack(_l10n.captureShareRetry);
    setState(() => _stage = _Stage.review);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  // The dare as the mission card reads it. A free spot carries no dare, so it
  // borrows the freestyle title with its accent markers dropped: the card
  // highlights the first word on its own.
  String _missionText() {
    final dare = promptText(widget.prompt);
    if (dare.isNotEmpty) return dare;
    return _l10n.captureSpotTitleFree.replaceAll('*', '');
  }

  // The round translucent button of the top bar: close, back and flash. A 44
  // disc with a white hairline, per the Mix 3 canvas.
  Widget _roundButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = SpotColors.pureWhite,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: _kTopButton,
        height: _kTopButton,
        child: Material(
          color: SpotColors.stickerBlack.withValues(alpha: _kCameraScrim),
          shape: CircleBorder(
            side: BorderSide(
              color: SpotColors.pureWhite.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }

  // "1 of 2 · the target", the step the player is on. It replaces the accent
  // colour as the signal saying which of the two cameras is open.
  Widget _stepPill(String label) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: SpotColors.stickerBlack,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: text.labelSmall?.copyWith(color: SpotColors.textPrimary),
      ),
    );
  }

  // Top bar: a round button left, the step in the middle, the flash right.
  // An empty box holds the right slot when there is no flash, so the pill
  // stays centred.
  Widget _topBar({required Widget leading, String? step, Widget? trailing}) {
    return Row(
      mainAxisAlignment: .spaceBetween,
      children: [
        leading,
        if (step != null) Flexible(child: _stepPill(step)),
        trailing ?? const SizedBox(width: _kTopButton),
      ],
    );
  }

  Widget _closeButton() => _roundButton(
        icon: Icons.close,
        label: _l10n.commonBack,
        onTap: () => Navigator.of(context).pop(),
      );

  // Flash toggle, on the camera stages only. Lime when armed, on both stages:
  // violet on the dark disc vanishes.
  Widget _flashButton() {
    final on = _flash != FlashMode.off;
    return _roundButton(
      icon: on ? Icons.flash_on : Icons.flash_off,
      label: on ? _l10n.captureFlashOn : _l10n.captureFlashOff,
      onTap: _toggleFlash,
      color: on ? SpotColors.bratLime : SpotColors.pureWhite,
    );
  }

  // Two black gradients, top and bottom, so the bar, the card and the shutter
  // read on any frame without a panel over the photo.
  Widget _stageShade() {
    Widget band(double height, double alpha, bool fromTop) => Container(
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: fromTop ? Alignment.topCenter : Alignment.bottomCenter,
              end: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [
                SpotColors.blackBrat.withValues(alpha: alpha),
                SpotColors.blackBrat.withValues(alpha: 0),
              ],
            ),
          ),
        );
    return IgnorePointer(
      child: Column(
        children: [band(220, 0.55, true), const Spacer(), band(280, 0.7, false)],
      ),
    );
  }

  // A lime sticker carrying a short line in capitals, slightly tilted.
  Widget _limeSticker(String label) {
    return Transform.rotate(
      angle: 0.035, // 2 degrees
      child: Container(
        constraints: const BoxConstraints(maxWidth: 190),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: SpotColors.bratLime,
          borderRadius: BorderRadius.circular(14),
          border: const Border.fromBorderSide(BorderSide(
            color: SpotColors.stickerBlack,
            width: SpotSizes.stickerBorder,
          )),
        ),
        child: Text(
          label.toUpperCase(),
          style: GoogleFonts.anton(
            fontSize: 19,
            height: 1.05,
            color: SpotColors.stickerBlack,
          ),
        ),
      ),
    );
  }

  // A photo in a black sticker frame, tilted. The border is the container
  // background showing through the padding, so the clip can never eat it.
  Widget _framedPhoto(
    Uint8List bytes, {
    required double size,
    required double radius,
    required double angle,
  }) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(SpotSizes.stickerBorder),
        decoration: BoxDecoration(
          color: SpotColors.stickerBlack,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius:
              BorderRadius.circular(radius - SpotSizes.stickerBorder),
          child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ),
    );
  }

  // The target already in hand, while the selfie is being framed and once it
  // is taken, with a lime check saying it is done. A tap shows it full
  // screen, with Retake spot.
  Widget _targetThumb(Uint8List bytes) {
    return Semantics(
      button: true,
      label: _l10n.captureReviewLabel,
      child: GestureDetector(
        onTap: _openSpotPeek,
        child: _targetThumbStack(bytes),
      ),
    );
  }

  Widget _targetThumbStack(Uint8List bytes) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _framedPhoto(bytes, size: 96, radius: 18, angle: -0.122),
        Positioned(
          right: -9,
          bottom: -9,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: SpotColors.bratLime,
              shape: BoxShape.circle,
              border: Border.all(
                color: SpotColors.stickerBlack,
                width: SpotSizes.stickerBorder,
              ),
            ),
            child: const Icon(
              Icons.check,
              size: 14,
              color: SpotColors.stickerBlack,
            ),
          ),
        ),
      ],
    );
  }

  // Optional location: a quiet pill, tap to enter or edit it.
  Widget _locationButton() {
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: _editLocation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(SpotRadius.ctaQuiet),
          border: Border.all(
            color: SpotColors.pureWhite.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: .min,
          children: [
            const Icon(
              Icons.place_outlined,
              size: 16,
              color: SpotColors.violetSoft,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _location ?? _l10n.captureAddLocation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: SpotColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editLocation() async {
    final controller = TextEditingController(text: _location ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_l10n.captureLocationDialogTitle),
        // The shared field style, white text on the dark field. Left to the
        // default, the typed text took the theme's dark ink and vanished on
        // the dark dialog (build 23 feedback, 21 Oct 2026).
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
          decoration: spotInputDecoration(
            ctx,
            hint: _l10n.captureLocationHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(_l10n.commonSave),
          ),
        ],
      ),
    );
    if (result == null) return;
    final trimmed = result.trim();
    setState(() => _location = trimmed.isEmpty ? null : trimmed);
  }

  // The dare on the review photo: a black chip, first word lime, one line.
  Widget _dareChip() {
    final upper = _missionText().toUpperCase();
    final cut = upper.indexOf(' ');
    final first = cut < 0 ? upper : upper.substring(0, cut);
    final rest = cut < 0 ? '' : upper.substring(cut);
    final style = GoogleFonts.anton(
      fontSize: 13,
      letterSpacing: 0.26,
      color: SpotColors.pureWhite,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: SpotColors.stickerBlack,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(
              text: first,
              style: const TextStyle(color: SpotColors.bratLime),
            ),
            TextSpan(text: rest),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_stage == _Stage.sharing) {
      body = _centered(_l10n.captureSharing);
    } else if (_peekSpot && _rear != null) {
      body = _spotPeekBody();
    } else if (_stage == _Stage.review) {
      body = _reviewBody();
    } else if (_stage == _Stage.selfieReview) {
      body = _selfieReviewBody();
    } else if (_noCamera) {
      body = _sampleBody();
    } else if (_cameraError != null) {
      body = _cameraErrorBody(_cameraError!);
    } else if (!_ready) {
      body = _centered(_l10n.captureStarting);
    } else {
      body = _cameraBody();
    }
    return Scaffold(body: body);
  }

  Widget _centered(String label) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisAlignment: .center,
        children: [
          const CircularProgressIndicator(color: SpotColors.bratLime),
          const SizedBox(height: 16),
          Text(label, style: text.bodyMedium),
        ],
      ),
    );
  }

  // Full-screen camera: bar on top, then the mission card on the target and
  // the "now, you" sticker on the selfie, the shutter at the bottom.
  Widget _cameraBody() {
    final controller = _controller!;
    final isRear = _stage == _Stage.rear;
    final text = Theme.of(context).textTheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        // The gesture wraps the PREVIEW alone. Around the whole Stack it
        // would swallow the taps of the shutter and the bar sitting on top.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _onZoomStart,
          onScaleUpdate: _onZoomUpdate,
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: controller.value.previewSize?.height ?? 1080,
              height: controller.value.previewSize?.width ?? 1440,
              child: CameraPreview(controller),
            ),
          ),
        ),
        _stageShade(),
        // The target gets a frame to aim into. The selfie gets none, a face
        // needs no aiming help.
        if (isRear) const _Brackets(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SpotSizes.screenPadH,
              vertical: SpotSizes.screenPadV,
            ),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                _topBar(
                  // Both stages carry a way out, so a player who opened the
                  // rear camera by mistake is not stuck.
                  leading: isRear
                      ? _closeButton()
                      : _roundButton(
                          icon: Icons.chevron_left,
                          label: _l10n.commonBack,
                          onTap: _backFromSelfieCam,
                        ),
                  step: isRear
                      ? _l10n.captureStepTarget
                      : _l10n.captureStepSelfie,
                  trailing: _flashButton(),
                ),
                const SizedBox(height: 20),
                if (isRear)
                  MissionCard(text: _missionText(), fontSize: 22)
                else
                  Row(
                    crossAxisAlignment: .start,
                    children: [
                      if (_rear != null) _targetThumb(_rear!),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: _limeSticker(_l10n.captureSelfieNow),
                      ),
                    ],
                  ),
                const Spacer(),
                if (isRear) ...[
                  Text(
                    _l10n.captureTargetHint,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: SpotColors.pureWhite,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                // The shutter stays centred, the camera roll sits left of it
                // on the target stage only.
                Row(
                  children: [
                    Expanded(
                      child: isRear
                          ? Center(
                              child: _roundButton(
                                icon: Icons.photo_library_outlined,
                                label: _l10n.captureFromRoll,
                                onTap: _pickSpot,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    _Shutter(
                      onTap: _shutter,
                      semanticLabel: isRear
                          ? _l10n.captureShutterSpot
                          : _l10n.captureShutterSelfie,
                    ),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Review: the captured photo as a card, the other one tilted over its
  // corner and swappable. Retake applies to whichever is large.
  Widget _reviewBody() {
    final text = Theme.of(context).textTheme;
    final selfie = _selfie;
    final showSelfie = _showSelfieBig && selfie != null;
    final big = showSelfie ? selfie : _rear!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotSizes.screenPadH,
          vertical: SpotSizes.screenPadV,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            Text(
              _l10n.captureReviewLabel.toUpperCase(),
              style: text.labelLarge?.copyWith(
                fontSize: 12,
                letterSpacing: 1.68,
                color: SpotColors.pink,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The card stops 18 short of the Stack so the inset hangs
                  // below it and stays inside the Stack, where it can be
                  // tapped.
                  Positioned.fill(
                    bottom: 18,
                    child: Container(
                      padding: const EdgeInsets.all(SpotSizes.stickerBorder),
                      decoration: BoxDecoration(
                        color: SpotColors.stickerBlack,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: Image.memory(
                          big,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: _dareChip(),
                    ),
                  ),
                  if (selfie != null)
                    Positioned(
                      right: -10,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _showSelfieBig = !_showSelfieBig),
                        child: _framedPhoto(
                          showSelfie ? _rear! : selfie,
                          size: 132,
                          radius: 22,
                          angle: 0.122, // 7 degrees
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Flexible(child: _locationButton()),
                if (_location == null) ...[
                  const SizedBox(width: 10),
                  Text(
                    _l10n.captureOptional.toUpperCase(),
                    style: text.labelSmall,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(_l10n.captureReviewNote, style: text.bodySmall),
            const SizedBox(height: 16),
            // Retake above, Share at the bottom, the order of the selfie
            // review (Retake, then Validate selfy): the primary sits where
            // the thumb rests, on every capture screen. Clement, 19 Oct 2026.
            if (showSelfie)
              SpotButton(
                label: _l10n.captureRetakeSelfie,
                emphasis: SpotEmphasis.secondary,
                variant: SpotButtonVariant.outlined,
                onPressed: _openSelfieCam,
              )
            else
              SpotButton(
                label: _l10n.captureRetakeSpot,
                emphasis: SpotEmphasis.secondary,
                variant: SpotButtonVariant.outlined,
                onPressed: _retakeSpot,
              ),
            const SizedBox(height: 10),
            // Guarded rather than assumed: the review is only reachable
            // with a selfie in hand, and this keeps it true if a new
            // path into it ever appears.
            SpotButton(
              label: _l10n.captureShare,
              onPressed: selfie == null ? null : _finish,
            ),
          ],
        ),
      ),
    );
  }

  // The selfie just taken, shown large. Validate keeps it, Retake shoots
  // again, the back button of the bar throws it away.
  Widget _selfieReviewBody() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(_pendingSelfie!, fit: BoxFit.cover,
            gaplessPlayback: true),
        _stageShade(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SpotSizes.screenPadH,
              vertical: SpotSizes.screenPadV,
            ),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                _topBar(
                  leading: _roundButton(
                    icon: Icons.chevron_left,
                    label: _l10n.commonBack,
                    onTap: _discardSelfie,
                  ),
                  step: _l10n.captureStepSelfie,
                ),
                const SizedBox(height: 20),
                // The same row as the selfie camera: the spot in hand on the
                // left, the sticker on the right.
                Row(
                  crossAxisAlignment: .start,
                  children: [
                    if (_rear != null) _targetThumb(_rear!),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: _limeSticker(
                        _l10n.captureSelfieDone.replaceAll('*', ''),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                SpotButton(
                  label: _l10n.captureRetake,
                  emphasis: SpotEmphasis.secondary,
                  variant: SpotButtonVariant.outlined,
                  onPressed: _openSelfieCam,
                ),
                const SizedBox(height: 10),
                SpotButton(
                  // "Add" read as one more optional step, which the selfie
                  // stopped being on 19 Aug. It confirms a shot now.
                  label: _l10n.captureValidateSelfie,
                  emphasis: SpotEmphasis.primary,
                  onPressed: _acceptSelfie,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // The spot full screen, opened from its thumbnail during the selfie. The
  // card of the final review, Retake spot above, Back to the selfy as the
  // primary at the bottom (DESIGN.md button order).
  Widget _spotPeekBody() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotSizes.screenPadH,
          vertical: SpotSizes.screenPadV,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            _topBar(
              leading: _roundButton(
                icon: Icons.chevron_left,
                label: _l10n.commonBack,
                onTap: _closeSpotPeek,
              ),
              step: _l10n.captureStepSelfie,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      padding: const EdgeInsets.all(SpotSizes.stickerBorder),
                      decoration: BoxDecoration(
                        color: SpotColors.stickerBlack,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: Image.memory(
                          _rear!,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: _dareChip(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SpotButton(
              label: _l10n.captureRetakeSpot,
              emphasis: SpotEmphasis.secondary,
              variant: SpotButtonVariant.outlined,
              onPressed: _retakeSpotFromPeek,
            ),
            const SizedBox(height: 10),
            SpotButton(
              label: _l10n.captureBackToSelfie,
              onPressed: _closeSpotPeek,
            ),
          ],
        ),
      ),
    );
  }

  // Camera refused or broken: a screen with a way out, rather than a
  // spinner that never resolves.
  Widget _cameraErrorBody(String message) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotSizes.screenPadH,
          vertical: SpotSizes.screenPadV,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            _topBar(leading: _closeButton()),
            const SizedBox(height: 20),
            MissionCard(text: _missionText(), fontSize: 22),
            const Spacer(),
            Text(message, style: text.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            // Only on a refusal, and it is the primary there. iOS shows the
            // permission sheet once and never again, so Try again alone was
            // a button that could not possibly work: it re-ran a call the
            // system had already settled. Settings is the only real way
            // back, and the OS drops the player straight on this app's page.
            if (_cameraDenied) ...[
              SpotButton(
                label: _l10n.captureOpenSettings,
                onPressed: () => AppSettings.openAppSettings(),
              ),
              const SizedBox(height: 12),
            ],
            SpotButton(
              label: _l10n.captureTryAgain,
              // Demoted behind Settings on a refusal: still there for the
              // player who fixes the permission and swipes straight back,
              // no longer the loudest thing on a screen it cannot fix.
              emphasis: _cameraDenied ? SpotEmphasis.system : SpotEmphasis.primary,
              variant: _cameraDenied
                  ? SpotButtonVariant.outlined
                  : SpotButtonVariant.filled,
              onPressed: _retryCamera,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sampleBody() {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotSizes.screenPadH,
          vertical: SpotSizes.screenPadV,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            _topBar(
              leading: _closeButton(),
              step: _l10n.captureStepTarget,
            ),
            const SizedBox(height: 20),
            MissionCard(text: _missionText(), fontSize: 22),
            const Spacer(),
            Text(
              _l10n.captureNoCamera,
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            SpotButton(
                label: _l10n.captureUseSample, onPressed: _useSample),
          ],
        ),
      ),
    );
  }
}

// The shutter, on both camera stages: a lime ring around a lime disc with a
// black border, per the Mix 3 canvas. It REVERSES the white blurred ring of
// 24 Aug, DESIGN.md: lime carries its own contrast on a dark frame and the
// black border holds it on a bright one.
//
// The touch target is the full 100 square, deliberately larger than the ring
// it draws: the shutter is pressed one-handed, at arm's length, often while
// aiming, and it is the only control on the screen that a missed tap costs
// a shot.
class _Shutter extends StatelessWidget {
  const _Shutter({required this.onTap, required this.semanticLabel});

  final VoidCallback onTap;
  final String semanticLabel;

  static const double _target = 100;
  static const double _diameter = 92;
  static const double _disc = 68;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: _target,
          height: _target,
          child: Center(
            child: Container(
              width: _diameter,
              height: _diameter,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: SpotColors.bratLime, width: 4),
              ),
              child: Container(
                width: _disc,
                height: _disc,
                decoration: BoxDecoration(
                  color: SpotColors.bratLime,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: SpotColors.stickerBlack,
                    width: SpotSizes.stickerBorder,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The aiming frame of the target stage: four lime corners around the middle
// of the screen, replacing the thin cross.
class _Brackets extends StatelessWidget {
  const _Brackets();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Center(
        child: SizedBox(
          width: 240,
          height: 240,
          child: CustomPaint(painter: _BracketsPainter()),
        ),
      ),
    );
  }
}

class _BracketsPainter extends CustomPainter {
  const _BracketsPainter();

  static const double _arm = 44;
  static const double _radius = 14;
  static const double _stroke = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = SpotColors.bratLime
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    // One corner, the top left, drawn on the middle of its stroke, then
    // mirrored into the three others.
    const h = _stroke / 2;
    final corner = Path()
      ..moveTo(h, _arm)
      ..lineTo(h, _radius)
      ..arcToPoint(
        const Offset(_radius, h),
        radius: const Radius.circular(_radius - h),
      )
      ..lineTo(_arm, h);
    for (final (sx, sy) in const [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      canvas.save();
      canvas.translate(sx > 0 ? 0 : size.width, sy > 0 ? 0 : size.height);
      canvas.scale(sx, sy);
      canvas.drawPath(corner, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BracketsPainter oldDelegate) => false;
}

// Sample photo generated for the simulator: a colour block with a lime
// brand stripe, varied on every call so spots stay tellable apart in the
// feed.
Uint8List _sampleImage() {
  final seed = DateTime.now().millisecondsSinceEpoch;
  final im = img.Image(width: 1080, height: 1440);
  img.fill(
    im,
    color: img.ColorRgb8(
      30 + (seed * 53) % 180,
      40 + (seed * 97) % 150,
      30 + (seed * 29) % 170,
    ),
  );
  img.fillRect(im, x1: 0, y1: 1040, x2: 1080, y2: 1440,
      color: img.ColorRgb8(198, 255, 41));
  return img.encodeJpg(im, quality: 85);
}
