import 'package:flutter/material.dart';

class StudyNewspaperCard extends StatelessWidget {
  const StudyNewspaperCard({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          'Open the Free Press Journal Republic Day edition from January 26, 1950',
      child: SizedBox(
        height: 218,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 8,
              right: 3,
              top: 8,
              bottom: 0,
              child: Transform.rotate(
                angle: .012,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4D5B9),
                    borderRadius: BorderRadius.circular(7),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.22),
                        blurRadius: 10,
                        offset: const Offset(1, 5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Material(
                elevation: 3,
                color: const Color(0xFF1D1B19),
                shadowColor: Colors.black.withOpacity(.25),
                borderRadius: BorderRadius.circular(7),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/study_newspaper_cover.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8C66E),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(.32),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'READ ISSUE',
                                  style: TextStyle(
                                    color: Color(0xFF3B1017),
                                    fontSize: 9,
                                    letterSpacing: .8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(width: 5),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Color(0xFF3B1017),
                                  size: 13,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
