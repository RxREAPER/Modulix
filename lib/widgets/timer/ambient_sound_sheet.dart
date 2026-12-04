import 'package:flutter/material.dart';
import '../../services/ambient_audio_service.dart';
import '../../theme/app_theme.dart';

export '../../services/ambient_audio_service.dart';

/// Animated sound icon that pulses when audio is actively playing
class SoundHumIcon extends StatefulWidget {
  final bool isActive;
  final Color color;
  final double size;
  const SoundHumIcon(
      {super.key, required this.isActive, required this.color, this.size = 20});

  @override
  State<SoundHumIcon> createState() => _SoundHumIconState();
}

class _SoundHumIconState extends State<SoundHumIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _pulse = Tween<double>(begin: 0.85, end: 1.18).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    if (widget.isActive) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(SoundHumIcon old) {
    super.didUpdateWidget(old);
    if (widget.isActive && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.isActive && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) {
      return Icon(Icons.volume_off_rounded,
          color: widget.color, size: widget.size);
    }

    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: widget.size * _pulse.value * 1.8,
              height: widget.size * _pulse.value * 1.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(
                    alpha: 0.15 * (1 - (_pulse.value - 0.85) / 0.33)),
              ),
            ),
            Icon(Icons.graphic_eq_rounded,
                color: widget.color, size: widget.size),
          ],
        );
      },
    );
  }
}

/// Interactive Multi-Track Ambient Audio Desk Mixer Sheet.
class AmbientSoundSheet extends StatefulWidget {
  final String activeSoundId;
  final ValueChanged<String>? onSelectSound;

  const AmbientSoundSheet({
    super.key,
    this.activeSoundId = 'none',
    this.onSelectSound,
  });

  static Future<void> show(
    BuildContext context, {
    String activeSoundId = 'none',
    ValueChanged<String>? onSelectSound,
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
      builder: (_) => AmbientSoundSheet(
        activeSoundId: activeSoundId,
        onSelectSound: onSelectSound,
      ),
    );
  }

  @override
  State<AmbientSoundSheet> createState() => _AmbientSoundSheetState();
}

class _AmbientSoundSheetState extends State<AmbientSoundSheet> {
  final AmbientAudioService _service = AmbientAudioService.instance;
  AmbientCategory _category = AmbientCategory.weather;

  @override
  void initState() {
    super.initState();
    _service.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _toggle(String id) async {
    await _service.toggleTrack(id);
    widget.onSelectSound?.call(_service.activeId);
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.primaryBlue;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;
    final line = AppTheme.borderLight;
    final surface = AppTheme.cardWhite;
    final active = _service.activeTrackIds;
    final sounds =
        kAmbientSounds.where((sound) => sound.category == _category).toList();
    String categoryName(AmbientCategory category) => switch (category) {
          AmbientCategory.weather => 'Weather',
          AmbientCategory.nature => 'Nature',
          AmbientCategory.focus => 'Focus',
        };

    return Container(
      height: MediaQuery.sizeOf(context).height * .86,
      decoration: BoxDecoration(
          color: AppTheme.paperBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
      child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(children: [
              Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                      color: line, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('YOUR SOUND SPACE',
                          style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                              letterSpacing: 1.3)),
                      const SizedBox(height: 4),
                      Text('Find your focus',
                          style: TextStyle(
                              color: ink,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.5)),
                      const SizedBox(height: 3),
                      Text('Choose a sound, or layer a few.',
                          style: TextStyle(color: muted, fontSize: 12)),
                    ])),
                IconButton.filledTonal(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 19)),
              ]),
              const SizedBox(height: 20),
              Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: line)),
                  child: Row(children: [
                    for (final category in AmbientCategory.values)
                      Expanded(
                          child: Semantics(
                              button: true,
                              selected: category == _category,
                              child: InkWell(
                                  onTap: () =>
                                      setState(() => _category = category),
                                  borderRadius: BorderRadius.circular(12),
                                  child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 11),
                                      decoration: BoxDecoration(
                                          color: category == _category
                                              ? accent.withValues(alpha: .13)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      child: Text(categoryName(category),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              color: category == _category
                                                  ? accent
                                                  : muted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800)))))),
                  ])),
              const SizedBox(height: 16),
              Expanded(
                  child: ListView(padding: EdgeInsets.zero, children: [
                Row(children: [
                  Expanded(
                      child: Text(categoryName(_category),
                          style: TextStyle(
                              color: ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w800))),
                  Text(
                      active.isEmpty
                          ? 'Tap to play'
                          : '${active.length} selected',
                      style: TextStyle(color: muted, fontSize: 11)),
                ]),
                const SizedBox(height: 10),
                LayoutBuilder(builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 300 &&
                          MediaQuery.textScalerOf(context).scale(1) < 1.5
                      ? 2
                      : 1;
                  final width =
                      (constraints.maxWidth - (columns - 1) * 10) / columns;
                  return Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final sound in sounds)
                      SizedBox(
                          width: width,
                          child: Semantics(
                              button: true,
                              selected: active.contains(sound.id),
                              label:
                                  '${sound.label}, ${active.contains(sound.id) ? 'selected' : 'not selected'}',
                              child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                      onTap: () => _toggle(sound.id),
                                      borderRadius: BorderRadius.circular(20),
                                      child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 160),
                                          constraints: const BoxConstraints(
                                              minHeight: 108),
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                              color: active.contains(sound.id)
                                                  ? accent.withValues(
                                                      alpha: .10)
                                                  : surface,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                  color:
                                                      active.contains(sound.id)
                                                          ? accent
                                                          : line,
                                                  width:
                                                      active.contains(sound.id)
                                                          ? 1.5
                                                          : 1)),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(children: [
                                                  Container(
                                                      width: 34,
                                                      height: 34,
                                                      decoration: BoxDecoration(
                                                          color:
                                                              accent.withValues(
                                                                  alpha: .11),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      11)),
                                                      child: Icon(sound.icon,
                                                          color: accent,
                                                          size: 18)),
                                                  const Spacer(),
                                                  Icon(
                                                      active.contains(sound.id)
                                                          ? Icons
                                                              .check_circle_rounded
                                                          : Icons
                                                              .add_circle_outline_rounded,
                                                      color: active.contains(
                                                              sound.id)
                                                          ? accent
                                                          : muted,
                                                      size: 20)
                                                ]),
                                                const SizedBox(height: 10),
                                                Text(sound.label,
                                                    style: TextStyle(
                                                        color: ink,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w800)),
                                                const SizedBox(height: 2),
                                                Text(sound.subtitle,
                                                    style: TextStyle(
                                                        color: muted,
                                                        fontSize: 10.5),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              ])))))),
                  ]);
                }),
                const SizedBox(height: 16),
                Container(
                    decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: line)),
                    child: Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: Material(
                            color: Colors.transparent,
                            child: ExpansionTile(
                                title: Text('Explore quick mixes',
                                    style: TextStyle(
                                        color: ink,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800)),
                                subtitle: Text('Ready-made combinations',
                                    style:
                                        TextStyle(color: muted, fontSize: 11)),
                                leading: Icon(Icons.auto_awesome_outlined,
                                    color: accent),
                                children: [
                                  for (final preset in kAmbientPresets)
                                    ListTile(
                                        leading:
                                            Icon(preset.icon, color: accent),
                                        title: Text(preset.name),
                                        trailing:
                                            _service.activePresetId == preset.id
                                                ? Icon(Icons.check_rounded,
                                                    color: accent)
                                                : null,
                                        onTap: () async {
                                          await _service.applyPreset(preset);
                                          widget.onSelectSound
                                              ?.call(_service.activeId);
                                        }),
                                ])))),
                if (active.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                      decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: line)),
                      child: Theme(
                          data: Theme.of(context)
                              .copyWith(dividerColor: Colors.transparent),
                          child: Material(
                              color: Colors.transparent,
                              child: ExpansionTile(
                                  title: Text('Adjust individual sounds',
                                      style: TextStyle(
                                          color: ink,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800)),
                                  leading:
                                      Icon(Icons.tune_rounded, color: accent),
                                  children: [
                                    for (final sound in kAmbientSounds
                                        .where((s) => active.contains(s.id)))
                                      Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14),
                                          child: Row(children: [
                                            SizedBox(
                                                width: 100,
                                                child: Text(sound.label,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                        color: ink,
                                                        fontSize: 11))),
                                            Expanded(
                                                child: Slider(
                                                    value:
                                                        _service.getTrackVolume(
                                                            sound.id),
                                                    activeColor: accent,
                                                    onChanged: (v) =>
                                                        _service.setTrackVolume(
                                                            sound.id, v),
                                                    semanticFormatterCallback:
                                                        (v) =>
                                                            '${sound.label} volume ${(v * 100).round()} percent')),
                                          ])),
                                  ])))),
                ],
                const SizedBox(height: 12),
              ])),
              Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 10, 4),
                  decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: line)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Icon(Icons.volume_up_rounded, color: accent, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('Volume',
                              style: TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13))),
                      if (active.isNotEmpty)
                        TextButton(
                            onPressed: () async {
                              await _service.clearAll();
                              widget.onSelectSound?.call('none');
                            },
                            child: const Text('Clear')),
                      IconButton(
                          tooltip: _service.isMuted
                              ? 'Unmute sounds'
                              : 'Mute sounds',
                          onPressed:
                              active.isEmpty ? null : _service.toggleMute,
                          icon: Icon(
                              _service.isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_outlined,
                              size: 20)),
                    ]),
                    Slider(
                        value: _service.masterVolume,
                        onChanged: _service.setMasterVolume,
                        activeColor: accent,
                        semanticFormatterCallback: (v) =>
                            'Volume ${(v * 100).round()} percent'),
                  ])),
            ]),
          )),
    );
  }
}
