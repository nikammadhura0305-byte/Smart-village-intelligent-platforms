import 'package:flutter/material.dart';
import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerCitizensScreen extends StatefulWidget {
  const OfficerCitizensScreen({super.key});

  @override
  State<OfficerCitizensScreen> createState() => _OfficerCitizensScreenState();
}

class _OfficerCitizensScreenState extends State<OfficerCitizensScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color lightGreen = Color(0xFFEAF5EE);

  bool _isLoading = true;
  List<Map<String, dynamic>> _citizens = [];
  String _searchQuery = '';
  String _selectedFilter = 'All'; // All, complaints, applications

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCitizens();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCitizens() async {
    setState(() => _isLoading = true);
    try {
      final list = await OfficerApiService.instance.getVillageCitizens(
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );
      if (mounted) {
        setState(() {
          _citizens = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> get _filteredCitizens {
    if (_selectedFilter == 'complaints') {
      return _citizens.where((c) => (c['complaints_count'] ?? 0) > 0).toList();
    } else if (_selectedFilter == 'applications') {
      return _citizens.where((c) => (c['applications_count'] ?? 0) > 0).toList();
    }
    return _citizens;
  }

  void _showCitizenDetailSheet(Map<String, dynamic> citizen) {
    final lang = AppLanguage.instance;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: lightGreen,
                  child: Text(
                    (citizen['full_name']?.toString().isNotEmpty == true)
                        ? citizen['full_name'].toString().substring(0, 1).toUpperCase()
                        : 'C',
                    style: const TextStyle(color: darkGreen, fontWeight: FontWeight.bold, fontSize: 24),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        citizen['full_name']?.toString() ?? 'नागरिक',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        citizen['village_name']?.toString() ?? 'Gram Panchayat',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _buildDetailRow(Icons.phone, lang.translate('दूरध्वनी / मोबाईल'), citizen['phone_number']?.toString() ?? '-'),
            const SizedBox(height: 10),
            _buildDetailRow(Icons.email_outlined, lang.translate('ईमेल पत्ता'), citizen['email']?.toString() ?? '-'),
            const SizedBox(height: 10),
            _buildDetailRow(Icons.calendar_today, lang.translate('नोंदणी दिनांक'), citizen['created_at']?.toString() ?? '-'),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: lightGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${citizen['complaints_count'] ?? 0}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: darkGreen),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          lang.translate('नोंदवलेल्या तक्रारी'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${citizen['applications_count'] ?? 0}',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          lang.translate('दाखले अर्ज'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: darkGreen, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx),
                child: Text(lang.translate('बंद करा')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 10),
        Text('$label: ', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = AppLanguage.instance;
    final totalCitizens = _citizens.length;
    final totalComplaints = _citizens.fold<int>(0, (sum, c) => sum + ((c['complaints_count'] as int?) ?? 0));
    final totalApplications = _citizens.fold<int>(0, (sum, c) => sum + ((c['applications_count'] as int?) ?? 0));

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        title: Text(lang.translate('नागरिक व लाभार्थी निर्देशिका')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Metrics summary banner
          Container(
            color: darkGreen,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                _buildStatBadge(lang.translate('एकूण नागरिक'), '$totalCitizens'),
                const SizedBox(width: 10),
                _buildStatBadge(lang.translate('दाखल तक्रारी'), '$totalComplaints'),
                const SizedBox(width: 10),
                _buildStatBadge(lang.translate('सेवा अर्ज'), '$totalApplications'),
              ],
            ),
          ),
          // Search & Filter bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: lang.translate('नागरिकाचे नाव, फोन किंवा ईमेल शोधा...'),
                    prefixIcon: const Icon(Icons.search, color: darkGreen),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                              _loadCitizens();
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    filled: true,
                    fillColor: const Color(0xFFF0F5F1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (val) {
                    setState(() => _searchQuery = val.trim());
                    _loadCitizens();
                  },
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildChip('All', lang.translate('सर्व नागरिक')),
                      const SizedBox(width: 8),
                      _buildChip('complaints', lang.translate('तक्रारदार नागरिक')),
                      const SizedBox(width: 8),
                      _buildChip('applications', lang.translate('दाखले अर्जदार')),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: darkGreen))
                : _filteredCitizens.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.people_outline, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              lang.translate('कोणतेही नागरिक आढळले नाहीत.'),
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        color: darkGreen,
                        onRefresh: _loadCitizens,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _filteredCitizens.length,
                          itemBuilder: (ctx, idx) {
                            final c = _filteredCitizens[idx];
                            final complaints = (c['complaints_count'] as int?) ?? 0;
                            final apps = (c['applications_count'] as int?) ?? 0;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: Colors.grey.shade200),
                              ),
                              elevation: 1,
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: lightGreen,
                                  child: Text(
                                    (c['full_name']?.toString().isNotEmpty == true)
                                        ? c['full_name'].toString().substring(0, 1).toUpperCase()
                                        : 'C',
                                    style: const TextStyle(color: darkGreen, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                title: Text(
                                  c['full_name']?.toString() ?? 'नागरिक',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                subtitle: Text(
                                  '${c['phone_number'] ?? '-'} • ${c['village_name'] ?? 'Gram Panchayat'}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (complaints > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade50,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: Colors.amber.shade700, width: 0.6),
                                        ),
                                        child: Text(
                                          '$complaints ${lang.translate('तक्रारी')}',
                                          style: TextStyle(fontSize: 10, color: Colors.amber.shade900, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    if (apps > 0) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade50,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: Colors.blue.shade700, width: 0.6),
                                        ),
                                        child: Text(
                                          '$apps ${lang.translate('दाखले')}',
                                          style: TextStyle(fontSize: 10, color: Colors.blue.shade900, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                                  ],
                                ),
                                onTap: () => _showCitizenDetailSheet(c),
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

  Widget _buildChip(String filterKey, String label) {
    final isSelected = _selectedFilter == filterKey;
    return ChoiceChip(
      selected: isSelected,
      label: Text(label),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : darkGreen,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      selectedColor: darkGreen,
      backgroundColor: lightGreen,
      onSelected: (val) {
        if (val) setState(() => _selectedFilter = filterKey);
      },
    );
  }

  Widget _buildStatBadge(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(30),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
