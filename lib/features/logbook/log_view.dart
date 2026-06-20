import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:logbook_app_088/features/onboarding/onboarding_view.dart';
import 'package:logbook_app_088/features/vision/vision_view.dart';
import 'log_controller.dart';
import 'models/log_model.dart';
import 'package:logbook_app_088/services/access_control_service.dart';
import 'log_editor_page.dart';
import 'package:logbook_app_088/theme/app_colors.dart';

// theme colors pulled from shared palette
const _kAccent = kPink;
const _kAccentDark = kPinkDark;
const _kAccentDeep = kPinkDeep;
// _kAccentLight was unused and caused const errors; remove it entirely

// synchronization indicator colors (not part of the magenta brand)
const Color _kSyncOk = Colors.green;
const Color _kSyncPending = Colors.orange;

// simple reusable blob used for subtle background decoration
Widget _buildBlob(double size, Color color, {double opacity = 0.08}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(opacity),
      ),
    );

class LogView extends StatefulWidget {
  final String username;
  final String role;      
  final String teamId;    

  const LogView({
    super.key,
    required this.username,
    required this.role,
    required this.teamId,
  });

  @override
  State<LogView> createState() => _LogViewState();
}

class _LogViewState extends State<LogView> {
  late final LogController _controller = LogController(
    username: widget.username,
    role: widget.role,         
    teamId: widget.teamId,      
  );
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      await _controller.loadLogs();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  (String, String) _getGreetingInfo() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 11) return ('☀️', 'Selamat Pagi');
    if (hour >= 11 && hour < 15) return ('🌤️', 'Selamat Siang');
    if (hour >= 15 && hour < 18) return ('🌇', 'Selamat Sore');
    return ('🌙', 'Selamat Malam');
  }

  Color _getCategoryColor(String category) {
    // distinct hues per category, defined in app_colors.dart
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



  Widget _buildActionBtn(IconData icon, Color color, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
      );

  void _showToast(String message, {bool isEdit = false}) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastWidget(
        message: message,
        isEdit: isEdit,
        onDone: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  void _showEditor({int? index, LogModel? log}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LogEditorPage(
          log: log,
          index: index,
          controller: _controller,
        ),
        fullscreenDialog: true,
      ),
    ).then((result) {
      if (result == true) {
        setState(() {});
        _showToast(
          log == null ? '✅ Catatan berhasil ditambahkan!' : '✏️ Catatan berhasil diperbarui!',
          isEdit: log != null,
        );
      }
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: kPinkLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 26),
              ),
              const SizedBox(height: 14),
              const Text(
                'Keluar Aplikasi?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _kAccentDeep),
              ),
              const SizedBox(height: 6),
              Text(
                'Yakin ingin logout?\nData Anda tetap tersimpan di perangkat.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("Batal"),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("Logout"),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const OnboardingView()),
        (_) => false,
      );
    }
  }

  Future<bool?> _showConfirmDeleteDialog(String title) => showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Hapus Catatan"),
          content: Text("Hapus '$title'? Tindakan ini tidak bisa dibatalkan."),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text("Batal"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text("Hapus"),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final (emoji, greeting) = _getGreetingInfo();

    return Scaffold(
      backgroundColor: kBackgroundLight,
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: _kAccent.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: FloatingActionButton.extended(
              onPressed: () => _showEditor(),
              backgroundColor: _kAccent,
              foregroundColor: Colors.white,
              elevation: 0,
              icon: const Icon(Icons.add_task_rounded),
              label: const Text("Catatan Baru", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: _kAccent.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: FloatingActionButton.extended(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const VisionView()),
                );
              },
              backgroundColor: kPinkLight,
              foregroundColor: _kAccentDark,
              elevation: 0,
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text("Buka Kamera", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: Container(
        // neutral gradient background rather than brand hues
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [kBackgroundLight, kScaffoldBackground],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            Positioned(left: -50, top: -40, child: _buildBlob(180, Colors.grey.shade300, opacity: 0.06)),
            Positioned(right: -30, bottom: 80, child: _buildBlob(140, Colors.grey.shade200, opacity: 0.05)),
            SafeArea(
              child: Column(
            children: [
              // profile header (moved from later)
              Container(
                height: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_kAccent, _kAccentDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            widget.username.isNotEmpty
                                ? widget.username[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: _kAccentDark,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$emoji $greeting',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            widget.username,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: _confirmLogout,
                        icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 22),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Connectivity Status & Offline Mode Indicator
              ValueListenableBuilder<bool>(
                valueListenable: _controller.isOffline,
                builder: (context, isOffline, _) {
                  if (isOffline) {
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFCD34D),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFCD34D).withValues(alpha: 0.1),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: Color(0xFFD97706),
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "Mode Offline – Data akan disinkron saat koneksi aktif",
                              style: TextStyle(
                                color: const Color(0xFF92400E),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  } else {
                    // Online mode - show pending sync count
                    return ValueListenableBuilder<List<String>>(
                      valueListenable: _controller.pendingSyncLogs,
                      builder: (context, pendingLogs, _) {
                        if (pendingLogs.isEmpty) {
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xECF9F4),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xA0DCC8),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.cloud_done_rounded,
                                  color: _kSyncOk,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    "Semua data sudah tersinkron ✓",
                                    style: TextStyle(
                                      color: _kSyncOk.withOpacity(0.8),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        } else {
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                            decoration: BoxDecoration(
                              color: _kSyncPending.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _kSyncPending.withOpacity(0.3),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: const AlwaysStoppedAnimation<Color>(_kSyncPending),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    "Menyinkron ${pendingLogs.length} catatan...",
                                    style: const TextStyle(
                                      color: _kSyncPending,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                    );
                  }
                },
              ),

              // Search bar (mimic design screenshot)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Container(
                  decoration: BoxDecoration(
                    color: kPinkLight,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    onChanged: _controller.searchLog,
                    decoration: InputDecoration(
                      hintText: "Cari catatan...",
                      hintStyle: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: kPink,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Log List
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: _kAccent))
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                                const SizedBox(height: 16),
                                Text(
                                  'Gagal memuat: $_error',
                                  style: const TextStyle(color: Colors.redAccent),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: _loadData,
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            ),
                          )
                        : ValueListenableBuilder<List<LogModel>>(
                            valueListenable: _controller.filteredLogs,
                            builder: (context, logs, child) {
                              // privacy filter at UI level just to be safe
                              final displayLogs = logs
                                  .where((l) => l.author == widget.username || l.isPublic)
                                  .toList()
                                ..sort((a, b) => b.date.compareTo(a.date)); // newest first


                              return RefreshIndicator(
                                onRefresh: _loadData,
                                color: _kAccent,
                                child: displayLogs.isEmpty
                                    ? ListView(
                                        physics: const AlwaysScrollableScrollPhysics(),
                                        children: [
                                          SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                                          Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 160,
                                                  height: 160,
                                                  child: Lottie.network(
                                                    'https://assets3.lottiefiles.com/packages/lf20_jzrkz1sy.json',
                                                    fit: BoxFit.contain,
                                                    errorBuilder: (context, error, stack) {
                                                      return Icon(
                                                        Icons.note_add_rounded,
                                                        size: 80,
                                                        color: _kAccent.withOpacity(0.5),
                                                      );
                                                    },
                                                  ),
                                                ),
                                                const SizedBox(height: 20),
                                                const Text(
                                                  'Belum Ada Catatan',
                                                  style: TextStyle(
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w800,
                                                    color: _kAccentDeep,
                                                    letterSpacing: -0.3,
                                                  ),
                                                ),
                                                const SizedBox(height: 10),
                                                Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 32),
                                                  child: Text(
                                                    'Mulai dengan membuat catatan pertamamu!',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontSize: 15,
                                                      color: Colors.grey.shade600,
                                                      fontWeight: FontWeight.w500,
                                                      height: 1.5,
                                                      letterSpacing: 0.1,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      )
                                    : ListView.builder(
                                        physics: const AlwaysScrollableScrollPhysics(),
                                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                                        itemCount: displayLogs.length,
                                        itemBuilder: (context, index) {
                                          final log = displayLogs[index];
                                          final catColor = _getCategoryColor(log.category);
                                          final isSynced = _controller.isLogSynced(log.title, log.author);

                                          final isOwner = log.author == widget.username;

                                          Widget card = Container(
                                              margin: const EdgeInsets.only(bottom: 14),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(24),
                                                border: Border.all(
                                                  color: catColor.withValues(alpha: 0.15),
                                                  width: 1.5,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black.withOpacity(0.05),
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 6),
                                                  ),
                                                ],
                                              ),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(24),
                                                child: IntrinsicHeight(
                                                  child: Row(
                                                    children: [
                                                      // colored stripe
                                                      Container(
                                                        width: 6,
                                                        decoration: BoxDecoration(
                                                          color: catColor,
                                                          borderRadius: const BorderRadius.only(
                                                            topLeft: Radius.circular(24),
                                                            bottomLeft: Radius.circular(24),
                                                          ),
                                                        ),
                                                      ),
                                                      // avatar for author
                                                      Padding(
                                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                                        child: CircleAvatar(
                                                          radius: 20,
                                                          backgroundColor: catColor.withOpacity(0.2),
                                                          child: Text(
                                                            log.author.isNotEmpty
                                                                ? log.author[0].toUpperCase()
                                                                : '?',
                                                            style: TextStyle(
                                                              color: catColor,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: Padding(
                                                          padding: const EdgeInsets.fromLTRB(8, 14, 16, 14),
                                                          child: Column(
                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                            children: [
                                                              Row(
                                                                children: [
                                                                  Container(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 10,
                                                                      vertical: 5,
                                                                    ),
                                                                    decoration: BoxDecoration(
                                                                      color: catColor,
                                                                      borderRadius: BorderRadius.circular(10),
                                                                    ),
                                                                    child: Text(
                                                                      log.category,
                                                                      style: const TextStyle(
                                                                        color: Colors.white,
                                                                        fontSize: 10,
                                                                        fontWeight: FontWeight.w700,
                                                                        letterSpacing: 0.4,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                  const Spacer(),
                                                                  Tooltip(
                                                                    message: isSynced
                                                                        ? 'Tersinkron ke cloud'
                                                                        : 'Menunggu sinkronisasi',
                                                                    child: Icon(
                                                                      isSynced
                                                                          ? Icons.cloud_done_rounded
                                                                          : Icons.cloud_upload_rounded,
                                                                      size: 14,
                                                                      color: isSynced
                                                                          ? Colors.green
                                                                          : Colors.orange,
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width: 8),
                                                                  Text(
                                                                    _controller.formatTimestamp(log.date),
                                                                    style: TextStyle(
                                                                      color: Colors.grey.shade500,
                                                                      fontSize: 11,
                                                                      fontWeight: FontWeight.w500,
                                                                      letterSpacing: 0.1,
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                              const SizedBox(height: 8),
                                                              Row(
                                                                children: [
                                                                  Expanded(
                                                                    child: Text(
                                                                      log.title,
                                                                      style: const TextStyle(
                                                                        fontWeight: FontWeight.w800,
                                                                        color: _kAccentDeep,
                                                                        fontSize: 16,
                                                                        letterSpacing: -0.2,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width: 4),
                                                                  Icon(
                                                                    log.isPublic
                                                                        ? Icons.public_rounded
                                                                        : Icons.lock_outline_rounded,
                                                                    size: 12,
                                                                    color: log.isPublic
                                                                        ? Colors.green
                                                                        : Colors.grey,
                                                                  ),
                                                                ],
                                                              ),
                                                              const SizedBox(height: 4),
                                                              Text(
                                                                log.description,
                                                                maxLines: 2,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: TextStyle(
                                                                  color: Colors.grey.shade600,
                                                                  fontSize: 13,
                                                                  height: 1.5,
                                                                  fontWeight: FontWeight.w400,
                                                                ),
                                                              ),
                                                              const SizedBox(height: 10),
                                                              Row(
                                                                mainAxisAlignment:
                                                                    MainAxisAlignment.end,
                                                                children: [
                                                                  if (isOwner && AccessControlService.canPerform(_controller.role, AccessControlService.actionUpdate, isOwner: true))
                                                                    _buildActionBtn(
                                                                      Icons.edit_rounded,
                                                                      Colors.blue,
                                                                      () => _showEditor(
                                                                        index: index,
                                                                        log: log,
                                                                      ),
                                                                    ),
                                                                ],
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );

                                          // wrap in dismissible for owner only
                                          if (isOwner) {
                                            return Dismissible(
                                              key: Key(log.id ?? (log.date.toString() + log.title)),
                                              direction: DismissDirection.endToStart,
                                              confirmDismiss: (_) => _showConfirmDeleteDialog(log.title),
                                              onDismissed: (_) {
                                                final removedLog = log;
                                                _controller.filteredLogs.value =
                                                    _controller.filteredLogs.value
                                                        .where((l) => l != removedLog)
                                                        .toList();
                                                _controller.logsNotifier.value =
                                                    _controller.logsNotifier.value
                                                        .where((l) => l != removedLog)
                                                        .toList();
                                                unawaited(_controller.removeLogModel(removedLog));
                                              },
                                              background: Container(
                                                margin: const EdgeInsets.only(bottom: 12),
                                                decoration: BoxDecoration(
                                                  color: Colors.redAccent,
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                alignment: Alignment.centerRight,
                                                padding: const EdgeInsets.only(right: 20),
                                                child: const Icon(
                                                  Icons.delete_forever_rounded,
                                                  color: Colors.white,
                                                  size: 26,
                                                ),
                                              ),
                                              child: card,
                                            );
                                          } else {
                                            return card;
                                          }
                                        },
                                      ),
                              );
                            },
                          ),
              ),
            ], // end Column children
          ), // end Column
        ), // end SafeArea
      ], // end Stack children
    ), // end Stack
  ), // end Container
); // end Scaffold
  }
}

class _ToastWidget extends StatefulWidget {
  final String message;
  final bool isEdit;
  final VoidCallback onDone;

  const _ToastWidget({
    required this.message,
    required this.isEdit,
    required this.onDone,
  });

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final Animation<double> _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  late final Animation<double> _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
    CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
  );

  @override
  void initState() {
    super.initState();
    _ctrl.forward();
    Future.delayed(const Duration(milliseconds: 1800), () async {
      if (mounted) await _ctrl.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const color = _kAccent;

    return Positioned(
      top: 0,
      bottom: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.25),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  border: Border.all(color: color.withOpacity(0.15), width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withOpacity(0.1),
                      ),
                      child: Icon(Icons.check_rounded, color: color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      widget.message,
                      style: const TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}