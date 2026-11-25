import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../language/app_language.dart';
import '../../services/document_api_service.dart';
import 'document_detail_screen.dart';
import 'my_applications_screen.dart';

class DocumentsListScreen extends StatefulWidget {
  const DocumentsListScreen({super.key});

  @override
  State<DocumentsListScreen> createState() => _DocumentsListScreenState();
}

class _DocumentsListScreenState extends State<DocumentsListScreen>
    with SingleTickerProviderStateMixin {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  List<DocumentServiceItem> _allServices = [];
  List<VillageDevelopmentItem> _developmentItems = [];
  List<GovernmentSchemeItem> _schemes = [];
  VillageProfileData? _villageProfile;

  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    AppLanguage.instance.addListener(_onLanguageChanged);
    _loadAllData();
  }

  void _onLanguageChanged() {
    if (mounted) {
      _loadAllData();
    }
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);

    try {
      final servicesFuture = DocumentApiService.instance.getDocumentServices();
      final devFuture = DocumentApiService.instance.getDevelopmentInfo();
      final schemesFuture = DocumentApiService.instance.getSchemes();
      final profileFuture = DocumentApiService.instance.getVillageProfile();

      final results = await Future.wait([
        servicesFuture,
        devFuture,
        schemesFuture,
        profileFuture,
      ]);

      if (!mounted) return;

      setState(() {
        _allServices = results[0] as List<DocumentServiceItem>;
        _developmentItems = results[1] as List<VillageDevelopmentItem>;
        _schemes = results[2] as List<GovernmentSchemeItem>;
        _villageProfile = results[3] as VillageProfileData;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    AppLanguage.instance.removeListener(_onLanguageChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showUrlDialog(BuildContext context, String url, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.public_rounded, color: primaryGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppLanguage.instance.translate(title),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLanguage.instance.translate('अधिकृत शासकीय संकेतस्थळ:'),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                url,
                style: const TextStyle(
                  color: primaryGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(AppLanguage.instance.translate('लिंक कॉपी करा')),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppLanguage.instance.translate('पोर्टल लिंक कॉपी केली.')),
                  backgroundColor: primaryGreen,
                ),
              );
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLanguage.instance.translate('ठीक आहे')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        title: Text(
          AppLanguage.instance.translate('शासकीय दाखले व सेवा (Documents)'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: AppLanguage.instance.translate('माझे अर्ज'),
            icon: const Icon(Icons.history_edu_rounded, size: 24),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MyApplicationsScreen(),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            Tab(text: AppLanguage.instance.translate('शासकीय दाखले')),
            Tab(text: AppLanguage.instance.translate('जमीन व मालमत्ता')),
            Tab(text: AppLanguage.instance.translate('विकास व वित्त माहिती')),
            Tab(text: AppLanguage.instance.translate('गाव माहिती व सुविधा')),
            Tab(text: AppLanguage.instance.translate('शासकीय योजना')),
          ],
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: primaryGreen))
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildCertificatesTab(),
                  _buildPropertyTab(),
                  _buildDevelopmentTab(),
                  _buildVillageProfileTab(),
                  _buildSchemesTab(),
                ],
              ),
      ),
    );
  }

  // --- TAB 1: Government Certificates (9 GP Certificates + Revenue Disclaimer Banner) ---
  Widget _buildCertificatesTab() {
    final certificates = _allServices.where((s) => s.category == 'certificates').toList();
    final filtered = certificates.where((item) {
      final q = _searchQuery.toLowerCase().trim();
      if (q.isEmpty) return true;
      return item.localizedTitle.toLowerCase().contains(q) ||
          item.titleMr.toLowerCase().contains(q) ||
          item.titleEn.toLowerCase().contains(q) ||
          item.titleHi.toLowerCase().contains(q) ||
          item.department.toLowerCase().contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: primaryGreen,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Revenue Department Disclaimer Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFD54F)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFFE65100), size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLanguage.instance.translate('महसूल विभाग दाखले सूचना'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE65100),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppLanguage.instance.translate(
                    'उत्पन्न, जात व नॉन-क्रिमीलेअर प्रमाणपत्रे महसूल विभागाकडून (तहसीलदार / SDO) आपले सरकार पोर्टलवर मिळतात, ग्रामपंचायतीकडून नाहीत.',
                  ),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF5D4037), height: 1.35),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(color: Color(0xFFE65100)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: Text(
                      AppLanguage.instance.translate('आपले सरकार पोर्टल उघडा'),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => _showUrlDialog(
                      context,
                      'https://aaplesarkar.mahaonline.gov.in',
                      'आपले सरकार पोर्टल',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Search Box
          _buildSearchBox('दाखला शोधा (उदा. जन्म, मृत्यू, रहिवासी)...'),
          const SizedBox(height: 14),

          // Certificates Cards
          if (filtered.isEmpty)
            _buildEmptyState('कोणताही दाखला आढळला नाही.')
          else
            ...filtered.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildServiceCard(item),
                )),
        ],
      ),
    );
  }

  // --- TAB 2: Land & Property Documents (Form 8 + Disclaimer) ---
  Widget _buildPropertyTab() {
    final propertyDocs = _allServices.where((s) => s.category == 'property').toList();

    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: primaryGreen,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Form 8 & Property Card Critical Legal Clarification Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F4FD),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF90CAF9)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Color(0xFF1565C0), size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLanguage.instance.translate('नमुना ८ कायदेशीर स्पष्टीकरण'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1565C0),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppLanguage.instance.translate(
                    'नमुना ८ हा केवळ कर आकारणी नोंदवही उतारा आहे. हा मालकी हक्काचा पुरावा नाही. मालकी हक्कासाठी ७/१२ किंवा सिटी सर्व्हे प्रॉपर्टी कार्ड पहावे.',
                  ),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF0D47A1), height: 1.35),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLanguage.instance.translate(
                    'प्रॉपर्टी कार्ड हे भूमी अभिलेख कार्यालयाकडून (सिटी सर्व्हे) दिले जाते, ग्रामपंचायतीकडून नाही.',
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF1565C0),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Property Cards
          ...propertyDocs.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildServiceCard(item),
              )),
        ],
      ),
    );
  }

  // --- TAB 3: Village Development & Financial Transparency ---
  Widget _buildDevelopmentTab() {
    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: primaryGreen,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _developmentItems.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = _developmentItems[index];
          final title = item.localizedTitle;

          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            elevation: 1,
            shadowColor: Colors.black.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primaryGreen.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.account_balance_rounded,
                          color: primaryGreen,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF263238),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.reportingYear,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Text(
                          AppLanguage.instance.translate(item.status),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.description,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF455A64), height: 1.35),
                  ),
                  if (item.summary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F8F5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        item.summary,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.source_rounded, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${AppLanguage.instance.translate('अधिकृत माहिती स्त्रोत')}: ${item.source}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (item.isDigitallyAvailable)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryGreen,
                            side: const BorderSide(color: primaryGreen),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.public_rounded, size: 16),
                          label: Text(
                            AppLanguage.instance.translate('eGramSwaraj पोर्टल'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => _showUrlDialog(
                            context,
                            item.officialUrl,
                            item.localizedTitle,
                          ),
                        )
                      else
                        Text(
                          AppLanguage.instance.translate(
                            'सध्या ही प्रत ऑनलाईन उपलब्ध नाही. कृपया ग्रामपंचायत कार्यालयाशी संपर्क साधा.',
                          ),
                          style: TextStyle(fontSize: 11, color: Colors.orange.shade900),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // --- TAB 4: Village Profile & Facilities (Verified Baseline) ---
  Widget _buildVillageProfileTab() {
    final profile = _villageProfile ?? DocumentApiService.fallbackVillageProfile;

    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: primaryGreen,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Village Header Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF08683C), Color(0xFF138A52)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF08683C).withValues(alpha: 0.2),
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
                      child: const Icon(Icons.location_city_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.villageName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${AppLanguage.instance.translate('तालुका')}: ${profile.taluka} | ${AppLanguage.instance.translate('जिल्हा')}: ${profile.district}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${AppLanguage.instance.translate('अधिकृत माहिती स्त्रोत')}: ${profile.source} (${profile.lastUpdated})',
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Statistics Grid
          _buildProfileMetricRow(
            icon1: Icons.people_alt_rounded,
            title1: 'एकूण लोकसंख्या',
            value1: profile.population,
            color1: Colors.blue.shade700,
            icon2: Icons.home_rounded,
            title2: 'एकूण कुटुंबे',
            value2: profile.households,
            color2: Colors.purple.shade700,
          ),
          const SizedBox(height: 10),
          _buildProfileMetricRow(
            icon1: Icons.agriculture_rounded,
            title1: 'शेतकरी संख्या',
            value1: profile.farmersCount,
            color1: Colors.green.shade800,
            icon2: Icons.school_rounded,
            title2: 'शाळा',
            value2: profile.schoolsCount,
            color2: Colors.teal.shade700,
          ),
          const SizedBox(height: 14),

          // Facilities List
          _buildFacilityCard(
            icon: Icons.child_care_rounded,
            title: 'अंगणवाडी',
            description: profile.anganwadiCount,
            color: Colors.pink.shade700,
          ),
          const SizedBox(height: 8),
          _buildFacilityCard(
            icon: Icons.water_drop_rounded,
            title: 'पिण्याचे पाणी',
            description: profile.drinkingWater,
            color: Colors.blue.shade800,
          ),
          const SizedBox(height: 8),
          _buildFacilityCard(
            icon: Icons.alt_route_rounded,
            title: 'रस्त्यांची स्थिती',
            description: profile.roadCondition,
            color: Colors.brown.shade700,
          ),
          const SizedBox(height: 8),
          _buildFacilityCard(
            icon: Icons.clean_hands_rounded,
            title: 'स्वच्छता स्थिती',
            description: profile.sanitationStatus,
            color: const Color(0xFF2E7D32),
          ),
          const SizedBox(height: 8),
          _buildFacilityCard(
            icon: Icons.bolt_rounded,
            title: 'वीज पुरवठा',
            description: profile.electricity,
            color: Colors.amber.shade900,
          ),
          const SizedBox(height: 8),
          _buildFacilityCard(
            icon: Icons.construction_rounded,
            title: 'चालू विकासकामे',
            description: profile.developmentProjects,
            color: Colors.indigo.shade800,
          ),
        ],
      ),
    );
  }

  // --- TAB 5: Government Schemes Section ---
  Widget _buildSchemesTab() {
    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: primaryGreen,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Privacy Protection Notice
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F8E9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC5E1A5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.security_rounded, color: primaryGreen, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLanguage.instance.translate(
                      'नागरिकांची गोपनीयता जपण्यासाठी आधार क्रमांक, बँक खाती व फोन नंबर जाहीर केले जात नाहीत. केवळ नाव, गाव व मंजूर योजना जाहीर केली जाते.',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade900,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Schemes Cards
          ..._schemes.map((scheme) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildSchemeCard(scheme),
              )),
        ],
      ),
    );
  }

  // --- Reusable UI Helpers ---

  Widget _buildSearchBox(String hint) {
    return TextField(
      controller: _searchController,
      onChanged: (val) => setState(() => _searchQuery = val),
      decoration: InputDecoration(
        hintText: AppLanguage.instance.translate(hint),
        prefixIcon: const Icon(Icons.search_rounded, color: primaryGreen),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          AppLanguage.instance.translate(message),
          style: TextStyle(color: Colors.grey.shade600),
        ),
      ),
    );
  }

  Widget _buildServiceCard(DocumentServiceItem item) {
    final title = item.localizedTitle;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DocumentDetailScreen(service: item),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primaryGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.category == 'property'
                      ? Icons.real_estate_agent_rounded
                      : Icons.description_rounded,
                  color: primaryGreen,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF263238),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.issuingAuthority,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.govtFee,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.processingDays,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileMetricRow({
    required IconData icon1,
    required String title1,
    required String value1,
    required Color color1,
    required IconData icon2,
    required String title2,
    required String value2,
    required Color color2,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricTile(icon1, title1, value1, color1),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMetricTile(icon2, title2, value2, color2),
        ),
      ],
    );
  }

  Widget _buildMetricTile(IconData icon, String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLanguage.instance.translate(title),
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFacilityCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Container(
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
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade800, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSchemeCard(GovernmentSchemeItem scheme) {
    final title = scheme.localizedTitle;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.policy_rounded, color: Colors.teal.shade800, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF263238),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        scheme.department,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              scheme.description,
              style: const TextStyle(fontSize: 13, color: Color(0xFF455A64), height: 1.35),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.card_giftcard_rounded, color: primaryGreen, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${AppLanguage.instance.translate('योजनेचे लाभ')}: ${scheme.benefits}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.apartment_rounded, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${AppLanguage.instance.translate('अंमलबजावणी यंत्रणा')}: ${scheme.implementingAuthority}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryGreen,
                  side: const BorderSide(color: primaryGreen),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(
                  AppLanguage.instance.translate('अधिकृत पोर्टल पहा'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: () => _showUrlDialog(
                  context,
                  scheme.officialPortalUrl,
                  scheme.localizedTitle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
