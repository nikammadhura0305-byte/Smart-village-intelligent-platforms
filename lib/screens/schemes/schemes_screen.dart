import 'package:flutter/material.dart';
import '../../language/app_language.dart';
import '../../services/citizen_api_service.dart';
import '../../services/citizen_storage_service.dart';

class SchemesScreen extends StatefulWidget {
  const SchemesScreen({super.key});

  @override
  State<SchemesScreen> createState() => _SchemesScreenState();
}

class _SchemesScreenState extends State<SchemesScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color lightGreen = Color(0xFFEAF5EE);

  bool _isLoading = true;
  List<Map<String, dynamic>> _schemes = [];
  List<String> _favoriteSchemeIds = [];
  String _selectedCategory = 'all';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, String>> _categories = [
    {'id': 'all', 'label': 'सर्व योजना'},
    {'id': 'agriculture', 'label': 'कृषी'},
    {'id': 'housing', 'label': 'गृहनिर्माण'},
    {'id': 'health', 'label': 'आरोग्य'},
    {'id': 'women_child', 'label': 'महिला व बाल'},
    {'id': 'education', 'label': 'शिक्षण व रोजगार'},
    {'id': 'social_welfare', 'label': 'सामाजिक न्याय'},
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        CitizenApiService.instance.getSchemes(),
        CitizenStorageService.instance.getFavoriteSchemeIds(),
      ]);
      if (mounted) {
        setState(() {
          _schemes = results[0] as List<Map<String, dynamic>>;
          _favoriteSchemeIds = results[1] as List<String>;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleFavorite(String schemeId) async {
    final isFav = await CitizenStorageService.instance.toggleFavoriteScheme(schemeId);
    setState(() {
      if (isFav) {
        if (!_favoriteSchemeIds.contains(schemeId)) _favoriteSchemeIds.add(schemeId);
      } else {
        _favoriteSchemeIds.remove(schemeId);
      }
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isFav
                ? AppLanguage.instance.translate('योजना जतन केली')
                : AppLanguage.instance.translate('योजना काढण्यात आली'),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  List<Map<String, dynamic>> get _filteredSchemes {
    return _schemes.where((scheme) {
      final cat = (scheme['category']?.toString() ?? '').toLowerCase();
      final title = (scheme['title']?.toString() ?? '').toLowerCase();
      final desc = (scheme['description']?.toString() ?? '').toLowerCase();
      final dept = (scheme['department']?.toString() ?? '').toLowerCase();
      final query = _searchQuery.toLowerCase().trim();

      final matchesCategory = _selectedCategory == 'all' || cat.contains(_selectedCategory) || _selectedCategory.contains(cat);
      final matchesSearch = query.isEmpty ||
          title.contains(query) ||
          desc.contains(query) ||
          dept.contains(query);

      return matchesCategory && matchesSearch;
    }).toList();
  }

  void _showSchemeDetails(Map<String, dynamic> scheme) {
    final schemeId = scheme['id']?.toString() ?? scheme['title']?.toString() ?? '';
    final isFav = _favoriteSchemeIds.contains(schemeId);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final eligibility = (scheme['eligibility'] as List?)?.cast<String>() ??
                [
                  'महाराष्ट्राचा / भारताचा नागरिक असणे आवश्यक.',
                  'कुटुंबाचे वार्षिक उत्पन्न विहित मर्यादेत असणे आवश्यक.',
                  'आधार कार्ड व बँक खाते संलग्न असणे बंधनकारक.',
                ];
            final documents = (scheme['documents_required'] as List?)?.cast<String>() ??
                [
                  'आधार कार्ड (Aadhaar Card)',
                  'रहिवासी दाखला (Residence Certificate)',
                  'उत्पन्नाचा दाखला (Income Certificate)',
                  'बँक पासबुक झेरॉक्स (Bank Passbook)',
                  'पासपोर्ट आकाराचे फोटो (Passport Photos)',
                ];

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              expand: false,
              builder: (context, scrollController) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: ListView(
                    controller: scrollController,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              scheme['title']?.toString() ?? '',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: darkGreen,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                              color: isFav ? darkGreen : Colors.grey,
                            ),
                            onPressed: () async {
                              await _toggleFavorite(schemeId);
                              setSheetState(() {});
                            },
                          ),
                        ],
                      ),
                      if (scheme['department'] != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4, bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: lightGreen,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            scheme['department'].toString(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: darkGreen,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        scheme['description']?.toString() ?? '',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (scheme['benefits'] != null) ...[
                        _sectionHeader(Icons.card_giftcard_rounded, 'मिळणारे लाभ (Benefits)'),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F9F5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFC8E6D3)),
                          ),
                          child: Text(
                            scheme['benefits'].toString(),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1B5E20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      _sectionHeader(Icons.verified_user_outlined, 'पात्रतेचे निकष (Eligibility Checklist)'),
                      const SizedBox(height: 8),
                      ...eligibility.map((crit) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.check_circle_outline, size: 18, color: darkGreen),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    crit,
                                    style: const TextStyle(fontSize: 12.5, height: 1.3),
                                  ),
                                ),
                              ],
                            ),
                          )),
                      const SizedBox(height: 20),
                      _sectionHeader(Icons.folder_shared_outlined, 'आवश्यक कागदपत्रे (Required Documents)'),
                      const SizedBox(height: 8),
                      ...documents.map((doc) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.description_outlined, size: 18, color: Colors.blueGrey),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    doc,
                                    style: const TextStyle(fontSize: 12.5, height: 1.3),
                                  ),
                                ),
                              ],
                            ),
                          )),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: darkGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(
                          AppLanguage.instance.translate('अधिकृत पोर्टलवर माहिती पहा'),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                AppLanguage.instance.translate('शासकीय अधिकृत पोर्टल माहिती उपलब्ध.'),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _sectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: darkGreen),
        const SizedBox(width: 8),
        Text(
          AppLanguage.instance.translate(title),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: darkGreen,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('शासकीय योजना केंद्र')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.white,
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: AppLanguage.instance.translate('योजना शोधा (उदा. किसान, घरकुल, पाणी)...'),
                    prefixIcon: const Icon(Icons.search, color: darkGreen),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F6F3),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategory == cat['id'];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(AppLanguage.instance.translate(cat['label']!)),
                          selected: isSelected,
                          selectedColor: darkGreen,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : Colors.black87,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 12,
                          ),
                          backgroundColor: Colors.grey.shade100,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _selectedCategory = cat['id']!);
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: darkGreen))
                : _filteredSchemes.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.search_off_rounded, size: 56, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              AppLanguage.instance.translate('कोणतीही योजना सापडली नाही.'),
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        color: darkGreen,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredSchemes.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final scheme = _filteredSchemes[index];
                            final id = scheme['id']?.toString() ?? scheme['title']?.toString() ?? '';
                            final isFav = _favoriteSchemeIds.contains(id);

                            return InkWell(
                              onTap: () => _showSchemeDetails(scheme),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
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
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: lightGreen,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.policy_rounded,
                                        color: darkGreen,
                                        size: 24,
                                      ),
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
                                                  scheme['title']?.toString() ?? '',
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                              ),
                                              InkWell(
                                                onTap: () => _toggleFavorite(id),
                                                child: Icon(
                                                  isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                                  color: isFav ? darkGreen : Colors.grey.shade400,
                                                  size: 20,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            scheme['description']?.toString() ?? '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.grey.shade600,
                                              height: 1.3,
                                            ),
                                          ),
                                          if (scheme['department'] != null) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              scheme['department'].toString(),
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                color: darkGreen,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
