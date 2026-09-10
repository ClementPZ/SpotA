import 'dart:ui' as ui;

import 'package:app_settings/app_settings.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../main.dart';
import '../notifications.dart';
import '../photo.dart';
import '../prompt_text.dart';
import '../theme.dart';
import '../widgets/round_action.dart';
import '../widgets/spot_title.dart';

// How dark the translucent surfaces on the camera stages are: the prompt
// panel, the flash toggle and the location chip. 55 percent and not 45,
// chosen 23 Aug off the measurements in DESIGN.md. The worst case is a white
// photo underneath, where 45 left the 13 point location chip at 3.36:1 and
// AA wants 4.5:1 for normal text. At 55 white reaches 4.74:1. One constant
// and not three literals, the three surfaces sit on the same screen and a
// scrim that drifts between them reads as a rendering bug.
const double _kCameraScrim = 0.55;

// Capturing today's spot (Capture / Selfy / Success selfy / Combo success
// mockups).
// The flow: full-screen rear camera with a violet reticle, then the front
// camera straight away ("Spot ... yourself", lime reticle, "Spot me" CTA),
// then "Spotted!" shows the selfie with Validate / Back / Retake, then review
// holding both, the selfie inset, tap to swap.
// THE SELFIE IS NOT OPTIONAL. Two images is the concept (SPEC section 4), and
// an Add selfy button on the review made half of it skippable. So the front
// camera is the next step rather than an offer, the review is only ever
// reached with both photos in hand, and Share cannot fire without them.
// On the review, Retake always applies to whichever photo is large.
// Colours: the spot is violet, the selfie is lime, Back is system.
// The simulator has no camera, so it generates sample photos.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, this.prompt, required this.groupId});

  // Today's prompts row (id, text), or null for a FREE SPOT, meaning a
  // capture started from the crew page with no prompt attached. Plus the
  // player's group.
  final Map<String, dynamic>? prompt;
  final String groupId;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

enum _Stage { rear, review, selfie, selfieReview, sharing }

class _CaptureScreenState extends State<CaptureScreen> {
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

  @override
  void initState() {
    super.initState();
    _init();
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
    setState(() => _ready = false);
    final cam = _cameras.firstWhere(
      (c) => c.lensDirection == dir,
      orElse: () => _cameras.first,
    );
    await _controller?.dispose();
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
  Future<void> _stopCamera() async {
    await _controller?.dispose();
    _controller = null;
    if (!mounted) return;
    setState(() => _ready = false);
  }

  Future<void> _shutter() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isTakingPicture) return;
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
      _snack(_l10n.captureFailed('$e'));
    }
  }

  // Simulator: generate a sample photo. Never a gallery import.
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
      final base = '${widget.groupId}/$slot/$uid';

      // Target and selfie upload as TWO files. The member page swaps them,
      // so they cannot be merged. The inset is drawn Flutter-side at
      // display time.
      final spotBytes = await compute(bakePhoto, _rear!);
      final spotPath = await _upload('${base}_spot.jpg', spotBytes);
      String? selfiePath;
      if (_selfie != null) {
        final selfieBytes = await compute(bakePhoto, _selfie!);
        selfiePath = await _upload('${base}_selfie.jpg', selfieBytes);
      }

      await supabase.from('spots').insert({
        'player_id': uid,
        'group_id': widget.groupId,
        'prompt_id': promptId,
        'photo_url': spotPath,
        'selfie_url': selfiePath,
        'location': _location,
      });
      // The spot is in, so the 17h reminder has nothing left to remind. It is
      // cancelled here rather than on the next Today load, which may not come
      // before 17h.
      await cancelTodayReminder();
      if (!mounted) return;
      // Pop rather than push the feed: whoever opened the camera reopens it.
      // Pushing here stacked a second crew page on the first, so the swipe
      // back landed on a stale one.
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _snack(_l10n.captureShareFailed('$e'));
      setState(() => _stage = _Stage.review);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  // Splits the dare into its first word and the remainder. The first word
  // rides with the accented prefix, the rest stays white, as in the mockups.
  // The dare comes from the database, so it is the translated column that is
  // split here, never the English one (prompt_text.dart).
  (String, String) _dareParts() {
    final dare = promptText(widget.prompt);
    final space = dare.indexOf(' ');
    if (space == -1) return (dare, '');
    return (dare.substring(0, space + 1), dare.substring(space + 1));
  }

  // The dare, its verb accented and the remainder white (rear camera). No
  // prefix: the dare carries its own verb since 22 Aug, so "Spot ... " here
  // read "Spot ... Spot something symmetrical". Free spot reads freestyle.
  String _promptTitle() {
    if (promptText(widget.prompt).isEmpty) {
      return _l10n.captureSpotTitleFree;
    }
    final (lead, rest) = _dareParts();
    return _l10n.captureSpotTitle(lead, rest);
  }

  // "Spotted!" then the dare, both verbs accented and the rest white
  // (review). "Spotted {dare}" could not survive the dare carrying its own
  // verb: it read "Spotted Stack five things". Free spot reads freestyle.
  String _spottedTitle() {
    if (promptText(widget.prompt).isEmpty) {
      return _l10n.captureSpottedTitleFree;
    }
    final (lead, rest) = _dareParts();
    return _l10n.captureSpottedTitle(lead, rest);
  }

  Widget _badge() => SvgPicture.asset(
        'assets/brand/spot_a_default.svg',
        width: 36,
        height: 36,
      );

  // The mockups' translucent panel. The title is ALL WHITE and the zigzag
  // keeps the accent, which is option 1 of the three DESIGN.md measured on
  // 20 Aug, chosen 23 Aug.
  //
  // The violet could not be saved. On this scrim it reaches 1.55:1 against
  // the 4.5:1 AA wants, and retinting does not rescue it: a lighter violet
  // peaks around 2:1, because the scrim is a mid grey and nothing violet
  // separates from a mid grey. Lime was the other candidate and it reads as
  // "press me" two centimetres lower, on the CTA. So the accent goes where it
  // costs nothing, the zigzag, which is decorative and out of the criterion.
  Widget _headerBox({
    required String marked,
    required SpotIntent intent,
    bool centered = false,
  }) {
    final text = Theme.of(context).textTheme;
    final accent = SpotColors.forIntent(intent);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: _kCameraScrim),
        borderRadius: BorderRadius.circular(SpotRadius.image),
      ),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: centered ? .center : .start,
        children: [
          Padding(
            // No margin reserved for the badge any more, it sits above the
            // panel, so the title runs the full width.
            padding: EdgeInsets.zero,
            child: Text.rich(
              TextSpan(
                children: spotSpans(
                  marked,
                  base: text.titleLarge?.copyWith(color: SpotColors.pureWhite),
                  // Violet again, Clement's call 23 Aug, REVERSING the all
                  // white banner of that morning. That change bought contrast
                  // on the marked word and cost the screen the one thing
                  // saying which of the two cameras you are pointing: violet
                  // on the target, lime on the selfie. He takes the
                  // accessibility hit knowingly, so this is a decision and
                  // not a regression to fix back, DESIGN.md.
                  accent: text.titleLarge?.copyWith(color: accent),
                ),
              ),
              textAlign: centered ? TextAlign.center : TextAlign.start,
            ),
          ),
          const SizedBox(height: 6),
          Zigzag(color: accent),
        ],
      ),
    );
  }

  // Top banner: the brand badge on its OWN line above the panel, right
  // aligned, as in the mockups. Overlaid on the panel it read as part of the
  // title block and pinned itself to the top of the TITLE, not of the screen.
  Widget _header(Widget headerBox, {Widget? leading}) {
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        // The badge keeps its line and its right edge. Leading rides the
        // same line rather than taking one of its own, which would push the
        // title down on the two stages that carry it.
        Row(
          children: [
            ?leading,
            const Spacer(),
            _badge(),
          ],
        ),
        const SizedBox(height: 10),
        headerBox,
      ],
    );
  }

  // Flash toggle, on the camera stages only. Translucent like the member
  // rail so the frame stays readable behind it, and it takes the colour of
  // the screen when armed: violet on the target, lime on the selfie.
  Widget _flashButton(SpotIntent intent) {
    final on = _flash != FlashMode.off;
    return Semantics(
      button: true,
      label: on ? _l10n.captureFlashOn : _l10n.captureFlashOff,
      child: SizedBox(
        width: SpotSizes.iconButton,
        height: SpotSizes.iconButton,
        child: Material(
          color: SpotColors.blackBrat.withValues(alpha: _kCameraScrim),
          borderRadius: BorderRadius.circular(SpotRadius.button),
          child: InkWell(
            borderRadius: BorderRadius.circular(SpotRadius.button),
            onTap: _toggleFlash,
            child: Icon(
              on ? Icons.flash_on : Icons.flash_off,
              color: on ? SpotColors.forIntent(intent) : SpotColors.pureWhite,
            ),
          ),
        ),
      ),
    );
  }

  // Optional location: a translucent chip, tap to enter or edit it.
  Widget _locationChip() {
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: _editLocation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: SpotColors.blackBrat.withValues(alpha: _kCameraScrim),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: .min,
          children: [
            const Icon(Icons.place, size: 16, color: SpotColors.pureWhite),
            const SizedBox(width: 6),
            Text(
              _location ?? _l10n.captureAddLocation,
              style: text.bodySmall?.copyWith(color: SpotColors.pureWhite),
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
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: _l10n.captureLocationHint,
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

  // Tappable inset on the review: the other photo, its border coloured by
  // what it holds (lime for a selfie, violet for a spot). That border is the
  // container background showing through the padding, so the clip can never
  // eat it.
  // onTap null leaves it inert, which is what the selfie CAMERA stage wants:
  // there the inset shows the target you already shot, and there is no second
  // photo to swap it with yet.
  Widget _inset(Uint8List bytes, SpotIntent intent, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 108,
        height: 138,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: SpotColors.forIntent(intent),
          borderRadius: BorderRadius.circular(20),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_stage == _Stage.sharing) {
      body = _centered(_l10n.captureSharing);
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
          const CircularProgressIndicator(color: SpotColors.electricViolet),
          const SizedBox(height: 16),
          Text(label, style: text.bodyMedium),
        ],
      ),
    );
  }

  // Full-screen camera: panel on top, reticle centred, CTA at the bottom.
  Widget _cameraBody() {
    final controller = _controller!;
    final isRear = _stage == _Stage.rear;
    // Target screen violet, selfie screen lime, per the colour rules.
    final intent = isRear ? SpotIntent.spot : SpotIntent.self;
    final title = _promptTitle();
    return Stack(
      fit: StackFit.expand,
      children: [
        // The gesture wraps the PREVIEW alone. Around the whole Stack it
        // would swallow the taps of the shutter and Back sitting on top.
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
        _Crosshair(color: SpotColors.forIntent(intent)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SpotSizes.screenPadH,
              vertical: SpotSizes.screenPadV,
            ),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                _header(
                  isRear
                      ? _headerBox(marked: title, intent: intent)
                      : _headerBox(
                          marked: _l10n.captureSelfieTitle,
                          intent: intent,
                        ),
                  leading: _flashButton(intent),
                ),
                const Spacer(),
                // The target already in hand, while the selfie is being
                // framed. Inert: there is no second photo to swap it with
                // until the selfie exists.
                if (!isRear && _rear != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: _inset(_rear!, SpotIntent.spot),
                  ),
                if (!isRear && _rear != null) const SizedBox(height: 16),
                // The shutter is centred and Back sits at its right, in a
                // Stack rather than a Row: a Row would have Back's width push
                // the shutter off the middle of the screen, and a camera
                // shutter that is not centred reads as misaligned.
                Stack(
                  alignment: Alignment.center,
                  children: [
                    _ShutterRing(
                      onTap: _shutter,
                      semanticLabel: isRear
                          ? _l10n.captureShutterSpot
                          : _l10n.captureShutterSelfie,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      // Both stages carry it, so a player who opened the rear
                      // camera by mistake is not stuck. Same widget as the
                      // spot page rail, and the capture scrim rather than the
                      // member one: it shares a screen with the panel, the
                      // flash toggle and the location chip.
                      child: RoundAction(
                        icon: Icons.arrow_back,
                        semanticLabel: _l10n.commonBack,
                        scrim: _kCameraScrim,
                        onTap: isRear
                            ? () => Navigator.of(context).pop()
                            : _backFromSelfieCam,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Review (Combo success mockups): the captured photo large, the other one
  // inset and swappable. Retake applies to whichever is large.
  Widget _reviewBody() {
    final selfie = _selfie;
    final showSelfie = _showSelfieBig && selfie != null;
    final big = showSelfie ? selfie : _rear!;
    final title = _spottedTitle();
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(big, fit: BoxFit.cover, gaplessPlayback: true),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SpotSizes.screenPadH,
              vertical: SpotSizes.screenPadV,
            ),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                _header(
                  _headerBox(marked: title, intent: SpotIntent.spot),
                ),
                const Spacer(),
                Row(
                  crossAxisAlignment: .end,
                  children: [
                    _locationChip(),
                    const Spacer(),
                    if (selfie != null)
                      _inset(
                        showSelfie ? _rear! : selfie,
                        showSelfie ? SpotIntent.spot : SpotIntent.self,
                        onTap: () =>
                            setState(() => _showSelfieBig = !_showSelfieBig),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                // Guarded rather than assumed: the review is only reachable
                // with a selfie in hand, and this keeps it true if a new
                // path into it ever appears.
                SpotButton(
                  label: _l10n.captureShareWithCrew,
                  onPressed: selfie == null ? null : _finish,
                ),
                const SizedBox(height: 12),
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
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Success selfy (mockup): the selfie just taken, shown large. Add keeps
  // it, Retake shoots again, Back throws it away.
  Widget _selfieReviewBody() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(_pendingSelfie!, fit: BoxFit.cover,
            gaplessPlayback: true),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SpotSizes.screenPadH,
              vertical: SpotSizes.screenPadV,
            ),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                _header(
                  _headerBox(
                    marked: _l10n.captureSelfieDone,
                    intent: SpotIntent.self,
                    centered: true,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: SpotButton(
                        label: _l10n.commonBack,
                        emphasis: SpotEmphasis.system,
                        variant: SpotButtonVariant.text,
                        onPressed: _discardSelfie,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SpotButton(
                        label: _l10n.captureRetake,
                        emphasis: SpotEmphasis.secondary,
                        variant: SpotButtonVariant.outlined,
                        onPressed: _openSelfieCam,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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

  // Camera refused or broken: a screen with a way out, rather than a
  // spinner that never resolves.
  Widget _cameraErrorBody(String message) {
    final text = Theme.of(context).textTheme;
    final title = _promptTitle();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotSizes.screenPadH,
          vertical: SpotSizes.screenPadV,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            _header(
              _headerBox(marked: title, intent: SpotIntent.spot),
            ),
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
            const SizedBox(height: 12),
            SpotButton(
              label: _l10n.commonBack,
              emphasis: SpotEmphasis.system,
              variant: SpotButtonVariant.text,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sampleBody() {
    final text = Theme.of(context).textTheme;
    final title = _promptTitle();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotSizes.screenPadH,
          vertical: SpotSizes.screenPadV,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            _header(
              _headerBox(marked: title, intent: SpotIntent.spot),
            ),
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

// The shutter, on both camera stages. A plain ring, the shape every camera
// app on a phone already uses, in place of the full-width "Spot it" CTA that
// was there until 23 Aug: a labelled button at the bottom of a camera reads
// as a form to submit rather than as a trigger to press.
//
// Black at low opacity over a blur rather than a solid colour. A white ring
// disappears on a bright sky and a black one on a night shot, but a blurred
// disc of the photo's own colours separates from the photo either way, which
// is what makes it readable without putting a brand colour on a control that
// belongs to the camera and not to the game.
//
// The touch target is the full 100 square, deliberately larger than the ring
// it draws: the shutter is pressed one-handed, at arm's length, often while
// aiming, and it is the only control on the screen that a missed tap costs
// a shot.
class _ShutterRing extends StatelessWidget {
  const _ShutterRing({required this.onTap, required this.semanticLabel});

  final VoidCallback onTap;
  final String semanticLabel;

  static const double _target = 100;
  static const double _diameter = 84;
  static const double _stroke = 6;

  @override
  Widget build(BuildContext context) {
    // Outer circle minus inner circle, evenOdd, so the blur applies to the
    // ring alone and the middle stays the untouched camera preview.
    final ring = Path()
      ..addOval(Rect.fromCircle(
          center: const Offset(_diameter / 2, _diameter / 2),
          radius: _diameter / 2))
      ..addOval(Rect.fromCircle(
          center: const Offset(_diameter / 2, _diameter / 2),
          radius: _diameter / 2 - _stroke))
      ..fillType = PathFillType.evenOdd;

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
            child: SizedBox(
              width: _diameter,
              height: _diameter,
              child: ClipPath(
                clipper: _RingClipper(ring),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: ColoredBox(
                    color: SpotColors.pureWhite.withValues(alpha: 0.7),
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

class _RingClipper extends CustomClipper<Path> {
  const _RingClipper(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_RingClipper oldClipper) => oldClipper.path != path;
}

// The reticle from the Capture / Selfy mockups: a thin cross in the screen
// colour, violet on the target and lime on the selfie.
class _Crosshair extends StatelessWidget {
  const _Crosshair({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: SizedBox(
          width: 150,
          height: 150,
          child: CustomPaint(painter: _CrosshairPainter(color: color)),
        ),
      ),
    );
  }
}

class _CrosshairPainter extends CustomPainter {
  const _CrosshairPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CrosshairPainter oldDelegate) =>
      color != oldDelegate.color;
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
