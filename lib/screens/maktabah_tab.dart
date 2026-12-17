import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'package:flutter/foundation.dart';

import '../widgets/maktabah_pdf_viewer.dart';

class MaktabahBook {
  const MaktabahBook({
    required this.number,
    required this.title,
    required this.assetPath,
  });

  final int number;
  final String title;
  final String assetPath;
}

class MaktabahTab extends StatefulWidget {
  const MaktabahTab({super.key});

  @override
  State<MaktabahTab> createState() => _MaktabahTabState();
}

class _MaktabahTabState extends State<MaktabahTab> {
  static const books = <MaktabahBook>[
    MaktabahBook(
      number: 1,
      title: 'Niat yang Dihadiran ketika Menuntut Ilmu',
      assetPath: 'Awrad/1._NIAT_YANG_DI_HADIRKAN_KETIKA_MENUNTUT_ILMU.pdf',
    ),
    MaktabahBook(
      number: 2,
      title: '10 Hajat kepada Allah',
      assetPath: 'Awrad/2._10_HAJAT_KEPADA_ALLAH.pdf',
    ),
    MaktabahBook(
      number: 3,
      title: 'Ratib Al-Attas',
      assetPath: 'Awrad/3._RATIB_AL-ATTAS-4-16.pdf',
    ),
    MaktabahBook(
      number: 4,
      title: 'Sholawat Badawy Qubra & Sholawat Sepuluh',
      assetPath: 'Awrad/4._SHOLAWAT_BADAWY_QUBRA_SHOLAWAT_SEPULUH_-17-20.pdf',
    ),
    MaktabahBook(
      number: 5,
      title: 'Zikir Benteng Iman',
      assetPath: 'Awrad/5._ZIKIR_BENTENG_IMAN_21.pdf',
    ),
    MaktabahBook(
      number: 6,
      title: 'Tata Cara Sholat Hajat',
      assetPath: 'Awrad/6._TATA_CARA_SHOLAT_HAJAT_22.pdf',
    ),
    MaktabahBook(
      number: 7,
      title: 'Ratib Al-Haddad',
      assetPath: 'Awrad/7._RATIB_AL-HADDAD-23-32.pdf',
    ),
    MaktabahBook(
      number: 8,
      title: 'Surah As-Sajdah',
      assetPath: 'Awrad/8._SURAH_AS-SAJADAH-33-38.pdf',
    ),
    MaktabahBook(
      number: 9,
      title: 'Surah Al-Mulk',
      assetPath: 'Awrad/9._SURAH_AL-MULK-39-43.pdf',
    ),
    MaktabahBook(
      number: 10,
      title: 'Tasbih yang Sangat Agung',
      assetPath: 'Awrad/10._TASBIH_YANG_SANGAT_AGUNG-44.pdf',
    ),
    MaktabahBook(
      number: 11,
      title: 'Aturan Bertahlil dan Doa Haul',
      assetPath: 'Awrad/11._ATURAN_BERTAHLIL_DAN_DOA_HAUL-45-58.pdf',
    ),
  ];

  final TextEditingController _searchController = TextEditingController();
  List<MaktabahBook> _filteredBooks = books;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filter(String query) {
    final normalized = query.trim().toLowerCase();
    setState(() {
      _filteredBooks = normalized.isEmpty
          ? books
          : books
                .where(
                  (book) =>
                      book.title.toLowerCase().contains(normalized) ||
                      book.number.toString() == normalized,
                )
                .toList();
    });
  }

  void _openBook(MaktabahBook book) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MaktabahPdfScreen(book: book)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: _filter,
            decoration: const InputDecoration(
              hintText: 'Cari kitab atau zikir...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
        ),
        Expanded(
          child: _filteredBooks.isEmpty
              ? const Center(child: Text('Buku tidak ditemukan'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _filteredBooks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final book = _filteredBooks[index];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${book.number}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          book.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text('Awrad • Dokumen PDF'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openBook(book),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class MaktabahPdfScreen extends StatefulWidget {
  const MaktabahPdfScreen({super.key, required this.book});

  final MaktabahBook book;

  @override
  State<MaktabahPdfScreen> createState() => _MaktabahPdfScreenState();
}

class _MaktabahPdfScreenState extends State<MaktabahPdfScreen> {
  PdfControllerPinch? _controller;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _controller = PdfControllerPinch(
        document: PdfDocument.openAsset(widget.book.assetPath),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.book.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (!kIsWeb) ...[
            IconButton(
              tooltip: 'Halaman sebelumnya',
              onPressed: () => _controller?.previousPage(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
              ),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            if (_controller != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: PdfPageNumber(
                  controller: _controller!,
                  builder: (_, loadingState, page, pagesCount) {
                    if (loadingState == PdfLoadingState.loading) {
                      return const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    return Center(
                      child: Text(
                        '$page/${pagesCount ?? 0}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    );
                  },
                ),
              ),
            IconButton(
              tooltip: 'Halaman berikutnya',
              onPressed: () => _controller?.nextPage(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
              ),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ],
      ),
      body: kIsWeb
          ? MaktabahPdfViewer(assetPath: widget.book.assetPath)
          : _controller == null
          ? const SizedBox.shrink()
          : PdfViewPinch(
              controller: _controller!,
              builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
                options: const DefaultBuilderOptions(),
                documentLoaderBuilder: (_) =>
                    const Center(child: CircularProgressIndicator()),
                pageLoaderBuilder: (_) =>
                    const Center(child: CircularProgressIndicator()),
                errorBuilder: (_, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Gagal membuka PDF:\n$error',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
