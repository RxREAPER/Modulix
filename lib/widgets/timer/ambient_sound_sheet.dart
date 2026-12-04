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
    final active = _service.activeTrackIds;
    return Container(
      height: MediaQuery.sizeOf(context).height * .86,
      decoration: BoxDecoration(
          color: AppTheme.paperBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      child: SafeArea(
          top: false,
          child: Column(children: [
            const SizedBox(height: 12),
            Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                    color: AppTheme.borderLight,
                    borderRadius: BorderRadius.circular(4))),
            Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 12, 8),
                child: Row(children: [
                  Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                          color: accent.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(15)),
                      child: SoundHumIcon(
                          isActive: _service.isPlaying,
                          color: accent,
                          size: 21)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Ambient sounds',
                            style: TextStyle(
                                color: ink,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                        Text(
                            active.isEmpty
                                ? 'Choose sounds for your focus session'
                                : '${active.length} sound${active.length == 1 ? '' : 's'} in your mix',
                            style: TextStyle(color: muted, fontSize: 12)),
                      ])),
                  IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: ink)),
                ])),
            Expanded(
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                  Text('QUICK MIXES',
                      style: TextStyle(
                          color: muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1)),
                  const SizedBox(height: 9),
                  SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final preset in kAmbientPresets)
                          Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(preset.name),
                                avatar: Icon(preset.icon, size: 17),
                                selected: _service.activePresetId == preset.id,
                                onSelected: (_) async {
                                  await _service.applyPreset(preset);
                                  widget.onSelectSound?.call(_service.activeId);
                                },
                              )),
                      ])),
                  const SizedBox(height: 18),
                  Container(
                      padding: const EdgeInsets.fromLTRB(14, 8, 12, 4),
                      decoration: BoxDecoration(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppTheme.borderLight)),
                      child: Column(children: [
                        Row(children: [
                          Icon(Icons.volume_up_rounded,
                              color: accent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text('Overall volume',
                                  style: TextStyle(
                                      color: ink,
                                      fontWeight: FontWeight.w800))),
                          Text('${(_service.masterVolume * 100).round()}%',
                              style: TextStyle(color: muted)),
                          IconButton(
                              tooltip: _service.isMuted
                                  ? 'Unmute sounds'
                                  : 'Mute sounds',
                              onPressed:
                                  active.isEmpty ? null : _service.toggleMute,
                              icon: Icon(_service.isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_outlined)),
                        ]),
                        Slider(
                            value: _service.masterVolume,
                            onChanged: _service.setMasterVolume,
                            activeColor: accent,
                            semanticFormatterCallback: (value) =>
                                'Overall volume ${(value * 100).round()} percent'),
                      ])),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(
                        child: Text('SOUNDS',
                            style: TextStyle(
                                color: muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1))),
                    if (active.isNotEmpty)
                      TextButton(
                          onPressed: () async {
                            await _service.clearAll();
                            widget.onSelectSound?.call('none');
                          },
                          child: const Text('Clear mix'))
                  ]),
                  for (final category in AmbientCategory.values) ...[
                    Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 8),
                        child: Text(
                            switch (category) {
                              AmbientCategory.weather => 'Weather',
                              AmbientCategory.nature => 'Nature',
                              AmbientCategory.focus => 'Focus',
                            },
                            style: TextStyle(
                                color: ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w800))),
                    for (final sound
                        in kAmbientSounds.where((s) => s.category == category))
                      Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                              decoration: BoxDecoration(
                                  color: AppTheme.cardWhite,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: active.contains(sound.id)
                                          ? accent
                                          : AppTheme.borderLight)),
                              child: Column(children: [
                                Material(
                                    color: Colors.transparent,
                                    child: SwitchListTile.adaptive(
                                        value: active.contains(sound.id),
                                        onChanged: (_) => _toggle(sound.id),
                                        secondary: Icon(sound.icon,
                                            color: active.contains(sound.id)
                                                ? accent
                                                : muted),
                                        title: Text(sound.label,
                                            style: TextStyle(
                                                color: ink,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700)),
                                        subtitle: Text(sound.subtitle,
                                            style: TextStyle(
                                                color: muted, fontSize: 12)),
                                        activeTrackColor: accent)),
                                if (active.contains(sound.id))
                                  Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 4),
                                      child: Row(children: [
                                        Icon(Icons.volume_down_rounded,
                                            size: 18, color: muted),
                                        Expanded(
                                            child: Slider(
                                                value: _service
                                                    .getTrackVolume(sound.id),
                                                onChanged: (value) =>
                                                    _service.setTrackVolume(
                                                        sound.id, value),
                                                activeColor: accent,
                                                semanticFormatterCallback:
                                                    (value) =>
                                                        '${sound.label} volume ${(value * 100).round()} percent')),
                                        Text(
                                            '${(_service.getTrackVolume(sound.id) * 100).round()}%',
                                            style: TextStyle(
                                                color: muted, fontSize: 12)),
                                      ])),
                              ]))),
                  ],
                ])),
          ])),
    );
  }
}
