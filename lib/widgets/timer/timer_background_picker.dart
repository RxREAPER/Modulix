import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../models/timer_theme.dart';
import '../../theme/app_theme.dart';

class TimerBackgroundPicker extends StatefulWidget {
  final TimerThemeData activeTheme;
  final ValueChanged<TimerThemeData> onSelectTheme;

  const TimerBackgroundPicker({
    super.key,
    required this.activeTheme,
    required this.onSelectTheme,
  });

  static Future<void> show(
    BuildContext context, {
    required TimerThemeData activeTheme,
    required ValueChanged<TimerThemeData> onSelectTheme,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 320),
        reverseDuration: Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      ),
      builder: (ctx) => TimerBackgroundPicker(
        activeTheme: activeTheme,
        onSelectTheme: onSelectTheme,
      ),
    );
  }

  @override
  State<TimerBackgroundPicker> createState() => _TimerBackgroundPickerState();
}

class _TimerBackgroundPickerState extends State<TimerBackgroundPicker> {
  late TimerThemeData scene = widget.activeTheme;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Material(
      color: AppTheme.paperBackground,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .88),
            child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  Center(
                      child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                              color: AppTheme.borderLight,
                              borderRadius: BorderRadius.circular(4)))),
                  Row(children: [
                    Expanded(
                        child: Text('Live backgrounds',
                            style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.inkForeground))),
                    CloseButton(onPressed: () => Navigator.pop(context)),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(children: [
                        Positioned.fill(child: _Poster(scene)),
                        if (!still && scene.hasVideo)
                          Positioned.fill(
                              child: _MotionPreview(
                                  key: ValueKey(scene.id),
                                  asset: scene.videoAssetPath!)),
                        Container(
                            width: double.infinity,
                            constraints: BoxConstraints(
                                minHeight:
                                    (MediaQuery.sizeOf(context).height * .32)
                                        .clamp(160, 330)),
                            alignment: Alignment.bottomLeft,
                            padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
                            decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                  Colors.transparent,
                                  Color(0xEE080B12)
                                ],
                                    stops: [
                                  .24,
                                  1
                                ])),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(scene.name,
                                      style: const TextStyle(
                                          fontSize: 32,
                                          height: 1.1,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1)),
                                  const SizedBox(height: 6),
                                  Text(scene.description,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 14)),
                                ])),
                      ])),
                  const SizedBox(height: 12),
                  Row(children: [
                    Text('Scene palette',
                        style: TextStyle(
                            color: AppTheme.mutedText,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(width: 14),
                    Expanded(
                        child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Row(children: [
                              for (final color in scene.paletteColors)
                                Expanded(
                                    child: AnimatedContainer(
                                        duration: Duration(
                                            milliseconds: still ? 0 : 240),
                                        height: 10,
                                        color: color)),
                            ]))),
                  ]),
                  const SizedBox(height: 20),
                  LayoutBuilder(builder: (context, box) {
                    final columns = box.maxWidth >= 300 ? 3 : 2;
                    return Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final item in kTimerThemes)
                        SizedBox(
                            width: (box.maxWidth - (columns - 1) * 8) / columns,
                            child: Semantics(
                                button: true,
                                selected: scene.id == item.id,
                                label: item.name,
                                child: ExcludeSemantics(
                                    child: Material(
                                        clipBehavior: Clip.antiAlias,
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                            onTap: () =>
                                                setState(() => scene = item),
                                            child: Stack(children: [
                                              Positioned.fill(
                                                  child: _Poster(item)),
                                              Container(
                                                  alignment:
                                                      Alignment.bottomLeft,
                                                  constraints:
                                                      const BoxConstraints(
                                                          minHeight: 72),
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                          8, 28, 8, 8),
                                                  decoration: const BoxDecoration(
                                                      gradient: LinearGradient(
                                                          begin: Alignment
                                                              .topCenter,
                                                          end: Alignment.bottomCenter,
                                                          colors: [
                                                        Colors.transparent,
                                                        Colors.black87
                                                      ])),
                                                  child: Text(item.name,
                                                      style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w700))),
                                              if (scene.id == item.id)
                                                const Positioned(
                                                    top: 5,
                                                    right: 5,
                                                    child: CircleAvatar(
                                                        radius: 10,
                                                        backgroundColor:
                                                            Colors.white,
                                                        child: Icon(Icons.check,
                                                            size: 16,
                                                            color:
                                                                Colors.black))),
                                            ])))))),
                    ]);
                  }),
                  const SizedBox(height: 18),
                  FilledButton(
                      onPressed: () {
                        if (scene.id != widget.activeTheme.id) {
                          widget.onSelectTheme(scene);
                        }
                        Navigator.pop(context);
                      },
                      child: Text(scene.id == widget.activeTheme.id
                          ? 'Done'
                          : 'Apply background')),
                ]),
          )),
    );
  }
}

class _Poster extends StatelessWidget {
  final TimerThemeData scene;
  const _Poster(this.scene);
  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(color: scene.backgroundColor);
    final path = scene.thumbnailAssetPath;
    return path == null
        ? fallback
        : Image.asset(path,
            fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
  }
}

class _MotionPreview extends StatefulWidget {
  final String asset;
  const _MotionPreview({super.key, required this.asset});
  @override
  State<_MotionPreview> createState() => _MotionPreviewState();
}

class _MotionPreviewState extends State<_MotionPreview> {
  late final player = VideoPlayerController.asset(widget.asset,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
  bool ready = false;
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await player.initialize();
      if (!mounted) return;
      await player.setVolume(0);
      if (!mounted) return;
      await player.setLooping(true);
      if (!mounted) return;
      await player.play();
      if (mounted) setState(() => ready = true);
    } catch (_) {
      // Keep the bundled poster visible if this device cannot decode the scene.
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const SizedBox.shrink();
    final size = player.value.size;
    return ClipRect(
        child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
                width: size.width,
                height: size.height,
                child: VideoPlayer(player))));
  }
}
