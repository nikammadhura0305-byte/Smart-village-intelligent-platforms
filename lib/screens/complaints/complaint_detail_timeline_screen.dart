import '../../app_ui.dart';
import '../../language/app_language.dart';
import '../../services/complaint_api_service.dart';
import '../../widgets/acknowledgement_card.dart';
import '../feedback/citizen_feedback_screen.dart';
import '../verification/verification_screen.dart';

class ComplaintDetailTimelineScreen extends StatefulWidget {
  final Map<String, dynamic> complaint;

  const ComplaintDetailTimelineScreen({
    super.key,
    required this.complaint,
  });

  @override
  State<ComplaintDetailTimelineScreen> createState() =>
      _ComplaintDetailTimelineScreenState();
}

class _ComplaintDetailTimelineScreenState
    extends State<ComplaintDetailTimelineScreen> {
  static const Color green = Color(0xFF147A46);
  static const Color darkGreen = Color(0xFF075B35);

  late Map<String, dynamic> _complaintData;

  @override
  void initState() {
    super.initState();
    _complaintData = Map<String, dynamic>.from(widget.complaint);
    _fetchLatestDetails();
  }

  Future<void> _fetchLatestDetails() async {
    final rawId = _complaintData['complaint_id'] ?? _complaintData['id'];
    int? cid;
    if (rawId is int) {
      cid = rawId;
    } else if (rawId != null) {
      cid = int.tryParse(rawId.toString().replaceAll('#', ''));
    }

    if (cid == null) return;

    try {
      final detail = await ComplaintApiService.instance.getComplaintDetail(cid);
      if (!mounted) return;
      setState(() {
        _complaintData['status'] = detail['status'] ?? _complaintData['status'];
        _complaintData['category'] = detail['category'] ?? _complaintData['category'];
        _complaintData['location'] = detail['exact_location'] ?? _complaintData['location'];
        _complaintData['description'] = detail['text'] ?? detail['complaint_text'] ?? _complaintData['description'];
        _complaintData['department'] = detail['department'] ?? _complaintData['department'];
        _complaintData['resolution_note'] = detail['resolution_note'];
      });
    } catch (_) {}
  }

  int _getTimelineStage(String status) {
    final s = status.toLowerCase();
    if (s == 'verified' || s == 'citizen_verified') return 5;
    if (s == 'resolved' || s == 'closed') return 4;
    if (s == 'in_progress' || s == 'in progress' || s == 'under_review') return 3;
    if (s == 'assigned' || s == 'acknowledged') return 2;
    return 1; // Submitted
  }

  @override
  Widget build(BuildContext context) {
    final status = _complaintData['status']?.toString() ?? 'Pending';
    final id = _complaintData['id']?.toString() ?? '#';
    final rawId = _complaintData['complaint_id']?.toString() ?? id.replaceAll('#', '');
    final category = _complaintData['category']?.toString() ?? 'ग्राम समस्या';
    final location = _complaintData['location']?.toString() ?? 'गाव परिसर';
    final description = _complaintData['description']?.toString() ?? '';
    final date = _complaintData['date']?.toString() ?? '';
    final currentStage = _getTimelineStage(status);

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        title: Text(
          AppLanguage.instance.translate('तक्रार सद्यस्थिती'),
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: darkGreen,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card 1: Complaint Summary
            _buildSummaryCard(id, category, status, date),
            const SizedBox(height: 18),

            // Card 2: 5-Stage Visual Timeline
            _buildTimelineCard(currentStage),
            const SizedBox(height: 18),

            // Card 3: Verification Action if resolved
            if (currentStage >= 4) ...[
              _buildVerificationActionCard(rawId, category, location, currentStage == 5),
              const SizedBox(height: 18),
            ],

            // Card 4: Complaint Details
            _buildDetailsCard(location, description),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String id, String category, String status, String date) {
    final color = _getStatusColor(status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ID: $id',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  AppLanguage.instance.translate(status),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            AppLanguage.instance.translate(category),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: darkGreen,
            ),
          ),
          if (date.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  date,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: darkGreen,
              side: const BorderSide(color: darkGreen),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            icon: const Icon(Icons.qr_code_2_rounded, size: 18),
            label: Text(
              AppLanguage.instance.translate('अधिकृत पावती व QR कोड पहा (Digital Receipt)'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (ctx) => DraggableScrollableSheet(
                  initialChildSize: 0.85,
                  maxChildSize: 0.95,
                  minChildSize: 0.5,
                  expand: false,
                  builder: (_, scrollCtrl) => SingleChildScrollView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    child: AcknowledgementCard(
                      title: 'नागरिक तक्रार नोंदणी पावती',
                      referenceNumber: id.startsWith('#') ? id : '#$id',
                      category: category,
                      citizenName: _complaintData['citizen_name']?.toString() ?? 'नागरिक',
                      villageName: _complaintData['village_name']?.toString() ?? _complaintData['location']?.toString() ?? 'गाव परिसर',
                      date: date.isNotEmpty ? date : DateTime.now().toString().split(' ').first,
                      status: status,
                      department: _complaintData['department']?.toString() ?? 'ग्रामपंचायत विभाग',
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(int currentStage) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLanguage.instance.translate('प्रगतीचा टप्पा (Tracking Timeline)'),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: darkGreen,
            ),
          ),
          const SizedBox(height: 16),
          _timelineStep(
            stepNumber: 1,
            title: 'तक्रार नोंदवली (Submitted)',
            description: 'तक्रार यशस्वीरित्या नोंदवली गेली आणि प्रणालीत सुरक्षित ठेवली.',
            isCompleted: currentStage >= 1,
            isCurrent: currentStage == 1,
            isLast: false,
          ),
          _timelineStep(
            stepNumber: 2,
            title: 'अधिकारी नियुक्त (Assigned)',
            description: 'ग्रामपंचायत किंवा जबाबदार विभागाकडे तक्रार सोपवण्यात आली.',
            isCompleted: currentStage >= 2,
            isCurrent: currentStage == 2,
            isLast: false,
          ),
          _timelineStep(
            stepNumber: 3,
            title: 'काम सुरू / प्रगतीपथावर (In Progress)',
            description: 'संबंधित अधिकारी किंवा कर्मचाऱ्यांनी समस्या निवारणाचे काम सुरू केले.',
            isCompleted: currentStage >= 3,
            isCurrent: currentStage == 3,
            isLast: false,
          ),
          _timelineStep(
            stepNumber: 4,
            title: 'समस्या निवारण पूर्ण (Resolved)',
            description: 'अधिकाऱ्यांनी काम पूर्ण केले व अहवाल सादर केला.',
            isCompleted: currentStage >= 4,
            isCurrent: currentStage == 4,
            isLast: false,
          ),
          _timelineStep(
            stepNumber: 5,
            title: 'नागरिक सत्यापन (Citizen Verified)',
            description: 'नागरिकाने कामाची पाहणी करून समाधानाने खात्री दिली.',
            isCompleted: currentStage >= 5,
            isCurrent: currentStage == 5,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _timelineStep({
    required int stepNumber,
    required String title,
    required String description,
    required bool isCompleted,
    required bool isCurrent,
    required bool isLast,
  }) {
    final activeColor = isCompleted ? const Color(0xFF0F8A52) : Colors.grey.shade300;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isCompleted
                    ? const Color(0xFF0F8A52)
                    : isCurrent
                        ? const Color(0xFFFFA000)
                        : Colors.grey.shade200,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isCurrent ? const Color(0xFFFFA000) : activeColor,
                  width: 2,
                ),
              ),
              child: Center(
                child: isCompleted
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                    : Text(
                        '$stepNumber',
                        style: TextStyle(
                          color: isCurrent ? Colors.white : Colors.grey.shade600,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
              ),
            ),
            if (!isLast)
              Container(
                width: 3,
                height: 44,
                color: isCompleted ? const Color(0xFF0F8A52) : Colors.grey.shade200,
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLanguage.instance.translate(title),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isCompleted || isCurrent ? FontWeight.bold : FontWeight.w600,
                    color: isCompleted || isCurrent ? Colors.black87 : Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  AppLanguage.instance.translate(description),
                  style: TextStyle(
                    fontSize: 11,
                    color: isCompleted || isCurrent ? Colors.black54 : Colors.grey.shade400,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerificationActionCard(
    String complaintId,
    String category,
    String location,
    bool alreadyVerified,
  ) {
    if (alreadyVerified) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF5EE),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF147A46).withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.verified_rounded, color: Color(0xFF147A46), size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLanguage.instance.translate('सत्यापित केले आहे'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF147A46),
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        AppLanguage.instance.translate('तुम्ही या समस्येच्या निवारणाची खात्री दिली आहे.'),
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                icon: const Icon(Icons.rate_review_rounded, size: 18, color: darkGreen),
                label: Text(
                  AppLanguage.instance.translate('अभिप्राय / समाधान रेटिंग नोंदवा'),
                  style: const TextStyle(color: darkGreen, fontWeight: FontWeight.bold, fontSize: 12),
                ),
                onPressed: () {
                  final cid = int.tryParse(complaintId.replaceAll('#', ''));
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CitizenFeedbackScreen(initialComplaintId: cid),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFB300)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rate_review_rounded, color: Color(0xFFE65100), size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLanguage.instance.translate('कामाची पाहणी व खात्री करा'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFE65100),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AppLanguage.instance.translate(
              'अधिकाऱ्यांनी काम पूर्ण केले असल्याचे नोंदवले आहे. कृपया कामाचे समाधान तपासून खात्री द्या.',
            ),
            style: const TextStyle(fontSize: 11, color: Colors.black87, height: 1.25),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF147A46),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.verified_user_rounded, size: 18),
              label: Text(
                AppLanguage.instance.translate('कामाची खात्री नोंदवा (Verify)'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => VerificationScreen(
                      complaintId: complaintId,
                      category: category,
                      location: location,
                    ),
                  ),
                );
                if (mounted) {
                  _fetchLatestDetails();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(String location, String description) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLanguage.instance.translate('तक्रारीचा संपूर्ण तपशील'),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: darkGreen,
            ),
          ),
          const SizedBox(height: 12),
          _detailItem(
            Icons.location_on_rounded,
            AppLanguage.instance.translate('ठिकाण'),
            location,
          ),
          const SizedBox(height: 10),
          _detailItem(
            Icons.description_rounded,
            AppLanguage.instance.translate('वर्णन'),
            description.isEmpty ? '-' : description,
          ),
          if (_complaintData['resolution_note'] != null) ...[
            const SizedBox(height: 10),
            _detailItem(
              Icons.task_alt_rounded,
              AppLanguage.instance.translate('अधिकारी अहवाल (Resolution Note)'),
              _complaintData['resolution_note'].toString(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailItem(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: green),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    final s = status.toLowerCase();
    if (s == 'resolved' || s == 'closed' || s == 'verified' || s == 'निराकरण झाले') {
      return const Color(0xFF2E7D32);
    }
    if (s == 'in_progress' || s == 'in progress' || s == 'कार्यवाही सुरू') {
      return const Color(0xFFF57C00);
    }
    return const Color(0xFFE53935);
  }
}
