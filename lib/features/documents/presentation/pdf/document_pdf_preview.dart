import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../pdf/document_pdf.dart';
import '../../pdf/printable_document.dart';

/// A document's PDF in its template, as the customer will see it.
class DocumentPdfPreview extends StatelessWidget {
  const DocumentPdfPreview({super.key, required this.printable, this.accent});

  final PrintableDocument printable;

  /// ARGB colour to preview instead of the business colour.
  final int? accent;

  @override
  Widget build(BuildContext context) {
    final p = printable;
    return PdfPagesPreview(
      content: (
        p.document,
        p.business,
        p.template,
        p.paidPaise,
        p.creditedPaise,
        p.related,
        accent,
      ),
      build: () => DocumentPdf.build(p, accent: accent),
      label: p.jobName,
    );
  }
}

/// A PDF drawn page by page to fit the width.
///
/// It redraws a moment after [content] changes, so typing in the editor
/// stays smooth, and keeps showing the previous pages until the new ones
/// are ready.
class PdfPagesPreview extends StatefulWidget {
  const PdfPagesPreview({
    super.key,
    required this.content,
    required this.build,
    required this.label,
    this.delay = const Duration(milliseconds: 400),
  });

  /// What the PDF shows; a change (by `==`) redraws it.
  final Object content;

  /// Makes the PDF for the current [content].
  final Future<Uint8List> Function() build;

  /// Names the pages for screen readers.
  final String label;
  final Duration delay;

  @override
  State<PdfPagesPreview> createState() => _PdfPagesPreviewState();
}

class _PdfPagesPreviewState extends State<PdfPagesPreview> {
  /// Whether this platform can draw PDF pages (not in widget tests). The
  /// answer is kept, not the future, which belongs to the zone it ran in.
  static bool? _canRaster;

  List<ui.Image> _pages = const [];
  Object? _error;
  bool _unavailable = false;
  bool _busy = false;
  Timer? _timer;
  var _run = 0;

  /// Resolution the layout asks for, and the one the pages were drawn at.
  double _dpi = 0;
  double _drawnDpi = 0;

  @override
  void didUpdateWidget(PdfPagesPreview old) {
    super.didUpdateWidget(old);
    if (old.content != widget.content) _schedule(widget.delay);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _run++;
    for (final page in _pages) {
      page.dispose();
    }
    super.dispose();
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, _draw);
  }

  Future<void> _draw() async {
    final run = ++_run;
    final dpi = _dpi;
    setState(() => _busy = true);
    try {
      _canRaster ??= (await Printing.info()).canRaster;
      if (!_canRaster!) {
        if (mounted) {
          setState(() {
            _unavailable = true;
            _busy = false;
          });
        }
        return;
      }
      final bytes = await widget.build();
      final pages = <ui.Image>[];
      await for (final page in Printing.raster(bytes, dpi: dpi)) {
        pages.add(await page.toImage());
      }
      if (!mounted || run != _run) {
        for (final page in pages) {
          page.dispose();
        }
        return;
      }
      final previous = _pages;
      setState(() {
        _pages = pages;
        _drawnDpi = dpi;
        _error = null;
        _busy = false;
      });
      for (final page in previous) {
        page.dispose();
      }
    } catch (error) {
      if (mounted && run == _run) {
        setState(() {
          _error = error;
          _busy = false;
        });
      }
    }
  }

  /// Picks a resolution for [width] logical pixels and redraws when it
  /// differs enough from the drawn one, e.g. after the window is resized.
  void _fit(double width) {
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    final dpi = (pixels / (PdfPageFormat.a4.width / PdfPageFormat.inch)).clamp(
      60.0,
      220.0,
    );
    if (_dpi == 0 || (dpi - _dpi).abs() > _dpi * 0.2) {
      final first = _dpi == 0;
      _dpi = dpi;
      if (first || (dpi - _drawnDpi).abs() > _drawnDpi * 0.2) {
        _schedule(first ? Duration.zero : const Duration(milliseconds: 250));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHigh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const padding = 16.0;
          final pageWidth = (constraints.maxWidth - 2 * padding).clamp(
            0.0,
            900.0,
          );
          _fit(pageWidth);

          if (_unavailable) {
            return const _Notice(
              icon: Icons.picture_as_pdf_outlined,
              title: 'Preview is not available here',
              message: 'Print or save the PDF to see it.',
            );
          }
          if (_error != null && _pages.isEmpty) {
            return _Notice(
              icon: Icons.error_outline,
              title: 'Could not draw the preview',
              message: '$_error',
            );
          }
          return Stack(
            children: [
              if (_pages.isEmpty)
                const Center(child: CircularProgressIndicator())
              else
                ListView.separated(
                  padding: const EdgeInsets.all(padding),
                  itemCount: _pages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final page = _pages[index];
                    return Center(
                      child: SizedBox(
                        width: pageWidth,
                        child: AspectRatio(
                          aspectRatio: page.width / page.height,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: theme.colorScheme.shadow.withValues(
                                    alpha: 0.18,
                                  ),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Semantics(
                              image: true,
                              label:
                                  'Page ${index + 1} of ${_pages.length} of '
                                  '${widget.label}',
                              child: RawImage(
                                image: page,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              if (_busy && _pages.isNotEmpty)
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
