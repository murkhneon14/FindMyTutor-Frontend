import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'study_shelf_books.dart';

class StudyBookReaderScreen extends StatefulWidget {
  const StudyBookReaderScreen({required this.book, super.key});

  final StudyShelfBookData book;

  @override
  State<StudyBookReaderScreen> createState() => _StudyBookReaderScreenState();
}

class _StudyBookReaderScreenState extends State<StudyBookReaderScreen> {
  String? _pdfPath;
  Object? _error;
  bool _loading = true;
  int? _pagesCount;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _loadBook();
  }

  Future<void> _loadBook() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tempDir = await getTemporaryDirectory();
      final pdfFile = File(
        '${tempDir.path}${Platform.pathSeparator}${widget.book.id}.pdf',
      );
      if (!await pdfFile.exists() || await pdfFile.length() == 0) {
        if (widget.book.pdfAssetPath case final assetPath?) {
          final data = await rootBundle.load(assetPath);
          final bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
          await pdfFile.writeAsBytes(bytes, flush: true);
        } else {
          final pdfUrl = widget.book.pdfUrl;
          if (pdfUrl == null) {
            throw Exception('This book has no PDF source.');
          }
          final client = http.Client();
          try {
            final response = await client
                .send(http.Request('GET', Uri.parse(pdfUrl)))
                .timeout(const Duration(seconds: 90));
            if (response.statusCode < 200 || response.statusCode >= 300) {
              throw Exception(
                'This book could not be downloaded. Please try again.',
              );
            }
            await response.stream.pipe(pdfFile.openWrite());
          } finally {
            client.close();
          }
        }
      }
      final signature = await pdfFile.openRead(0, 5).first;
      if (String.fromCharCodes(signature) != '%PDF-') {
        await pdfFile.delete();
        throw Exception('This link did not return a valid PDF.');
      }
      if (!mounted) return;
      setState(() {
        _pdfPath = pdfFile.path;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const wine = Color(0xFF3B1017);
    const gold = Color(0xFFE8C66E);
    final missingPdfSource =
        widget.book.pdfAssetPath == null && widget.book.pdfUrl == null;
    return Scaffold(
      backgroundColor: const Color(0xFFF2ECE2),
      appBar: AppBar(
        backgroundColor: wine,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.book.detail,
              style: const TextStyle(color: gold, fontSize: 11),
            ),
          ],
        ),
        actions: [
          if (_pagesCount != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${_currentPage + 1} / $_pagesCount',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8E202B)),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.menu_book_rounded, size: 42, color: wine),
                    const SizedBox(height: 12),
                    const Text(
                      'Couldn’t open this book',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: wine,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      missingPdfSource
                          ? 'This book needs a hosted PDF link before it can be opened.'
                          : 'Check your connection and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loadBook,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : PDFView(
              key: ValueKey(widget.book.id),
              filePath: _pdfPath,
              fitPolicy: FitPolicy.WIDTH,
              enableSwipe: true,
              swipeHorizontal: true,
              autoSpacing: true,
              pageFling: true,
              backgroundColor: const Color(0xFFF2ECE2),
              onRender: (pages) {
                if (mounted) setState(() => _pagesCount = pages);
              },
              onPageChanged: (page, pages) {
                if (!mounted) return;
                setState(() {
                  _currentPage = page ?? 0;
                  _pagesCount = pages ?? _pagesCount;
                });
              },
              onError: (error) {
                if (mounted) setState(() => _error = error);
              },
            ),
    );
  }
}
