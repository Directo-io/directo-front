import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/data/mock/mock_menu_repository.dart';
import 'package:directo/domain/models/menu.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

class MenuUploadView extends StatefulWidget {
  const MenuUploadView({super.key});

  @override
  State<MenuUploadView> createState() => _MenuUploadViewState();
}

enum _UploadPhase { idle, processing, review, published }

class _MenuUploadViewState extends State<MenuUploadView> {
  _UploadPhase _phase = _UploadPhase.idle;
  ExtractedMenu? _extraction;
  String? _fileName;
  final _selectedBrands = <String>{};
  final _repo = MockMenuRepository();
  double _progress = 0;

  Future<void> _pickFile(AppStrings s) async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: false);
      if (result == null) return;
      _fileName = result.files.single.name;
    } catch (_) {
      _fileName = 'menu_scan.pdf';
    }
    setState(() {
      _phase = _UploadPhase.processing;
      _progress = 0;
    });
    _animateProgress();
    final extraction = await _repo.uploadMenuFile(_fileName);
    if (!mounted) return;
    setState(() {
      _extraction = extraction;
      _phase = _UploadPhase.review;
    });
  }

  void _animateProgress() async {
    for (var i = 1; i <= 10; i++) {
      await Future.delayed(const Duration(milliseconds: 230));
      if (!mounted) return;
      setState(() => _progress = i / 10);
    }
  }

  void _publish() async {
    if (_selectedBrands.isEmpty) return;
    for (final b in _selectedBrands) {
      await _repo.publishMenu(b, _extraction!);
    }
    if (!mounted) return;
    setState(() => _phase = _UploadPhase.published);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Row(
            children: [
              Text(s.navMenuUpload, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const Spacer(),
              if (_phase == _UploadPhase.review)
                Text('${_extraction?.categories.length ?? 0} catégories', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
            ],
          ),
        ),
        Expanded(child: _buildBody(s)),
      ],
    );
  }

  Widget _buildBody(AppStrings s) {
    switch (_phase) {
      case _UploadPhase.idle:
        return _buildIdle(s);
      case _UploadPhase.processing:
        return _buildProcessing(s);
      case _UploadPhase.review:
        return _buildReview(s);
      case _UploadPhase.published:
        return _buildPublished(s);
    }
  }

  Widget _buildIdle(AppStrings s) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppTokens.surfaceElevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: AppTokens.onSurfaceDisabled),
              ),
              child: const Icon(Icons.upload_file, size: 48, color: AppTokens.brandOrange),
            ),
            const SizedBox(height: 24),
            Text('Importez un menu existant', style: TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
            const SizedBox(height: 8),
            Text(
              'Photo ou PDF. L’extraction remplit les catégories et articles, puis vous validez avant publication.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(onPressed: () => _pickFile(s), icon: const Icon(Icons.photo), label: const Text('Photo')),
                const SizedBox(width: 12),
                ElevatedButton.icon(onPressed: () => _pickFile(s), icon: const Icon(Icons.picture_as_pdf), label: const Text('PDF')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcessing(AppStrings s) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: CircularProgressIndicator(value: _progress, strokeWidth: 6, backgroundColor: AppTokens.surfaceBright),
                ),
                const Icon(Icons.document_scanner, size: 40, color: AppTokens.brandOrange),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(s.processing, style: TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w700, color: AppTokens.onSurface)),
          const SizedBox(height: 6),
          Text('$_fileName', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
          const SizedBox(height: 4),
          Text('${(_progress * 100).round()}%', style: TextStyle(color: AppTokens.brandOrange, fontSize: AppTokens.textBody, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _buildReview(AppStrings s) {
    final ext = _extraction!;
    return Row(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppTokens.brandAmber.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: AppTokens.brandAmber, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Les lignes surlignées ont une confiance faible. Vérifiez-les avant de publier.',
                        style: TextStyle(color: AppTokens.brandAmber, fontSize: AppTokens.textBodySmall),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...ext.categories.map((cat) => _extractedCategory(cat, s)),
            ],
          ),
        ),
        Container(
          width: 300,
          color: AppTokens.surfaceElevated,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.publishTo, style: const TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 12),
              ...MockData.brands.map((b) => CheckboxListTile(
                    value: _selectedBrands.contains(b.id),
                    onChanged: (v) => setState(() => v! ? _selectedBrands.add(b.id) : _selectedBrands.remove(b.id)),
                    title: Text(b.name, style: TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall)),
                    activeColor: AppTokens.brandOrange,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  )),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _selectedBrands.isEmpty ? null : _publish,
                  child: Text(s.publish),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _extractedCategory(ExtractedCategory cat, AppStrings s) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: cat.confidence < 0.8 ? AppTokens.brandAmber.withValues(alpha: 0.5) : AppTokens.onSurfaceDisabled),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(cat.name, style: const TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                const SizedBox(width: 8),
                _confidenceBadge(cat.confidence),
                const Spacer(),
                const Icon(Icons.edit, size: 16, color: AppTokens.onSurfaceMid),
              ],
            ),
            const SizedBox(height: 8),
            ...cat.items.map((it) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(it.name, style: TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall)),
                            Text(it.description, style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption)),
                          ],
                        ),
                      ),
                      if (it.confidence < 0.75) _confidenceBadge(it.confidence, small: true),
                      const SizedBox(width: 10),
                      Text('${it.price.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall)),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _confidenceBadge(double c, {bool small = false}) {
    final low = c < 0.75;
    final color = low ? AppTokens.brandAmber : AppTokens.statusReady;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
      child: Text('${(c * 100).round()}%', style: TextStyle(color: color, fontSize: AppTokens.textCaptionSmall, fontWeight: FontWeight.w800)),
    );
  }

  Widget _buildPublished(AppStrings s) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(color: AppTokens.statusReady.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: const Icon(Icons.check, size: 52, color: AppTokens.statusReady),
          ),
          const SizedBox(height: 20),
          Text(s.published, style: TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
          const SizedBox(height: 6),
          Text('${_selectedBrands.length} marque(s) mise(s) à jour.', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => setState(() {
              _phase = _UploadPhase.idle;
              _selectedBrands.clear();
              _extraction = null;
            }),
            child: const Text('Nouvel import'),
          ),
        ],
      ),
    );
  }
}
