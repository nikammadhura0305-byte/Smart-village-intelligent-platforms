import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../language/app_language.dart';
import '../../services/document_api_service.dart';
import 'apply_document_screen.dart';

class DocumentDetailScreen extends StatelessWidget {
  final DocumentServiceItem service;

  const DocumentDetailScreen({super.key, required this.service});

  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);
  static const Color lightGreenBg = Color(0xFFEAF5EE);

  void _showUrlDialog(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.public_rounded, color: primaryGreen),
            const SizedBox(width: 8),
            Text(AppLanguage.instance.translate('अधिकृत शासकीय पोर्टल')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLanguage.instance.translate('महाराष्ट्र शासनाचे अधिकृत आपले सरकार पोर्टल:'),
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
    return ListenableBuilder(
      listenable: AppLanguage.instance,
      builder: (context, _) {
        final displayTitle = service.localizedTitle;

        return Scaffold(
          backgroundColor: const Color(0xFFF7FAF7),
          appBar: AppBar(
            backgroundColor: darkGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              displayTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card
            Container(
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
                    color: const Color(0xFF08683C).withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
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
                        child: Icon(
                          service.category == 'property'
                              ? Icons.real_estate_agent_rounded
                              : Icons.description_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayTitle,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              service.department,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      service.description,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Legal Clarification Card (Form 8 / Specific property notes)
            if (service.legalClarification != null && service.legalClarification!.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFFB74D), width: 1.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.gavel_rounded, color: Color(0xFFE65100), size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLanguage.instance.translate('नमुना ८ कायदेशीर स्पष्टीकरण'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFE65100),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            service.legalClarification!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF4E342E),
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Issuing Authority & Verification Information
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_balance_rounded, color: primaryGreen, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        '${AppLanguage.instance.translate('सक्षम वितरण अधिकारी')}:',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          service.issuingAuthority,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF263238),
                          ),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.verified_user_rounded, color: Color(0xFF1565C0), size: 20),
                      const SizedBox(width: 10),
                      Text(
                        '${AppLanguage.instance.translate('भौतिक पडताळणी')}:',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: service.physicalVerificationRequired
                              ? Colors.orange.shade50
                              : Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: service.physicalVerificationRequired
                                ? Colors.orange.shade300
                                : Colors.green.shade300,
                          ),
                        ),
                        child: Text(
                          service.physicalVerificationRequired
                              ? AppLanguage.instance.translate('आवश्यक आहे')
                              : AppLanguage.instance.translate('आवश्यक नाही'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: service.physicalVerificationRequired
                                ? Colors.orange.shade900
                                : Colors.green.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Fee & Timeline quick facts
            Row(
              children: [
                Expanded(
                  child: _quickFactCard(
                    icon: Icons.payments_rounded,
                    title: 'शासकीय शुल्क',
                    value: service.govtFee,
                    color: const Color(0xFF1E88E5),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _quickFactCard(
                    icon: Icons.schedule_rounded,
                    title: 'वितरण कालावधी',
                    value: service.processingDays,
                    color: const Color(0xFFFB8C00),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Benefits section
            _sectionHeader(Icons.verified_rounded, 'फायदे व उपयोग'),
            const SizedBox(height: 8),
            _listBlock(service.benefits, Icons.check_circle_rounded, primaryGreen),
            const SizedBox(height: 18),

            // Eligibility section
            _sectionHeader(Icons.how_to_reg_rounded, 'पात्रता निकष'),
            const SizedBox(height: 8),
            _listBlock(service.eligibility, Icons.arrow_right_rounded, Colors.blueGrey),
            const SizedBox(height: 18),

            // Mandatory Supporting Documents
            _sectionHeader(Icons.task_rounded, 'अनिवार्य कागदपत्रे'),
            const SizedBox(height: 8),
            ...service.mandatoryDocuments.map((doc) => _documentTile(
                  title: doc,
                  isMandatory: true,
                )),
            const SizedBox(height: 14),

            // Optional Supporting Documents
            if (service.optionalDocuments.isNotEmpty) ...[
              _sectionHeader(Icons.note_add_rounded, 'पर्यायी कागदपत्रे (लागू असल्यास)'),
              const SizedBox(height: 8),
              ...service.optionalDocuments.map((doc) => _documentTile(
                    title: doc,
                    isMandatory: false,
                  )),
              const SizedBox(height: 18),
            ],

            // Application Procedure
            _sectionHeader(Icons.format_list_numbered_rounded, 'अर्ज करण्याची पद्धत'),
            const SizedBox(height: 8),
            _procedureBlock(service.procedure),
            const SizedBox(height: 20),

            // Official portal link
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.public_rounded, color: Colors.blue.shade700, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLanguage.instance.translate('अधिकृत शासकीय पोर्टल'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          service.officialPortalUrl,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.blue.shade800,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => _showUrlDialog(context, service.officialPortalUrl),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.blue.shade800,
                      side: BorderSide(color: Colors.blue.shade600),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    child: Text(
                      AppLanguage.instance.translate('तपासा'),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: service.canApply
                ? ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 3,
                    ),
                    icon: const Icon(Icons.app_registration_rounded, size: 22),
                    label: Text(
                      AppLanguage.instance.translate('दाखल्यासाठी अर्ज करा (Apply Now)'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ApplyDocumentScreen(service: service),
                        ),
                      );
                    },
                  )
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: darkGreen,
                      side: const BorderSide(color: darkGreen, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.business_rounded, size: 22),
                    label: Text(
                      AppLanguage.instance.translate('ग्रामपंचायत कार्यालयाशी संपर्क साधा'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppLanguage.instance.translate(
                              'सध्या ही प्रत ऑनलाईन उपलब्ध नाही. कृपया ग्रामपंचायत कार्यालयाशी संपर्क साधा.',
                            ),
                          ),
                          backgroundColor: darkGreen,
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  },
);
}

  Widget _quickFactCard({
    required IconData icon,
    required String title,
    required String value,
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

  Widget _sectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, color: darkGreen, size: 20),
        const SizedBox(width: 8),
        Text(
          AppLanguage.instance.translate(title),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: darkGreen,
          ),
        ),
      ],
    );
  }

  Widget _listBlock(List<String> items, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: items
            .map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: color, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item,
                          style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _documentTile({required String title, required bool isMandatory}) {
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
          Icon(
            isMandatory ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            size: 18,
            color: isMandatory ? primaryGreen : Colors.grey,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isMandatory ? Colors.red.shade50 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isMandatory
                  ? AppLanguage.instance.translate('अनिवार्य')
                  : AppLanguage.instance.translate('पर्यायी'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isMandatory ? Colors.red.shade700 : Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _procedureBlock(List<String> steps) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: steps
            .map((step) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.arrow_circle_right_rounded, color: primaryGreen, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          step,
                          style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }
}
