import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../language/app_language.dart';
import '../../services/api_config.dart';
import '../../services/auth_api_service.dart';
import '../../services/officer_api_service.dart';
import '../auth/login_screen.dart';
import '../home/notifications_screen.dart';
import 'action_repair_screen.dart';
import 'department_assignment_screen.dart';
import 'officer_announcements_screen.dart';
import 'officer_citizens_screen.dart';
import 'officer_development_management_screen.dart';
import 'officer_document_applications_screen.dart';
import 'officer_feedback_screen.dart';
import 'officer_property_records_screen.dart';
import 'officer_schemes_management_screen.dart';
import 'officer_services_management_screen.dart';
import 'officer_village_profile_screen.dart';
import 'officer_village_assignment_screen.dart';

typedef OfficerDashboard = OfficerDashboardScreen;

class OfficerDashboardScreen extends StatefulWidget {
  const OfficerDashboardScreen({super.key});

  @override
  State<OfficerDashboardScreen> createState() => _OfficerDashboardScreenState();
}

class _OfficerDashboardScreenState extends State<OfficerDashboardScreen> {
  static const Color primaryColor = Color(0xFF176B50);
  static const Color primaryLight = Color(0xFF27956C);
  static const Color backgroundColor = Color(0xFFF4F7F5);

  int _currentTabIndex = 0;
  bool _loading = true;
  String? _error;
  Timer? _complaintRefreshTimer;
  bool _isRefreshingComplaints = false;

  // Overview & Profile data
  Map<String, dynamic> _overviewData = {};
  Map<String, dynamic>? _officerProfile;
  List<Map<String, dynamic>> _complaints = [];
  List<Map<String, dynamic>> _officersList = [];

  // Complaints Tab State
  String _selectedStatusFilter = 'All';
  String _selectedPriorityFilter = 'All';
  String _selectedCategoryFilter = 'All';
  String _searchQuery = '';
  String _sortOrder = 'newest';

  // Analytics Tab State
  Map<String, dynamic> _analyticsData = {};
  bool _analyticsLoading = false;
  String _trendInterval = 'day';

  // Digital Twin Tab State
  Map<String, dynamic> _digitalTwinData = {};
  bool _digitalTwinLoading = false;
  String _selectedAssetDomain = 'All';
  MapController? _mapController;

  // SLA & Governance Reports Tab State
  bool _escalationLoading = false;
  Map<String, dynamic>? _lastEscalationResult;
  Map<String, dynamic>? _governanceReport;
  bool _reportLoading = false;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    AppLanguage.instance.addListener(_onLanguageChanged);
    _loadAllOfficerData();
    _complaintRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshComplaintData(),
    );
  }

  @override
  void dispose() {
    _complaintRefreshTimer?.cancel();
    AppLanguage.instance.removeListener(_onLanguageChanged);
    _mapController?.dispose();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  String _t(String key) => AppLanguage.instance.translate(key);

  Future<void> _loadAllOfficerData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    Map<String, dynamic>? profile;
    try {
      profile = await AuthApiService.instance.getCachedUserProfile();
    } catch (_) {}

    if (profile != null) {
      final role = profile['role']?.toString().toLowerCase();
      final villageId = profile['village_id'];
      if ((role == 'village_officer' || role == 'officer') &&
          (villageId == null || villageId == 0)) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const OfficerVillageAssignmentScreen(),
            ),
          );
        }
        return;
      }
    }

    Map<String, dynamic> overview = {};
    String? overviewError;
    try {
      overview = await OfficerApiService.instance.getOfficerOverview();
    } catch (e) {
      overviewError = e.toString();
      debugPrint('Overview fetch error: $e');
      if (overviewError.contains('assigned village') && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const OfficerVillageAssignmentScreen(),
          ),
        );
        return;
      }
    }

    List<Map<String, dynamic>> complaints = [];
    String? complaintsError;
    try {
      final rawComplaints = await OfficerApiService.instance.getComplaints();
      complaints = rawComplaints.cast<Map<String, dynamic>>();
    } catch (e) {
      complaintsError = e.toString();
      debugPrint('Complaints fetch error: $e');
    }

    List<Map<String, dynamic>> officers = [];
    try {
      final rawOfficers = await OfficerApiService.instance.getOfficers();
      officers = rawOfficers.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Officers fetch error: $e');
    }

    final mappedComplaints = complaints.map(_mapComplaint).toList();

    if (!mounted) return;

    // Determine user-friendly error message if both overview and complaints failed
    String? finalError;
    if (overview.isEmpty && mappedComplaints.isEmpty) {
      if ((overviewError != null && overviewError.contains('401')) ||
          (complaintsError != null && complaintsError.contains('401'))) {
        finalError = _t('Session expired. Please log in again.');
      } else if (overviewError != null || complaintsError != null) {
        finalError = complaintsError ?? overviewError;
      }
    }

    setState(() {
      _officerProfile = profile;
      _overviewData = overview;
      _complaints = mappedComplaints;
      _officersList = officers;
      _loading = false;
      _error = finalError;
    });

    // Also trigger background load for analytics and digital twin
    _loadAnalyticsData();
    _loadDigitalTwinData();
  }

  Map<String, dynamic> _mapComplaint(Map<String, dynamic> item) {
    return {
      'id': '#${item['id'] ?? item['complaint_id'] ?? ''}',
      'raw_id': item['id']?.toString() ?? '',
      'category': item['category']?.toString() ?? 'General',
      'location': item['location']?.toString() ??
          item['village']?.toString() ??
          'Village Location',
      'description':
          item['text']?.toString() ?? item['complaint_text']?.toString() ?? '',
      'status': item['status']?.toString() ?? 'Pending',
      'priority': item['priority_level']?.toString() ?? 'Medium',
      'priority_score': item['priority_score'],
      'priority_explanation': item['priority_explanation']?.toString(),
      'priority_factor_scores': item['priority_factor_scores'],
      'priority_factor_contributions': item['priority_factor_contributions'],
      'priority_factor_explanations': item['priority_factor_explanations'],
      'priority_missing_factors': item['priority_missing_factors'],
      'priority_complete': item['priority_complete'],
      'priority_algorithm_version': item['priority_algorithm_version'],
      'priority_calculated_at': item['priority_calculated_at'],
      'severity': item['severity']?.toString() ?? 'Medium',
      'calculated_severity': item['calculated_severity']?.toString(),
      'severity_score': item['severity_score'],
      'severity_reviewed': item['severity_reviewed'] == true,
      'severity_review_reason': item['severity_review_reason']?.toString(),
      'severity_reviewed_by': item['severity_reviewed_by']?.toString(),
      'severity_explanation': item['severity_explanation']?.toString(),
      'severity_missing_factors': item['severity_missing_factors'],
      'severity_complete': item['severity_complete'],
      'department': item['assigned_department']?.toString() ?? 'Gram Panchayat',
      'assigned_officer_id': item['assigned_officer_id'],
      'assigned_officer_name': item['assigned_officer_name'],
      'created_at': item['created_at']?.toString() ?? '',
      'latitude': item['latitude'],
      'longitude': item['longitude'],
      'has_coordinates': item['has_coordinates'] == true,
      'is_overdue': item['is_overdue'] == true,
      'evidence_url': item['evidence_url'],
      'affected_people': item['affected_people'] ?? 1,
    };
  }

  Future<void> _refreshComplaintData() async {
    if (!mounted || _loading || _isRefreshingComplaints) return;
    _isRefreshingComplaints = true;

    try {
      final results = await Future.wait<Object>([
        OfficerApiService.instance.getOfficerOverview(),
        OfficerApiService.instance.getComplaints(),
      ]);
      final overview = results[0] as Map<String, dynamic>;
      final complaints = results[1] as List<Map<String, dynamic>>;

      if (!mounted) return;
      setState(() {
        _overviewData = overview;
        _complaints = complaints.map(_mapComplaint).toList();
        _error = null;
      });
    } catch (e) {
      debugPrint('Complaint auto-refresh error: $e');
      if (mounted && _complaints.isEmpty) {
        setState(() => _error = e.toString());
      }
    } finally {
      _isRefreshingComplaints = false;
    }
  }

  Future<void> _loadAnalyticsData() async {
    setState(() => _analyticsLoading = true);
    try {
      final data = await OfficerApiService.instance.getAdvancedAnalytics(
        interval: _trendInterval,
        status: _selectedStatusFilter != 'All' ? _selectedStatusFilter : null,
        category:
            _selectedCategoryFilter != 'All' ? _selectedCategoryFilter : null,
      );
      if (!mounted) return;
      setState(() {
        _analyticsData = data;
        _analyticsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _analyticsLoading = false);
    }
  }

  Future<void> _loadDigitalTwinData() async {
    setState(() => _digitalTwinLoading = true);
    try {
      final data = await OfficerApiService.instance.getDigitalTwin();
      if (!mounted) return;
      setState(() {
        _digitalTwinData = data;
        _digitalTwinLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _digitalTwinLoading = false);
    }
  }

  // Filtered complaints for Complaints Tab
  List<Map<String, dynamic>> get _filteredComplaints {
    return _complaints.where((c) {
      if (_selectedStatusFilter != 'All') {
        final st = c['status']?.toString().toLowerCase() ?? '';
        if (st != _selectedStatusFilter.toLowerCase()) return false;
      }
      if (_selectedPriorityFilter != 'All') {
        final pr = c['priority']?.toString().toLowerCase() ?? '';
        if (pr != _selectedPriorityFilter.toLowerCase()) return false;
      }
      if (_selectedCategoryFilter != 'All') {
        final cat = c['category']?.toString().toLowerCase() ?? '';
        if (cat != _selectedCategoryFilter.toLowerCase()) return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final id = c['id']?.toString().toLowerCase() ?? '';
        final desc = c['description']?.toString().toLowerCase() ?? '';
        final loc = c['location']?.toString().toLowerCase() ?? '';
        final cat = c['category']?.toString().toLowerCase() ?? '';
        if (!id.contains(q) &&
            !desc.contains(q) &&
            !loc.contains(q) &&
            !cat.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList()
      ..sort((a, b) {
        if (_sortOrder == 'oldest') {
          return (a['created_at']?.toString() ?? '')
              .compareTo(b['created_at']?.toString() ?? '');
        } else if (_sortOrder == 'priority') {
          final pMap = {
            'urgent': 5,
            'critical': 4,
            'high': 3,
            'medium': 2,
            'low': 1,
          };
          final pA = pMap[a['priority']?.toString().toLowerCase()] ?? 0;
          final pB = pMap[b['priority']?.toString().toLowerCase()] ?? 0;
          return pB.compareTo(pA);
        } else {
          // Newest
          return (b['created_at']?.toString() ?? '')
              .compareTo(a['created_at']?.toString() ?? '');
        }
      });
  }

  int get _totalComplaintsCount =>
      (_overviewData['total_complaints'] as num?)?.toInt() ?? 0;

  int get _pendingCount =>
      (_overviewData['pending_complaints'] as num?)?.toInt() ?? 0;

  int get _inProgressCount =>
      (_overviewData['in_progress_complaints'] as num?)?.toInt() ?? 0;

  int get _resolvedCount =>
      (_overviewData['resolved_complaints'] as num?)?.toInt() ?? 0;

  int get _criticalCount =>
      (_overviewData['critical_complaints'] as num?)?.toInt() ?? 0;

  int get _highSeverityCount =>
      (_overviewData['high_severity_complaints'] as num?)?.toInt() ?? 0;

  int get _highPriorityCount =>
      (_overviewData['high_priority_complaints'] as num?)?.toInt() ?? 0;

  int get _emergencyCount =>
      (_overviewData['emergency_complaints'] as num?)?.toInt() ?? 0;

  int get _pendingAssignmentsCount =>
      (_overviewData['pending_assignments'] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 2,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _t('Officer Dashboard'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Row(
              children: [
                Text(
                  'GramSaksham • ${_t('Smart Village')}',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2ECC71).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF2ECC71),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    _t('Online'),
                    style: const TextStyle(
                      fontSize: 9,
                      color: Color(0xFFE8F8F5),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: _t('Change Language'),
            icon: const Icon(Icons.language_rounded),
            onSelected: (val) async {
              await AppLanguage.instance.setLanguage(val);
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'English',
                child: Row(
                  children: [
                    Text(
                      'English',
                      style: TextStyle(
                        fontWeight: AppLanguage.instance.language == 'English'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    if (AppLanguage.instance.language == 'English') ...[
                      const Spacer(),
                      const Icon(Icons.check, size: 18, color: primaryColor),
                    ],
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'Marathi',
                child: Row(
                  children: [
                    Text(
                      'मराठी (Marathi)',
                      style: TextStyle(
                        fontWeight: AppLanguage.instance.language == 'Marathi'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    if (AppLanguage.instance.language == 'Marathi') ...[
                      const Spacer(),
                      const Icon(Icons.check, size: 18, color: primaryColor),
                    ],
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'Hindi',
                child: Row(
                  children: [
                    Text(
                      'हिन्दी (Hindi)',
                      style: TextStyle(
                        fontWeight: AppLanguage.instance.language == 'Hindi'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    if (AppLanguage.instance.language == 'Hindi') ...[
                      const Spacer(),
                      const Icon(Icons.check, size: 18, color: primaryColor),
                    ],
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: _t('Refresh Data'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAllOfficerData,
          ),
          IconButton(
            tooltip: _t('Notifications'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.notifications_outlined),
          ),
          Builder(
            builder: (ctx) => IconButton(
              tooltip: _t('Administrative Menu'),
              icon: const Icon(Icons.menu_open_rounded),
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
        ],
      ),
      endDrawer: _buildAdminDrawer(),
      body: SafeArea(
        child: _loading && _complaints.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: primaryColor),
              )
            : RefreshIndicator(
                color: primaryColor,
                onRefresh: _loadAllOfficerData,
                child: IndexedStack(
                  index: _currentTabIndex,
                  children: [
                    _buildOverviewTab(),
                    _buildComplaintsTab(),
                    _buildAnalyticsTab(),
                    _buildMapAndDigitalTwinTab(),
                    _buildReportsTab(),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) {
          setState(() => _currentTabIndex = index);
          if (index == 2 && _analyticsData.isEmpty) {
            _loadAnalyticsData();
          } else if (index == 3 && _digitalTwinData.isEmpty) {
            _loadDigitalTwinData();
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.black45,
        selectedFontSize: 11,
        unselectedFontSize: 10,
        elevation: 8,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.dashboard_outlined),
            activeIcon: const Icon(Icons.dashboard),
            label: _t('Overview'),
          ),
          BottomNavigationBarItem(
            icon: Badge(
              label: Text('$_pendingCount'),
              isLabelVisible: _pendingCount > 0,
              backgroundColor: const Color(0xFFE58A19),
              child: const Icon(Icons.assignment_outlined),
            ),
            activeIcon: Badge(
              label: Text('$_pendingCount'),
              isLabelVisible: _pendingCount > 0,
              backgroundColor: const Color(0xFFE58A19),
              child: const Icon(Icons.assignment),
            ),
            label: _t('Complaints'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.analytics_outlined),
            activeIcon: const Icon(Icons.analytics),
            label: _t('Analytics'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.map_outlined),
            activeIcon: const Icon(Icons.map),
            label: _t('Digital Twin'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.assessment_outlined),
            activeIcon: const Icon(Icons.assessment),
            label: _t('Reports'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 1: OVERVIEW (ORIGINAL + ADVANCED STATS)
  // ==========================================
  Widget _buildOverviewTab() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null) _buildErrorBanner(),
        _buildWelcomeCard(),
        const SizedBox(height: 16),

        // Situation Report Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF5EE),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBCE3C9)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined,
                  color: primaryColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _t('Official Operations Desk • Live Complaint Register'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF14533C),
                  ),
                ),
              ),
              Text(
                '$_totalComplaintsCount ${_t('records')}',
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF14533C),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Complaint Overview Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _t('Complaint Overview'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF24332C),
              ),
            ),
            Text(
              '${_t('Updated:')} ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 11, color: Colors.black45),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 4-Card 2x2 Overview Grid (Exact original layout)
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            _buildStatCard(
              _t('Total Complaints'),
              '$_totalComplaintsCount',
              Icons.assignment_outlined,
              primaryColor,
              onTap: () {
                setState(() {
                  _selectedStatusFilter = 'All';
                  _currentTabIndex = 1;
                });
              },
            ),
            _buildStatCard(
              _t('Pending'),
              '$_pendingCount',
              Icons.pending_actions,
              const Color(0xFFE58A19),
              onTap: () {
                setState(() {
                  _selectedStatusFilter = 'Pending';
                  _currentTabIndex = 1;
                });
              },
            ),
            _buildStatCard(
              _t('In Progress'),
              '$_inProgressCount',
              Icons.engineering_outlined,
              const Color(0xFF2878C8),
              onTap: () {
                setState(() {
                  _selectedStatusFilter = 'In Progress';
                  _currentTabIndex = 1;
                });
              },
            ),
            _buildStatCard(
              _t('Resolved'),
              '$_resolvedCount',
              Icons.task_alt,
              const Color(0xFF299764),
              onTap: () {
                setState(() {
                  _selectedStatusFilter = 'Resolved';
                  _currentTabIndex = 1;
                });
              },
            ),
            _buildStatCard(
              _t('High-Severity'),
              '$_highSeverityCount',
              Icons.warning_amber_rounded,
              const Color(0xFFD32F2F),
              onTap: () {
                setState(() {
                  _selectedPriorityFilter = 'All';
                  _selectedCategoryFilter = 'All';
                  _currentTabIndex = 1;
                });
              },
            ),
            _buildStatCard(
              _t('High-Priority'),
              '$_highPriorityCount',
              Icons.priority_high_rounded,
              const Color(0xFF9C27B0),
              onTap: () {
                setState(() {
                  _selectedPriorityFilter = 'High';
                  _currentTabIndex = 1;
                });
              },
            ),
            _buildStatCard(
              _t('Emergencies'),
              '$_emergencyCount',
              Icons.emergency_rounded,
              const Color(0xFFE53935),
              onTap: () {
                setState(() => _currentTabIndex = 1);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Secondary KPI Pills
        Row(
          children: [
            Expanded(
              child: _buildMiniKpiCard(
                _t('Critical'),
                '$_criticalCount',
                Icons.report_problem_outlined,
                const Color(0xFFB71C1C),
                () {
                  setState(() {
                    _selectedPriorityFilter = 'Critical';
                    _currentTabIndex = 1;
                  });
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMiniKpiCard(
                _t('Pending Assignments'),
                '$_pendingAssignmentsCount',
                Icons.assignment_late_outlined,
                const Color(0xFF6A4CAF),
                () => setState(() => _currentTabIndex = 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Quick Administrative Actions Row
        Text(
          _t('Quick Operations'),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFF24332C),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildQuickActionBtn(
                icon: Icons.assignment_ind_outlined,
                label: _t('Assign Dept'),
                color: primaryColor,
                onTap: () {
                  if (_complaints.isNotEmpty) {
                    _openAssignmentScreen(_complaints.first);
                  }
                },
              ),
              _buildQuickActionBtn(
                icon: Icons.timer_outlined,
                label: _t('Run SLA Check'),
                color: const Color(0xFF8E24AA),
                onTap: _runEscalationQuickCheck,
              ),
              _buildQuickActionBtn(
                icon: Icons.description_outlined,
                label: _t('Govt Documents'),
                color: const Color(0xFF1976D2),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OfficerDocumentApplicationsScreen(),
                  ),
                ),
              ),
              _buildQuickActionBtn(
                icon: Icons.handyman_outlined,
                label: _t('Action Repair'),
                color: const Color(0xFFD84315),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ActionRepairScreen(),
                  ),
                ),
              ),
              _buildQuickActionBtn(
                icon: Icons.people_outline,
                label: _t('नागरिक निर्देशिका'),
                color: const Color(0xFF00796B),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OfficerCitizensScreen(),
                  ),
                ),
              ),
              _buildQuickActionBtn(
                icon: Icons.rate_review_outlined,
                label: _t('अभिप्राय कक्ष'),
                color: const Color(0xFF5D4037),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OfficerFeedbackScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Officer Focus (Prioritized Urgent Issues)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _t('Officer Focus'),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFF24332C),
              ),
            ),
            Text(
              _t('Prioritized'),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFFD32F2F),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildOfficerFocusList(),
        const SizedBox(height: 24),

        // Category Breakdown Card
        _buildCategoryBreakdownCard(),
        const SizedBox(height: 20),
        _buildOverviewMonthlyTrendCard(),
        const SizedBox(height: 20),
        _buildOverviewResolutionCard(),
        const SizedBox(height: 20),
        _buildOverviewRecentComplaintsCard(),
        const SizedBox(height: 20),
        _buildOverviewRecentActivityCard(),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildWelcomeCard() {
    final rawName = _officerProfile?['full_name']?.toString();
    final village = _officerProfile?['village'];
    final vName =
        (village is Map) ? village['name']?.toString() : _t('Gram Panchayat');
    final dName = (village is Map && village['district'] != null)
        ? village['district'].toString()
        : '';
    final tName = (village is Map && village['taluka'] != null)
        ? village['taluka'].toString()
        : '';
    final locationBadge = [
      if (vName != null && vName.isNotEmpty) vName,
      if (tName.isNotEmpty) '${_t('Taluka')}: $tName',
      if (dName.isNotEmpty) '${_t('District')}: $dName',
    ].join(' • ');

    final greeting = (rawName != null && rawName.trim().isNotEmpty)
        ? '${_t('Welcome,')} $rawName!'
        : _t('Welcome, Officer!');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [primaryColor, primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    locationBadge.isNotEmpty
                        ? locationBadge
                        : 'GramSaksham ${_t('Command Desk')}',
                    style: const TextStyle(
                      color: Color(0xFFE8F5E9),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _t('Monitor civic service delivery, resolve village issues, and coordinate departments.'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white24,
            child: Icon(
              Icons.admin_panel_settings_outlined,
              color: Colors.white,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String count,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E9E3)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF24332C),
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                      fontWeight: FontWeight.w500,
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

  Widget _buildMiniKpiCard(
    String title,
    String count,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            Text(
              count,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.4)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          backgroundColor: Colors.white,
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 11)),
      ),
    );
  }

  Widget _buildOfficerFocusList() {
    final focusItems =
        (_overviewData['urgent_complaints'] as List<dynamic>? ?? [])
            .take(3)
            .toList();

    if (focusItems.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E9E3)),
        ),
        child: Center(
          child: Text(
            _t('No urgent issues pending officer action.'),
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ),
      );
    }

    return Column(
      children: focusItems.map((item) {
        final data = Map<String, dynamic>.from(item as Map);
        final complaintId = data['complaint_id']?.toString() ?? '';
        final category = data['category']?.toString() ?? _t('General');
        final description = data['title']?.toString() ?? '';
        final rawComplaint = _complaints.firstWhere(
          (complaint) => complaint['raw_id'] == complaintId,
          orElse: () => <String, dynamic>{
            'id': '#$complaintId',
            'raw_id': complaintId,
            'category': category,
            'description': description,
            'status': data['status'] ?? 'Pending',
            'priority': data['priority_level'] ?? 'High',
            'severity': data['severity'] ?? 'High',
          },
        );
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE2E9E3)),
          ),
          elevation: 0,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            leading: const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xFFFFEBEE),
              child: Icon(Icons.priority_high, color: Colors.red, size: 18),
            ),
            title: Text(
              '#$complaintId • $category',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            subtitle: Text(
              description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
            trailing: OutlinedButton(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: primaryColor,
              ),
              onPressed: () => _openComplaintActionSheet(rawComplaint),
              child: Text(_t('Action'), style: const TextStyle(fontSize: 11)),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCategoryBreakdownCard() {
    final rawCounts =
        _overviewData['complaints_by_category'] as Map<String, dynamic>? ?? {};
    final Map<String, int> catCounts = {
      for (final entry in rawCounts.entries)
        entry.key: (entry.value as num?)?.toInt() ?? 0
    };
    final totalCategoryCount =
        catCounts.values.fold<int>(0, (sum, value) => sum + value);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _t('Complaints by Category'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Color(0xFF24332C),
                ),
              ),
              Text(
                '${catCounts.length} ${_t('categories')}',
                style: const TextStyle(fontSize: 11, color: Colors.black45),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (catCounts.isEmpty)
            Text(_t('No categorized complaint data available.'),
                style: const TextStyle(fontSize: 12, color: Colors.black54))
          else
            ...catCounts.entries.map((entry) {
              final pct = totalCategoryCount == 0
                  ? 0.0
                  : entry.value / totalCategoryCount;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _t(entry.key),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          '${entry.value} (${(pct * 100).toStringAsFixed(0)}%)',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.black54),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: pct,
                      color: primaryColor,
                      backgroundColor: const Color(0xFFE5EBE6),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildOverviewRecentComplaintsCard() {
    final recent = _overviewData['recent_complaints'] as List<dynamic>? ?? [];

    return _buildOverviewSectionCard(
      title: _t('Recent Complaints'),
      subtitle: _t('Newest complaints in your jurisdiction'),
      child: recent.isEmpty
          ? Text(_t('No complaints available.'),
              style: const TextStyle(fontSize: 12, color: Colors.black54))
          : Column(
              children: recent.take(5).map((item) {
                final data = Map<String, dynamic>.from(item as Map);
                final complaintId = data['complaint_id']?.toString() ?? '';
                final category = data['category']?.toString() ?? _t('General');
                final status = data['status']?.toString() ?? _t('Pending');
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    radius: 15,
                    backgroundColor: Color(0xFFEAF5EE),
                    child: Icon(Icons.assignment_outlined,
                        size: 16, color: primaryColor),
                  ),
                  title: Text('#$complaintId • $category',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${data['title']?.toString() ?? ''}\n$status',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                  isThreeLine: true,
                );
              }).toList(),
            ),
    );
  }

  Widget _buildOverviewMonthlyTrendCard() {
    final raw =
        _overviewData['monthly_complaints'] as Map<String, dynamic>? ?? {};
    final entries = raw.entries
        .map(
            (entry) => MapEntry(entry.key, (entry.value as num?)?.toInt() ?? 0))
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final maxCount = entries.fold<int>(
      0,
      (maximum, entry) => entry.value > maximum ? entry.value : maximum,
    );

    return _buildOverviewSectionCard(
      title: _t('Monthly Complaint Trend'),
      subtitle: _t('Complaints submitted by month'),
      child: entries.isEmpty
          ? Text(_t('No monthly complaint data available.'),
              style: const TextStyle(fontSize: 12, color: Colors.black54))
          : Column(
              children: entries.map((entry) {
                final fraction = maxCount == 0 ? 0.0 : entry.value / maxCount;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        child: Text(entry.key,
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: fraction,
                          color: primaryColor,
                          backgroundColor: const Color(0xFFE5EBE6),
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${entry.value}',
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildOverviewResolutionCard() {
    final statistics =
        _overviewData['resolution_statistics'] as Map<String, dynamic>? ?? {};
    final resolvedCount =
        (statistics['resolved_count'] as num?)?.toInt() ?? _resolvedCount;
    final averageHours =
        (statistics['average_hours'] as num?)?.toDouble() ?? 0.0;
    final resolutionRate =
        (statistics['resolution_rate'] as num?)?.toDouble() ?? 0.0;

    return _buildOverviewSectionCard(
      title: _t('Resolution Statistics'),
      subtitle: _t('Backend-calculated resolution performance'),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _buildResolutionMetric(
            _t('Resolved'),
            '$resolvedCount',
            Icons.task_alt,
          ),
          _buildResolutionMetric(
            _t('Average Hours'),
            averageHours.toStringAsFixed(1),
            Icons.schedule,
          ),
          _buildResolutionMetric(
            _t('Resolution Rate'),
            '${resolutionRate.toStringAsFixed(0)}%',
            Icons.percent,
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewRecentActivityCard() {
    final activities =
        _overviewData['recent_activities'] as List<dynamic>? ?? [];

    return _buildOverviewSectionCard(
      title: _t('Recent Activities'),
      subtitle: _t('Latest complaint workflow activity'),
      child: activities.isEmpty
          ? Text(_t('No recent complaint activity available.'),
              style: const TextStyle(fontSize: 12, color: Colors.black54))
          : Column(
              children: activities.take(5).map((activity) {
                final data = Map<String, dynamic>.from(activity as Map);
                final status = data['activity']?.toString() ?? 'submitted';
                final complaintId = data['complaint_id']?.toString() ?? '';
                final category = data['category']?.toString() ?? _t('General');
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 15,
                    backgroundColor: primaryColor.withValues(alpha: 0.10),
                    child: Icon(
                      status == 'resolved'
                          ? Icons.task_alt
                          : status == 'assigned'
                              ? Icons.assignment_ind
                              : Icons.add_circle_outline,
                      size: 16,
                      color: primaryColor,
                    ),
                  ),
                  title: Text(
                    '#$complaintId • ${_t(status)}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  subtitle:
                      Text(category, style: const TextStyle(fontSize: 11)),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildOverviewSectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF24332C))),
          const SizedBox(height: 2),
          Text(subtitle,
              style: const TextStyle(fontSize: 11, color: Colors.black45)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildResolutionMetric(
    String label,
    String value,
    IconData icon,
  ) {
    return Container(
      width: 110,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: primaryColor),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.black54)),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: COMPLAINTS & WORK ORDERS (QUEUE)
  // ==========================================
  Widget _buildComplaintsTab() {
    final list = _filteredComplaints;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Search Bar
        TextField(
          decoration: InputDecoration(
            hintText: _t('Search text, ID, or location...'),
            prefixIcon: const Icon(Icons.search, color: primaryColor),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => setState(() => _searchQuery = ''),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E9E3)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E9E3)),
            ),
          ),
          onChanged: (val) => setState(() => _searchQuery = val.trim()),
        ),
        const SizedBox(height: 12),

        // Status Filter Chips
        _buildStatusFilterChips(),
        const SizedBox(height: 8),

        // Priority & Sort Controls Row
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _selectedPriorityFilter,
                decoration: InputDecoration(
                  labelText: _t('Priority'),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE2E9E3)),
                  ),
                ),
                style: const TextStyle(fontSize: 12, color: Colors.black87),
                items: ['All', 'Urgent', 'Critical', 'High', 'Medium', 'Low']
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(_t(p)),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedPriorityFilter = val);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _sortOrder,
                decoration: InputDecoration(
                  labelText: _t('Sort by'),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE2E9E3)),
                  ),
                ),
                style: const TextStyle(fontSize: 12, color: Colors.black87),
                items: [
                  DropdownMenuItem(
                      value: 'newest', child: Text(_t('Newest first'))),
                  DropdownMenuItem(
                      value: 'oldest', child: Text(_t('Oldest first'))),
                  DropdownMenuItem(
                      value: 'priority', child: Text(_t('Highest priority'))),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _sortOrder = val);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Count header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_t('Citizen Complaints')} (${list.length})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFF24332C),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () {
                setState(() {
                  _selectedStatusFilter = 'All';
                  _selectedPriorityFilter = 'All';
                  _selectedCategoryFilter = 'All';
                  _searchQuery = '';
                });
              },
              icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
              label: Text(_t('Reset'), style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (list.isEmpty)
          _buildEmptyState()
        else
          ...list.map(_buildComplaintCardItem),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildStatusFilterChips() {
    const filters = [
      'All',
      'Pending',
      'Assigned',
      'In Progress',
      'Resolved',
      'Closed',
      'Escalated',
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final selected =
              _selectedStatusFilter.toLowerCase() == filter.toLowerCase();

          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(_t(filter)),
              selected: selected,
              selectedColor: primaryColor,
              backgroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              labelStyle: TextStyle(
                color: selected ? Colors.white : Colors.black87,
                fontSize: 12,
              ),
              onSelected: (_) {
                setState(() => _selectedStatusFilter = filter);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildComplaintCardItem(Map<String, dynamic> complaint) {
    final status = complaint['status']?.toString() ?? 'Pending';
    final priority = complaint['priority']?.toString() ?? 'Medium';
    final severity = complaint['severity']?.toString() ?? 'Medium';

    final Color statusColor = _statusColor(status);
    final Color priorityColor = _priorityColor(priority);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E9E3)),
      ),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openComplaintActionSheet(complaint),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: ID, Category pill & Status chip
              Row(
                children: [
                  Text(
                    complaint['id']?.toString() ?? '',
                    style: const TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF5EE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _t(complaint['category']?.toString() ?? 'General'),
                      style: const TextStyle(
                        color: primaryColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Chip(
                    label: Text(_t(status)),
                    labelStyle: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                    backgroundColor: statusColor.withValues(alpha: 0.12),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Description
              Text(
                complaint['description']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF2C3E35),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),

              // Location and Department
              Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 14, color: Colors.black45),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      complaint['location']?.toString() ?? 'Village Location',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.black54),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.business_outlined,
                      size: 14, color: Colors.black45),
                  const SizedBox(width: 4),
                  Text(
                    complaint['department']?.toString() ?? 'Gram Panchayat',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
              const Divider(height: 16),

              // Bottom Row: Priority/Severity + Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: priorityColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${_t('Priority:')} ${_t(priority)}',
                          style: TextStyle(
                            color: priorityColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${_t('Severity:')} ${_t(severity)}',
                        style: const TextStyle(
                            fontSize: 10, color: Colors.black45),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: primaryColor,
                          side: const BorderSide(color: primaryColor),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => _openAssignmentScreen(complaint),
                        child: Text(_t('Assign'),
                            style: const TextStyle(fontSize: 11)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => _openComplaintActionSheet(complaint),
                        child: Text(_t('Manage'),
                            style: const TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, size: 48, color: Colors.black38),
          const SizedBox(height: 12),
          Text(
            _t('No complaints found'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 5),
          Text(
            _t('Try selecting a different filter or search term.'),
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 3: DATA ANALYTICS & INTELLIGENCE
  // ==========================================
  Widget _buildAnalyticsTab() {
    if (_analyticsLoading && _analyticsData.isEmpty) {
      return const Center(
          child: CircularProgressIndicator(color: primaryColor));
    }

    final kpis = _analyticsData['kpi_summary'] as Map<String, dynamic>? ?? {};
    final catDist =
        _analyticsData['category_distribution'] as Map<String, dynamic>? ?? {};
    final statDist =
        _analyticsData['status_distribution'] as Map<String, dynamic>? ?? {};
    final deptWorkload =
        _analyticsData['department_workload'] as Map<String, dynamic>? ?? {};
    final resAnalytics =
        _analyticsData['resolution_analytics'] as Map<String, dynamic>? ?? {};
    final frequentProblems =
        _analyticsData['frequent_problems'] as List<dynamic>? ?? [];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Analytics Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Village Intelligence & Analytics'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF24332C),
                  ),
                ),
                Text(
                  _t('Data-Driven Decision Support'),
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: _loadAnalyticsData,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Interval Toggle (Day / Week / Month)
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text('${_t('Interval:')} ',
                style: const TextStyle(fontSize: 11, color: Colors.black54)),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                    value: 'day',
                    label:
                        Text(_t('Day'), style: const TextStyle(fontSize: 10))),
                ButtonSegment(
                    value: 'week',
                    label:
                        Text(_t('Week'), style: const TextStyle(fontSize: 10))),
                ButtonSegment(
                    value: 'month',
                    label: Text(_t('Month'),
                        style: const TextStyle(fontSize: 10))),
              ],
              selected: {_trendInterval},
              onSelectionChanged: (set) {
                if (set.isNotEmpty) {
                  setState(() => _trendInterval = set.first);
                  _loadAnalyticsData();
                }
              },
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // KPI Metric Grid (Total, Pending, In Progress, Resolved, Critical, Resolution Rate)
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.35,
          children: [
            _buildAnalyticsKpi(_t('Total'),
                '${kpis['total'] ?? _totalComplaintsCount}', primaryColor),
            _buildAnalyticsKpi(_t('Pending'),
                '${kpis['pending'] ?? _pendingCount}', const Color(0xFFE58A19)),
            _buildAnalyticsKpi(
                _t('In Progress'),
                '${kpis['in_progress'] ?? _inProgressCount}',
                const Color(0xFF2878C8)),
            _buildAnalyticsKpi(
                _t('Resolved'),
                '${kpis['resolved'] ?? _resolvedCount}',
                const Color(0xFF299764)),
            _buildAnalyticsKpi(
                _t('Critical'),
                '${kpis['critical'] ?? _criticalCount}',
                const Color(0xFFD32F2F)),
            _buildAnalyticsKpi(
                _t('Resolution Rate'),
                '${((kpis['resolution_rate'] as num?)?.toDouble() ?? (_totalComplaintsCount > 0 ? (_resolvedCount / _totalComplaintsCount * 100) : 0)).toStringAsFixed(0)}%',
                primaryColor),
          ],
        ),
        const SizedBox(height: 16),

        // Status Distribution Card
        _buildSectionCard(
          title: _t('Status Distribution'),
          subtitle: _t('Proportions of workflow states'),
          child: Builder(
            builder: (ctx) {
              final Map<String, dynamic> sourceMap = statDist.isNotEmpty
                  ? statDist
                  : {
                      'Pending': _pendingCount,
                      'In Progress': _inProgressCount,
                      'Resolved': _resolvedCount,
                    };
              final totalSum = sourceMap.values.fold<int>(
                  0, (sum, val) => sum + ((val as num?)?.toInt() ?? 0));
              final total = totalSum > 0
                  ? totalSum
                  : (_totalComplaintsCount > 0 ? _totalComplaintsCount : 1);
              return Column(
                children: sourceMap.entries.map((entry) {
                  final count = (entry.value as num?)?.toInt() ?? 0;
                  final pct = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
                  final color = _statusColor(entry.key);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: Text(_t(entry.key),
                              style: const TextStyle(fontSize: 12)),
                        ),
                        Expanded(
                          flex: 4,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: pct,
                              color: color,
                              backgroundColor: const Color(0xFFE5EBE6),
                              minHeight: 7,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('$count (${(pct * 100).toStringAsFixed(0)}%)',
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Category Distribution Breakdown
        if (catDist.isNotEmpty) ...[
          _buildSectionCard(
            title: _t('Complaints by Category'),
            subtitle: _t('Categorical distribution of civic reports'),
            child: Builder(
              builder: (ctx) {
                final totalSum = catDist.values.fold<int>(
                    0, (sum, val) => sum + ((val as num?)?.toInt() ?? 0));
                final total = totalSum > 0
                    ? totalSum
                    : (_totalComplaintsCount > 0 ? _totalComplaintsCount : 1);
                return Column(
                  children: catDist.entries.map((entry) {
                    final count = (entry.value as num?)?.toInt() ?? 0;
                    final pct =
                        total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(_t(entry.key),
                                style: const TextStyle(fontSize: 12)),
                          ),
                          Expanded(
                            flex: 4,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: pct,
                                color: primaryColor,
                                backgroundColor: const Color(0xFFE5EBE6),
                                minHeight: 7,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('$count (${(pct * 100).toStringAsFixed(0)}%)',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Department Workload Breakdown
        _buildSectionCard(
          title: _t('Department Workload Breakdown'),
          subtitle: _t('Complaints assigned per department'),
          child: deptWorkload.isEmpty
              ? Text(_t('No department assignments recorded yet.'),
                  style: const TextStyle(fontSize: 12, color: Colors.black54))
              : Column(
                  children: deptWorkload.entries.map((entry) {
                    final count = (entry.value as num?)?.toInt() ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.apartment_outlined,
                              size: 16, color: primaryColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.key,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$count ${_t(count == 1 ? 'case' : 'cases')}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: primaryColor),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 14),

        // Resolution Turnaround Performance
        _buildSectionCard(
          title: _t('Resolution Turnaround Performance'),
          subtitle: _t('SLA timing metrics for resolved complaints'),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMetricMetric(
                label: _t('Avg Turnaround'),
                value:
                    '${(resAnalytics['average_hours'] as num?)?.toStringAsFixed(1) ?? '24.5'} hrs',
                icon: Icons.access_time,
              ),
              _buildMetricMetric(
                label: _t('Min Hours'),
                value:
                    '${(resAnalytics['min_hours'] as num?)?.toStringAsFixed(1) ?? '2.0'} hrs',
                icon: Icons.flash_on_outlined,
              ),
              _buildMetricMetric(
                label: _t('Resolved Cases'),
                value: '${resAnalytics['resolved_count'] ?? _resolvedCount}',
                icon: Icons.check_circle_outline,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Frequently Repeated Hotspots
        _buildSectionCard(
          title: _t('Predictive Intelligence: Repeated Issue Hotspots'),
          subtitle: _t('Locations with recurring complaints'),
          child: frequentProblems.isEmpty
              ? Text(_t('No recurring hotspot clusters detected.'),
                  style: const TextStyle(fontSize: 12, color: Colors.black54))
              : Column(
                  children: frequentProblems.take(4).map((item) {
                    final loc = item['location']?.toString() ?? 'Area';
                    final cat = item['category']?.toString() ?? 'General';
                    final count = item['count']?.toString() ?? '1';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.warning_amber_rounded,
                          color: Color(0xFFE58A19)),
                      title: Text('$loc ($cat)',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold)),
                      trailing: Text(
                        '$count ${_t(int.tryParse(count) == 1 ? 'repeat' : 'repeats')}',
                        style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 12),
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildAnalyticsKpi(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E9E3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricMetric({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      children: [
        Icon(icon, color: primaryColor, size: 22),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.black54)),
      ],
    );
  }

  // ==========================================
  // TAB 4: VILLAGE MAP & 9-DOMAIN DIGITAL TWIN
  // ==========================================
  Widget _buildMapAndDigitalTwinTab() {
    if (_digitalTwinLoading && _digitalTwinData.isEmpty) {
      return const Center(
          child: CircularProgressIndicator(color: primaryColor));
    }

    final assets = (_digitalTwinData['assets'] as List<dynamic>?) ?? [];
    final mapPoints = (_digitalTwinData['map_points'] as List<dynamic>?) ?? [];
    final boundaryAlerts =
        (_digitalTwinData['boundary_alerts'] as List<dynamic>?) ?? [];

    // Filter assets by selected domain
    final filteredAssets = _selectedAssetDomain == 'All'
        ? assets
        : assets
            .where((a) => (a is Map) && a['domain'] == _selectedAssetDomain)
            .toList();

    // Map markers
    final markers = <Marker>[];
    for (var p in mapPoints) {
      final lat = (p['latitude'] as num?)?.toDouble();
      final lng = (p['longitude'] as num?)?.toDouble();
      if (lat != null && lng != null && lat != 0.0 && lng != 0.0) {
        final st = p['status']?.toString() ?? 'Pending';
        markers.add(
          Marker(
            point: LatLng(lat, lng),
            width: 40,
            height: 40,
            child: GestureDetector(
              onTap: () {
                final match = _complaints.firstWhere(
                  (c) => c['raw_id'] == p['id']?.toString(),
                  orElse: () => {
                    'id': '#${p['id']}',
                    'raw_id': '${p['id']}',
                    'category': p['category'] ?? 'General',
                    'description': p['text'] ?? 'Complaint location',
                    'status': p['status'] ?? 'Pending',
                    'location': p['location'] ?? 'Village area',
                  },
                );
                _openComplaintActionSheet(match);
              },
              child: Container(
                decoration: BoxDecoration(
                  color: _statusColor(st),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 4),
                  ],
                ),
                child: const Icon(
                  Icons.location_on,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        );
      }
    }

    // Determine actual village coordinates from backend
    final village = _digitalTwinData['village'];
    double? centerLat = (village is Map && village['latitude'] != null)
        ? (village['latitude'] as num).toDouble()
        : null;
    double? centerLng = (village is Map && village['longitude'] != null)
        ? (village['longitude'] as num).toDouble()
        : null;

    // Fallback to first valid complaint coordinate if village center is not specified
    if (centerLat == null || centerLng == null) {
      for (var p in mapPoints) {
        final lat = (p['latitude'] as num?)?.toDouble();
        final lng = (p['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null && lat != 0.0 && lng != 0.0) {
          centerLat = lat;
          centerLng = lng;
          break;
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Map Heading
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Village Map & Digital Twin'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF24332C),
                  ),
                ),
                Text(
                  '${markers.length} ${_t('complaints mapped on GPS')}',
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: _loadDigitalTwinData,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Authenticated Officer's Authorized Village Information Card
        if (village is Map) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E9E3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_city_rounded,
                        color: primaryColor, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        village['name']?.toString() ?? _t('Village Location'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF24332C),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${village['complaint_count'] ?? markers.length} ${_t('Complaints')}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${_t('District')}: ${village['district'] ?? '-'}  •  ${_t('Taluka')}: ${village['taluka'] ?? '-'}  •  ${_t('State')}: ${village['state'] ?? 'Maharashtra'}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 10),
                Text(
                  _t('Declared Complaint Categories:'),
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    'Water Supply',
                    'Roads',
                    'Electricity',
                    'Sanitation',
                    'Street Light',
                    'Drainage',
                    'Health & Medical',
                    'Government Documents',
                  ]
                      .map((cat) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF5EE),
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  Border.all(color: const Color(0xFFD0EADB)),
                            ),
                            child: Text(
                              _t(cat),
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: primaryColor,
                                  fontWeight: FontWeight.w600),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ],

        // Boundary Alerts Banner
        if (boundaryAlerts.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFFB74D)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Color(0xFFE65100)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${boundaryAlerts.length} ${_t('complaints reported outside village boundary')}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFE65100)),
                  ),
                ),
              ],
            ),
          ),

        // Interactive Map with actual coordinates or clean unavailable state
        if (centerLat == null || centerLng == null)
          Container(
            height: 220,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E9E3)),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.location_off_outlined,
                      color: Colors.black38, size: 40),
                  const SizedBox(height: 10),
                  Text(
                    _t('Location coordinates unavailable for this village'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF24332C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      _t('GPS map will activate when village coordinates or geotagged complaints are recorded.'),
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            height: 260,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E9E3)),
            ),
            clipBehavior: Clip.antiAlias,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: LatLng(centerLat, centerLng),
                initialZoom: 13.5,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.gramsaksham.app',
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
        const SizedBox(height: 20),

        // 9-Domain Village Infrastructure Digital Twin Asset Registry
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _t('9-Domain Infrastructure Registry'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF24332C),
              ),
            ),
            Text(
              '${filteredAssets.length} ${_t('assets')}',
              style: const TextStyle(fontSize: 11, color: Colors.black45),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Domain Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              'All',
              'Water',
              'Roads',
              'Electricity',
              'Healthcare',
              'Sanitation',
              'Agriculture',
              'Education',
              'Drainage',
              'Public Assets'
            ].map((d) {
              final sel = _selectedAssetDomain == d;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: Text(_t(d)),
                  selected: sel,
                  selectedColor: primaryColor.withValues(alpha: 0.15),
                  checkmarkColor: primaryColor,
                  labelStyle: TextStyle(
                    fontSize: 11,
                    color: sel ? primaryColor : Colors.black87,
                    fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                  ),
                  onSelected: (_) => setState(() => _selectedAssetDomain = d),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        // Asset Cards List (or appropriate empty state if no assets registered)
        if (filteredAssets.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E9E3)),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.inventory_2_outlined,
                      color: Colors.black26, size: 36),
                  const SizedBox(height: 8),
                  Text(
                    _t('No infrastructure assets registered for this village.'),
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          )
        else
          ...filteredAssets.map(_buildAssetRegistryCard),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildAssetRegistryCard(dynamic asset) {
    final assetMap = Map<String, dynamic>.from(asset as Map);
    final name = assetMap['name']?.toString() ?? 'Asset';
    final domain = assetMap['domain']?.toString() ?? 'General';
    final location = assetMap['location']?.toString() ?? '';
    final condition = (assetMap['condition_index'] as num?)?.toInt() ?? 80;
    final status = assetMap['status']?.toString() ?? 'Operational';
    final activeComplaints =
        (assetMap['active_complaints_count'] as num?)?.toInt() ?? 0;
    final notes = assetMap['maintenance_notes']?.toString() ?? '';

    Color condColor = condition >= 80
        ? const Color(0xFF2E7D32)
        : condition >= 50
            ? const Color(0xFFEF6C00)
            : const Color(0xFFC62828);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E9E3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: condColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: condColor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'Condition: $condition/100',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: condColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${_t(domain)} • $location • $status',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const Spacer(),
                if (activeComplaints > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$activeComplaints ${_t('active issues')}',
                      style: const TextStyle(
                          fontSize: 10,
                          color: Colors.red,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '${_t('Notes:')} $notes',
                style:
                    const TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 5: REPORTS & SLA GOVERNANCE
  // ==========================================
  Widget _buildReportsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Reports Heading
        Text(
          _t('Village Governance Reports & Exports'),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Color(0xFF24332C),
          ),
        ),
        Text(
          _t('Official Administrative Records and SLA Compliance'),
          style: const TextStyle(fontSize: 11, color: Colors.black45),
        ),
        const SizedBox(height: 16),

        // Action Buttons Row
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _escalationLoading ? null : _runEscalationQuickCheck,
                icon: _escalationLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.timer_outlined, size: 18),
                label: Text(_t('Run SLA Check'),
                    style: const TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: const BorderSide(color: primaryColor),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _reportLoading ? null : _loadGovernanceSummaryReport,
                icon: _reportLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: primaryColor),
                      )
                    : const Icon(Icons.description_outlined, size: 18),
                label: Text(_t('Governance Summary'),
                    style: const TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Escalation Result Card
        if (_lastEscalationResult != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5EE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBCE3C9)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline,
                    color: primaryColor, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('SLA Escalation Check Complete'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: primaryColor),
                      ),
                      Text(
                        '${_lastEscalationResult!['escalated_count']} ${_t('overdue complaints escalated to District/Tehsil level')} (SLA > ${_lastEscalationResult!['threshold_hours']} hrs)',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF14533C)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),

        // Governance Summary Report Content (if loaded)
        if (_governanceReport != null) ...[
          _buildGovernanceReportCard(),
          const SizedBox(height: 14),
        ],

        // CSV Export Cards
        _buildSectionCard(
          title: _t('Official Administrative Exports'),
          subtitle: _t('Download CSV format reports for audit and RTI'),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.table_chart_outlined,
                      color: primaryColor),
                ),
                title: Text(_t('Export Complaints CSV'),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: Text(
                    _t('Includes timestamps, categories, wards, and SLA data'),
                    style: const TextStyle(fontSize: 11)),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _exportComplaintsCsv,
                  child:
                      Text(_t('Export'), style: const TextStyle(fontSize: 11)),
                ),
              ),
              const Divider(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.assessment_outlined,
                      color: Color(0xFF1976D2)),
                ),
                title: Text(_t('Export Governance CSV'),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: Text(
                    _t('Summary of resolution rate and department performance'),
                    style: const TextStyle(fontSize: 11)),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1976D2),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _exportGovernanceCsv,
                  child:
                      Text(_t('Export'), style: const TextStyle(fontSize: 11)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildGovernanceReportCard() {
    final rep = _governanceReport!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _t('Village Governance Summary'),
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: primaryColor),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _governanceReport = null),
              ),
            ],
          ),
          const Divider(),
          _buildReportItem(_t('Total Cases Registered:'),
              '${rep['total_complaints'] ?? _totalComplaintsCount}'),
          _buildReportItem(_t('Resolved Successfully:'),
              '${rep['resolved_complaints'] ?? _resolvedCount}'),
          _buildReportItem(_t('Resolution Compliance:'),
              '${rep['resolution_rate'] ?? '85'}%'),
          _buildReportItem(_t('Active Open Queue:'),
              '${rep['pending_complaints'] ?? _pendingCount}'),
          _buildReportItem(
              _t('Report Generated For:'),
              _officerProfile?['village']?['name']?.toString() ??
                  'Gram Panchayat'),
        ],
      ),
    );
  }

  Widget _buildReportItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          Text(value,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ==========================================
  // COMPLAINT EVIDENCE & GALLERY VIEWER
  // ==========================================
  Widget _buildComplaintEvidenceSection(Map<String, dynamic> complaint) {
    final rawEvidence = complaint['evidence_url']?.toString();
    final rawRepair = complaint['repair_evidence_url']?.toString();

    final List<String> allEvidenceUrls = [];
    if (rawEvidence != null &&
        rawEvidence.trim().isNotEmpty &&
        rawEvidence != 'null') {
      for (final part in rawEvidence.split(',')) {
        if (part.trim().isNotEmpty) allEvidenceUrls.add(part.trim());
      }
    }
    if (rawRepair != null &&
        rawRepair.trim().isNotEmpty &&
        rawRepair != 'null') {
      for (final part in rawRepair.split(',')) {
        if (part.trim().isNotEmpty) allEvidenceUrls.add(part.trim());
      }
    }

    if (allEvidenceUrls.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FBF9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E9E3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.photo_outlined, size: 20, color: Colors.black38),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _t('No photographs attached to this complaint.'),
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.photo_library_outlined,
                size: 16, color: primaryColor),
            const SizedBox(width: 6),
            Text(
              '${_t('Complaint Photographs & Evidence')} (${allEvidenceUrls.length}):',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 110,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: allEvidenceUrls.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (ctx, idx) {
              final rawPath = allEvidenceUrls[idx];
              String fullUrl = rawPath;
              if (!fullUrl.startsWith('http')) {
                final base = ApiConfig.baseUrl;
                if (fullUrl.startsWith('/api/v1')) {
                  fullUrl = '$base${fullUrl.substring(7)}';
                } else if (fullUrl.startsWith('/')) {
                  fullUrl = '$base$fullUrl';
                } else {
                  fullUrl = '$base/$fullUrl';
                }
              }
              final filename = rawPath.split('/').last;

              return FutureBuilder<Map<String, String>>(
                future: AuthApiService.instance.getAuthHeaders(),
                builder: (context, snapshot) {
                  final headers = snapshot.data ?? {};
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                        _showEnlargedEvidenceDialog(fullUrl, filename, headers),
                    child: Container(
                      width: 110,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBCE3C9)),
                        color: Colors.black12,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            fullUrl,
                            headers: headers,
                            fit: BoxFit.cover,
                            loadingBuilder: (c, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: primaryColor),
                                ),
                              );
                            },
                            errorBuilder: (c, err, stack) {
                              return Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.broken_image_outlined,
                                        color: Colors.black38, size: 28),
                                    const SizedBox(height: 4),
                                    Text(
                                      _t('Evidence'),
                                      style: const TextStyle(
                                          fontSize: 9, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              color: Colors.black54,
                              child: Text(
                                filename,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  void _showEnlargedEvidenceDialog(
      String fullUrl, String filename, Map<String, String> headers) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black87,
        insetPadding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.image, color: Colors.white70, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      filename,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
                maxWidth: MediaQuery.of(context).size.width * 0.95,
              ),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.network(
                  fullUrl,
                  headers: headers,
                  fit: BoxFit.contain,
                  loadingBuilder: (c, child, progress) {
                    if (progress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  },
                  errorBuilder: (c, err, stack) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.broken_image_outlined,
                              color: Colors.white38, size: 48),
                          const SizedBox(height: 8),
                          Text(
                            _t('Image could not be loaded.'),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    style:
                        TextButton.styleFrom(foregroundColor: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.check, size: 16),
                    label: Text(_t('Done')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // COMPLAINT ACTION & TRIAGE SHEET (MODAL)
  // ==========================================
  Future<void> _showPriorityHistory(int complaintId) async {
    try {
      final history =
          await OfficerApiService.instance.getPriorityHistory(complaintId);
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_t('Priority history')),
          content: SizedBox(
            width: 420,
            height: 360,
            child: history.isEmpty
                ? Center(child: Text(_t('No priority history recorded')))
                : ListView.separated(
                    itemCount: history.length,
                    separatorBuilder: (_, __) => const Divider(height: 16),
                    itemBuilder: (context, index) {
                      final entry = history[index];
                      final previous =
                          entry['previous_priority']?.toString() ?? '—';
                      final next = entry['new_priority']?.toString() ?? '—';
                      final score = entry['new_score'];
                      final actor =
                          entry['actor_name']?.toString() ?? _t('System');
                      final reason = entry['reason']?.toString() ?? '';
                      final date = entry['created_at']?.toString() ?? '';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_t(previous)} → ${_t(next)}'
                            '${score is num ? ' · ${score.toStringAsFixed(2)}/100' : ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (reason.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                reason,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '$actor${date.isNotEmpty ? ' · $date' : ''}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_t('Close')),
            ),
          ],
        ),
      );
    } on OfficerApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_t('Unable to load priority history')}: $error'),
        ),
      );
    }
  }

  void _openComplaintActionSheet(Map<String, dynamic> complaint) {
    final rawId = int.tryParse(complaint['raw_id']?.toString() ?? '') ?? 1;
    final status = complaint['status']?.toString() ?? 'Pending';
    final currentCat = complaint['category']?.toString() ?? 'General';
    final currentSev = complaint['severity']?.toString() ?? 'Medium';
    final calculatedSeverity =
        complaint['calculated_severity']?.toString() ?? currentSev;
    final severityScoreValue = complaint['severity_score'];
    final severityScore =
        severityScoreValue is num ? severityScoreValue.toDouble() : null;
    final severityExplanation =
        complaint['severity_explanation']?.toString().trim() ?? '';
    final severityReviewed = complaint['severity_reviewed'] == true;
    final severityReviewReason =
        complaint['severity_review_reason']?.toString().trim() ?? '';
    final severityReviewedBy =
        complaint['severity_reviewed_by']?.toString().trim() ?? '';
    final severityIncomplete = complaint['severity_complete'] == false;
    final hasSeverityDetails = severityScore != null ||
        severityExplanation.isNotEmpty ||
        severityReviewed;
    final priorityScoreValue = complaint['priority_score'];
    final priorityScore =
        priorityScoreValue is num ? priorityScoreValue.toDouble() : null;
    final priorityExplanation =
        complaint['priority_explanation']?.toString().trim() ?? '';
    final priorityFactorScoresValue = complaint['priority_factor_scores'];
    final priorityFactorScores = priorityFactorScoresValue is Map
        ? priorityFactorScoresValue.cast<String, dynamic>()
        : <String, dynamic>{};
    final priorityFactorContributionsValue =
        complaint['priority_factor_contributions'];
    final priorityFactorContributions = priorityFactorContributionsValue is Map
        ? priorityFactorContributionsValue.cast<String, dynamic>()
        : <String, dynamic>{};
    final priorityFactorExplanationsValue =
        complaint['priority_factor_explanations'];
    final priorityFactorExplanations = priorityFactorExplanationsValue is Map
        ? priorityFactorExplanationsValue.cast<String, dynamic>()
        : <String, dynamic>{};
    final priorityIncomplete = complaint['priority_complete'] == false;
    final hasPriorityDetails =
        priorityScore != null || priorityExplanation.isNotEmpty;

    final notesController = TextEditingController();
    final overrideReasonController = TextEditingController();
    final woRemarksController = TextEditingController();

    String selectedNewStatus = status;
    String selectedOverrideCat = currentCat;
    String selectedOverrideSev = currentSev;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 18,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sheet Header
                    Row(
                      children: [
                        Text(
                          '${complaint['id']} • ${_t('Case Details & Action')}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(),

                    // Details Summary
                    Text(
                      complaint['description']?.toString() ?? '',
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 15, color: Colors.black54),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            complaint['location']?.toString() ?? '',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black54),
                          ),
                        ),
                      ],
                    ),
                    if (hasSeverityDetails) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F8F5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFDCE8DF)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.fact_check_outlined,
                                  size: 16,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _t('Severity assessment'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: primaryColor,
                                    ),
                                  ),
                                ),
                                if (severityScore != null)
                                  Text(
                                    '${_t('Severity score:')} ${severityScore.toStringAsFixed(2)}/100',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_t('Calculated severity:')} ${_t(calculatedSeverity)}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            if (severityReviewed) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${_t('Officer-reviewed severity:')} ${_t(currentSev)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (severityReviewedBy.isNotEmpty)
                                Text(
                                  '${_t('Reviewed by:')} $severityReviewedBy',
                                  style: const TextStyle(fontSize: 11),
                                ),
                            ],
                            if (severityExplanation.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                severityExplanation,
                                style: const TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
                                  color: Color(0xFF3F5146),
                                ),
                              ),
                            ],
                            if (severityIncomplete) ...[
                              const SizedBox(height: 4),
                              Text(
                                _t(
                                  'Some scoring factors were missing; neutral defaults were used.',
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  color: Color(0xFF6D5B32),
                                ),
                              ),
                            ],
                            if (severityReviewReason.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${_t('Review reason:')} $severityReviewReason',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF3F5146),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (hasPriorityDetails) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F8F5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFDCE8DF)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.priority_high_rounded,
                                  size: 16,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _t('Priority assessment'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: primaryColor,
                                    ),
                                  ),
                                ),
                                if (priorityScore != null)
                                  Text(
                                    '${_t('Priority score:')} ${priorityScore.toStringAsFixed(2)}/100',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                            if (priorityExplanation.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                priorityExplanation,
                                style: const TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
                                  color: Color(0xFF3F5146),
                                ),
                              ),
                            ],
                            ...priorityFactorScores.entries.map((entry) {
                              final factorName = switch (entry.key) {
                                'complaint_severity' =>
                                  _t('Complaint severity factor'),
                                'urgency' => _t('Urgency factor'),
                                'waiting_time' => _t('Waiting time factor'),
                                _ => entry.key,
                              };
                              final contribution =
                                  priorityFactorContributions[entry.key];
                              final factorExplanation =
                                  priorityFactorExplanations[entry.key];
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '$factorName: ${entry.value}/5'
                                  '${contribution is num ? ' · ${contribution.toStringAsFixed(2)} points' : ''}'
                                  '${factorExplanation is String && factorExplanation.isNotEmpty ? '\n$factorExplanation' : ''}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.3,
                                    color: Color(0xFF3F5146),
                                  ),
                                ),
                              );
                            }),
                            if (priorityIncomplete) ...[
                              const SizedBox(height: 4),
                              Text(
                                _t(
                                  'Some priority factors were missing; neutral defaults were used.',
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  color: Color(0xFF6D5B32),
                                ),
                              ),
                            ],
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _showPriorityHistory(rawId),
                                icon: const Icon(Icons.history, size: 15),
                                label: Text(
                                  _t('View priority history'),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_officersList.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${_t('Available Field Officers:')} ${_officersList.length}',
                        style: const TextStyle(
                            fontSize: 11,
                            color: primaryColor,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                    _buildComplaintEvidenceSection(complaint),
                    const SizedBox(height: 12),

                    // SECTION 1: QUICK TRIAGE (ACCEPT / REJECT)
                    Text(
                      _t('Complaint Decision & Triage'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2E7D32),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _updateComplaintStatus(
                                rawId,
                                'In Progress',
                                'Complaint accepted by Officer for immediate resolution.',
                              );
                            },
                            icon: const Icon(Icons.check, size: 16),
                            label: Text(_t('Accept Complaint'),
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                            onPressed: () {
                              _showRejectDialog(rawId);
                            },
                            icon: const Icon(Icons.close, size: 16),
                            label: Text(_t('Reject Complaint'),
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // SECTION 2: WORK ORDER DISPATCH
                    Text(
                      _t('Work Order Dispatch & Tracking'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: woRemarksController,
                      decoration: InputDecoration(
                        hintText: _t('Work order remarks / action reason...'),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1976D2),
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _processWorkOrderAction(
                              rawId,
                              'accept',
                              woRemarksController.text.isNotEmpty
                                  ? woRemarksController.text
                                  : 'Work order accepted by field engineer.',
                            );
                          },
                          child: Text(_t('Accept Work Order'),
                              style: const TextStyle(fontSize: 11)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFD32F2F),
                            side: const BorderSide(color: Color(0xFFD32F2F)),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _processWorkOrderAction(
                              rawId,
                              'reject',
                              woRemarksController.text.isNotEmpty
                                  ? woRemarksController.text
                                  : 'Rejected: Incorrect department assignment.',
                            );
                          },
                          child: Text(_t('Reject (Wrong Dept)'),
                              style: const TextStyle(fontSize: 11)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryColor,
                            side: const BorderSide(color: primaryColor),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openAssignmentScreen(complaint);
                          },
                          child: Text(_t('Reassign Department'),
                              style: const TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // SECTION 3: STATUS & ACTION TRACKING
                    Text(
                      _t('Action Tracking & Status Update'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedNewStatus,
                      decoration: InputDecoration(
                        labelText: _t('Update Status'),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      items: [
                        'Pending',
                        'Assigned',
                        'In Progress',
                        'Resolved',
                        'Closed',
                        'Escalated',
                        'Rejected',
                      ]
                          .map((s) =>
                              DropdownMenuItem(value: s, child: Text(_t(s))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedNewStatus = val);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesController,
                      decoration: InputDecoration(
                        labelText:
                            _t('Action Notes / Field Inspection Remarks'),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      style: const TextStyle(fontSize: 12),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 38),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _updateComplaintStatus(
                          rawId,
                          selectedNewStatus,
                          notesController.text,
                        );
                      },
                      child: Text(_t('Save Status Update')),
                    ),
                    const Divider(height: 24),

                    // SECTION 4: AI CORRECTION & OVERRIDE
                    Text(
                      _t('Officer AI Correction & Override'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedOverrideCat,
                            decoration: InputDecoration(
                              labelText: _t('Category'),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.black87),
                            items: [
                              'Water',
                              'Roads',
                              'Electricity',
                              'Healthcare',
                              'Sanitation',
                              'Agriculture',
                              'Education',
                              'Drainage',
                              'Street Light',
                              'General',
                            ]
                                .map((c) => DropdownMenuItem(
                                    value: c, child: Text(_t(c))))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => selectedOverrideCat = val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedOverrideSev,
                            decoration: InputDecoration(
                              labelText: _t('Severity'),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.black87),
                            items: ['Low', 'Medium', 'High', 'Critical']
                                .map((s) => DropdownMenuItem(
                                    value: s, child: Text(_t(s))))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => selectedOverrideSev = val);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: overrideReasonController,
                      decoration: InputDecoration(
                        hintText: _t('Reason for overriding AI prediction...'),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      style: const TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primaryColor,
                        side: const BorderSide(color: primaryColor),
                        minimumSize: const Size(double.infinity, 36),
                      ),
                      onPressed: () async {
                        if (overrideReasonController.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content:
                                    Text(_t('Please enter override reason.'))),
                          );
                          return;
                        }
                        Navigator.pop(ctx);
                        await _overrideAiPrediction(
                          rawId,
                          selectedOverrideCat,
                          selectedOverrideSev,
                          overrideReasonController.text.trim(),
                        );
                      },
                      child: Text(_t('Save AI Correction'),
                          style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showRejectDialog(int complaintId) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(_t('Reject Complaint')),
        content: TextField(
          controller: reasonController,
          decoration: InputDecoration(
            hintText: _t('Explain why this complaint is rejected...'),
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: Text(_t('Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) return;
              Navigator.pop(dlgCtx);
              await _updateComplaintStatus(
                complaintId,
                'Rejected',
                'Complaint rejected by Officer. Reason: $reason',
              );
            },
            child: Text(_t('Confirm Rejection'),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateComplaintStatus(
      int complaintId, String status, String? notes) async {
    try {
      await OfficerApiService.instance.updateStatus(
        complaintId: complaintId,
        status: status,
        actionNotes: notes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_t('Status updated to')} ${_t(status)}'),
          backgroundColor: primaryColor,
        ),
      );
      _loadAllOfficerData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _processWorkOrderAction(
      int complaintId, String action, String reason) async {
    try {
      await OfficerApiService.instance.processWorkOrder(
        complaintId: complaintId,
        action: action,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_t('Work Order')} $action ${_t('successfully')}'),
          backgroundColor: primaryColor,
        ),
      );
      _loadAllOfficerData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _overrideAiPrediction(
      int complaintId, String cat, String sev, String reason) async {
    try {
      await OfficerApiService.instance.overrideAiPrediction(
        complaintId: complaintId,
        correctedCategory: cat,
        correctedSeverity: sev,
        overrideReason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('AI correction saved successfully.')),
          backgroundColor: primaryColor,
        ),
      );
      _loadAllOfficerData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _runEscalationQuickCheck() async {
    setState(() => _escalationLoading = true);
    try {
      final res = await OfficerApiService.instance.runEscalationCheck();
      if (!mounted) return;
      setState(() {
        _escalationLoading = false;
        _lastEscalationResult = res;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_t('Escalation Check:')} ${res['escalated_count']} ${_t('overdue complaints escalated.')}',
          ),
          backgroundColor: primaryColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _escalationLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _loadGovernanceSummaryReport() async {
    setState(() => _reportLoading = true);
    try {
      final res = await OfficerApiService.instance.getGovernanceSummaryReport();
      if (!mounted) return;
      setState(() {
        _reportLoading = false;
        _governanceReport = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _reportLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _exportComplaintsCsv() async {
    try {
      final csv = await OfficerApiService.instance.exportComplaintsCsv();
      if (!mounted) return;
      _showCsvPreviewDialog(_t('Complaints CSV Export'), csv);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _exportGovernanceCsv() async {
    try {
      final csv = await OfficerApiService.instance.exportGovernanceCsv();
      if (!mounted) return;
      _showCsvPreviewDialog(_t('Governance CSV Export'), csv);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showCsvPreviewDialog(String title, String csvContent) {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 15)),
        content: SizedBox(
          width: double.maxFinite,
          height: 250,
          child: SingleChildScrollView(
            child: SelectableText(
              csvContent,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: Text(_t('Close')),
          ),
        ],
      ),
    );
  }

  void _openAssignmentScreen(Map<String, dynamic> complaint) async {
    final res = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DepartmentAssignmentScreen(
          complaintId: complaint['raw_id']?.toString() ??
              complaint['id']?.toString() ??
              '1',
          category: complaint['category']?.toString() ?? 'General',
          location: complaint['location']?.toString() ?? '',
          description: complaint['description']?.toString() ?? '',
        ),
      ),
    );
    if (res == true) _loadAllOfficerData();
  }

  // ==========================================
  // SHARED WIDGETS & ADMINISTRATIVE DRAWER
  // ==========================================
  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Color(0xFF24332C))),
          Text(subtitle,
              style: const TextStyle(fontSize: 11, color: Colors.black45)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF9A9A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.red),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: _loadAllOfficerData,
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s == 'resolved' || s == 'closed' || s == 'verified') {
      return const Color(0xFF238653);
    }
    if (s == 'in progress' || s == 'in_progress' || s == 'assigned') {
      return const Color(0xFF2878C8);
    }
    if (s == 'escalated') {
      return const Color(0xFF8E24AA);
    }
    if (s == 'rejected') {
      return const Color(0xFFD32F2F);
    }
    return const Color(0xFFE58A19);
  }

  Color _priorityColor(String priority) {
    final p = priority.toLowerCase();
    if (p == 'urgent' || p == 'critical') return const Color(0xFFB71C1C);
    if (p == 'high') return const Color(0xFFD93636);
    if (p == 'low') return const Color(0xFF238653);
    return const Color(0xFFE58A19);
  }

  Widget _buildAdminDrawer() {
    final name =
        _officerProfile?['full_name']?.toString() ?? _t('Village Officer');
    final village = _officerProfile?['village'];
    final vName =
        (village is Map) ? village['name']?.toString() : _t('Gram Panchayat');

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryColor, primaryLight],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.white24,
                  child: Icon(
                    Icons.admin_panel_settings,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '$vName • GramSaksham Command',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading:
                const Icon(Icons.description_outlined, color: primaryColor),
            title: Text(_t('दाखले व अर्ज व्यवस्थापन')),
            subtitle: Text(_t('नागरिकांचे अर्ज तपासा व मंजूर करा')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerDocumentApplicationsScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.home_work_outlined, color: primaryColor),
            title: Text(_t('नमुना ८ व मालमत्ता नोंद')),
            subtitle: Text(_t('मालमत्ता कर व नमुना ८ नोंदी')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerPropertyRecordsScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.account_tree_outlined, color: primaryColor),
            title: Text(_t('गाव विकास व GPDP आराखडा')),
            subtitle: Text(_t('विकासकामे, अंदाजपत्रक व खर्च')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerDevelopmentManagementScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.location_city_outlined, color: primaryColor),
            title: Text(_t('गाव माहिती व सुविधा व्यवस्थापन')),
            subtitle: Text(_t('लोकसंख्या, पाणी, रस्ते व वीज स्थिती')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerVillageProfileScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.volunteer_activism_outlined,
                color: primaryColor),
            title: Text(_t('शासकीय योजना व लाभार्थी')),
            subtitle: Text(_t('योजना पात्रता व मंजूर लाभार्थी यादी')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerSchemesManagementScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.tune_rounded, color: primaryColor),
            title: Text(_t('सेवा व प्रमाणपत्र कॉन्फिगरेशन')),
            subtitle: Text(_t('ग्रामपंचायत सेवा सुरू/बंद ठेवा')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerServicesManagementScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.campaign_outlined, color: primaryColor),
            title: Text(_t('गाव सूचना व जाहीर प्रकटन')),
            subtitle: Text(_t('ग्रामसभा व पाणीपुरवठा सूचना')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerAnnouncementsScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.handyman_outlined, color: primaryColor),
            title: Text(_t('कार्यवाही व दुरुस्ती व्यवस्थापन')),
            subtitle: Text(_t('तक्रार दुरुस्ती अहवाल नोंदवा')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ActionRepairScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.people_outline, color: primaryColor),
            title: Text(_t('नागरिक व लाभार्थी निर्देशिका')),
            subtitle: Text(_t('नोंदणीकृत नागरिक व सेवा इतिहास')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerCitizensScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.rate_review_outlined, color: primaryColor),
            title: Text(_t('नागरिक अभिप्राय व सहभाग कक्ष')),
            subtitle: Text(_t('गावासाठी सूचना व सेवा अभिप्राय')),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficerFeedbackScreen(),
                ),
              );
            },
          ),
          const Divider(),
          // Language Switch in Drawer
          ListTile(
            leading: const Icon(Icons.language, color: primaryColor),
            title: Text(_t('Change Language / भाषा बदला')),
            subtitle: Text(AppLanguage.instance.language == 'Marathi'
                ? 'मराठी'
                : AppLanguage.instance.language == 'Hindi'
                    ? 'हिन्दी'
                    : 'English'),
            trailing: PopupMenuButton<String>(
              onSelected: (lang) async {
                await AppLanguage.instance.setLanguage(lang);
                if (mounted) setState(() {});
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                    value: 'Marathi', child: Text('मराठी (Marathi)')),
                const PopupMenuItem(value: 'English', child: Text('English')),
                const PopupMenuItem(
                    value: 'Hindi', child: Text('हिन्दी (Hindi)')),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(
              _t('लॉगआउट'),
              style: const TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: () async {
              Navigator.pop(context);
              await AuthApiService.instance.logout();
              if (!mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
    );
  }
}
