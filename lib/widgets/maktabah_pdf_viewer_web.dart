import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

class MaktabahPdfViewer extends StatefulWidget {
  const MaktabahPdfViewer({super.key, required this.assetPath});

  final String assetPath;

  @override
  State<MaktabahPdfViewer> createState() => _MaktabahPdfViewerState();
}

class _MaktabahPdfViewerState extends State<MaktabahPdfViewer> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType =
        'maktabah-pdf-${widget.assetPath.hashCode}-${identityHashCode(this)}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final segments = widget.assetPath.split('/');
      final encodedPath = segments
          .map((segment) => Uri.encodeComponent(segment))
          .join('/');
      final pdfUrl = Uri.base.resolve('assets/$encodedPath').toString();

      final iframe = html.IFrameElement()
        ..src = pdfUrl
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allowFullscreen = true;
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
