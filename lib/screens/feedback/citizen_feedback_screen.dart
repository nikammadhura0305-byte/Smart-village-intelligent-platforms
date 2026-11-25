import 'package:flutter/material.dart';
import '../../language/app_language.dart';
import '../../services/citizen_api_service.dart';

class CitizenFeedbackScreen extends StatefulWidget {
  final int? initialComplaintId;
  const CitizenFeedbackScreen({super.key, this.initialComplaintId});

  @override
  State<CitizenFeedbackScreen> createState() => _CitizenFeedbackScreenState();
}

class _CitizenFeedbackScreenState extends State<CitizenFeedbackScreen> with SingleTickerProviderStateMixin {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color lightGreen = Color(0xFFEAF5EE);

  late TabController _tabController;
  int _starRating = 5;
  String _feedbackType = 'suggestion';
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmitting = false;

  final List<Map<String, String>> _panchayatContacts = [
    {
      'name': 'श्रीमती सुनिता पाटील',
      'role': 'सरपंच (Sarpanch)',
      'phone': '+91 98220 12345',
      'hours': 'सकाळी १० ते दुपारी २',
    },
    {
      'name': 'श्री. राजेश देशमुख',
      'role': 'ग्रामसेवक (Gram Sevak)',
      'phone': '+91 98220 23456',
      'hours': 'सोमवार ते शनिवार',
    },
    {
      'name': 'श्री. प्रकाश कांबळे',
      'role': 'तलाठी (Talathi)',
      'phone': '+91 98220 34567',
      'hours': 'मंगळवार व गुरुवार',
    },
    {
      'name': 'श्री. विठ्ठल जाधव',
      'role': 'पाणी पुरवठा ऑपरेटर',
      'phone': '+91 98220 45678',
      'hours': '२४/७ आपत्कालीन संपर्क',
    },
    {
      'name': 'श्री. संजय शिंदे',
      'role': 'ग्रामपंचायत वायरमन / इलेक्ट्रिशियन',
      'phone': '+91 98220 56789',
      'hours': 'सकाळी ९ ते संध्याकाळी ६',
    },
    {
      'name': 'श्रीमती आशाताई भोसले',
      'role': 'अंगणवाडी मुख्य सेविका',
      'phone': '+91 98220 67890',
      'hours': 'सकाळी ९ ते दुपारी ३',
    },
  ];

  final List<Map<String, String>> _faqs = [
    {
      'q': 'तक्रार नोंदवल्यानंतर त्यावर कधी कारवाई होते?',
      'a': 'तक्रार नोंदवल्यास संबंधित विभागाच्या अधिकाऱ्याकडे २४ तासांच्या आत सोपवली जाते व साधारण २ ते ७ दिवसांत निवारण केले जाते.',
    },
    {
      'q': 'नमुना ८ आणि इतर दाखले कसे मिळतील?',
      'a': 'शासकीय सेवा विभागात जाऊन ऑनलाइन अर्ज करा. आवश्यक कागदपत्रे जोडा व ग्रामपंचायत मान्यतेनंतर थेट डिजिटल स्वाक्षरीत दाखला डाउनलोड करा.',
    },
    {
      'q': 'शासकीय योजनांसाठी अर्ज कसा करावा?',
      'a': 'योजना केंद्रामध्ये जाऊन योजनेची पात्रता व आवश्यक कागदपत्रे तपासा आणि दिलेल्या अधिकृत संकेतस्थळावरून किंवा ग्रामपंचायतीत अर्ज सादर करा.',
    },
    {
      'q': 'इंटरनेट नसल्यास तक्रार कशी नोंदवता येईल?',
      'a': 'इंटरनेट नसताना तक्रार मसुदा म्हणून जतन केली जाते आणि नेटवर्क उपलब्ध झाल्यावर आपोआप सिंक होते.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLanguage.instance.translate('कृपया आपला अभिप्राय किंवा सूचना लिहा.')),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final success = await CitizenApiService.instance.submitFeedback(
      feedbackType: _feedbackType,
      rating: _starRating,
      comment: comment,
      complaintId: widget.initialComplaintId,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      _commentController.clear();
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: const Icon(Icons.check_circle_rounded, color: darkGreen, size: 48),
          title: Text(AppLanguage.instance.translate('धन्यवाद!')),
          content: Text(
            AppLanguage.instance.translate(
              'आपला मौल्यवान अभिप्राय / सूचना ग्रामपंचायतीकडे यशस्वीरीत्या नोंदवला गेला आहे.',
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: darkGreen, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLanguage.instance.translate('ठीक आहे')),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLanguage.instance.translate('अभिप्राय नोंदवण्यात अडचण आली. कृपया पुन्हा प्रयत्न करा.')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('नागरिक सहभाग व अभिप्राय')),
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
          tabs: [
            Tab(text: AppLanguage.instance.translate('अभिप्राय / सूचना')),
            Tab(text: AppLanguage.instance.translate('संपर्क सूची')),
            Tab(text: AppLanguage.instance.translate('नेहमीचे प्रश्न')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFeedbackForm(),
          _buildDirectoryTab(),
          _buildFaqTab(),
        ],
      ),
    );
  }

  Widget _buildFeedbackForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F7A46), Color(0xFF1AA260)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(Icons.rate_review_rounded, color: Colors.white, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLanguage.instance.translate('गावाच्या विकासात आपले मत महत्त्वाचे'),
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppLanguage.instance.translate('ग्रामपंचायतीच्या सेवांचे मूल्यांकन करा किंवा सुधारणेसाठी सूचना नोंदवा.'),
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _sectionTitle('अभिप्राय प्रकार (Feedback Type)'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _typeChoiceChip('suggestion', 'गाव सुधारणा सूचना', Icons.lightbulb_outline),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _typeChoiceChip('service_rating', 'सेवा समाधान', Icons.thumb_up_alt_outlined),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle('समाधान रेटिंग (Overall Rating)'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final starNum = index + 1;
                return IconButton(
                  iconSize: 34,
                  icon: Icon(
                    starNum <= _starRating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: const Color(0xFFFFB300),
                  ),
                  onPressed: () => setState(() => _starRating = starNum),
                );
              }),
            ),
          ),
          const SizedBox(height: 20),
          _sectionTitle('आपली सूचना किंवा अभिप्राय तपशील (Comments)'),
          const SizedBox(height: 8),
          TextField(
            controller: _commentController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: AppLanguage.instance.translate('येथे आपले विचार किंवा सूचना सविस्तर मांडा...'),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: darkGreen, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: darkGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _isSubmitting ? null : _submitFeedback,
              icon: _isSubmitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.send_rounded, size: 20),
              label: Text(
                AppLanguage.instance.translate('अभिप्राय सादर करा (Submit Feedback)'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeChoiceChip(String id, String label, IconData icon) {
    final isSelected = _feedbackType == id;
    return InkWell(
      onTap: () => setState(() => _feedbackType = id),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? lightGreen : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? darkGreen : Colors.grey.shade300, width: isSelected ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? darkGreen : Colors.grey.shade700, size: 22),
            const SizedBox(height: 6),
            Text(
              AppLanguage.instance.translate(label),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? darkGreen : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDirectoryTab() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _panchayatContacts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final c = _panchayatContacts[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: lightGreen,
                child: const Icon(Icons.person, color: darkGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c['name']!,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    Text(
                      c['role']!,
                      style: const TextStyle(fontSize: 12, color: darkGreen, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'वेळ: ${c['hours']}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.phone_in_talk_rounded, color: darkGreen),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${c['name']}: ${c['phone']}')),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFaqTab() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _faqs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _faqs[index];
        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: ExpansionTile(
            title: Text(
              AppLanguage.instance.translate(item['q']!),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  AppLanguage.instance.translate(item['a']!),
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700, height: 1.4),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      AppLanguage.instance.translate(title),
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF263238)),
    );
  }
}
