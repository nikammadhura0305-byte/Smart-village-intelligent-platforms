import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerAnnouncementsScreen extends StatefulWidget {
  const OfficerAnnouncementsScreen({super.key});

  @override
  State<OfficerAnnouncementsScreen> createState() =>
      _OfficerAnnouncementsScreenState();
}

class _OfficerAnnouncementsScreenState
    extends State<OfficerAnnouncementsScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  List<Map<String, dynamic>> _announcements = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAnnouncements();
  }

  Future<void> _fetchAnnouncements() async {
    setState(() => _isLoading = true);
    try {
      final list = await OfficerApiService.instance.getAnnouncements();
      if (!mounted) return;
      setState(() {
        _announcements = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _showCreateAnnouncementDialog() {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'ग्रामसभा (Gram Sabha)');
    final prioCtrl = TextEditingController(text: 'High');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppLanguage.instance.translate('गावासाठी नवीन नोटीस / सूचना प्रकाशित करा'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('सूचनेचे शीर्षक (Title)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: catCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('वर्ग / प्रकार (Category)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(
                      value: 'ग्रामसभा (Gram Sabha)', child: Text('ग्रामसभा (Gram Sabha)')),
                  DropdownMenuItem(
                      value: 'पाणीपुरवठा (Water Supply)',
                      child: Text('पाणीपुरवठा (Water Supply)')),
                  DropdownMenuItem(
                      value: 'विकास कामे (Development)',
                      child: Text('विकास कामे (Development)')),
                  DropdownMenuItem(
                      value: 'आरोग्य व स्वच्छता (Health)',
                      child: Text('आरोग्य व स्वच्छता (Health)')),
                  DropdownMenuItem(
                      value: 'आपत्कालीन सूचना (Emergency)',
                      child: Text('आपत्कालीन सूचना (Emergency)')),
                ],
                onChanged: (v) => catCtrl.text = v ?? 'ग्रामसभा (Gram Sabha)',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: prioCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('प्राधान्य (Priority)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(value: 'Normal', child: Text('सामान्य (Normal)')),
                  DropdownMenuItem(value: 'High', child: Text('महत्त्वाचे (High)')),
                  DropdownMenuItem(value: 'Urgent', child: Text('तातडीचे (Urgent)')),
                ],
                onChanged: (v) => prioCtrl.text = v ?? 'High',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('सूचनेचा पूर्ण मजकूर (Message Body)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppLanguage.instance.translate('टीप: ही सूचना प्रसिद्ध केल्यावर गावातील सर्व नोंदणीकृत नागरिकांच्या ॲपवर थेट नोटिफिकेशन पाठवले जाईल.'),
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLanguage.instance.translate('रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty || contentCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await OfficerApiService.instance.createAnnouncement(
                  title: titleCtrl.text.trim(),
                  content: contentCtrl.text.trim(),
                  category: catCtrl.text,
                  priority: prioCtrl.text,
                );
                await _fetchAnnouncements();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(AppLanguage.instance.translate('सूचना यशस्वीरित्या प्रकाशित केली आणि नागरिकांना पाठवली.')),
                    backgroundColor: primaryGreen,
                  ),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            child: Text(AppLanguage.instance.translate('प्रकाशित करा')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('ग्राम सूचना व जाहीर प्रकटना')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'रिफ्रेश',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchAnnouncements,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.campaign_rounded),
        label: Text(AppLanguage.instance.translate('नवीन सूचना द्या')),
        onPressed: _showCreateAnnouncementDialog,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryGreen))
          : _announcements.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_none_rounded,
                          size: 56, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        AppLanguage.instance.translate('कोणतीही सूचना प्रकाशित केलेली नाही.'),
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchAnnouncements,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                    itemCount: _announcements.length,
                    itemBuilder: (ctx, i) {
                      final a = _announcements[i];
                      final isUrgent =
                          a['priority']?.toString().toLowerCase() == 'urgent';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isUrgent
                                ? Colors.red.shade300
                                : Colors.grey.shade200,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isUrgent
                                          ? Colors.red.shade50
                                          : Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      a['priority']?.toString() ?? 'Normal',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isUrgent
                                            ? Colors.red.shade800
                                            : Colors.blue.shade800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      a['category']?.toString() ?? 'General',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: primaryGreen,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    a['created_at'] != null
                                        ? a['created_at']
                                            .toString()
                                            .split('T')
                                            .first
                                        : '',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.black54),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                a['title']?.toString() ?? 'सूचना',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1B3D2F),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                a['content']?.toString() ?? '',
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.black87,
                                    height: 1.3),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
