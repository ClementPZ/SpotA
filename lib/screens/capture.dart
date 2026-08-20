import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../photo.dart';
import '../theme.dart';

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
    try {
      _cameras = await availableCameras();
    } catch (_) {
      _cameras = const [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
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
      setState(() => _cameraError = _cameraMessage(e));
      return;
    }
    if (!mounted) return;
    setState(() {
      _ready = true;
      _cameraError = null;
    });
  }

  // A refused permission reads differently from a camera that merely failed:
  // one is fixed in Settings, the other by trying again.
  static String _cameraMessage(Object e) {
    final denied = e is CameraException &&
        e.code.toLowerCase().contains('accessdenied');
    return denied
        ? 'Spot a needs the camera to play.\nTurn it on in Settings, '
            'Spot a, Camera, then come back.'
        : 'The camera could not start.\nTry again.';
  }

  Future<void> _retryCamera() async {
    setState(() => _cameraError = null);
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
      setState(() {
        _pendingSelfie = bytes;
        _stage = _Stage.selfieReview;
      });
    } catch (e) {
      _snack('Capture failed: $e');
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
      if (!mounted) return;
      // Pop rather than push the feed: whoever opened the camera reopens it.
      // Pushing here stacked a second crew page on the first, so the swipe
      // back landed on a stale one.
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _snack('Could not share your spot: $e');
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

  // "Spot ... a" in violet, remainder white (rear camera). Free spot reads
  // freestyle.
  (String, String) _promptParts() {
    final promptText = widget.prompt?['text'] as String? ?? '';
    if (promptText.isEmpty) return ('Spot ... ', 'freestyle');
    final space = promptText.indexOf(' ');
    final lead = space == -1
        ? 'Spot ... $promptText'
        : 'Spot ... ${promptText.substring(0, space + 1)}';
    final rest = space == -1 ? '' : promptText.substring(space + 1);
    return (lead, rest);
  }

  // "Spotted a" in violet, remainder white (review). Free spot reads
  // freestyle.
  (String, String) _spottedParts() {
    final promptText = widget.prompt?['text'] as String? ?? '';
    if (promptText.isEmpty) return ('Spotted ', 'freestyle');
    final space = promptText.indexOf(' ');
    final lead = space == -1
        ? 'Spotted $promptText'
        : 'Spotted ${promptText.substring(0, space + 1)}';
    final rest = space == -1 ? '' : promptText.substring(space + 1);
    return (lead, rest);
  }

  Widget _badge() => SvgPicture.asset(
        'assets/brand/spot_a_default.svg',
        width: 36,
        height: 36,
      );

  // The mockups' translucent panel: two-tone title with a matching zigzag.
  Widget _headerBox({
    required String lead,
    String rest = '',
    required SpotIntent intent,
    bool centered = false,
  }) {
    final text = Theme.of(context).textTheme;
    final accent = SpotColors.forIntent(intent);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: 0.45),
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
                text: lead,
                style: text.titleLarge?.copyWith(color: accent),
                children: [
                  if (rest.isNotEmpty)
                    TextSpan(
                      text: rest,
                      style: text.titleLarge
                          ?.copyWith(color: SpotColors.pureWhite),
                    ),
                ],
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
  Widget _header(Widget headerBox) {
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Align(alignment: Alignment.centerRight, child: _badge()),
        const SizedBox(height: 10),
        headerBox,
      ],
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
          color: SpotColors.blackBrat.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: .min,
          children: [
            const Icon(Icons.place, size: 16, color: SpotColors.pureWhite),
            const SizedBox(width: 6),
            Text(
              _location ?? 'Add location',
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
        title: const Text('Add a location'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Where did you spot it?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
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
  Widget _inset(Uint8List bytes, SpotIntent intent) {
    return GestureDetector(
      onTap: () => setState(() => _showSelfieBig = !_showSelfieBig),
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
      body = _centered('Sharing your spot...');
    } else if (_stage == _Stage.review) {
      body = _reviewBody();
    } else if (_stage == _Stage.selfieReview) {
      body = _selfieReviewBody();
    } else if (_noCamera) {
      body = _sampleBody();
    } else if (_cameraError != null) {
      body = _cameraErrorBody(_cameraError!);
    } else if (!_ready) {
      body = _centered('Starting camera...');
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
    final (lead, rest) = _promptParts();
    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: controller.value.previewSize?.height ?? 1080,
            height: controller.value.previewSize?.width ?? 1440,
            child: CameraPreview(controller),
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
                      ? _headerBox(lead: lead, rest: rest, intent: intent)
                      : _headerBox(
                          lead: 'Spot ... ',
                          rest: 'yourself',
                          intent: intent,
                        ),
                ),
                const Spacer(),
                SpotButton(
                  label: isRear ? 'Spot it' : 'Spot me',
                  emphasis: SpotEmphasis.primary,
                  onPressed: _shutter,
                ),
                const SizedBox(height: 12),
                // Only the selfie stage used to carry this, so a player who
                // opened the rear camera by mistake was stuck.
                SpotButton(
                  label: 'Back',
                  emphasis: SpotEmphasis.system,
                  variant: SpotButtonVariant.text,
                  onPressed: isRear
                      ? () => Navigator.of(context).pop()
                      : _backFromSelfieCam,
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
    final (lead, rest) = _spottedParts();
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
                  _headerBox(lead: lead, rest: rest, intent: SpotIntent.spot),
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
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                // Guarded rather than assumed: the review is only reachable
                // with a selfie in hand, and this keeps it true if a new
                // path into it ever appears.
                SpotButton(
                  label: 'Share with crew',
                  onPressed: selfie == null ? null : _finish,
                ),
                const SizedBox(height: 12),
                if (showSelfie)
                  SpotButton(
                    label: 'Retake selfy',
                    emphasis: SpotEmphasis.secondary,
                    variant: SpotButtonVariant.outlined,
                    onPressed: _openSelfieCam,
                  )
                else
                  SpotButton(
                    label: 'Retake spot',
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
                    lead: 'Spotted!',
                    intent: SpotIntent.self,
                    centered: true,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: SpotButton(
                        label: 'Back',
                        emphasis: SpotEmphasis.system,
                        variant: SpotButtonVariant.text,
                        onPressed: _discardSelfie,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SpotButton(
                        label: 'Retake',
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
                  label: 'Validate selfy',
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
    final (lead, rest) = _promptParts();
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
              _headerBox(lead: lead, rest: rest, intent: SpotIntent.spot),
            ),
            const Spacer(),
            Text(message, style: text.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            SpotButton(label: 'Try again', onPressed: _retryCamera),
            const SizedBox(height: 12),
            SpotButton(
              label: 'Back',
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
    final (lead, rest) = _promptParts();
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
              _headerBox(lead: lead, rest: rest, intent: SpotIntent.spot),
            ),
            const Spacer(),
            Text(
              'This device has no camera (simulator).\n'
              'Use a sample photo to demo the flow.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            SpotButton(label: 'Use a sample photo', onPressed: _useSample),
          ],
        ),
      ),
    );
  }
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
