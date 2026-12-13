import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The edition controls sit on the stationary leaf underneath the hinged cover.
class StudyAtlas extends StatelessWidget {
  const StudyAtlas(
      {super.key,
      required this.open,
      required this.edition,
      required this.onEdition,
      required this.accent});
  final bool open;
  final String edition;
  final ValueChanged<String> onEdition;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final paper = dark ? const Color(0xff343631) : const Color(0xfffaf2de);
    final ink = dark ? const Color(0xfffff3db) : const Color(0xff26392e);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(builder: (context, box) {
      final width = math.min(box.maxWidth * .84, 340.0);
      return TweenAnimationBuilder<double>(
        tween: Tween(end: open ? 1 : 0),
        duration: reduced ? Duration.zero : const Duration(milliseconds: 620),
        curve: Curves.easeInOutCubic,
        builder: (context, t, _) => CustomPaint(
            painter: _DeskObjects(t, dark),
            child: Transform.translate(
                offset: Offset(-box.maxWidth * .09 * (1 - t), 0),
                child: Transform.scale(
                    scale: .78 + .22 * t,
                    child: Align(
                      child: Transform.rotate(
                          angle: -.065 * (1 - t),
                          child: SizedBox(
                              width: width,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                      width: width,
                                      constraints:
                                          const BoxConstraints(minHeight: 236),
                                      padding: const EdgeInsets.fromLTRB(
                                          23, 16, 14, 16),
                                      decoration: BoxDecoration(
                                          color: paper,
                                          borderRadius:
                                              BorderRadius.circular(9),
                                          border: Border(
                                              left: BorderSide(
                                                  color: accent, width: 6)),
                                          boxShadow: const [
                                            BoxShadow(
                                                color: Color(0x33000000),
                                                offset: Offset(2, 7),
                                                blurRadius: 12)
                                          ]),
                                      child: ExcludeSemantics(
                                          excluding: !open,
                                          child: IgnorePointer(
                                              ignoring: !open || t < .85,
                                              child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text('Syllabus edition',
                                                        style: TextStyle(
                                                            color: ink,
                                                            fontSize: 22,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700)),
                                                    const SizedBox(height: 12),
                                                    for (final choice in [
                                                      (
                                                        'marrow_8',
                                                        'Marrow Edition 8'
                                                      ),
                                                      (
                                                        'marrow_6_5',
                                                        'Marrow Edition 6.5'
                                                      )
                                                    ])
                                                      Semantics(
                                                          selected: edition ==
                                                              choice.$1,
                                                          child: Material(
                                                              color: edition ==
                                                                      choice.$1
                                                                  ? ink.withValues(
                                                                      alpha:
                                                                          .10)
                                                                  : Colors
                                                                      .transparent,
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                      8),
                                                              child: ListTile(
                                                                  contentPadding: const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          8),
                                                                  title: Text(
                                                                      choice.$2,
                                                                      style: TextStyle(color: ink)),
                                                                  trailing: Icon(edition == choice.$1 ? Icons.radio_button_checked : Icons.radio_button_off, color: ink),
                                                                  onTap: () => onEdition(choice.$1)))),
                                                  ])))),
                                  if (t < 1)
                                    Positioned.fill(
                                        child: IgnorePointer(
                                            child: ExcludeSemantics(
                                                child: Transform(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    transform:
                                                        Matrix4.identity()
                                                          ..setEntry(
                                                              3, 2, .0015)
                                                          ..rotateY(
                                                              t * math.pi * .5),
                                                    child: DecoratedBox(
                                                        decoration: BoxDecoration(
                                                            color: const Color(
                                                                0xff214e46),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        8),
                                                            border: Border(
                                                                left: BorderSide(
                                                                    color: Colors
                                                                        .black
                                                                        .withValues(
                                                                            alpha:
                                                                                .25),
                                                                    width: 9))),
                                                        child: Stack(
                                                            fit:
                                                                StackFit.expand,
                                                            children: [
                                                              Padding(
                                                                  padding:
                                                                      const EdgeInsets
                                                                          .all(
                                                                          9),
                                                                  child: DecoratedBox(
                                                                      decoration:
                                                                          BoxDecoration(
                                                                              border: Border.all(color: const Color(0xffbba576))))),
                                                              Column(
                                                                  mainAxisAlignment:
                                                                      MainAxisAlignment
                                                                          .center,
                                                                  children: [
                                                                    Image.asset(
                                                                        'assets/icons/subjects/anatomy.png',
                                                                        height:
                                                                            118,
                                                                        fit: BoxFit
                                                                            .contain,
                                                                        color: const Color(
                                                                            0xffeee0b9),
                                                                        colorBlendMode:
                                                                            BlendMode.srcIn),
                                                                    const SizedBox(
                                                                        height:
                                                                            6),
                                                                    const Text(
                                                                        'Medical Atlas',
                                                                        style: TextStyle(
                                                                            fontFamily:
                                                                                'EBGaramond',
                                                                            fontSize:
                                                                                29,
                                                                            color:
                                                                                Color(0xffffedc2))),
                                                                  ]),
                                                            ])))))),
                                ],
                              ))),
                    )))),
      );
    });
  }
}

/// The loose study objects recede as the atlas comes forward.
class _DeskObjects extends CustomPainter {
  const _DeskObjects(this.open, this.dark);
  final double open;
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    if (open >= 1) return;
    final fade = 1 - open;
    final ink = dark ? const Color(0xffbac9b6) : const Color(0xff546859);
    final paint = Paint()
      ..color = ink.withValues(alpha: .14 * fade)
      ..strokeWidth = 1;
    // Ruled drafting mat.
    for (double x = 8; x < size.width; x += 18) {
      for (double y = 5; y < size.height; y += 18) {
        canvas.drawCircle(Offset(x, y), .85, paint);
      }
    }
    canvas.save();
    canvas.translate(size.width * (.80 + .09 * open), size.height * .26);
    canvas.rotate(.13);
    final slip = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-37, -37, 74, 84), const Radius.circular(4));
    paint.color =
        Color.lerp(const Color(0xffe5e7d4), const Color(0xfff6eacb), fade)!
            .withValues(alpha: fade);
    canvas.drawRRect(slip, paint);
    paint.color = ink.withValues(alpha: .55 * fade);
    for (int i = 0; i < 4; i++) {
      final y = -18.0 + i * 14;
      canvas.drawLine(Offset(-19, y), Offset(i == 3 ? 6 : 24, y), paint);
    }
    canvas.restore();
    canvas.save();
    canvas.translate(size.width * (.84 + .09 * open), size.height * .78);
    final radius = math.min(34.0, size.width * .10);
    paint.color = const Color(0xffb77851).withValues(alpha: fade);
    canvas.drawCircle(Offset.zero, radius + 3, paint);
    paint.color = const Color(0xfff4e7cc).withValues(alpha: fade);
    canvas.drawCircle(Offset.zero, radius, paint);
    paint.color = const Color(0xff39534c).withValues(alpha: fade);
    for (int i = 0; i < 30; i++) {
      canvas.drawLine(Offset(0, -radius + 3),
          Offset(0, -radius + (i % 5 == 0 ? 9 : 6)), paint);
      canvas.rotate(2 * math.pi / 30);
    }
    paint.strokeWidth = 3;
    canvas.drawLine(Offset.zero, Offset(radius * .43, -radius * .41), paint);
    canvas.drawCircle(Offset.zero, 3, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DeskObjects old) => old.open != open || old.dark != dark;
}
