import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../language/app_language.dart';
import '../../services/citizen_api_service.dart';

class MyVillageScreen extends StatefulWidget {
  const MyVillageScreen({super.key});

  @override
  State<MyVillageScreen> createState() => _MyVillageScreenState();
}

class _MyVillageScreenState extends State<MyVillageScreen> with SingleTickerProviderStateMixin {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color lightGreen = Color(0xFFEAF5EE);

  late TabController _tabController;
  bool _isLoading = true;

  Map<String, dynamic> _villageProfile = {};
  List<Map<String, dynamic>> _facilities = [];
  List<Map<String, dynamic>> _projects = [];
  String _selectedMapDomain = 'all';

  final List<Map<String, String>> _domainFilters = [
    {'id': 'all', 'label': 'सर्व सुविधा'},
    {'id': 'water', 'label': 'पाणी पुरवठा'},
    {'id': 'roads', 'label': 'रस्ते व प्रकाश'},
    {'id': 'health', 'label': 'आरोग्य'},
    {'id': 'education', 'label': 'शिक्षण'},
    {'id': 'sanitation', 'label': 'स्वच्छता'},
    {'id': 'electricity', 'label': 'वीज'},
    {'id': 'community', 'label': 'सार्वजनिक हॉल'},
    {'id': 'digital', 'label': 'डिजिटल सेवा'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadVillageData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadVillageData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        CitizenApiService.instance.getVillageProfile(),
        CitizenApiService.instance.getVillageFacilities(),
        CitizenApiService.instance.getDevelopmentInfo(),
      ]);

      if (mounted) {
        setState(() {
          _villageProfile = results[0] as Map<String, dynamic>;
          _facilities = results[1] as List<Map<String, dynamic>>;
          _projects = results[2] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('माझे गाव व सुविधा')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          isScrollable: true,
          tabs: [
            Tab(text: AppLanguage.instance.translate('गाव माहिती')),
            Tab(text: AppLanguage.instance.translate('सार्वजनिक सुविधा')),
            Tab(text: AppLanguage.instance.translate('विकास कामे')),
            Tab(text: AppLanguage.instance.translate('ग्राम नकाशा')),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: darkGreen))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildProfileTab(),
                _buildFacilitiesTab(),
                _buildProjectsTab(),
                _buildMapTab(),
              ],
            ),
    );
  }

  // --- TAB 1: Village Profile & Demographics ---
  Widget _buildProfileTab() {
    final vName = _villageProfile['name']?.toString() ?? 'ग्रामपंचायत';
    final taluka = _villageProfile['taluka']?.toString() ?? '-';
    final district = _villageProfile['district']?.toString() ?? '-';
    final population = _villageProfile['population']?.toString() ?? '3,850';
    final households = _villageProfile['households']?.toString() ?? '780';
    final sarpanch = _villageProfile['sarpanch']?.toString() ?? 'श्रीमती सुनिता पाटील (सरपंच)';
    final gramSevak = _villageProfile['gram_sevak']?.toString() ?? 'श्री. राजेश देशमुख (ग्रामसेवक)';
    final officeAddress = _villageProfile['office_address']?.toString() ?? 'ग्रामपंचायत कार्यालय, मुख्य चौक, गावठाण';
    final contactNumber = _villageProfile['contact_number']?.toString() ?? '0231-245678';

    return RefreshIndicator(
      onRefresh: _loadVillageData,
      color: darkGreen,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F7A46), Color(0xFF1AA260)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: darkGreen.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.account_balance_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ग्रामपंचायत $vName',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'तालुका: $taluka | जिल्हा: $district',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: Colors.white70, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          officeAddress,
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionTitle(Icons.people_alt_rounded, 'लोकसंख्या व सांख्यिकी (Demographics)'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _statTile('एकूण लोकसंख्या', population, Icons.group_rounded, const Color(0xFF1E88E5))),
              const SizedBox(width: 10),
              Expanded(child: _statTile('एकूण कुटुंबे', households, Icons.cottage_rounded, const Color(0xFFFB8C00))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _statTile('साक्षरता दर', '84.2%', Icons.school_rounded, const Color(0xFF43A047))),
              const SizedBox(width: 10),
              Expanded(child: _statTile('ग्राम प्रभाग (Wards)', '4 प्रभाग', Icons.map_rounded, const Color(0xFF8E24AA))),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle(Icons.badge_rounded, 'पदाधिकारी व संपर्क (Officials & Contact)'),
          const SizedBox(height: 8),
          _officialContactCard(sarpanch, 'सरपंच (Sarpanch)', Icons.person_rounded),
          const SizedBox(height: 8),
          _officialContactCard(gramSevak, 'ग्रामसेवक (Gram Sevak)', Icons.assignment_ind_rounded),
          const SizedBox(height: 8),
          _officialContactCard(contactNumber, 'कार्यालय संपर्क (Panchayat Phone)', Icons.phone_rounded),
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            AppLanguage.instance.translate(label),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _officialContactCard(String name, String role, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: lightGreen,
            radius: 18,
            child: Icon(icon, color: darkGreen, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                Text(
                  AppLanguage.instance.translate(role),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- TAB 2: 9-Domain Public Facilities ---
  Widget _buildFacilitiesTab() {
    if (_facilities.isEmpty) {
      return Center(
        child: Text(
          AppLanguage.instance.translate('सार्वजनिक सुविधांची माहिती उपलब्ध नाही.'),
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadVillageData,
      color: darkGreen,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _facilities.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final fac = _facilities[index];
          final domain = fac['domain']?.toString() ?? 'इतर';
          final name = fac['name']?.toString() ?? 'सार्वजनिक सुविधा';
          final loc = fac['location']?.toString() ?? '';
          final status = fac['status']?.toString() ?? 'सक्रिय';
          final inCharge = fac['in_charge']?.toString();

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _domainColor(domain).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_domainIcon(domain), color: _domainColor(domain), size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: status.toLowerCase().contains('सक्रिय') || status.toLowerCase().contains('active')
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFFFF3E0),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: status.toLowerCase().contains('सक्रिय') || status.toLowerCase().contains('active')
                                    ? Colors.green.shade800
                                    : Colors.orange.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'विभाग: $domain',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: darkGreen),
                      ),
                      if (loc.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'ठिकाण: $loc',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                      if (inCharge != null && inCharge.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'प्रभारी: $inCharge',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- TAB 3: Development Projects Tracker ---
  Widget _buildProjectsTab() {
    if (_projects.isEmpty) {
      return Center(
        child: Text(
          AppLanguage.instance.translate('सध्या कोणतीही विकास कामे प्रलंबित नाहीत.'),
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadVillageData,
      color: darkGreen,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _projects.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final p = _projects[index];
          final title = p['title']?.toString() ?? 'विकास काम';
          final scheme = p['scheme_name']?.toString() ?? 'GPDP';
          final budget = p['budget_allocated']?.toString() ?? '₹0';
          final progress = (p['progress_pct'] as num?)?.toDouble() ?? 0.0;
          final status = p['status']?.toString() ?? 'चालू';
          final startDate = p['start_date']?.toString() ?? '-';
          final targetDate = p['target_date']?.toString() ?? '-';

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'योजना: $scheme',
                            style: const TextStyle(fontSize: 11, color: darkGreen, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: progress >= 100
                            ? const Color(0xFFE8F5E9)
                            : const Color(0xFFE3F2FD),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: progress >= 100 ? Colors.green.shade800 : Colors.blue.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('मंजूर निधी: $budget', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    Text('${progress.toInt()}% पूर्ण', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: darkGreen)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (progress / 100.0).clamp(0.0, 1.0),
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(progress >= 100 ? Colors.green : darkGreen),
                    minHeight: 7,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('सुरू: $startDate', style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
                    Text('अपेक्षित पूर्णता: $targetDate', style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- TAB 4: Interactive Public Village Map ---
  Widget _buildMapTab() {
    final filteredFacilities = _facilities.where((f) {
      if (_selectedMapDomain == 'all') return true;
      final d = (f['domain']?.toString() ?? '').toLowerCase();
      return d.contains(_selectedMapDomain);
    }).toList();

    // Default center near village coordinates or Maharashtra default
    final centerLat = (_villageProfile['latitude'] as num?)?.toDouble() ?? 18.5204;
    final centerLng = (_villageProfile['longitude'] as num?)?.toDouble() ?? 73.8567;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: Colors.white,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _domainFilters.map((df) {
                final isSelected = _selectedMapDomain == df['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(AppLanguage.instance.translate(df['label']!)),
                    selected: isSelected,
                    selectedColor: darkGreen,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      setState(() => _selectedMapDomain = df['id']!);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          color: const Color(0xFFFFF9E6),
          child: Row(
            children: [
              const Icon(Icons.shield_outlined, size: 16, color: Color(0xFFB78103)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLanguage.instance.translate('नागरिक गोपनीयता: फक्त सार्वजनिक सुविधा व कार्यालये दर्शविली आहेत.'),
                  style: const TextStyle(fontSize: 11, color: Color(0xFF7A5700), fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(centerLat, centerLng),
              initialZoom: 14,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.gramsaksham_app',
              ),
              MarkerLayer(
                markers: filteredFacilities.map((fac) {
                  final lat = (fac['latitude'] as num?)?.toDouble() ?? centerLat;
                  final lng = (fac['longitude'] as num?)?.toDouble() ?? centerLng;
                  final domain = fac['domain']?.toString() ?? '';

                  return Marker(
                    point: LatLng(lat, lng),
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => _showFacilityDetailDialog(fac),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: _domainColor(domain), width: 2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
                          ],
                        ),
                        child: Icon(
                          _domainIcon(domain),
                          size: 22,
                          color: _domainColor(domain),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showFacilityDetailDialog(Map<String, dynamic> fac) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(_domainIcon(fac['domain']?.toString() ?? ''), color: darkGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                fac['name']?.toString() ?? 'सुविधा तपशील',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _dialogDetailRow('विभाग', fac['domain']?.toString() ?? '-'),
            _dialogDetailRow('ठिकाण', fac['location']?.toString() ?? '-'),
            _dialogDetailRow('स्थिती', fac['status']?.toString() ?? '-'),
            if (fac['in_charge'] != null) _dialogDetailRow('प्रभारी', fac['in_charge'].toString()),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLanguage.instance.translate('बंद करा')),
          ),
        ],
      ),
    );
  }

  Widget _dialogDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: Colors.black87, fontSize: 13),
          children: [
            TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 20, color: darkGreen),
        const SizedBox(width: 8),
        Text(
          AppLanguage.instance.translate(title),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: darkGreen),
        ),
      ],
    );
  }

  IconData _domainIcon(String domain) {
    final d = domain.toLowerCase();
    if (d.contains('water') || d.contains('पाणी')) return Icons.water_drop_rounded;
    if (d.contains('road') || d.contains('रस्ते')) return Icons.add_road_rounded;
    if (d.contains('health') || d.contains('आरोग्य')) return Icons.local_hospital_rounded;
    if (d.contains('school') || d.contains('शिक्षण')) return Icons.school_rounded;
    if (d.contains('sanitation') || d.contains('स्वच्छता')) return Icons.cleaning_services_rounded;
    if (d.contains('electric') || d.contains('वीज')) return Icons.bolt_rounded;
    if (d.contains('community') || d.contains('सभागृह')) return Icons.domain_rounded;
    return Icons.business_rounded;
  }

  Color _domainColor(String domain) {
    final d = domain.toLowerCase();
    if (d.contains('water') || d.contains('पाणी')) return const Color(0xFF1E88E5);
    if (d.contains('road') || d.contains('रस्ते')) return const Color(0xFF5D4037);
    if (d.contains('health') || d.contains('आरोग्य')) return const Color(0xFFE53935);
    if (d.contains('school') || d.contains('शिक्षण')) return const Color(0xFF43A047);
    if (d.contains('sanitation') || d.contains('स्वच्छता')) return const Color(0xFF00897B);
    if (d.contains('electric') || d.contains('वीज')) return const Color(0xFFFB8C00);
    return darkGreen;
  }
}
