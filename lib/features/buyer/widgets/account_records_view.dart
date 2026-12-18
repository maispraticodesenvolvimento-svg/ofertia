import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/product_image.dart';
import 'account_desktop_shell.dart';

class AccountRecord {
  const AccountRecord({
    required this.id,
    required this.title,
    required this.subtitle,
    this.price,
    this.date,
    this.category,
    this.imageDataUrl,
    this.secondaryLabel,
    this.onSecondary,
    this.onDetails,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? price;
  final DateTime? date;
  final String? category;
  final String? imageDataUrl;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final VoidCallback? onDetails;
}

/// Lista em página inteira com busca, filtro por data e por categoria.
class AccountRecordsView extends StatefulWidget {
  const AccountRecordsView({
    super.key,
    required this.title,
    required this.searchHint,
    required this.dateLabel,
    required this.categoryLabel,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.records,
    this.pending,
  });

  final String title;
  final String searchHint;
  final String dateLabel;
  final String categoryLabel;
  final String emptyMessage;
  final IconData emptyIcon;
  final List<AccountRecord> records;

  /// Carregamento ou erro, mostrado no lugar da lista.
  final Widget? pending;

  @override
  State<AccountRecordsView> createState() => _AccountRecordsViewState();
}

class _AccountRecordsViewState extends State<AccountRecordsView> {
  static const _periods = {0: 'Todas as datas', 30: 'Últimos 30 dias', 90: 'Últimos 3 meses', 365: 'Último ano'};

  String _query = '';
  int _days = 0;
  String _category = '';

  List<AccountRecord> get _visible {
    final query = _query.trim().toLowerCase();
    final since = DateTime.now().subtract(Duration(days: _days));
    return widget.records.where((record) {
      if (_days > 0 && (record.date == null || record.date!.isBefore(since))) return false;
      if (_category.isNotEmpty && record.category != _category) return false;
      return query.isEmpty || '${record.title} ${record.subtitle} ${record.id}'.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.records.map((r) => r.category ?? '').where((c) => c.isNotEmpty).toSet().toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AccountPageTitle(widget.title),
        Row(
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: _searchField(),
              ),
            ),
            const SizedBox(width: 24),
            _filter<int>(widget.dateLabel, _days, 0, _periods, (value) => setState(() => _days = value)),
            const SizedBox(width: 8),
            _filter<String>(
              widget.categoryLabel,
              _category,
              '',
              {'': 'Todas', for (final category in categories) category: category},
              (value) => setState(() => _category = value),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(child: widget.pending ?? _list()),
      ],
    );
  }

  Widget _searchField() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: const BorderSide(color: AppColors.grey300),
    );
    return SizedBox(
      height: 36,
      child: TextField(
        onChanged: (value) => setState(() => _query = value),
        textAlignVertical: TextAlignVertical.center,
        style: GoogleFonts.inter(fontSize: 13),
        decoration: InputDecoration(
          hintText: widget.searchHint,
          hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.grey500),
          prefixIcon: const Icon(Icons.search, size: 19, color: AppColors.grey600),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.primary)),
        ),
      ),
    );
  }

  Widget _filter<T>(String label, T value, T noFilter, Map<T, String> options, ValueChanged<T> onSelected) {
    final active = value != noFilter;
    final color = active ? AppColors.primary : AppColors.grey900;
    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: value,
      onSelected: onSelected,
      color: Colors.white,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        for (final option in options.entries)
          PopupMenuItem<T>(value: option.key, child: Text(option.value, style: GoogleFonts.inter(fontSize: 13))),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                active ? options[value] ?? '$value' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 13, color: color),
              ),
            ),
            Icon(Icons.keyboard_arrow_down, size: 17, color: color),
          ],
        ),
      ),
    );
  }

  Widget _list() {
    final records = _visible;
    if (records.isEmpty) {
      final filtered = widget.records.isNotEmpty;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(filtered ? Icons.search_off : widget.emptyIcon, size: 48, color: AppColors.grey400),
            const SizedBox(height: 12),
            Text(
              filtered ? 'Nenhum resultado para a busca ou os filtros escolhidos.' : widget.emptyMessage,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.grey600),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: records.length,
      itemBuilder: (_, index) => _row(records[index]),
    );
  }

  Widget _row(AccountRecord record) {
    return Padding(
      key: ValueKey(record.id),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _Thumbnail(dataUrl: record.imageDataUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.grey900),
                ),
                const SizedBox(height: 4),
                Text(
                  record.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey500),
                ),
              ],
            ),
          ),
          if (record.price != null) ...[
            const SizedBox(width: 16),
            Text(
              record.price!,
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.grey900),
            ),
          ],
          if (record.onSecondary != null) ...[
            const SizedBox(width: 12),
            TextButton(
              onPressed: record.onSecondary,
              style: _buttonStyle(Colors.transparent),
              child: Text(record.secondaryLabel ?? ''),
            ),
          ],
          if (record.onDetails != null) ...[
            const SizedBox(width: 12),
            TextButton(
              onPressed: record.onDetails,
              style: _buttonStyle(AppColors.primary.withValues(alpha: 0.12)),
              child: const Text('Ver detalhe'),
            ),
          ],
        ],
      ),
    );
  }

  ButtonStyle _buttonStyle(Color background) => TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: AppColors.primary,
        padding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
      );
}

/// Guarda a imagem montada para não decodificar o base64 a cada tecla digitada na busca.
class _Thumbnail extends StatefulWidget {
  const _Thumbnail({required this.dataUrl});

  final String? dataUrl;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late Widget _image = _build();

  Widget _build() => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox.square(dimension: 80, child: ProductImage(dataUrl: widget.dataUrl)),
      );

  @override
  void didUpdateWidget(_Thumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dataUrl != widget.dataUrl) _image = _build();
  }

  @override
  Widget build(BuildContext context) => _image;
}
