import 'package:flutter/material.dart';
import '../../language/app_language.dart';
import '../../services/auth_api_service.dart';
import '../../services/citizen_api_service.dart';
import '../../services/citizen_storage_service.dart';
import '../../services/complaint_api_service.dart';
import '../../widgets/gramsaksham_mark.dart';
import '../auth/login_screen.dart';
import '../complaints/my_complaints_screen.dart';
import '../complaints/report_problem_screen.dart';
import '../documents/documents_list_screen.dart';
import '../documents/my_applications_screen.dart';
import '../feedback/citizen_feedback_screen.dart';
import '../profile/citizen_profile_screen.dart';
import '../schemes/schemes_screen.dart';
import '../village/my_village_screen.dart';
import 'ai_sahayak_screen.dart';
import 'notifications_screen.dart' as app_notifications;

class CitizenHomeScreen extends StatefulWidget {
  const CitizenHomeScreen({super.key});

  @override
  State<CitizenHomeScreen> createState() => _CitizenHomeScreenState();
}

class _CitizenHomeScreenState extends State<CitizenHomeScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color lightGreenBg = Color(0xFFEAF5EE);

  String? _userName;
  String? _villageName;
  String? _districtName;

  int _totalComplaints = 0;
  int _activeComplaints = 0;
  int _resolvedComplaints = 0;
  bool _isLoadingStats = false;

  List<Map<String, dynamic>> _announcements = [];
  List<Map<String, dynamic>> _applications = [];
  List<Map<String, dynamic>> _recentComplaints = [];
  bool _hasDraft = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadComplaintStats();
    _loadAnnouncementsAndApplications();
  }

  Future<void> _loadProfile() async {
    final cached = await AuthApiService.instance.getCachedUserProfile();
    if (cached != null && mounted) {
      setState(() {
        _userName = cached['full_name']?.toString();
        final v = cached['village'];
        if (v is Map) {
          _villageName = v['name']?.toString();
          _districtName = v['district']?.toString();
        }
      });
    }

    try {
      final user = await AuthApiService.instance.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _userName = user['full_name']?.toString();
        final v = user['village'];
        if (v is Map) {
          _villageName = v['name']?.toString();
          _districtName = v['district']?.toString();
        }
      });
    } catch (_) {}
  }

  Future<void> _loadComplaintStats() async {
    if (_isLoadingStats) return;
    setState(() => _isLoadingStats = true);
    try {
      final list = await ComplaintApiService.instance.getCitizenComplaints();
      if (!mounted) return;
      int active = 0;
      int resolved = 0;
      for (final c in list) {
        final st = (c['status']?.toString() ?? '').toLowerCase();
        if (st == 'resolved' || st == 'closed' || st == 'verified') {
          resolved++;
        } else {
          active++;
        }
      }
      setState(() {
        _totalComplaints = list.length;
        _activeComplaints = active;
        _resolvedComplaints = resolved;
        _recentComplaints = list.take(3).toList();
        _isLoadingStats = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  Future<void> _loadAnnouncementsAndApplications() async {
    try {
      final results = await Future.wait([
        CitizenApiService.instance.getAnnouncements(),
        CitizenApiService.instance.getMyApplications(),
        CitizenStorageService.instance.getComplaintDraft(),
      ]);

      if (mounted) {
        setState(() {
          _announcements = results[0] as List<Map<String, dynamic>>;
          _applications = results[1] as List<Map<String, dynamic>>;
          _hasDraft = results[2] != null;
        });
      }
    } catch (_) {}
  }

  Future<void> _openScreen(
    BuildContext context,
    Widget screen,
    String screenName,
  ) async {
    debugPrint('$screenName BUTTON CLICKED');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => screen,
      ),
    );
    if (mounted) {
      _loadComplaintStats();
      _loadAnnouncementsAndApplications();
    }
  }

  void _showLanguageDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.language_rounded, color: darkGreen),
            const SizedBox(width: 10),
            Text(AppLanguage.instance.translate('भाषा निवडा')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _languageTile('Marathi', 'मराठी'),
            _languageTile('Hindi', 'हिंदी'),
            _languageTile('English', 'English'),
          ],
        ),
      ),
    );
  }

  Widget _languageTile(String langKey, String label) {
    final isSelected = AppLanguage.instance.language == langKey;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected ? darkGreen : Colors.grey,
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      onTap: () async {
        await AppLanguage.instance.setLanguage(langKey);
        if (mounted) Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguage.instance,
      builder: (context, _) => _buildHome(context),
    );
  }

  Widget _buildHome(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      drawer: _buildDrawer(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await Future.wait([
                    _loadProfile(),
                    _loadComplaintStats(),
                    _loadAnnouncementsAndApplications(),
                  ]);
                },
                color: darkGreen,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _welcomeBanner(),
                      if (_announcements.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _announcementsSection(),
                      ],
                      if (_hasDraft) ...[
                        const SizedBox(height: 12),
                        _pendingDraftAlert(),
                      ],
                      const SizedBox(height: 16),
                      _statsRow(),
                      const SizedBox(height: 18),
                      _heroActionCards(),
                      const SizedBox(height: 20),
                      _quickCategoryPills(),
                      const SizedBox(height: 22),
                      _governmentServicesSection(),
                      const SizedBox(height: 20),
                      _aiSahayakCard(),
                      const SizedBox(height: 20),
                      _applicationsSummarySection(),
                      const SizedBox(height: 20),
                      _governmentSchemesSection(),
                      const SizedBox(height: 20),
                      if (_recentComplaints.isNotEmpty) ...[
                        _recentActivitySection(),
                        const SizedBox(height: 20),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            _bottomNavigation(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: Row(
        children: [
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu_rounded, color: darkGreen, size: 28),
              onPressed: () => Scaffold.of(ctx).openDrawer(),
              tooltip: AppLanguage.instance.translate('मेनू'),
            ),
          ),
          const GramSakshamMark(size: 38),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppLanguage.instance.translate('ग्रामसक्षम'),
                style: const TextStyle(
                  color: darkGreen,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                ),
              ),
              Text(
                AppLanguage.instance.translate('स्मार्ट ग्राम पंचायत'),
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            tooltip: AppLanguage.instance.translate('भाषा निवडा'),
            onPressed: () => _showLanguageDialog(context),
            icon: const Icon(Icons.language_rounded, color: darkGreen, size: 22),
          ),
          IconButton(
            tooltip: AppLanguage.instance.translate('सूचना'),
            onPressed: () => _openScreen(
              context,
              const app_notifications.NotificationsScreen(),
              'HEADER NOTIFICATIONS',
            ),
            icon: const Icon(Icons.notifications_outlined, color: darkGreen, size: 23),
          ),
          IconButton(
            tooltip: AppLanguage.instance.translate('माझे प्रोफाईल'),
            onPressed: () => _openScreen(
              context,
              const CitizenProfileScreen(),
              'HEADER PROFILE',
            ),
            icon: const Icon(Icons.account_circle_outlined, color: darkGreen, size: 25),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
            color: darkGreen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.person, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 12),
                Text(
                  _userName ?? AppLanguage.instance.translate('नागरिक'),
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                Text(
                  _villageName != null ? '$_villageName (${_districtName ?? ""})' : 'ग्रामपंचायत',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _drawerTile(Icons.home_rounded, 'मुख्य पान (Home)', () => Navigator.pop(context)),
                _drawerTile(Icons.assignment_turned_in_rounded, 'शासकीय सेवा व दाखले', () {
                  Navigator.pop(context);
                  _openScreen(context, const DocumentsListScreen(), 'DRAWER DOCS');
                }),
                _drawerTile(Icons.edit_note_rounded, 'समस्या नोंदवा (Report Problem)', () {
                  Navigator.pop(context);
                  _openScreen(context, const ReportProblemScreen(), 'DRAWER REPORT');
                }),
                _drawerTile(Icons.timeline_rounded, 'माझ्या तक्रारी (My Complaints)', () {
                  Navigator.pop(context);
                  _openScreen(context, const MyComplaintsScreen(), 'DRAWER COMPLAINTS');
                }),
                _drawerTile(Icons.policy_rounded, 'शासकीय योजना केंद्र (Schemes)', () {
                  Navigator.pop(context);
                  _openScreen(context, const SchemesScreen(), 'DRAWER SCHEMES');
                }),
                _drawerTile(Icons.account_balance_rounded, 'माझे गाव व सुविधा (Village & Map)', () {
                  Navigator.pop(context);
                  _openScreen(context, const MyVillageScreen(), 'DRAWER VILLAGE');
                }),
                _drawerTile(Icons.rate_review_rounded, 'नागरिक सहभाग व संपर्क', () {
                  Navigator.pop(context);
                  _openScreen(context, const CitizenFeedbackScreen(), 'DRAWER FEEDBACK');
                }),
                _drawerTile(Icons.notifications_rounded, 'सूचना व इशारे', () {
                  Navigator.pop(context);
                  _openScreen(context, const app_notifications.NotificationsScreen(), 'DRAWER NOTIFS');
                }),
                _drawerTile(Icons.person_outline_rounded, 'माझे प्रोफाईल व सेटिंग्ज', () {
                  Navigator.pop(context);
                  _openScreen(context, const CitizenProfileScreen(), 'DRAWER PROFILE');
                }),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: Colors.red),
                  title: Text(
                    AppLanguage.instance.translate('लॉगआउट'),
                    style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    await AuthApiService.instance.logout();
                    if (!context.mounted) return;
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: darkGreen, size: 22),
      title: Text(
        AppLanguage.instance.translate(title),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      onTap: onTap,
    );
  }

  Widget _welcomeBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF08683C), Color(0xFF138A52)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF08683C).withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _userName != null && _userName!.isNotEmpty
                      ? '${AppLanguage.instance.translate('नमस्कार')}, $_userName!'
                      : AppLanguage.instance.translate('नमस्कार!'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded, color: Colors.white, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      AppLanguage.instance.translate('सत्यापित नागरिक'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_rounded, size: 15, color: Color(0xFFFFD54F)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _villageName != null && _villageName!.isNotEmpty
                        ? '$_villageName (${_districtName ?? ""})'
                        : AppLanguage.instance.translate('गाव जोडलेले नाही'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _announcementsSection() {
    return Column(
      children: _announcements.map((ann) {
        final isAlert = (ann['is_alert'] == true) || (ann['type']?.toString().toLowerCase() == 'alert');
        final title = ann['title']?.toString() ?? 'सूचना';
        final message = ann['message']?.toString() ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isAlert ? const Color(0xFFFFEBEE) : const Color(0xFFFFF8E1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isAlert ? Colors.red.shade300 : Colors.amber.shade300,
              width: 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isAlert ? Icons.warning_amber_rounded : Icons.campaign_rounded,
                color: isAlert ? Colors.red.shade700 : Colors.orange.shade800,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isAlert ? Colors.red.shade900 : Colors.brown.shade900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isAlert ? Colors.red.shade800 : Colors.brown.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _pendingDraftAlert() {
    return InkWell(
      onTap: () => _openScreen(context, const ReportProblemScreen(), 'RESUME DRAFT'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F2FD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.shade300),
        ),
        child: Row(
          children: [
            const Icon(Icons.edit_note_rounded, color: Colors.blue, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLanguage.instance.translate('आपला अपूर्ण तक्रार मसुदा जतन आहे. पूर्ण करण्यासाठी येथे दाबा.'),
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0D47A1)),
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.blue),
          ],
        ),
      ),
    );
  }

  Widget _statsRow() {
    return Row(
      children: [
        Expanded(
          child: _statCard(
            title: 'एकूण तक्रारी',
            count: _totalComplaints,
            icon: Icons.assignment_outlined,
            color: const Color(0xFF1E88E5),
            bgColor: const Color(0xFFE8F1FC),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statCard(
            title: 'प्रगतीपथावर',
            count: _activeComplaints,
            icon: Icons.hourglass_top_rounded,
            color: const Color(0xFFFB8C00),
            bgColor: const Color(0xFFFFF4E5),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statCard(
            title: 'निवारण झाले',
            count: _resolvedComplaints,
            icon: Icons.check_circle_rounded,
            color: const Color(0xFF43A047),
            bgColor: const Color(0xFFEBF7ED),
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return InkWell(
      onTap: () => _openScreen(context, const MyComplaintsScreen(), 'STATS COMPLAINTS'),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              AppLanguage.instance.translate(title),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.grey.shade800,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroActionCards() {
    return Row(
      children: [
        // Primary: Report a problem
        Expanded(
          flex: 6,
          child: InkWell(
            onTap: () => _openScreen(
              context,
              const ReportProblemScreen(),
              'HERO REPORT PROBLEM',
            ),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F7A46), Color(0xFF1CA360)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F7A46).withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.edit_document, color: Colors.white, size: 26),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLanguage.instance.translate('समस्या नोंदवा'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLanguage.instance.translate('गावातील अडचण थेट ग्रामपंचायतीला कळवा'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Secondary: Track complaints
        Expanded(
          flex: 5,
          child: InkWell(
            onTap: () => _openScreen(
              context,
              const MyComplaintsScreen(),
              'HERO MY COMPLAINTS',
            ),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: darkGreen.withValues(alpha: 0.2), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: lightGreenBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.timeline_rounded, color: darkGreen, size: 26),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLanguage.instance.translate('माझ्या तक्रारी'),
                    style: const TextStyle(
                      color: darkGreen,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLanguage.instance.translate('तक्रारींची स्थिती व कारवाई पहा'),
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickCategoryPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _quickPill(Icons.policy_rounded, 'शासकीय योजना', () {
            _openScreen(context, const SchemesScreen(), 'QUICK SCHEMES');
          }),
          const SizedBox(width: 8),
          _quickPill(Icons.account_balance_rounded, 'माझे गाव व नकाशे', () {
            _openScreen(context, const MyVillageScreen(), 'QUICK VILLAGE');
          }),
          const SizedBox(width: 8),
          _quickPill(Icons.rate_review_rounded, 'नागरिक अभिप्राय', () {
            _openScreen(context, const CitizenFeedbackScreen(), 'QUICK FEEDBACK');
          }),
        ],
      ),
    );
  }

  Widget _quickPill(IconData icon, String label, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, color: darkGreen, size: 16),
      label: Text(
        AppLanguage.instance.translate(label),
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: darkGreen),
      ),
      backgroundColor: Colors.white,
      side: BorderSide(color: darkGreen.withValues(alpha: 0.3)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onPressed: onTap,
    );
  }

  Widget _governmentServicesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.account_balance_rounded, color: darkGreen, size: 20),
                const SizedBox(width: 8),
                Text(
                  AppLanguage.instance.translate('शासकीय सेवा व दाखले'),
                  style: const TextStyle(
                    color: darkGreen,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () => _openScreen(
                context,
                const DocumentsListScreen(),
                'HOME ALL DOCUMENTS',
              ),
              child: Text(
                AppLanguage.instance.translate('सर्व दाखले पहा >'),
                style: const TextStyle(
                  color: darkGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0D693C), Color(0xFF1E8A54)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0D693C).withValues(alpha: 0.22),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openScreen(
                context,
                const DocumentsListScreen(),
                'HOME DOCUMENTS HERO',
              ),
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.description_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLanguage.instance.translate('शासकीय दाखले / प्रमाणपत्रे'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppLanguage.instance.translate('उत्पन्न, जात, रहिवासी दाखला, रेशन कार्डसाठी थेट अर्ज करा'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _quickDocChip(
                'जन्म प्रमाणपत्र',
                Icons.child_friendly_rounded,
                const Color(0xFF169B70),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _quickDocChip(
                'रहिवासी दाखला',
                Icons.home_work_rounded,
                const Color(0xFF8855D9),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _quickDocChip(
                'नमुना ८ उतारा',
                Icons.real_estate_agent_rounded,
                const Color(0xFFEB8B24),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _openScreen(
            context,
            const MyApplicationsScreen(),
            'HOME MY APPLICATIONS',
          ),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                const Icon(Icons.history_edu_rounded, color: darkGreen, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLanguage.instance.translate('माझे दाखल केलेले अर्ज तपासा (Track Applications)'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF263238),
                    ),
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, size: 16, color: darkGreen),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickDocChip(String title, IconData icon, Color color) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => _openScreen(
          context,
          const DocumentsListScreen(),
          'QUICK DOC $title',
        ),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                AppLanguage.instance.translate(title),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2E3E33),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aiSahayakCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF4E8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8C88B), width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE49B24),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.psychology_alt_rounded, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLanguage.instance.translate('AI सहाय्यक'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF6B4500),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  AppLanguage.instance.translate('गावातील योजना, दाखले व नियमांबद्दल विचारा'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.brown.shade700,
                    height: 1.2,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE49B24),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            onPressed: () => _openScreen(
              context,
              const AiSahayakScreen(),
              'AI ASSISTANT BANNER',
            ),
            child: Text(
              AppLanguage.instance.translate('सुरू करा'),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _applicationsSummarySection() {
    if (_applications.isEmpty) return const SizedBox.shrink();

    final pending = _applications.where((a) => (a['status']?.toString().toLowerCase() != 'approved')).length;
    final approved = _applications.where((a) => (a['status']?.toString().toLowerCase() == 'approved')).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.description_outlined, color: darkGreen, size: 20),
              const SizedBox(width: 8),
              Text(
                AppLanguage.instance.translate('दाखले अर्जांची स्थिती (Applications Summary)'),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: darkGreen),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text('$pending', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFE65100))),
                      Text(AppLanguage.instance.translate('प्रलंबित अर्ज'), style: const TextStyle(fontSize: 10, color: Color(0xFFE65100))),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text('$approved', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                      Text(AppLanguage.instance.translate('मंजूर दाखले'), style: const TextStyle(fontSize: 10, color: Color(0xFF1B5E20))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _governmentSchemesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.campaign_rounded, color: darkGreen, size: 20),
                const SizedBox(width: 6),
                Text(
                  AppLanguage.instance.translate('शासकीय योजना व माहिती'),
                  style: const TextStyle(
                    color: darkGreen,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () => _openScreen(context, const SchemesScreen(), 'ALL SCHEMES LINK'),
              child: Text(
                AppLanguage.instance.translate('सर्व योजना >'),
                style: const TextStyle(color: darkGreen, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _schemeCard(
          title: 'जल जीवन मिशन',
          description: 'प्रत्येक ग्रामीण कुटुंबाला शुद्ध नळाचे पाणी उपलब्ध करून देणे.',
          icon: Icons.water_drop_rounded,
          color: Colors.blue.shade700,
        ),
        const SizedBox(height: 8),
        _schemeCard(
          title: 'पीएम किसान सन्मान निधी',
          description: 'शेतकऱ्यांना वार्षिक ₹६,००० थेट बँक खात्यात आर्थिक सहाय्य.',
          icon: Icons.grass_rounded,
          color: Colors.green.shade700,
        ),
      ],
    );
  }

  Widget _schemeCard({
    required String title,
    required String description,
    required IconData icon,
    required Color color,
  }) {
    return InkWell(
      onTap: () => _openScreen(context, const SchemesScreen(), 'SCHEME CARD CLICK'),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLanguage.instance.translate(title),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppLanguage.instance.translate(description),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recentActivitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.history_rounded, color: darkGreen, size: 20),
            const SizedBox(width: 6),
            Text(
              AppLanguage.instance.translate('अलीकडील हालचाली (Recent Activity)'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: darkGreen),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ..._recentComplaints.map((c) {
          final cat = c['category']?.toString() ?? 'तक्रार';
          final desc = c['description']?.toString() ?? '';
          final status = c['status']?.toString() ?? 'Pending';

          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 8, color: darkGreen),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cat, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                      if (desc.isNotEmpty)
                        Text(
                          desc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: lightGreenBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    status,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: darkGreen),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _bottomNavigation(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(22),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_rounded, 'Home', true, () {}),
          _navItem(
            Icons.assignment_turned_in_rounded,
            'Services',
            false,
            () => _openScreen(context, const DocumentsListScreen(), 'BOTTOM SERVICES'),
          ),
          _navItem(
            Icons.add_circle_rounded,
            'Report',
            false,
            () => _openScreen(context, const ReportProblemScreen(), 'BOTTOM REPORT'),
          ),
          _navItem(
            Icons.timeline_rounded,
            'Complaints',
            false,
            () => _openScreen(context, const MyComplaintsScreen(), 'BOTTOM COMPLAINTS'),
          ),
          _navItem(
            Icons.account_balance_rounded,
            'Village',
            false,
            () => _openScreen(context, const MyVillageScreen(), 'BOTTOM VILLAGE'),
          ),
        ],
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? const Color(0xFF078746) : Colors.blueGrey,
            ),
            const SizedBox(height: 3),
            Text(
              AppLanguage.instance.translate(label),
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? const Color(0xFF078746) : Colors.blueGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
