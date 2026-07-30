import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../theme.dart';
import 'feed.dart';

// Etape 5: capture du spot du jour (maquettes Capture / Selfy / Success selfy
// / Combo success).
// Flow: camera arriere plein ecran (viseur lime) -> review "Spotted <prompt>"
// ou la photo capturee EST visible avant de partager (on sait ce qu'on
// partage) -> Add selfy: camera avant ("Spot ... yourself", viseur vert,
// CTA "Spot me") -> "Spotted!" (le selfie s'affiche: Add / Back / Retake) ->
// retour review avec le selfie en incrustation, permutable au tap.
// Sur la review, le Retake s'applique a la photo affichee en grand.
// Couleurs: le spot est lime, le selfie est vert, Back est systeme.
// Le simulateur n'a pas de camera: photos d'exemple generees.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, this.prompt, required this.groupId});

  // Ligne prompts du jour (id, text), ou null pour un FREE SPOT (capture
  // libre depuis la crew page, sans prompt). Et le groupe du joueur.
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
  Uint8List? _rear;
  Uint8List? _selfie;
  // Selfie qui vient d'etre pris, en attente de Add / Retake / Back.
  Uint8List? _pendingSelfie;
  // Review: le selfie est affiche en grand (tap sur l'incrustation).
  bool _showSelfieBig = false;
  // Localisation optionnelle du spot ("Add location" sur la review).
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
      setState(() => _noCamera = true); // simulateur, pas de camera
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
    } catch (e) {
      if (!mounted) return;
      _snack('Camera error: $e');
      return;
    }
    if (!mounted) return;
    setState(() => _ready = true);
  }

  // Libere la camera pendant les ecrans de review.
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
      setState(() {
        if (wasRear) {
          _rear = bytes;
          _showSelfieBig = false;
          _stage = _Stage.review;
        } else {
          _pendingSelfie = bytes;
          _stage = _Stage.selfieReview;
        }
      });
    } catch (e) {
      _snack('Capture failed: $e');
    }
  }

  // Simulateur: photo d'exemple generee (pas d'import galerie).
  void _useSample() {
    setState(() {
      _rear = _sampleImage();
      _showSelfieBig = false;
      _stage = _Stage.review;
    });
  }

  Future<void> _retakeSpot() async {
    setState(() => _stage = _Stage.rear);
    if (_noCamera) return; // l'ecran d'exemple se reaffiche
    await _startCamera(CameraLensDirection.back);
  }

  // Ouvre la camera selfie (Add selfy comme Retake selfy).
  Future<void> _openSelfieCam() async {
    if (_noCamera) {
      // Simulateur: selfie d'exemple, qui passe par le meme ecran Success.
      setState(() {
        _pendingSelfie = _sampleImage();
        _stage = _Stage.selfieReview;
      });
      return;
    }
    setState(() => _stage = _Stage.selfie);
    await _startCamera(CameraLensDirection.front);
  }

  Future<void> _backFromSelfieCam() async {
    await _stopCamera();
    if (!mounted) return;
    setState(() => _stage = _Stage.review);
  }

  // Success selfy: Add valide le selfie, Back le jette.
  void _acceptSelfie() {
    setState(() {
      _selfie = _pendingSelfie;
      _pendingSelfie = null;
      _showSelfieBig = false;
      _stage = _Stage.review;
    });
  }

  void _discardSelfie() {
    setState(() {
      _pendingSelfie = null;
      _stage = _Stage.review;
    });
  }

  // Upload d'un JPEG dans le bucket prive, chemin retourne.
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
      // Free spot: pas de prompt, un dossier freestyle horodate (un joueur
      // peut en poster plusieurs, pas d'ecrasement).
      final slot = promptId ??
          'freestyle-${DateTime.now().millisecondsSinceEpoch}';
      final base = '${widget.groupId}/$slot/$uid';

      // Cible et selfie partent en DEUX fichiers: la member page les permute,
      // donc on ne peut pas les fusionner. L'incrustation est dessinee cote
      // Flutter a l'affichage.
      final spotBytes = await compute(_bake, _rear!);
      final spotPath = await _upload('${base}_spot.jpg', spotBytes);
      String? selfiePath;
      if (_selfie != null) {
        final selfieBytes = await compute(_bake, _selfie!);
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
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CommunityFeedScreen(prompt: widget.prompt),
        ),
      );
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

  // "Spot ... a" lime + reste blanc (camera arriere). Free spot: freestyle.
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

  // "Spotted a" lime + reste blanc (review). Free spot: freestyle.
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

  // Encart translucide des maquettes: titre deux tons + zigzag assorti.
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
            // Marge a droite pour ne pas passer sous le badge superpose.
            padding: EdgeInsets.only(right: centered ? 0 : 40),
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

  // Bandeau haut: encart pleine largeur, badge brand superpose en haut a droite
  // (comme les maquettes), pour que le titre s'etende bord a bord.
  Widget _header(Widget headerBox) {
    return Stack(
      children: [
        headerBox,
        Positioned(top: 0, right: 0, child: _badge()),
      ],
    );
  }

  // Localisation optionnelle: chip translucide, tap pour saisir / modifier.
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

  // Incrustation tapable (review): l'autre photo, bord a la couleur de ce
  // qu'elle contient (selfie vert, spot lime). Le "bord" est le fond du
  // conteneur (padding), pour qu'il ne soit jamais rogne par le clip.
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
          const CircularProgressIndicator(color: SpotColors.bratLime),
          const SizedBox(height: 16),
          Text(label, style: text.bodyMedium),
        ],
      ),
    );
  }

  // Camera plein ecran: encart en haut, viseur au centre, CTA en bas.
  Widget _cameraBody() {
    final controller = _controller!;
    final isRear = _stage == _Stage.rear;
    // Ecran cible = lime, ecran selfie = vert (regles couleur).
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
                  intent: intent,
                  onPressed: _shutter,
                ),
                if (!isRear) ...[
                  const SizedBox(height: 12),
                  SpotButton(
                    label: 'Back',
                    intent: SpotIntent.system,
                    variant: SpotButtonVariant.text,
                    onPressed: _backFromSelfieCam,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Review (maquettes Combo success): la photo capturee en grand, l'autre en
  // incrustation permutable. Le Retake s'applique a la photo en grand.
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
                SpotButton(label: 'Share with crew', onPressed: _finish),
                if (selfie == null) ...[
                  const SizedBox(height: 12),
                  SpotButton(
                    label: 'Add selfy',
                    intent: SpotIntent.self,
                    onPressed: _openSelfieCam,
                  ),
                ],
                const SizedBox(height: 12),
                if (showSelfie)
                  SpotButton(
                    label: 'Retake selfy',
                    intent: SpotIntent.self,
                    variant: SpotButtonVariant.outlined,
                    onPressed: _openSelfieCam,
                  )
                else
                  SpotButton(
                    label: 'Retake spot',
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

  // Success selfy (maquette): le selfie qui vient d'etre pris, en grand.
  // Add le valide, Retake le refait, Back le jette.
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
                        intent: SpotIntent.system,
                        variant: SpotButtonVariant.text,
                        onPressed: _discardSelfie,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SpotButton(
                        label: 'Retake',
                        intent: SpotIntent.self,
                        variant: SpotButtonVariant.outlined,
                        onPressed: _openSelfieCam,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SpotButton(
                  label: 'Add',
                  intent: SpotIntent.self,
                  onPressed: _acceptSelfie,
                ),
              ],
            ),
          ),
        ),
      ],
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

// Viseur des maquettes Capture / Selfy: fine croix a la couleur de l'ecran
// (lime sur la cible, vert sur le selfie).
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

// Applique l'orientation EXIF et reencode, dans un isolate (compute) car le
// decode/encode JPEG peut etre lourd.
// Il n'y a plus de composite: la cible et le selfie restent deux images
// distinctes (la member page les permute), l'incrustation est dessinee cote
// Flutter a l'affichage.
Uint8List _bake(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  return img.encodeJpg(img.bakeOrientation(decoded), quality: 88);
}

// Photo d'exemple generee pour le simulateur (bloc de couleur + bande lime
// brand), variable a chaque appel pour distinguer les spots dans le feed.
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
