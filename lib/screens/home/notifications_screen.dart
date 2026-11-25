
import '../../app_ui.dart';
import '../../language/app_language.dart';
import '../../services/notification_api_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const green = Color(0xFF218653);
  static const darkGreen = Color(0xFF145C3A);

  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data =
          await NotificationApiService.instance.getNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguage.instance,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF3F7F4),
          appBar: AppBar(
            backgroundColor: darkGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              AppLanguage.instance.translate('सूचना'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              IconButton(
                tooltip: AppLanguage.instance.translate('Refresh'),
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadNotifications,
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _loadNotifications,
            child: _buildBody(),
          ),
        );
      },
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: green));
    }
    if (_error != null && _notifications.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.orange),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadNotifications,
                child: Text(AppLanguage.instance.translate('Refresh')),
              ),
            ],
          ),
        ),
      );
    }

    final hasRealNotifications = _notifications.isNotEmpty;

    final defaultCards = [
      (
        title: AppLanguage.instance.translate('ग्रामसक्षममध्ये स्वागत!'),
        message: AppLanguage.instance.translate(
          'गावातील समस्या नोंदवण्यासाठी समस्या नोंदवा हा पर्याय वापरा.',
        ),
        date: AppLanguage.instance.translate('माहिती'),
        icon: Icons.waving_hand_rounded,
        color: const Color(0xFF218653),
      ),
      (
        title: AppLanguage.instance.translate('तक्रारींचे अपडेट'),
        message: AppLanguage.instance.translate(
          'तक्रार सबमिट केल्यानंतर स्थिती पाहण्यासाठी माझ्या तक्रारी उघडा.',
        ),
        date: AppLanguage.instance.translate('माहिती'),
        icon: Icons.assignment_rounded,
        color: const Color(0xFF2376C9),
      ),
      (
        title: AppLanguage.instance.translate('ग्रामपंचायत सेवा'),
        message: AppLanguage.instance.translate(
          'सेवेसंबंधी अद्ययावत माहितीसाठी ग्रामपंचायत कार्यालयाशी संपर्क साधा.',
        ),
        date: AppLanguage.instance.translate('माहिती'),
        icon: Icons.account_balance_rounded,
        color: const Color(0xFFE28A2B),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (hasRealNotifications)
          ..._notifications.map((item) {
            final type = item['notification_type']?.toString() ?? 'SYSTEM';
            final msg = item['message']?.toString() ?? '';
            final date = _formatDate(item['created_at']?.toString());
            final complaintId = item['complaint_id'];

            return _buildNotificationCard(
              title: complaintId != null
                  ? '${AppLanguage.instance.translate('तक्रार')} #$complaintId'
                  : AppLanguage.instance.translate('प्रणाली सूचना'),
              message: msg,
              date: date,
              icon: type.contains('ASSIGN')
                  ? Icons.engineering_rounded
                  : (type.contains('RESOLVE')
                      ? Icons.check_circle_rounded
                      : Icons.campaign_rounded),
              color: type.contains('RESOLVE')
                  ? green
                  : const Color(0xFF2376C9),
            );
          })
        else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              AppLanguage.instance.translate('नवीन सूचना'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: darkGreen,
              ),
            ),
          ),
          ...defaultCards.map(
            (c) => _buildNotificationCard(
              title: c.title,
              message: c.message,
              date: c.date,
              icon: c.icon,
              color: c.color,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNotificationCard({
    required String title,
    required String message,
    required String date,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDFE9E2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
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
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F3D2E),
                        ),
                      ),
                    ),
                    if (date.isNotEmpty)
                      Text(
                        date,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade800,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
