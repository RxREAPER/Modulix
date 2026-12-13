import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/app_state_provider.dart';
import '../../widgets/profile/profile_customization.dart';
import 'study_atlas.dart';

final onboardingSavingProvider = StateProvider<bool>((ref) => false);

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.replay = false});
  final bool replay;
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  static const draftKey = 'modulix_study_desk_draft';
  final name = TextEditingController();
  SharedPreferences? prefs;
  int scene = 0;
  String edition = 'marrow_8', avatar = 'letter', color = 'indigo';
  bool ready = false, saving = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final profile = ref.read(appStateProvider).valueOrNull;
    name.text =
        profile?.doctorName == 'Doctor' ? '' : profile?.doctorName ?? '';
    edition = profile?.activeEdition ?? edition;
    avatar = profile?.avatarIconId ?? avatar;
    color = profile?.avatarColorId ?? color;
    if (!widget.replay) {
      try {
        final draft = jsonDecode(prefs?.getString(draftKey) ?? 'null');
        if (draft is Map) {
          if (draft['scene'] is int) {
            scene = (draft['scene'] as int).clamp(0, 2);
          }
          if (draft['name'] is String) name.text = draft['name'];
          if (['marrow_8', 'marrow_6_5'].contains(draft['edition'])) {
            edition = draft['edition'];
          }
          if (draft['avatar'] is String) avatar = draft['avatar'];
          if (draft['color'] is String) color = draft['color'];
        }
      } on FormatException {/* Start fresh with the stored profile. */}
    }
    setState(() => ready = true);
  }

  void _draft() {
    if (!widget.replay) {
      prefs?.setString(
          draftKey,
          jsonEncode({
            'scene': scene,
            'name': name.text,
            'edition': edition,
            'avatar': avatar,
            'color': color
          }));
    }
  }

  void _move(int next) {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    setState(() => scene = next);
    _draft();
  }

  Future<void> _finish(String route) async {
    if (saving) return;
    final router = GoRouter.of(context);
    final guard = ref.read(onboardingSavingProvider.notifier);
    setState(() => saving = true);
    guard.state = true;
    try {
      await ref.read(appStateProvider.notifier).completeOnboarding(
          doctorName: name.text,
          activeEdition: edition,
          avatarColorId: color,
          avatarIconId: avatar);
      await prefs?.remove(draftKey);
      if (mounted) router.go(route);
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Couldn’t save your desk. Please try again.')));
      }
    } finally {
      guard.state = false;
    }
  }

  Future<void> _personalize() async {
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => StatefulBuilder(
            builder: (context, refresh) => SafeArea(
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        children: [
                      Text('Personalize your bookplate',
                          style: Theme.of(context).textTheme.titleLarge),
                      Wrap(spacing: 6, children: [
                        for (final p in kProfilePalette)
                          ChoiceChip(
                              label: Text(p.label),
                              selected: color == p.id,
                              onSelected: (_) {
                                setState(() => color = p.id);
                                refresh(() {});
                                _draft();
                              })
                      ]),
                      const Divider(),
                      Wrap(spacing: 6, children: [
                        for (final a in kProfileAvatars)
                          ChoiceChip(
                              avatar: ProfileAvatar(
                                  size: 24,
                                  iconId: a.id,
                                  colorId: color,
                                  doctorName: name.text),
                              label: Text(a.label),
                              selected: avatar == a.id,
                              onSelected: (_) {
                                setState(() => avatar = a.id);
                                refresh(() {});
                                _draft();
                              })
                      ]),
                      FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Done')),
                    ]))));
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    const titles = [
      'Set up your study desk',
      'Make it yours',
      'Where would you like to start?'
    ];
    return PopScope(
        canPop: scene == 0 && !saving,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !saving && scene > 0) _move(scene - 1);
        },
        child: Scaffold(
            body: SafeArea(
                child: !ready
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(22, 10, 22, 32),
                        children: [
                            Row(children: [
                              if (scene > 0)
                                BackButton(
                                    onPressed:
                                        saving ? null : () => _move(scene - 1)),
                              Text('Modulix',
                                  style: theme.textTheme.titleLarge),
                              const Spacer(),
                              if (widget.replay)
                                IconButton(
                                    tooltip: 'Close',
                                    onPressed: saving
                                        ? null
                                        : () {
                                            if (context.canPop()) {
                                              context.pop();
                                            } else {
                                              context.go('/');
                                            }
                                          },
                                    icon: const Icon(Icons.close))
                            ]),
                            const SizedBox(height: 18),
                            DecoratedBox(
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: dark
                                            ? [
                                                const Color(0xff243733),
                                                const Color(0xff172421)
                                              ]
                                            : [
                                                const Color(0xffe5e7d4),
                                                const Color(0xffc4cdbc)
                                              ])),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 30),
                                    child: StudyAtlas(
                                        open: scene == 1,
                                        edition: edition,
                                        accent: profileAvatarColor(color),
                                        onEdition: (v) {
                                          HapticFeedback.selectionClick();
                                          setState(() => edition = v);
                                          _draft();
                                        }))),
                            const SizedBox(height: 26),
                            Semantics(
                                header: true,
                                child: Text(titles[scene],
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700))),
                            const SizedBox(height: 14),
                            if (scene == 0) ...[
                              const Text(
                                  'Choose your syllabus and your first study activity.'),
                              const SizedBox(height: 24),
                              FilledButton.icon(
                                  onPressed: () => _move(1),
                                  icon: const Icon(Icons.menu_book),
                                  label: const Text('Open my atlas'))
                            ],
                            if (scene == 1) ...[
                              TextField(
                                  controller: name,
                                  textCapitalization: TextCapitalization.words,
                                  onChanged: (_) => _draft(),
                                  decoration: const InputDecoration(
                                      labelText: 'Your name (optional)',
                                      border: OutlineInputBorder())),
                              ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: ProfileAvatar(
                                      size: 36,
                                      iconId: avatar,
                                      colorId: color,
                                      doctorName: name.text),
                                  title: const Text('Personalize bookplate'),
                                  trailing: const Icon(Icons.tune),
                                  onTap: _personalize),
                              FilledButton(
                                  onPressed: () => _move(2),
                                  child: const Text('Continue')),
                            ],
                            if (scene == 2) ...[
                              for (final target in [
                                (
                                  Icons.menu_book,
                                  'Explore curriculum',
                                  '/curriculum'
                                ),
                                (Icons.edit_note, 'Plan a task', '/tasks/new'),
                                (Icons.timer_outlined, 'Set up Focus', '/timer?setup=true')
                              ])
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(target.$1),
                                    title: Text(target.$2),
                                    trailing: const Icon(Icons.arrow_forward),
                                    onTap: saving
                                        ? null
                                        : () => _finish(target.$3)),
                              TextButton(
                                  onPressed: saving ? null : () => _finish('/'),
                                  child: const Text('Go to Home')),
                            ],
                          ]))));
  }
}
