import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerServicesManagementScreen extends StatefulWidget {
  const OfficerServicesManagementScreen({super.key});

  @override
  State<OfficerServicesManagementScreen> createState() =>
      _OfficerServicesManagementScreenState();
}

class _OfficerServicesManagementScreenState
    extends State<OfficerServicesManagementScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  bool _isLoading = true;
  List<Map<String, dynamic>> _servicesConfig = [];

  // Default Gram Panchayat services catalog
  final List<Map<String, String>> _allServices = [
    {
      'id': 'birth_cert',
      'title': 'जन्म प्रमाणपत्र (Birth Certificate)',
      'authority': 'ग्रामपंचायत (निबंधक, जन्म-मृत्यू नोंदणी)',
      'default_rts': '३ ते ५ दिवस',
    },
    {
      'id': 'death_cert',
      'title': 'मृत्यू प्रमाणपत्र (Death Certificate)',
      'authority': 'ग्रामपंचायत (निबंधक, जन्म-मृत्यू नोंदणी)',
      'default_rts': '३ ते ५ दिवस',
    },
    {
      'id': 'residence_cert',
      'title': 'रहिवासी दाखला (Residence Certificate)',
      'authority': 'ग्रामपंचायत (ग्रामसेवक / ग्रामविकास अधिकारी)',
      'default_rts': '२ ते ३ दिवस',
    },
    {
      'id': 'marriage_cert',
      'title': 'विवाह नोंदणी प्रमाणपत्र (Marriage Certificate)',
      'authority': 'ग्रामपंचायत (विवाह निबंधक)',
      'default_rts': '५ ते ७ दिवस',
    },
    {
      'id': 'family_cert',
      'title': 'कुटुंब नोंद उतारा (Family Certificate)',
      'authority': 'ग्रामपंचायत (ग्रामसेवक)',
      'default_rts': '२ ते ३ दिवस',
    },
    {
      'id': 'noc_cert',
      'title': 'ना-हरकत प्रमाणपत्र (NOC)',
      'authority': 'ग्रामपंचायत कार्यालय',
      'default_rts': '५ ते ७ दिवस',
    },
    {
      'id': 'house_tax_cert',
      'title': 'घरपट्टी कर भरणा दाखला (House Tax Payment)',
      'authority': 'ग्रामपंचायत (वसुली विभाग)',
      'default_rts': '१ ते २ दिवस',
    },
    {
      'id': 'property_tax_receipt',
      'title': 'मालमत्ता कर पावती (Property Tax Receipt)',
      'authority': 'ग्रामपंचायत (वसुली विभाग)',
      'default_rts': 'तत्काळ / १ दिवस',
    },
    {
      'id': 'no_dues_cert',
      'title': 'थकबाकी नसलेचा दाखला (No-Dues Certificate)',
      'authority': 'ग्रामपंचायत कार्यालय',
      'default_rts': '२ ते ३ दिवस',
    },
    {
      'id': 'form_8',
      'title': 'नमुना ८ - मालमत्ता नोंद उतारा (Form 8 Extract)',
      'authority': 'ग्रामपंचायत (कर आकारणी नोंद)',
      'default_rts': '२ ते ४ दिवस',
    },
    {
      'id': 'house_extract',
      'title': 'घर नोंद उतारा (House Extract)',
      'authority': 'ग्रामपंचायत कार्यालय',
      'default_rts': '२ ते ४ दिवस',
    },
    {
      'id': 'tax_assessment',
      'title': 'कर आकारणी नोंद वही उतारा (Tax Assessment)',
      'authority': 'ग्रामपंचायत कार्यालय',
      'default_rts': '३ ते ५ दिवस',
    },
    {
      'id': 'construction_noc',
      'title': 'बांधकाम ना-हरकत / परवानगी (Construction NOC)',
      'authority': 'ग्रामपंचायत (मासिक सभा मंजुरी)',
      'default_rts': '७ ते १५ दिवस',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    setState(() => _isLoading = true);
    try {
      final config = await OfficerApiService.instance.getServicesConfig();
      if (!mounted) return;
      setState(() {
        _servicesConfig = config;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  bool _isServiceAvailable(String serviceId) {
    final found = _servicesConfig.firstWhere(
      (s) => s['service_id'] == serviceId,
      orElse: () => {'is_available': true},
    );
    return found['is_available'] == true;
  }

  String _getServiceInstructions(String serviceId) {
    final found = _servicesConfig.firstWhere(
      (s) => s['service_id'] == serviceId,
      orElse: () => {'local_instructions': ''},
    );
    return found['local_instructions']?.toString() ?? '';
  }

  String _getServiceRts(String serviceId, String fallback) {
    final found = _servicesConfig.firstWhere(
      (s) => s['service_id'] == serviceId,
      orElse: () => {'rts_days': fallback},
    );
    return found['rts_days']?.toString() ?? fallback;
  }

  Future<void> _toggleService(String serviceId, bool newValue) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await OfficerApiService.instance.updateServiceConfig(
        serviceId: serviceId,
        isAvailable: newValue,
      );
      await _loadConfig();
      messenger.showSnackBar(
        SnackBar(
          content: Text(newValue ? 'सेवा सुरू करण्यात आली.' : 'सेवा तात्पुरती बंद केली.'),
          backgroundColor: newValue ? primaryGreen : Colors.orange.shade800,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('बदल सेव्ह करता आला नाही: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showEditInstructionsDialog(Map<String, String> service) {
    final serviceId = service['id']!;
    final instructionsCtrl =
        TextEditingController(text: _getServiceInstructions(serviceId));
    final rtsCtrl = TextEditingController(
        text: _getServiceRts(serviceId, service['default_rts']!));
    final contactCtrl = TextEditingController(text: 'ग्रामपंचायत कार्यालय, १० ते ५');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          service['title']!,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('सक्षम प्राधिकारी: ${service['authority']}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
              const SizedBox(height: 12),
              TextField(
                controller: rtsCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('RTS कालावधी (सेवा हमी कायदा)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: instructionsCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('नागरिकांसाठी विशेष सूचना / आवश्यक कागदपत्रे'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contactCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('कार्यालयीन वेळ व संपर्क'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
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
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await OfficerApiService.instance.updateServiceConfig(
                  serviceId: serviceId,
                  isAvailable: _isServiceAvailable(serviceId),
                  localInstructions: instructionsCtrl.text.trim(),
                  officeContact: contactCtrl.text.trim(),
                  rtsDays: rtsCtrl.text.trim(),
                );
                await _loadConfig();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(AppLanguage.instance.translate('सूचना यशस्वीरित्या जतन केल्या.')),
                    backgroundColor: primaryGreen,
                  ),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            child: Text(AppLanguage.instance.translate('जतन करा')),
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
        title: Text(AppLanguage.instance.translate('शासकीय प्रमाणपत्रे व सेवा नियंत्रण')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryGreen))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Legal boundary alert
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade400),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.gavel_rounded, color: Colors.amber.shade900, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguage.instance.translate('महत्त्वाची कायदेशीर नोंद'),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppLanguage.instance.translate(
                                'उत्पन्न, जात व नॉन-क्रीमी लेअर प्रमाणपत्रे ही महसूल विभागाची (तहसीलदार/SDO) सेवा असून ग्रामपंचायत स्तरावरून दिली जात नाहीत. ग्रामपंचायतीने केवळ अधिकृत ९ प्रमाणपत्रे व ४ मालमत्ता सेवांचे नियंत्रण करावे.',
                              ),
                              style: TextStyle(
                                color: Colors.brown.shade800,
                                fontSize: 12,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLanguage.instance.translate('सुरू / बंद सेवा व सूचना व्यवस्थापन'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1B3D2F),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLanguage.instance.translate('गावातील नागरिकांसाठी ज्या सेवा चालू ठेवायच्या आहेत त्या ऑन ठेवा. तसेच सेवा हमी कायदा (RTS) कालावधी व आवश्यक सूचना येथे अद्ययावत करा.'),
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                ..._allServices.map((service) {
                  final serviceId = service['id']!;
                  final isAvail = _isServiceAvailable(serviceId);
                  final rts = _getServiceRts(serviceId, service['default_rts']!);
                  final instructions = _getServiceInstructions(serviceId);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: isAvail
                            ? primaryGreen.withValues(alpha: 0.25)
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  service['title']!,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: isAvail ? const Color(0xFF1B3D2F) : Colors.grey,
                                  ),
                                ),
                              ),
                              Switch(
                                value: isAvail,
                                activeColor: primaryGreen,
                                onChanged: (val) => _toggleService(serviceId, val),
                              ),
                            ],
                          ),
                          Text(
                            'सक्षम अधिकारी: ${service['authority']}',
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'सेवा हमी कायदा (RTS): $rts',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryGreen,
                              ),
                            ),
                          ),
                          if (instructions.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'स्थानिक सूचना: $instructions',
                              style: const TextStyle(fontSize: 11, color: Colors.black87),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryGreen,
                                side: const BorderSide(color: primaryGreen),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                minimumSize: const Size(0, 32),
                              ),
                              icon: const Icon(Icons.edit_note_rounded, size: 16),
                              label: Text(
                                AppLanguage.instance.translate('सूचना व कालावधी बदला'),
                                style: const TextStyle(fontSize: 11),
                              ),
                              onPressed: () => _showEditInstructionsDialog(service),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
