import 'package:flutter/material.dart';
import 'package:logbook_app_088/theme/app_colors.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:logbook_app_088/features/logbook/models/log_model.dart';
import 'package:logbook_app_088/features/logbook/log_controller.dart';
import 'package:logbook_app_088/helpers/log_helper.dart';

class LogEditorPage extends StatefulWidget {
  final LogModel? log;
  final int? index;
  final LogController controller;

  const LogEditorPage({
    super.key,
    this.log,
    this.index,
    required this.controller,
  });

  @override
  State<LogEditorPage> createState() => _LogEditorPageState();
}

class _LogEditorPageState extends State<LogEditorPage> {
  late TextEditingController _titleController;
  late TextEditingController _descController;
  String _selectedCategory = 'Mechanical';
  bool _isPublic = false; // privacy switch
  bool _isSaving = false;

  // palette colors
  static const Color _kAccent = kPink;
  static const Color _kAccentDeep = kPinkDeep;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.log?.title ?? '');
    _descController = TextEditingController(text: widget.log?.description ?? '');
    if (widget.log != null) {
      _selectedCategory = widget.log!.category;
      _isPublic = widget.log!.isPublic;
    }
    _descController.addListener(() {
      setState(() {});
    });
  }

  Future<void> _save() async {
    // Validasi input
    if (_titleController.text.trim().isEmpty) {
      _showSnackBar('Judul tidak boleh kosong', isError: true);
      return;
    }

    if (_descController.text.trim().isEmpty) {
      _showSnackBar('Deskripsi tidak boleh kosong', isError: true);
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      if (widget.log == null) {
        // Create new log
        await widget.controller.addLog(
          _titleController.text.trim(),
          _descController.text.trim(),
          _selectedCategory,
          isPublic: _isPublic,
        );
        await LogHelper.writeLog('LOG: Catatan baru berhasil dibuat');
        if (mounted) {
          _showSnackBar('Catatan berhasil disimpan!');
        }
      } else {
        // Update existing log
        if (widget.index == null) {
          throw Exception('Index tidak valid untuk update');
        }
        await widget.controller.updateLog(
          widget.index!,
          _titleController.text.trim(),
          _descController.text.trim(),
          _selectedCategory,
          isPublic: _isPublic,
        );
        await LogHelper.writeLog('LOG: Catatan berhasil diupdate');
        if (mounted) {
          _showSnackBar('Catatan berhasil diperbarui!');
        }
      }

      // Pop back to previous page
      if (mounted) {
        Navigator.of(context).pop(true); // true = data updated
      }
    } catch (e) {
      await LogHelper.writeLog('ERROR: Gagal simpan catatan - $e', level: 1);
      if (mounted) {
        _showSnackBar('Gagal menyimpan: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  // helper for category icons
  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Electronic':
        return Icons.memory_rounded;
      case 'Software':
        return Icons.code_rounded;
      case 'Urgent':
        return Icons.priority_high_rounded;
      case 'Work':
        return Icons.work_rounded;
      case 'Personal':
      case 'Pribadi':
        return Icons.person_rounded;
      case 'Mechanical':
      default:
        return Icons.build_rounded;
    }
  }

  Widget _buildCategoryButton(String category) {
    final isSelected = _selectedCategory == category;
    final color = _getCategoryColor(category);

    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = category),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.85) : color.withOpacity(0.3),
            width: isSelected ? 2.5 : 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _getCategoryIcon(category),
              size: 16,
              color: isSelected ? Colors.white : color,
            ),
            const SizedBox(width: 6),
            Text(
              category,
              style: TextStyle(
                color: isSelected ? Colors.white : color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'Electronic':
        return kCategoryElectronic;
      case 'Software':
        return kCategorySoftware;
      case 'Urgent':
        return kCategoryUrgent;
      case 'Work':
        return kCategoryWork;
      case 'Personal':
      case 'Pribadi':
        return kCategoryPersonal;
      case 'Mechanical':
      default:
        return kCategoryMechanical;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.log != null;

    return WillPopScope(
      onWillPop: () async {
        if (_titleController.text != (widget.log?.title ?? '') ||
            _descController.text != (widget.log?.description ?? '') ||
            _selectedCategory != (widget.log?.category ?? 'Pribadi')) {
          final shouldDiscard = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Perubahan Belum Disimpan'),
              content: const Text('Anda memiliki perubahan yang belum disimpan. Yakin ingin keluar?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Batal'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Keluar', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          );
          return shouldDiscard ?? false;
        }
        return true;
      },
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              isEditMode ? 'Edit Catatan' : 'Catatan Baru',
              style: const TextStyle(
                color: _kAccentDeep,
                fontWeight: FontWeight.w800,
              ),
            ),
            elevation: 0,
            backgroundColor: Colors.white,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: _kAccent),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Center(
                  child: _isSaving
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(_kAccent),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.save, color: _kAccent),
                          onPressed: _isSaving ? null : _save,
                        ),
                ),
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(0),
              child: SizedBox.shrink(),
            ),
          ),
          body: LayoutBuilder(builder: (context, constraints) {
            final isWide = constraints.maxWidth > 700;
            return isWide
                ? Row(
                    children: [
                      Expanded(child: _buildEditorForm()),
                      Container(width: 1, color: Colors.grey.shade300),
                      Expanded(child: _buildPreviewPane()),
                    ],
                  )
                : DefaultTabController(
                    length: 2,
                    child: Column(
                      children: [
                        TabBar(
                          tabs: [
                            Tab(child: Text('Editor', style: TextStyle(color: _kAccent))),
                            Tab(child: Text('Pratinjau', style: TextStyle(color: _kAccent))),
                          ],
                          indicatorColor: _kAccent,
                          labelColor: _kAccent,
                          unselectedLabelColor: Colors.grey,
                        ),
                        Expanded(
                          child: TabBarView(
                            children: [_buildEditorForm(), _buildPreviewPane()],
                          ),
                        ),
                      ],
                    ),
                  );
          }),
        ),
      ),
    );
  }

  Widget _buildEditorForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Judul Catatan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _kAccentDeep,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _titleController,
            enabled: !_isSaving,
            decoration: InputDecoration(
              labelText: 'Masukkan judul...',
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.transparent),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kAccent, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Kategori',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _kAccentDeep,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 32.0), // extra vertical breathing room
            child: Center(
              child: Wrap(
                spacing: 12,
                runSpacing: 12, // more vertical padding between rows
                alignment: WrapAlignment.center,
                runAlignment: WrapAlignment.center,
                children: ['Mechanical', 'Electronic', 'Software', 'Urgent', 'Work', 'Personal']
                    .map((cat) => SizedBox(
                          width: 120, // fixed min width so chips look uniform
                          child: _buildCategoryButton(cat),
                        ))
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Publik'),
              Switch(
                value: _isPublic,
                onChanged: (v) => setState(() => _isPublic = v),
                activeColor: _kAccent,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Deskripsi (Markdown supported)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _kAccentDeep,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _descController,
            enabled: !_isSaving,
            maxLines: null,
            minLines: 12,
            expands: false,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              hintText: 'Tulis laporan dengan format Markdown...\n\n# Heading\n- Bullet point\n**Bold text**',
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.transparent),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kAccent, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                _isSaving ? 'Menyimpan...' : 'Simpan Catatan',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kAccent,
                foregroundColor: Colors.white,
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewPane() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_titleController.text.isNotEmpty) ...[
            Text(
              _titleController.text,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: _kAccentDeep,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: _getCategoryColor(_selectedCategory),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _selectedCategory,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),
          ],
          if (_descController.text.isEmpty)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.description_outlined,
                    size: 64,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada deskripsi',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            )
          else
            MarkdownBody(
              data: _descController.text,
              styleSheet: MarkdownStyleSheet(
                h1: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: _kAccentDeep,
                ),
                h2: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: _kAccentDeep,
                ),
                h3: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _kAccent,
                ),
                p: TextStyle(
                  fontSize: 15,
                  color: Colors.grey.shade800,
                  height: 1.6,
                ),
                code: TextStyle(
                  backgroundColor: Colors.grey.shade200,
                  fontFamily: 'monospace',
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }
}