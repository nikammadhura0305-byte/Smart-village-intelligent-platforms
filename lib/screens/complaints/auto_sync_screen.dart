import '../../app_ui.dart';
import '../../services/complaint_api_service.dart';
import '../../services/complaint_storage.dart';
import 'ai_processing_screen.dart';

class AutoSyncScreen extends StatefulWidget {
  final String category;
  final String location;
  final String description;

  const AutoSyncScreen({
    super.key,
    required this.category,
    required this.location,
    required this.description,
  });

  @override
  State<AutoSyncScreen> createState() => _AutoSyncScreenState();
}

class _AutoSyncScreenState extends State<AutoSyncScreen> {
  static const Color green = Color(0xFF218653);
  static const Color darkGreen = Color(0xFF145C3A);

  final bool _internetAvailable = true;
  bool _syncing = false;
  bool _synced = false;
  String? _syncMessage;

  Future<void> _startSync() async {
    if (_syncing || _synced) return;

    if (!_internetAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('इंटरनेट उपलब्ध झाल्यावर पुन्हा प्रयत्न करा.'),
        ),
      );
      return;
    }

    setState(() {
      _syncing = true;
      _syncMessage = 'सर्व्हरशी जोडणी करत आहे...';
    });

    try {
      // 1. Submit current complaint if present
      String? serverComplaintId;
      final desc = widget.description.trim();
      final cat = widget.category.trim();
      final fullText = desc.isNotEmpty ? desc : cat;

      if (fullText.isNotEmpty) {
        final res = await ComplaintApiService.instance.submitComplaint(
          complaintText: fullText,
          exactLocation: widget.location.trim().isNotEmpty ? widget.location.trim() : null,
        );
        serverComplaintId = (res['complaint_id'] ?? res['id'])?.toString();
      }

      // 2. Also sync any pending offline complaints from ComplaintStorage
      final batchSynced = await ComplaintStorage.syncPendingComplaints();

      if (!mounted) return;

      setState(() {
        _syncing = false;
        _synced = true;
        _syncMessage = serverComplaintId != null
            ? 'तक्रार यशस्वीरित्या सिंक झाली! तक्रार क्र.: $serverComplaintId'
            : '$batchSynced प्रलंबित तक्रारी यशस्वीरित्या सिंक झाल्या!';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_syncMessage ?? 'सिंक यशस्वी!'),
          backgroundColor: green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _syncing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('सिंक अयशस्वी: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _continueToAI() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AIProcessingScreen(
          category: widget.category,
          location: widget.location,
          description: widget.description,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F7F4),
      appBar: AppBar(
        title: const Text(
          'तक्रार ऑटो सिंक',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      height: 105,
                      width: 105,
                      decoration: BoxDecoration(
                        color: green.withValues(alpha: 0.10),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _synced
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_sync_rounded,
                        color: green,
                        size: 60,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    _synced
                        ? 'सिंक प्रक्रिया यशस्वी!'
                        : _syncing
                            ? 'तक्रार सिंक होत आहे...'
                            : 'ऑटो सिंक व्यवस्थापन',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: darkGreen,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _synced
                        ? (_syncMessage ?? 'आता AI विश्लेषणाच्या पुढील टप्प्यावर जा.')
                        : 'इंटरनेट कनेक्टिव्हिटी तपासा आणि तक्रार थेट सर्व्हरवर सिंक करा.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black54,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFDDE9E0),
                      ),
                    ),
                    child: Column(
                      children: [
                        _statusRow(
                          Icons.wifi_rounded,
                          'इंटरनेट स्थिती',
                          _internetAvailable ? 'उपलब्ध (Connected)' : 'अनुपलब्ध',
                          _internetAvailable ? green : Colors.red,
                        ),
                        const Divider(height: 24),
                        _statusRow(
                          Icons.cloud_queue_rounded,
                          'सर्व्हर स्थिती',
                          _synced
                              ? 'सिंक पूर्ण (Synced)'
                              : _syncing
                                  ? 'सिंक प्रगतीपथावर...'
                                  : 'प्रलंबित (Pending)',
                          _synced
                              ? green
                              : _syncing
                                  ? Colors.orange
                                  : Colors.grey.shade700,
                        ),
                        const Divider(height: 24),
                        _summary('प्रकार', widget.category),
                        _summary('ठिकाण', widget.location),
                        _summary('वर्णन', widget.description,
                            translateValue: false),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_syncing)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: LinearProgressIndicator(
                        color: green,
                        backgroundColor: Color(0xFFDDE9E0),
                        minHeight: 5,
                      ),
                    ),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _syncing || _synced ? null : _startSync,
                      icon: Icon(
                        _synced
                            ? Icons.check_circle
                            : Icons.cloud_upload_rounded,
                      ),
                      label: Text(
                        _synced
                            ? 'सिंक पूर्ण झाले'
                            : _syncing
                                ? 'सिंक होत आहे...'
                                : 'आता सिंक करा',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: green,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.green.shade200,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _synced ? _continueToAI : null,
                      icon: const Icon(Icons.psychology_alt_rounded),
                      label: const Text('पुढे जा — AI विश्लेषण'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: darkGreen,
                        side: const BorderSide(color: green),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('मागील स्क्रीनवर जा'),
                    style: TextButton.styleFrom(
                      foregroundColor: darkGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusRow(
    IconData icon,
    String title,
    String status,
    Color color,
  ) {
    return Row(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Flexible(
          child: Text(
            status,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summary(
    String title,
    String value, {
    bool translateValue = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              '$title:',
              style: const TextStyle(color: Colors.black54),
            ),
          ),
          Expanded(
            child: Text(
              value.trim().isEmpty ? 'माहिती उपलब्ध नाही' : value,
              translate: value.trim().isEmpty || translateValue,
              softWrap: true,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF26352B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
