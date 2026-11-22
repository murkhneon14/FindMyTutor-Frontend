import 'dart:math' as math;

import 'package:flutter/material.dart';

class StudyShelfBookData {
  const StudyShelfBookData({
    required this.id,
    required this.title,
    required this.detail,
    this.pdfUrl,
    this.pdfAssetPath,
    this.coverAssetPath,
    required this.color,
    required this.accent,
    required this.icon,
  });

  final String id;
  final String title;
  final String detail;
  final String? pdfUrl;
  final String? pdfAssetPath;
  final String? coverAssetPath;
  final Color color;
  final Color accent;
  final IconData icon;
}

class StudyShelfBooks extends StatefulWidget {
  const StudyShelfBooks({
    required this.books,
    required this.onOpenBook,
    super.key,
  });

  final List<StudyShelfBookData> books;
  final ValueChanged<StudyShelfBookData> onOpenBook;

  @override
  State<StudyShelfBooks> createState() => _StudyShelfBooksState();
}

class _StudyShelfBooksState extends State<StudyShelfBooks> {
  String? _selectedBookId;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 246,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF332018), Color(0xFF543322), Color(0xFF2A1912)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x260D0502),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _WoodGrainPainter())),
          Positioned(
            left: 0,
            right: 0,
            bottom: 19,
            height: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF9B693E).withOpacity(.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(.35),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 23,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF8A5733), Color(0xFF492B1C)],
                ),
                border: Border(
                  top: BorderSide(color: Color(0xFFB98551), width: 1.2),
                ),
              ),
            ),
          ),
          ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: widget.books.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final book = widget.books[index];
              return _StudyShelfBookCard(
                key: ValueKey(book.id),
                book: book,
                isSelected: _selectedBookId == book.id,
                onSelect: () => setState(() => _selectedBookId = book.id),
                onOpen: () => widget.onOpenBook(book),
              );
            },
          ),
          Positioned(
            right: 12,
            bottom: 3,
            child: IgnorePointer(
              child: Text(
                'SWIPE TO BROWSE',
                style: TextStyle(
                  color: const Color(0xFFFFE5B0).withOpacity(.72),
                  letterSpacing: 1.25,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudyShelfBookCard extends StatefulWidget {
  const _StudyShelfBookCard({
    required this.book,
    required this.isSelected,
    required this.onSelect,
    required this.onOpen,
    super.key,
  });

  final StudyShelfBookData book;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onOpen;

  @override
  State<_StudyShelfBookCard> createState() => _StudyShelfBookCardState();
}

class _StudyShelfBookCardState extends State<_StudyShelfBookCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _turn;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 430),
      reverseDuration: const Duration(milliseconds: 340),
    );
    _turn = Tween<double>(
      begin: .52,
      end: 0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _scale = Tween<double>(
      begin: .94,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    if (widget.isSelected) _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant _StudyShelfBookCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected != oldWidget.isSelected) {
      if (widget.isSelected) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  void _handleTap() {
    if (widget.isSelected && _controller.isCompleted) {
      widget.onOpen();
    } else {
      widget.onSelect();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    return GestureDetector(
      onTap: _handleTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final matrix = Matrix4.identity()
            ..setEntry(3, 2, .0015)
            ..rotateY(_turn.value);
          return Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: Transform.scale(scale: _scale.value, child: child),
          );
        },
        child: SizedBox(
          width: book.coverAssetPath == null ? 142 : 158,
          height: 190,
          child: Stack(
            children: [
              Positioned(
                left: 9,
                right: 1,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9D7B5),
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(7),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.38),
                        blurRadius: 8,
                        offset: const Offset(3, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 2,
                bottom: 1,
                width: 15,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.lerp(book.color, Colors.black, .25),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(6),
                    ),
                    border: Border(
                      right: BorderSide(
                        color: book.accent.withOpacity(.7),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 4,
                top: 2,
                bottom: 2,
                child: Container(
                  padding: book.coverAssetPath == null
                      ? const EdgeInsets.fromLTRB(12, 12, 10, 10)
                      : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        book.color,
                        Color.lerp(book.color, Colors.black, .25)!,
                      ],
                    ),
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(6),
                    ),
                    border: Border.all(
                      color: book.accent.withOpacity(.64),
                      width: 1,
                    ),
                  ),
                  child: book.coverAssetPath == null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(book.icon, color: book.accent, size: 20),
                                const Spacer(),
                                Text(
                                  'NCERT',
                                  style: TextStyle(
                                    color: book.accent.withOpacity(.9),
                                    fontSize: 8,
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              book.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFFFFF6E3),
                                height: 1.08,
                                fontFamily: 'Georgia',
                                fontSize: book.title.length > 24 ? 14 : 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Container(
                              height: 1,
                              color: book.accent.withOpacity(.65),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              book.detail.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: book.accent,
                                fontSize: 7,
                                letterSpacing: .65,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        )
                      : ClipRRect(
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(5),
                          ),
                          child: Image.asset(
                            book.coverAssetPath!,
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                            errorBuilder: (context, error, stackTrace) =>
                                ColoredBox(
                                  color: book.color,
                                  child: Center(
                                    child: Icon(
                                      book.icon,
                                      color: book.accent,
                                      size: 30,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                ),
              ),
              if (widget.isSelected && book.coverAssetPath == null)
                Positioned(
                  left: 20,
                  right: 10,
                  bottom: 10,
                  child: IgnorePointer(
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        color: book.accent,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(.22),
                            blurRadius: 5,
                          ),
                        ],
                      ),
                      child: const Text(
                        'TAP AGAIN TO READ',
                        style: TextStyle(
                          color: Color(0xFF382418),
                          fontSize: 7,
                          letterSpacing: .7,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WoodGrainPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 7; i++) {
      final y = 24.0 + i * 34;
      paint
        ..color = const Color(0xFFFFD9A0).withOpacity(i.isEven ? .045 : .025)
        ..strokeWidth = i.isEven ? 1.2 : .7;
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width; x += 52) {
        path.quadraticBezierTo(
          x + 24,
          y + math.sin((x / 52) + i) * 3.5,
          x + 52,
          y,
        );
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WoodGrainPainter oldDelegate) => false;
}
