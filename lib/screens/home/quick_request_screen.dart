import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/theme.dart';
import '../../models/chat_room.dart';
import '../../models/quick_request.dart';
import '../../services/location_service.dart';
import '../../services/quick_request_service.dart';
import '../../services/subscription_service.dart';
import '../chat_screen.dart';
import '../subscription/subscription_screen.dart';

/// A request (from Explore) to show the Quick Request tab on a given section.
/// [serial] changes on every tap so repeating the same tap still notifies.
class QuickRequestOpen {
  const QuickRequestOpen({
    required this.role,
    required this.innerTab,
    required this.serial,
  });

  final String role;
  final int innerTab;
  final int serial;
}

class QuickRequestScreen extends StatefulWidget {
  final String userRole;
  final int initialTab;
  final String? initialClassGrade;
  final String? initialSubject;
  final String? initialRequestId;

  /// True when shown as a nav bar tab: no back button, and lists leave room
  /// for the floating nav bar.
  final bool embedded;

  /// Lets the nav bar switch this panel to a section (Explore's button).
  final ValueListenable<QuickRequestOpen?>? openRequests;

  /// Opens the Account tab (for teacher verification).
  final VoidCallback? onOpenAccount;

  const QuickRequestScreen({
    super.key,
    required this.userRole,
    this.initialTab = 0,
    this.initialClassGrade,
    this.initialSubject,
    this.initialRequestId,
    this.embedded = false,
    this.openRequests,
    this.onOpenAccount,
  });

  @override
  State<QuickRequestScreen> createState() => _QuickRequestScreenState();
}

class _QuickRequestScreenState extends State<QuickRequestScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _subjects = [
    'Mathematics',
    'Science',
    'English',
    'History',
    'Physics',
    'Chemistry',
    'Biology',
    'Computer Science',
    'Economics',
    'Business Studies',
    'Geography',
    'Hindi',
    'Political Science',
    'Accountancy',
    'Baking Lessons',
    'Music Lessons',
  ];

  static const List<String> _grades = [
    'Pre-School',
    '1st Grade',
    '2nd Grade',
    '3rd Grade',
    '4th Grade',
    '5th Grade',
    '6th Grade',
    '7th Grade',
    '8th Grade',
    '9th Grade',
    '10th Grade',
    '11th Grade',
    '12th Grade',
    'BA',
    'B.COM',
    'B.Sc',
    'Other',
  ];

  final QuickRequestService _service = QuickRequestService();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _minBudgetController = TextEditingController();
  final TextEditingController _maxBudgetController = TextEditingController();
  final TextEditingController _timingController = TextEditingController();
  final TextEditingController _locationLabelController = TextEditingController();
  final TextEditingController _customSubjectController = TextEditingController();
  late final TabController _tabController;

  final Set<String> _selectedSubjects = <String>{};
  List<QuickRequest> _myRequests = <QuickRequest>[];
  List<QuickRequestLead> _leads = <QuickRequestLead>[];
  List<QuickRequestAlert> _alerts = <QuickRequestAlert>[];
  Position? _position;
  String? _userId;
  String? _userName;
  String? _classGrade;
  String? _filterClassGrade;
  String? _filterSubject;
  String _genderPreference = 'any';
  double _radiusKm = 10;
  bool _budgetFlexible = true;
  bool _loading = true;
  bool _submitting = false;
  bool _gettingLocation = false;
  bool _needsVerification = false;
  String? _error;
  String? _highlightRequestId;

  bool get _isTeacher => widget.userRole == 'teacher';
  int get _tabCount => _isTeacher ? 2 : 3;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _tabCount,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, _tabCount - 1).toInt(),
    );
    _highlightRequestId = widget.initialRequestId;
    _filterClassGrade = widget.initialClassGrade;
    _filterSubject = widget.initialSubject;
    widget.openRequests?.addListener(_onOpenRequest);
    _loadData();
  }

  void _onOpenRequest() {
    final request = widget.openRequests?.value;
    if (request == null || !mounted) return;
    _tabController.animateTo(request.innerTab.clamp(0, _tabCount - 1).toInt());
    _loadData(showLoading: false);
  }

  /// Extra space under scrolling lists so the floating nav bar never covers
  /// the last item.
  EdgeInsets _listPadding(double value) => EdgeInsets.fromLTRB(
        value,
        value,
        value,
        value + (widget.embedded ? 96 : 0),
      );

  @override
  void dispose() {
    widget.openRequests?.removeListener(_onOpenRequest);
    _tabController.dispose();
    _minBudgetController.dispose();
    _maxBudgetController.dispose();
    _timingController.dispose();
    _locationLabelController.dispose();
    _customSubjectController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool showLoading = true}) async {
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      _userId = prefs.getString('user_id');
      _userName = prefs.getString('user_name') ?? 'FindMyTutor member';

      if (_isTeacher) {
        try {
          _leads = await _service.getMatchingRequests(
            classGrade: _filterClassGrade,
            subject: _filterSubject,
          );
          _needsVerification = false;
          _error = null;
        } on QuickRequestApiException catch (error) {
          _leads = <QuickRequestLead>[];
          _needsVerification = error.statusCode == 403;
          _error = _needsVerification ? null : error.message;
        }
      } else {
        _myRequests = await _service.getMyRequests();
        _error = null;
      }

      try {
        _alerts = await _service.getAlerts();
      } catch (_) {
        // Request and lead views remain available if the alert list is offline.
      }
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _gettingLocation = true);
    final position = await LocationService.getFreshLocation();
    if (!mounted) return;
    setState(() {
      _position = position;
      _gettingLocation = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(position == null
            ? 'Could not get current location. Your saved profile location will be used.'
            : 'Current location selected for this request.'),
      ),
    );
  }

  void _addCustomSubject() {
    final value = _customSubjectController.text.trim();
    if (value.isEmpty) return;
    if (_selectedSubjects.length >= 10 && !_selectedSubjects.contains(value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can choose up to 10 subjects.')),
      );
      return;
    }
    setState(() {
      _selectedSubjects.add(value);
      _customSubjectController.clear();
    });
  }

  Future<void> _submitRequest() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSubjects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose at least one subject.')),
      );
      return;
    }
    if (_classGrade == null || _classGrade!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a class or grade.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final body = <String, dynamic>{
        'subjects': _selectedSubjects.toList(),
        'classGrade': _classGrade,
        'budgetFlexible': _budgetFlexible,
        'genderPreference': _genderPreference,
        'timings': _timingController.text.trim().isEmpty
            ? <String>[]
            : <String>[_timingController.text.trim()],
        'locationLabel': _locationLabelController.text.trim(),
        'radiusKm': _radiusKm.round(),
      };
      if (!_budgetFlexible) {
        if (_minBudgetController.text.trim().isNotEmpty) {
          body['minBudget'] = num.parse(_minBudgetController.text.trim());
        }
        if (_maxBudgetController.text.trim().isNotEmpty) {
          body['maxBudget'] = num.parse(_maxBudgetController.text.trim());
        }
      }
      if (_position != null) {
        body['latitude'] = _position!.latitude;
        body['longitude'] = _position!.longitude;
      }

      await _service.createRequest(body);
      await _loadData(showLoading: false);
      if (!mounted) return;
      _tabController.animateTo(0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your request is live and matching tutors have been notified.')),
      );
      setState(() {
        _selectedSubjects.clear();
        _classGrade = null;
        _budgetFlexible = true;
        _minBudgetController.clear();
        _maxBudgetController.clear();
        _timingController.clear();
      });
      _formKey.currentState?.reset();
    } on QuickRequestApiException catch (error) {
      _showMessage(error.message, isError: true);
    } catch (error) {
      _showMessage('Could not post the request: $error', isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _validateBudget(String? value) {
    if (_budgetFlexible) return null;
    final minText = _minBudgetController.text.trim();
    final maxText = _maxBudgetController.text.trim();
    if (minText.isEmpty && maxText.isEmpty) {
      return 'Enter a fee or choose flexible budget';
    }
    if (value != null && value.trim().isNotEmpty && num.tryParse(value.trim()) == null) {
      return 'Enter a valid amount';
    }
    final min = num.tryParse(minText);
    final max = num.tryParse(maxText);
    if (min != null && max != null && min > max) {
      return 'Minimum must be less than maximum';
    }
    return null;
  }

  Future<void> _respondToLead(QuickRequestLead lead) async {
    // The dialog owns its text controller. Disposing it here, right after
    // the dialog pops, killed it while the TextField was still animating out
    // and caused the red '_dependents.isEmpty' error screen.
    final message = await showDialog<String>(
      context: context,
      builder: (_) => const _InterestDialog(),
    );
    if (message == null || !mounted) return;

    try {
      await _service.respond(
        requestId: lead.request.id,
        action: 'interested',
        message: message,
      );
      await _loadData(showLoading: false);
      _showMessage('Your interest was sent to the parent.');
    } on QuickRequestApiException catch (error) {
      _showMessage(error.message, isError: true);
    }
  }

  Future<void> _declineLead(QuickRequestLead lead) async {
    try {
      await _service.respond(requestId: lead.request.id, action: 'declined');
      await _loadData(showLoading: false);
      _showMessage('Request dismissed.');
    } on QuickRequestApiException catch (error) {
      _showMessage(error.message, isError: true);
    }
  }

  Future<void> _clearLeadFilters() async {
    setState(() {
      _filterClassGrade = null;
      _filterSubject = null;
    });
    await _loadData();
  }

  Future<void> _startTeacherChat(QuickRequestLead lead) async {
    try {
      final chat = await _service.startChat(lead.request.id);
      await _openChat(chat);
      await _loadData(showLoading: false);
    } on QuickRequestApiException catch (error) {
      if (error.statusCode == 403) {
        await _openSubscription();
      } else {
        _showMessage(error.message, isError: true);
        if (error.statusCode == 409) await _loadData(showLoading: false);
      }
    }
  }

  Future<void> _acceptTeacher(QuickRequest request, QuickRequestInterest interest) async {
    final teacherId = interest.teacher['_id']?.toString() ?? '';
    if (teacherId.isEmpty) {
      _showMessage('Teacher details are unavailable.', isError: true);
      return;
    }
    // Chatting is a Premium feature: say so before opening the chat.
    final isPremium = await SubscriptionService().isPremiumUser();
    if (!mounted) return;
    if (!isPremium) {
      await _showPremiumRequired();
      return;
    }
    try {
      final chat = await _service.acceptTeacher(
        requestId: request.id,
        teacherId: teacherId,
      );
      await _openChat(chat);
      await _loadData(showLoading: false);
    } on QuickRequestApiException catch (error) {
      if (error.statusCode == 403) {
        await _showPremiumRequired();
      } else {
        _showMessage(error.message, isError: true);
      }
    }
  }

  /// Explains that chatting needs Premium, then offers the subscription page.
  Future<void> _showPremiumRequired() async {
    final upgrade = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.lock_outline_rounded,
            color: AppTheme.primaryColor, size: 32),
        title: const Text('Premium needed to chat'),
        content: const Text(
          'This tutor is ready to talk. Get Premium to open the chat and message them directly.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Maybe later'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Get Premium'),
          ),
        ],
      ),
    );
    if (upgrade == true) await _openSubscription();
  }

  Future<void> _openChat(ChatRoom chat) async {
    if (_userId == null || !mounted) return;
    final otherUser = chat.getOtherParticipant(_userId!) ??
        ChatUser(id: '', name: 'Tutor', email: '', role: 'teacher');
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          chatId: chat.id,
          currentUserId: _userId!,
          currentUserName: _userName ?? 'FindMyTutor member',
          otherUser: otherUser,
        ),
      ),
    );
  }

  Future<void> _closeRequest(QuickRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Close this request?'),
        content: const Text('Tutors will no longer see it as an open lead.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep open'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Close request'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.closeRequest(request.id);
      await _loadData(showLoading: false);
      _showMessage('Request closed.');
    } on QuickRequestApiException catch (error) {
      _showMessage(error.message, isError: true);
    }
  }

  Future<void> _openSubscription() async {
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.errorColor : null,
      ),
    );
  }

  Future<void> _openAlert(QuickRequestAlert alert) async {
    try {
      await _service.markAlertRead(alert.id);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _highlightRequestId = alert.requestId;
      if (_isTeacher && alert.type == 'new_request') {
        _filterClassGrade = alert.classGrade;
        _filterSubject = alert.subject;
      }
    });
    _tabController.animateTo(0);
    if (alert.type == 'teacher_interested') {
      _showMessage('${alert.actorName} is interested in your request.');
    } else {
      _showMessage('Open nearby requests to view this lead.');
    }
    await _loadData(showLoading: false);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _isTeacher
        ? const [Tab(text: 'Nearby requests'), Tab(text: 'Alerts')]
        : const [
            Tab(text: 'My requests'),
            Tab(text: 'Post request'),
            Tab(text: 'Alerts'),
          ];
    final unread = _alerts.where((alert) => alert.readAt == null).length;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tabLabels = <Widget>[
      ...tabs.take(tabs.length - 1),
      Tab(text: unread == 0 ? 'Alerts' : 'Alerts ($unread)'),
    ];
    // Same header as Messages and My Profile: plain theme title on the page
    // background with a primary-colored action on the right.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                    widget.embedded ? 20 : 8, 20, 20, 12),
                child: Row(
                  children: [
                    if (!widget.embedded) const BackButton(),
                    Expanded(
                      child: Text(
                        'Quick Requests',
                        style: Theme.of(context).textTheme.displayMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      icon: const Icon(Icons.refresh),
                      onPressed: () => _loadData(),
                      color: AppTheme.primaryColor,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TabBar(
                    controller: _tabController,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    labelColor: AppTheme.primaryColor,
                    unselectedLabelColor: isDark
                        ? AppTheme.darkTextSecondary
                        : AppTheme.textSecondary,
                    labelStyle: Theme.of(context).textTheme.titleSmall,
                    unselectedLabelStyle:
                        Theme.of(context).textTheme.titleSmall,
                    splashBorderRadius: BorderRadius.circular(12),
                    tabs: tabLabels,
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: _isTeacher
                      ? [_buildTeacherFeed(), _buildAlerts()]
                      : [_buildMyRequests(), _buildRequestForm(), _buildAlerts()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequestForm() {
    if (_loading && _myRequests.isEmpty && _userId == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Form(
      key: _formKey,
      child: ListView(
        padding: _listPadding(18),
        children: [
          _sectionIntro(
            'Tell tutors what you need',
            'We’ll notify verified tutors nearby who match your request.',
            Icons.campaign_outlined,
          ),
          const SizedBox(height: 18),
          _fieldLabel('Subjects'),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: _subjects.map((subject) {
              final selected = _selectedSubjects.contains(subject);
              return FilterChip(
                label: Text(subject),
                selected: selected,
                onSelected: (value) {
                  setState(() {
                    if (value && _selectedSubjects.length < 10) {
                      _selectedSubjects.add(subject);
                    } else {
                      _selectedSubjects.remove(subject);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customSubjectController,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Add another subject',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _addCustomSubject(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Add subject',
                onPressed: _addCustomSubject,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (_selectedSubjects.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: _selectedSubjects
                  .where((subject) => !_subjects.contains(subject))
                  .map((subject) => InputChip(
                        label: Text(subject),
                        onDeleted: () => setState(() => _selectedSubjects.remove(subject)),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 18),
          _fieldLabel('Class or grade'),
          DropdownButtonFormField<String>(
            value: _classGrade,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Select a class or grade',
            ),
            items: _grades
                .map((grade) => DropdownMenuItem(value: grade, child: Text(grade)))
                .toList(),
            onChanged: (value) => setState(() => _classGrade = value),
            validator: (value) => value == null ? 'Choose a class or grade' : null,
          ),
          const SizedBox(height: 10),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('I’m flexible on budget'),
            subtitle: const Text('Let tutors share their fee range'),
            value: _budgetFlexible,
            onChanged: (value) => setState(() => _budgetFlexible = value),
          ),
          if (!_budgetFlexible) ...[
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _minBudgetController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: const InputDecoration(
                      labelText: 'Minimum fee (₹)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateBudget,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _maxBudgetController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: const InputDecoration(
                      labelText: 'Maximum fee (₹)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateBudget,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          _fieldLabel('Teacher gender preference'),
          DropdownButtonFormField<String>(
            value: _genderPreference,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'any', child: Text('Any')),
              DropdownMenuItem(value: 'male', child: Text('Male')),
              DropdownMenuItem(value: 'female', child: Text('Female')),
            ],
            onChanged: (value) => setState(() => _genderPreference = value ?? 'any'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _timingController,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Suitable timings',
              hintText: 'For example, weekdays 5–7 PM',
              helperText: 'Tutors will see your preferred times when they review the request.',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.schedule_rounded),
            ),
          ),
          const SizedBox(height: 18),
          _fieldLabel('Location and search radius'),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_position == null
                            ? 'Use your current location or saved profile location'
                            : 'Current location selected'),
                      ),
                      TextButton(
                        onPressed: _gettingLocation ? null : _useCurrentLocation,
                        child: _gettingLocation
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Use current'),
                      ),
                    ],
                  ),
                  TextField(
                    controller: _locationLabelController,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 160,
                    decoration: const InputDecoration(
                      labelText: 'Area name (optional)',
                      hintText: 'For example, Naharlagun',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(child: Text('Search radius')),
                      Text('${_radiusKm.round()} km', style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                  Slider(
                    value: _radiusKm,
                    min: 1,
                    max: 100,
                    divisions: 99,
                    label: '${_radiusKm.round()} km',
                    onChanged: (value) => setState(() => _radiusKm = value),
                  ),
                  Text(
                    'Your exact coordinates are used for matching and are not shown to tutors.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _submitting ? null : _submitRequest,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(_submitting ? 'Posting request…' : 'Post Quick Request'),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
          ),
          const SizedBox(height: 12),
          Text(
            'Your request stays active for up to 14 days. You can close it any time.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildMyRequests() {
    if (_loading && _myRequests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _myRequests.isEmpty) return _errorView(_error!);
    if (_myRequests.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadData(showLoading: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _listPadding(24),
          children: [
            const SizedBox(height: 70),
            Icon(Icons.post_add_rounded, size: 58, color: AppTheme.primaryColor.withOpacity(.6)),
            const SizedBox(height: 16),
            const Text('No requests yet', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text('Post one tuition requirement and nearby tutors can respond.', textAlign: TextAlign.center),
            const SizedBox(height: 18),
            Center(
              child: FilledButton.icon(
                onPressed: () => _tabController.animateTo(1),
                icon: const Icon(Icons.add),
                label: const Text('Post a request'),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _loadData(showLoading: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _listPadding(14),
        itemCount: _myRequests.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _parentRequestCard(_myRequests[index]),
      ),
    );
  }

  Widget _parentRequestCard(QuickRequest request) {
    final highlighted = request.id == _highlightRequestId;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: highlighted ? AppTheme.primaryColor : Colors.transparent,
          width: highlighted ? 1.5 : 0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${request.classGrade} · ${request.subjects.join(', ')}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                _statusChip(request.status),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _detailChip(Icons.currency_rupee_rounded, request.budgetLabel),
                _detailChip(Icons.location_on_outlined, request.locationLabel.isEmpty ? '${request.radiusKm.round()} km radius' : '${request.locationLabel} · ${request.radiusKm.round()} km'),
                if (request.timings.isNotEmpty) _detailChip(Icons.schedule_rounded, request.timings.join(', ')),
              ],
            ),
            const SizedBox(height: 10),
            if (request.interestedTeachers.isEmpty)
              Text('No tutors have responded yet.', style: Theme.of(context).textTheme.bodySmall)
            else ...[
              Text(
                '${request.interestedTeachers.length} tutor${request.interestedTeachers.length == 1 ? '' : 's'} interested',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              ...request.interestedTeachers.map((interest) => _teacherInterestCard(request, interest)),
            ],
            if (request.status == 'open' || request.status == 'matched')
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _closeRequest(request),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Close request'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _teacherInterestCard(QuickRequest request, QuickRequestInterest interest) {
    final teacher = interest.teacher;
    final teacherId = teacher['_id']?.toString() ?? '';
    final profile = teacher['teacherProfile'] is Map
        ? Map<String, dynamic>.from(teacher['teacherProfile'] as Map)
        : const <String, dynamic>{};
    final subjects = (profile['subjects'] as List? ?? const []).map((value) => value.toString()).take(3).join(', ');
    final name = teacher['name']?.toString() ?? 'Interested tutor';
    final alreadyMatched = request.status == 'matched' && request.matchedTeacherId == teacherId;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (subjects.isNotEmpty) Text(subjects, style: Theme.of(context).textTheme.bodySmall),
          if (profile['qualifications'] != null && profile['qualifications'].toString().isNotEmpty)
            Text(profile['qualifications'].toString(), style: Theme.of(context).textTheme.bodySmall),
          if (interest.message.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('“${interest.message}”'),
          ],
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: teacherId.isEmpty ? null : () => _acceptTeacher(request, interest),
              icon: Icon(alreadyMatched ? Icons.chat_bubble_outline : Icons.check_circle_outline),
              label: Text(alreadyMatched ? 'Open chat' : 'Message tutor'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherFeed() {
    if (_needsVerification) {
      return _verificationRequired();
    }
    if (_loading && _leads.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_error != null && _leads.isEmpty) return _errorView(_error!);
    if (_leads.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadData(showLoading: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _listPadding(24),
          children: [
            const SizedBox(height: 75),
            Icon(Icons.search_rounded, size: 58, color: AppTheme.primaryColor.withOpacity(.6)),
            const SizedBox(height: 16),
            const Text('No matching requests nearby', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text('We’ll show requests here when they match your verified profile.', textAlign: TextAlign.center),
            if (_filterClassGrade != null || _filterSubject != null) ...[
              const SizedBox(height: 14),
              Center(
                child: TextButton.icon(
                  onPressed: _clearLeadFilters,
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: const Text('Clear notification filter'),
                ),
              ),
            ],
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _loadData(showLoading: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _listPadding(14),
        children: [
          if (_filterClassGrade != null || _filterSubject != null)
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.filter_alt_outlined, size: 18),
                label: Text([
                  if (_filterClassGrade != null) _filterClassGrade!,
                  if (_filterSubject != null) _filterSubject!,
                ].join(' · ')),
                onDeleted: _clearLeadFilters,
              ),
            ),
          ..._leads.map(_leadCard),
        ],
      ),
    );
  }

  Widget _leadCard(QuickRequestLead lead) {
    final request = lead.request;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${request.classGrade} · ${request.subjects.join(', ')}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                if (lead.readAt == null)
                  Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(color: AppTheme.primaryColor, shape: BoxShape.circle),
                  ),
              ],
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _detailChip(Icons.currency_rupee_rounded, request.budgetLabel),
                if (lead.distanceKm != null) _detailChip(Icons.near_me_outlined, '${lead.distanceKm!.toStringAsFixed(1)} km away'),
                if (request.locationLabel.isNotEmpty) _detailChip(Icons.location_on_outlined, request.locationLabel),
                if (request.timings.isNotEmpty) _detailChip(Icons.schedule_rounded, request.timings.join(', ')),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: lead.responseStatus == 'interested' ? null : () => _respondToLead(lead),
                    icon: const Icon(Icons.waving_hand_outlined),
                    label: Text(lead.responseStatus == 'interested' ? 'Interest sent' : 'I’m interested'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _startTeacherChat(lead),
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                    label: const Text('Message parent'),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _declineLead(lead),
                child: const Text('Not for me'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlerts() {
    if (_loading && _alerts.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_alerts.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadData(showLoading: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _listPadding(24),
          children: const [
            SizedBox(height: 90),
            Icon(Icons.notifications_none_rounded, size: 56, color: Colors.grey),
            SizedBox(height: 14),
            Text('You’re all caught up', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            SizedBox(height: 6),
            Text('Quick Request updates will appear here.', textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _loadData(showLoading: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _listPadding(12),
        itemCount: _alerts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final alert = _alerts[index];
          final isInterest = alert.type == 'teacher_interested';
          final title = isInterest
              ? '${alert.actorName} is interested'
              : 'New nearby tuition request';
          final description = isInterest
              ? 'Open your request to review the tutor and start a chat.'
              : '${alert.classGrade ?? 'A student'} · ${alert.subject ?? 'New lead'}';
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppTheme.primaryColor.withOpacity(.1),
                child: Icon(isInterest ? Icons.person_add_alt_1 : Icons.campaign_outlined, color: AppTheme.primaryColor),
              ),
              title: Text(title, style: TextStyle(fontWeight: alert.readAt == null ? FontWeight.w700 : FontWeight.w500)),
              subtitle: Text(description),
              trailing: alert.readAt == null ? const Icon(Icons.circle, size: 9, color: AppTheme.primaryColor) : const Icon(Icons.chevron_right),
              onTap: () => _openAlert(alert),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionIntro(String title, String subtitle, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.primaryColor.withOpacity(.13),
            child: Icon(icon, color: AppTheme.primaryColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 3),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      );

  Widget _detailChip(IconData icon, String text) => Chip(
        avatar: Icon(icon, size: 16),
        label: Text(text, overflow: TextOverflow.ellipsis),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      );

  Widget _statusChip(String status) {
    final color = switch (status) {
      'matched' => AppTheme.successColor,
      'closed' || 'expired' => AppTheme.textSecondary,
      _ => AppTheme.primaryColor,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
      child: Text(
        status[0].toUpperCase() + status.substring(1),
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  /// Shown to teachers who aren't verified yet: what they're missing, how the
  /// feed works once verified, and a direct way to the Account tab.
  Widget _verificationRequired() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.textSecondary;
    Widget step(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: AppTheme.primaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: TextStyle(color: secondary, height: 1.35)),
              ),
            ],
          ),
        );

    return RefreshIndicator(
      onRefresh: () => _loadData(showLoading: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _listPadding(20),
        children: [
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.verified_user_rounded,
                  size: 42, color: AppTheme.primaryColor),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Get verified to see requests',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Students nearby post what they need here. Only verified teachers can see and reply to them.',
            textAlign: TextAlign.center,
            style: TextStyle(color: secondary, height: 1.4),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.black.withOpacity(0.06),
              ),
            ),
            child: Column(
              children: [
                step(Icons.badge_outlined,
                    'Finish teacher verification from your Account.'),
                step(Icons.campaign_outlined,
                    'You\'ll be alerted when a student near you posts a matching request.'),
                step(Icons.chat_bubble_outline_rounded,
                    'Send interest or message the parent straight away.'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (widget.onOpenAccount != null)
            FilledButton.icon(
              onPressed: widget.onOpenAccount,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Go to Account to verify'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _loadData(),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Already verified? Check again'),
          ),
        ],
      ),
    );
  }

  Widget _errorView(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _loadData(),
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
}

/// "Express interest" dialog. It owns its text controller so the controller
/// lives exactly as long as the TextField, including the close animation.
class _InterestDialog extends StatefulWidget {
  const _InterestDialog();

  @override
  State<_InterestDialog> createState() => _InterestDialogState();
}

class _InterestDialogState extends State<_InterestDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Express interest'),
      content: TextField(
        controller: _controller,
        maxLength: 500,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Add a short message for the parent (optional)',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Send interest'),
        ),
      ],
    );
  }
}
