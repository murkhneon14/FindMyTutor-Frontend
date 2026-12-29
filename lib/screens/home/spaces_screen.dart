import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/api.dart';
import '../../config/features.dart';
import '../../services/boost_service.dart';
import '../../services/app_cache.dart';
import '../../services/apple_purchase_service.dart';
import '../../services/moderation_service.dart';
import '../../widgets/user_safety_menu.dart';
import '../../services/portfolio_pass_service.dart';
import '../subscription/subscription_screen.dart';

/// A personal, locally editable profile space. The visual language intentionally
/// feels like a tiny nostalgic desktop rather than another profile form.
class SpacesScreen extends StatefulWidget {
  const SpacesScreen({
    super.key,
    this.onOpenMessages,
    this.onEditingChanged,
    this.publicSpace,
  });

  final VoidCallback? onOpenMessages;
  final ValueChanged<bool>? onEditingChanged;
  final Map<String, dynamic>? publicSpace;

  @override
  State<SpacesScreen> createState() => _SpacesScreenState();
}

class _SpacesScreenState extends State<SpacesScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const _storageKey = 'personal_space_v1';
  static const _defaultBackgroundAsset =
      'assets/images/spaces_bliss_background.jpeg';
  static const _palettes = <List<Color>>[
    [Color(0xFF9DC7FF), Color(0xFF76C8D3), Color(0xFF397E45)],
    [Color(0xFFF5B7D2), Color(0xFFC7A6FF), Color(0xFF573D83)],
    [Color(0xFFFFD590), Color(0xFFFFA77F), Color(0xFF773C48)],
    [Color(0xFFB5E7A0), Color(0xFF65C8C8), Color(0xFF244F5E)],
    [Color(0xFFE7D9B7), Color(0xFFB6A7C5), Color(0xFF393546)],
  ];

  String _name = 'Your name';
  String _handle = '@yourspace';
  String _intro = 'welcome to my little corner ✿';
  String _role = 'student';
  String _website = '';
  String _social = '';
  String _playlistUrl = '';
  String _avatarPath = '';
  String _backgroundPath = '';
  double _backgroundBlur = 0;
  String _font = 'Rounded';
  String _template = 'Sky Garden';
  String _profileCardStyle = 'desktop';
  String _boardTab = 'ABOUT ME';
  final List<String> _boardPhotos = ['', '', ''];
  String? _selectedCanvasItemId;
  final Map<int, Offset> _elementPointers = {};
  final Map<String, (double, double, double, double)> _pinchStarts = {};
  int _palette = 0;
  int _playerStyle = 1;
  bool _editing = false;
  bool _browseSpaces = true;
  bool _loadingCommunitySpaces = true;
  bool _communitySpacesLoadFailed = false;
  String _communityFilter = 'All';
  final List<Map<String, dynamic>> _communitySpaces = [];
  bool _animated = true;
  bool _isPublished = true;
  bool _savingPublication = false;
  bool _portfolioPassActive = false;
  bool _developerPassBypass = false;
  PortfolioPassService? _portfolioPassServiceInstance;
  PortfolioPassService get _portfolioPassService =>
      _portfolioPassServiceInstance ??= PortfolioPassService();
  bool _loading = true;
  final List<_SpaceBlock> _blocks = [];

  List<Color> get _colors => _palettes[_palette.clamp(0, _palettes.length - 1)];
  bool get _isPublicSpaceView => widget.publicSpace != null;
  bool get _hasPortfolioAccess => _portfolioPassActive || _developerPassBypass;

  @override
  void initState() {
    super.initState();
    if (_isPublicSpaceView) {
      _hydratePublicSpace(widget.publicSpace!);
      _loading = false;
      _browseSpaces = false;
    } else {
      _loadSpace();
      _loadCommunitySpaces(useCache: true);
    }
  }

  @override
  void dispose() {
    _portfolioPassServiceInstance?.dispose();
    super.dispose();
  }

  Future<void> _loadCommunitySpaces({bool useCache = false}) async {
    if (mounted && !_loadingCommunitySpaces) {
      setState(() {
        _loadingCommunitySpaces = true;
        _communitySpacesLoadFailed = false;
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentUserId = prefs.getString('user_id');
      final published = await _fetchPublishedSpaces(
        currentUserId,
        useCache: useCache,
      );
      final blocked = await ModerationService.instance.cachedBlockedIds();
      if (!mounted) return;
      setState(() {
        _communitySpaces
          ..clear()
          ..addAll(published.where((space) => !blocked.contains(space['_id'])));
        _loadingCommunitySpaces = false;
        _communitySpacesLoadFailed = false;
      });
    } catch (error) {
      debugPrint('Community Spaces load failed: $error');
      if (mounted) {
        setState(() {
          _loadingCommunitySpaces = false;
          _communitySpacesLoadFailed = true;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchPublishedSpaces(
    String? currentUserId, {
    bool useCache = false,
  }) async {
    try {
      // The first load reuses the list preloaded during splash; refreshes
      // (pull to refresh, retry) always ask the server.
      final response = await AppCache.instance.get(
        '${ApiConfig.spacesPublic}?page=1&limit=30',
        force: !useCache,
      );
      if (response.statusCode != 200) {
        throw HttpException(
          'Published Spaces request failed (${response.statusCode})',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['spaces'] is! List) {
        throw const FormatException('Published Spaces response is invalid');
      }
      final rows = decoded['spaces'] as List<dynamic>;
      return rows
          .whereType<Map>()
          .map((entry) {
            final space = Map<String, dynamic>.from(entry);
            final rawUserId = space['userId'];
            final id = rawUserId is Map
                ? (rawUserId['_id'] ?? rawUserId['id'])?.toString()
                : rawUserId?.toString();
            if (id == null || id.isEmpty || id == currentUserId) return null;
            final roleRaw = (space['role'] ?? '').toString().toLowerCase();
            final role = roleRaw == 'teacher' ? 'Tutor' : 'Student';
            final name = (space['name'] ?? 'Learner').toString();
            final intro = (space['intro'] ?? '').toString().trim();
            final avatar = (space['avatarPath'] ?? '').toString();
            final bg = (space['backgroundPath'] ?? '').toString();
            return {
              ...space,
              '_id': id,
              'displayName': name,
              'spaceSubtitle': intro.isNotEmpty
                  ? intro
                  : (space['handle']?.toString().isNotEmpty == true
                        ? space['handle'].toString()
                        : '$role · FindMyTutor'),
              'spaceRole': role,
              'spaceImage': avatar.isNotEmpty ? avatar : bg,
            };
          })
          .whereType<Map<String, dynamic>>()
          .toList();
    } catch (error) {
      debugPrint('Could not load published Spaces: $error');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchCommunityProfiles(
    String endpoint,
    String token,
    String role,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200 || response.body.trim().startsWith('<')) {
        return [];
      }
      final decoded = jsonDecode(response.body);
      final List<dynamic> rows = decoded is List
          ? decoded
          : decoded is Map
          ? (decoded['teachers'] ??
                    decoded['students'] ??
                    decoded['profiles'] ??
                    [])
                as List<dynamic>
          : <dynamic>[];
      return rows.whereType<Map>().map((entry) {
        final profile = Map<String, dynamic>.from(entry);
        final user = profile['userId'] is Map
            ? Map<String, dynamic>.from(profile['userId'] as Map)
            : profile;
        final id = user['_id'] ?? profile['userId'] ?? profile['_id'];
        final name = (user['name'] ?? profile['name'] ?? 'Learner').toString();
        final bio =
            (profile['bio'] ?? profile['about'] ?? profile['description'] ?? '')
                .toString();
        final subjects = profile['subjects'] ?? profile['subject'];
        final subtitle = bio.trim().isNotEmpty
            ? bio.trim()
            : subjects is List && subjects.isNotEmpty
            ? subjects.take(3).join(' · ')
            : subjects?.toString() ??
                  (role == 'Tutor'
                      ? 'Tutor · FindMyTutor'
                      : 'Student · FindMyTutor');
        final image =
            user['profileImage'] ??
            user['profilePicture'] ??
            user['photoUrl'] ??
            user['avatar'] ??
            profile['profileImage'] ??
            '';
        return {
          ...profile,
          '_id': id?.toString(),
          'displayName': name,
          'spaceSubtitle': subtitle,
          'spaceRole': role,
          'spaceImage': image.toString(),
        };
      }).toList();
    } catch (error) {
      debugPrint('Could not load $role Spaces: $error');
      return [];
    }
  }

  Future<void> _loadSpace() async {
    final prefs = await SharedPreferences.getInstance();
    final userName = prefs.getString('user_name');
    final userRole = prefs.getString('user_role');

    // The backend copy is the source of truth for a signed-in profile. Read it
    // before hydrating the editor; the cached copy remains available offline.
    final token = prefs.getString('auth_token');
    var seedBackendFromCache = false;
    if (token != null && token.isNotEmpty) {
      try {
        // Uses the copy preloaded during splash once, then drops it, so a
        // later reload always reads the latest saved Space from the server.
        final response = await AppCache.instance.get(
          ApiConfig.spacesMe,
          token: token,
          consume: true,
          timeout: const Duration(seconds: 5),
        );
        debugPrint('Spaces GET /me status: ${response.statusCode}');
        if (response.statusCode == 200) {
          final remote = _spaceFromResponse(response.body);
          if (remote != null) {
            _portfolioPassActive = _portfolioPassIsActive(remote);
            await prefs.setString(_storageKey, jsonEncode(remote));
          }
        } else if (response.statusCode == 404 &&
            prefs.containsKey(_storageKey)) {
          // Older local drafts predate the backend endpoint. Seed the new
          // endpoint once so edits made before this update are retained.
          seedBackendFromCache = true;
        }
      } catch (error) {
        debugPrint('Space backend load failed; using local draft: $error');
      }
    }

    try {
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        _name = saved['name'] as String? ?? userName ?? _name;
        _handle = saved['handle'] as String? ?? '@${_slug(_name)}';
        _intro = saved['intro'] as String? ?? _intro;
        _role = saved['role'] as String? ?? userRole ?? _role;
        _website = saved['website'] as String? ?? '';
        _social = saved['social'] as String? ?? '';
        _playlistUrl = saved['playlistUrl'] as String? ?? '';
        _avatarPath = saved['avatarPath'] as String? ?? '';
        _backgroundPath = saved['backgroundPath'] as String? ?? '';
        _backgroundBlur = (saved['backgroundBlur'] as num?)?.toDouble() ?? 0;
        _font = saved['font'] as String? ?? _font;
        _template = saved['template'] as String? ?? _template;
        _profileCardStyle =
            saved['profileCardStyle'] as String? ?? _profileCardStyle;
        final photos = saved['boardPhotos'] as List<dynamic>?;
        if (photos != null) {
          for (
            var i = 0;
            i < math.min(photos.length, _boardPhotos.length);
            i++
          ) {
            _boardPhotos[i] = photos[i] as String? ?? '';
          }
        }
        _palette = (saved['palette'] as num?)?.toInt() ?? 0;
        _playerStyle = (saved['playerStyle'] as num?)?.toInt() ?? 1;
        _animated = saved['animated'] as bool? ?? true;
        _isPublished = saved['isPublished'] as bool? ?? true;
        final savedBlocks = saved['blocks'] as List<dynamic>?;
        if (savedBlocks != null) {
          _blocks.clear();
          for (final value in savedBlocks) {
            final json = value as Map<String, dynamic>;
            final block = _SpaceBlock.fromJson(json);
            if (block.kind == 'canvas' || block.kind == 'photos') {
              if (block.imagePath.isNotEmpty && block.canvasItems.isEmpty) {
                block.canvasItems.add(_CanvasItem.photo(block.imagePath));
              }
              block.kind = 'elements';
              _refreshElementsSpace(block);
              _blocks.add(block);
            } else if (block.kind == 'element' || block.kind == 'elements') {
              if (block.imagePath.isNotEmpty && block.canvasItems.isEmpty) {
                block.canvasItems.add(_CanvasItem.photo(block.imagePath));
              }
              block.kind = 'elements';
              _refreshElementsSpace(block);
              _blocks.add(block);
            } else {
              _blocks.add(block);
            }
          }
        }
        final elements = saved['floatingElements'] as List<dynamic>?;
        if (elements != null) {
          final savedElements = elements.whereType<Map<String, dynamic>>().map(
            _CanvasItem.fromJson,
          );
          for (final item in savedElements) {
            if (!_blocks.any(
              (block) =>
                  block.canvasItems.any((existing) => existing.id == item.id),
            )) {
              _addElementToLayer(item);
            }
          }
        }
        if (_separateLegacyElementStack()) await _save();
      } else {
        _name = userName?.trim().isNotEmpty == true ? userName! : _name;
        _handle = '@${_slug(_name)}';
        _role = userRole ?? _role;
        _blocks.addAll(_defaultBlocks(_role));
      }
    } catch (_) {
      _blocks
        ..clear()
        ..addAll(_defaultBlocks(_role));
    }
    // Show the Space now; the developer-account check runs afterwards instead
    // of keeping the spinner up for another network request.
    if (mounted) setState(() => _loading = false);
    if (token != null && token.isNotEmpty) {
      final bypass = await _isDeveloperAccount(token);
      if (mounted && bypass != _developerPassBypass) {
        setState(() => _developerPassBypass = bypass);
      }
    }
    if (seedBackendFromCache) await _save();
  }

  Future<bool> _isDeveloperAccount(String token) async {
    const developerPhones = {'7004584141', '9365548017'};
    try {
      final response = await AppCache.instance.getMe(
        token,
        timeout: const Duration(seconds: 8),
      );
      if (response.statusCode != 200) return false;
      final decoded = jsonDecode(response.body);
      final user = decoded is Map ? decoded['user'] : null;
      final phone = user is Map ? user['phone']?.toString() ?? '' : '';
      final digits = phone.replaceAll(RegExp(r'\D'), '');
      return developerPhones.any(digits.endsWith);
    } catch (error) {
      debugPrint('Could not check developer Space access: $error');
      return false;
    }
  }

  bool _portfolioPassIsActive(Map<String, dynamic> profile) {
    final pass = profile['portfolioPass'];
    if (pass is Map) {
      final status = pass['status']?.toString().toLowerCase();
      if (pass['active'] == true ||
          pass['isActive'] == true ||
          status == 'active') {
        return true;
      }
      final expiry = DateTime.tryParse(pass['expiresAt']?.toString() ?? '');
      return expiry != null && expiry.isAfter(DateTime.now());
    }
    return profile['portfolioPassActive'] == true ||
        profile['hasPortfolioPass'] == true;
  }

  Map<String, dynamic>? _spaceFromResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      dynamic candidate = decoded['space'] ?? decoded['data'] ?? decoded;
      if (candidate is Map && candidate['space'] is Map) {
        candidate = candidate['space'];
      }
      if (candidate is! Map) return null;

      final space = Map<String, dynamic>.from(candidate);
      const profileFields = {
        'name',
        'handle',
        'intro',
        'website',
        'social',
        'playlistUrl',
        'font',
        'template',
        'profileCardStyle',
        'blocks',
      };
      return space.keys.any(profileFields.contains) ? space : null;
    } catch (error) {
      debugPrint('Could not decode backend Space: $error');
      return null;
    }
  }

  String _publicImagePath(dynamic value) {
    final path = value?.toString().trim() ?? '';
    if (path.isEmpty || _isRemoteImage(path)) return path;
    return Uri.parse(ApiConfig.baseUrl).resolve(path).toString();
  }

  void _hydratePublicSpace(Map<String, dynamic> space) {
    _name = (space['name'] ?? space['displayName'] ?? 'Community member')
        .toString();
    _handle = (space['handle'] ?? '@${_slug(_name)}').toString();
    _intro = (space['intro'] ?? space['spaceSubtitle'] ?? '').toString();
    _role = (space['role'] ?? space['spaceRole'] ?? 'student').toString();
    _website = (space['website'] ?? '').toString();
    _social = (space['social'] ?? '').toString();
    _playlistUrl = (space['playlistUrl'] ?? '').toString();
    _avatarPath = _publicImagePath(space['avatarPath'] ?? space['spaceImage']);
    _backgroundPath = _publicImagePath(space['backgroundPath']);
    _backgroundBlur = (space['backgroundBlur'] as num?)?.toDouble() ?? 0;
    _font = (space['font'] ?? _font).toString();
    _template = (space['template'] ?? _template).toString();
    _profileCardStyle = (space['profileCardStyle'] ?? _profileCardStyle)
        .toString();
    _palette = (space['palette'] as num?)?.toInt() ?? 0;
    _playerStyle = (space['playerStyle'] as num?)?.toInt() ?? 1;
    _animated = space['animated'] as bool? ?? false;
    _isPublished = true;

    final photos = space['boardPhotos'];
    if (photos is List) {
      for (var i = 0; i < math.min(photos.length, _boardPhotos.length); i++) {
        _boardPhotos[i] = _publicImagePath(photos[i]);
      }
    }

    final savedBlocks = space['blocks'];
    if (savedBlocks is List) {
      for (final value in savedBlocks.whereType<Map>()) {
        final block = _SpaceBlock.fromJson(Map<String, dynamic>.from(value));
        block.imagePath = _publicImagePath(block.imagePath);
        for (final item in block.canvasItems) {
          item.imagePath = _publicImagePath(item.imagePath);
        }
        if (block.kind == 'canvas' || block.kind == 'photos') {
          if (block.imagePath.isNotEmpty && block.canvasItems.isEmpty) {
            block.canvasItems.add(_CanvasItem.photo(block.imagePath));
          }
          block.kind = 'elements';
          _refreshElementsSpace(block);
        } else if (block.kind == 'element' || block.kind == 'elements') {
          if (block.imagePath.isNotEmpty && block.canvasItems.isEmpty) {
            block.canvasItems.add(_CanvasItem.photo(block.imagePath));
          }
          block.kind = 'elements';
          _refreshElementsSpace(block);
        }
        _blocks.add(block);
      }
    }
    _editing = false;
  }

  static String _slug(String value) {
    final slug = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
    return slug.isEmpty ? 'myspace' : slug;
  }

  List<_SpaceBlock> _defaultBlocks(String role) => [
    _SpaceBlock(
      'desktop',
      'My little desktop',
      'a few things I love lately',
      items: ['favorite books', 'what I am learning', 'little ideas'],
    ),
    _SpaceBlock('playlist', 'On repeat', 'add a song that feels like you'),
    _SpaceBlock(
      'about',
      'A little about me',
      role == 'teacher'
          ? 'What I teach, how I teach, and the things that inspire me.'
          : 'A small collection of things I am learning and loving.',
    ),
    _SpaceBlock(
      'interests',
      'Current favorites',
      'books · art · big ideas · chai',
    ),
    _SpaceBlock('guestbook', 'Leave a little note', 'the wall is open ✦'),
  ];

  _SpaceBlock _ensureElementsLayer() {
    if (_blocks.isNotEmpty && _blocks.last.kind == 'elements') {
      return _blocks.last;
    }
    final block = _SpaceBlock('elements', '', '', elementSpace: 100);
    final hasEarlierElementGroup = _blocks.any(
      (entry) => entry.kind == 'elements',
    );
    if (hasEarlierElementGroup) {
      _blocks.add(block);
    } else {
      final desktopIndex = _blocks.indexWhere(
        (entry) => entry.kind == 'desktop',
      );
      _blocks.insert(
        desktopIndex < 0 ? _blocks.length : desktopIndex + 1,
        block,
      );
    }
    return block;
  }

  _SpaceBlock _addElementToLayer(_CanvasItem item, {bool place = true}) {
    final layer = _ensureElementsLayer();
    if (place) {
      final dimensions = _elementDimensions(item);
      final previousBottom = layer.canvasItems.fold<double>(0, (
        bottom,
        existing,
      ) {
        final existingSize = _elementDimensions(existing);
        return math.max(
          bottom,
          existing.y + existingSize.height * existing.scale / 2,
        );
      });
      item.x = .5;
      item.y = previousBottom + dimensions.height * item.scale / 2 + 16;
    }
    layer.canvasItems.add(item);
    _refreshElementsSpace(layer);
    return layer;
  }

  Size _elementDimensions(_CanvasItem item) => switch (item.type) {
    'photo' => const Size(190, 150),
    'sticker' => const Size(74, 74),
    _ => const Size(172, 92),
  };

  void _refreshElementsSpace(_SpaceBlock block) {
    block.elementSpace = block.canvasItems.fold<double>(20, (height, item) {
      final dimensions = _elementDimensions(item);
      return math.max(height, item.y + dimensions.height * item.scale / 2 + 15);
    });
  }

  bool _separateLegacyElementStack() {
    var changed = false;
    for (final layer in _blocks.where((block) => block.kind == 'elements')) {
      if (layer.canvasItems.length < 2) continue;
      var wasAutoPlacedTogether = true;
      for (var index = 0; index < layer.canvasItems.length; index++) {
        final item = layer.canvasItems[index];
        final dimensions = _elementDimensions(item);
        final oldX = (.5 + ((index % 3) - 1) * .12).clamp(.15, .85);
        final oldY = math.max(
          dimensions.height * item.scale / 2 + 15,
          90 + index * 20,
        );
        if ((item.x - oldX).abs() >= .002 || (item.y - oldY).abs() >= 1) {
          wasAutoPlacedTogether = false;
          break;
        }
      }
      if (!wasAutoPlacedTogether) continue;

      var previousBottom = 0.0;
      for (final item in layer.canvasItems) {
        final dimensions = _elementDimensions(item);
        item.x = .5;
        item.y = previousBottom + dimensions.height * item.scale / 2 + 16;
        previousBottom = item.y + dimensions.height * item.scale / 2;
      }
      _refreshElementsSpace(layer);
      changed = true;
    }
    return changed;
  }

  void _setEditing(bool value) {
    if (value && !_hasPortfolioAccess) {
      _showPortfolioCheckoutInfo();
      return;
    }
    if (_editing == value) return;
    setState(() => _editing = value);
    widget.onEditingChanged?.call(value);
  }

  void _bringElementToFront(_SpaceBlock block, _CanvasItem item) {
    if (block.canvasItems.lastOrNull != item) {
      block.canvasItems
        ..remove(item)
        ..add(item);
    }
    _selectedCanvasItemId = item.id;
  }

  Future<bool> _save({bool requireBackendConfirmation = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'name': _name,
      'handle': _handle,
      'intro': _intro,
      'role': _role,
      'website': _website,
      'social': _social,
      'playlistUrl': _playlistUrl,
      'avatarPath': _avatarPath,
      'backgroundPath': _backgroundPath,
      'backgroundBlur': _backgroundBlur,
      'font': _font,
      'template': _template,
      'profileCardStyle': _profileCardStyle,
      'boardPhotos': _boardPhotos,
      'palette': _palette,
      'playerStyle': _playerStyle,
      'animated': _animated,
      'isPublished': _isPublished,
      'blocks': _blocks.map((e) => e.toJson()).toList(),
    };
    await prefs.setString(_storageKey, jsonEncode(payload));

    // Keep a local draft offline; publication can require backend confirmation.
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) return !requireBackendConfirmation;

    try {
      final response = await http
          .put(
            Uri.parse(ApiConfig.spacesMe),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'Space backend sync failed (${response.statusCode}): '
          '${response.body}',
        );
        return false;
      }

      if (!requireBackendConfirmation) return true;

      final decoded = jsonDecode(response.body);
      final savedSpace = decoded is Map ? decoded['space'] : null;
      return decoded is Map &&
          decoded['success'] == true &&
          savedSpace is Map &&
          savedSpace['isPublished'] is bool &&
          savedSpace['isPublished'] == _isPublished;
    } catch (e) {
      debugPrint('Space backend sync failed: $e');
      return false;
    }
  }

  Future<String> _uploadSpaceImage(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) {
      throw StateError('Sign in to upload Space images.');
    }

    final file = File(path);
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) throw StateError('The selected image is empty.');
    final fileName = path.split(Platform.pathSeparator).last;
    final extension = fileName.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'png' => 'image/png',
      _ => throw StateError('Choose a JPEG, PNG, or WebP image.'),
    };
    final request = http.Request(
      'POST',
      Uri.parse(ApiConfig.spacesUploadImage),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Content-Type'] = contentType;
    request.headers['X-File-Name'] = fileName;
    request.bodyBytes = bytes;

    final streamed = await request.send().timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Image upload failed (${response.statusCode}).');
    }
    final url = data['url']?.toString() ?? '';
    if ((response.statusCode == 200 || response.statusCode == 201) &&
        data['success'] == true &&
        _isRemoteImage(url)) {
      return url;
    }
    throw Exception(
      data['message']?.toString() ??
          'Image upload failed (${response.statusCode}).',
    );
  }

  Future<void> _uploadAndPersistImage({
    required String localPath,
    required ValueChanged<String> onUploaded,
    required VoidCallback onFailure,
  }) async {
    try {
      final url = await _uploadSpaceImage(localPath);
      if (!mounted) return;
      setState(() => onUploaded(url));
      await _save();
      if (mounted) _showImageUploadMessage('Image uploaded.');
    } catch (error) {
      debugPrint('Space image upload failed: $error');
      if (!mounted) return;
      setState(onFailure);
      _showImageUploadMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showImageUploadMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _isRemoteImage(String path) {
    final uri = Uri.tryParse(path);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  bool _imageExists(String path) =>
      path.isNotEmpty && (_isRemoteImage(path) || File(path).existsSync());

  ImageProvider<Object> _imageProvider(String path) =>
      _isRemoteImage(path) ? NetworkImage(path) : FileImage(File(path));

  Widget _spaceImage(String path, {BoxFit fit = BoxFit.cover}) => Image(
    image: _imageProvider(path),
    fit: fit,
    errorBuilder: (context, error, stack) => const SizedBox.shrink(),
  );

  TextStyle _text({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = const Color(0xFF17212A),
    bool italic = false,
  }) {
    final family = switch (_font) {
      'Serif' => 'Georgia',
      'Mono' => 'monospace',
      'Typewriter' => 'Courier New',
      _ => null,
    };
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      height: 1.2,
      letterSpacing: _font == 'Mono' ? -.3 : 0,
    );
  }

  Future<void> _pickImage({required bool background}) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1800,
    );
    if (picked == null) return;
    final previousPath = background ? _backgroundPath : _avatarPath;
    setState(() {
      if (background) {
        _backgroundPath = picked.path;
      } else {
        _avatarPath = picked.path;
      }
    });
    await _uploadAndPersistImage(
      localPath: picked.path,
      onUploaded: (url) {
        if (background) {
          _backgroundPath = url;
        } else {
          _avatarPath = url;
        }
      },
      onFailure: () {
        if (background) {
          _backgroundPath = previousPath;
        } else {
          _avatarPath = previousPath;
        }
      },
    );
  }

  Future<void> _pickBoardPhoto(int index) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1400,
    );
    if (picked == null) return;
    final previousPath = _boardPhotos[index];
    setState(() => _boardPhotos[index] = picked.path);
    await _uploadAndPersistImage(
      localPath: picked.path,
      onUploaded: (url) => _boardPhotos[index] = url,
      onFailure: () => _boardPhotos[index] = previousPath,
    );
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: _name);
    final handle = TextEditingController(text: _handle);
    final intro = TextEditingController(text: _intro);
    final website = TextEditingController(text: _website);
    final social = TextEditingController(text: _social);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF202124),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => _EditorSheet(
        title: 'Your little corner',
        child: Column(
          children: [
            _field(name, 'Name'),
            _field(handle, 'Your handle'),
            _field(intro, 'Welcome note', maxLines: 2),
            _field(website, 'Website link'),
            _field(social, 'Social link'),
            const SizedBox(height: 16),
            _sheetButton('Profile photo', Icons.camera_alt_outlined, () {
              Navigator.pop(context);
              _pickImage(background: false);
            }),
            const SizedBox(height: 16),
            _applyButton('Save my space', () async {
              setState(() {
                _name = name.text.trim().isEmpty
                    ? 'Your name'
                    : name.text.trim();
                _handle = handle.text.trim().isEmpty
                    ? '@${_slug(_name)}'
                    : handle.text.trim();
                _intro = intro.text.trim();
                _website = website.text.trim();
                _social = social.text.trim();
              });
              await _save();
              if (context.mounted) Navigator.pop(context);
            }),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: Colors.white.withOpacity(.08),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget _sheetButton(String title, IconData icon, VoidCallback onTap) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(title),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withOpacity(.2)),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      );

  Widget _applyButton(String title, VoidCallback onTap) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF8FF04B),
        foregroundColor: const Color(0xFF183414),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      ),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    ),
  );

  Future<void> _editBlock(int index) async {
    if (index < 0 || index >= _blocks.length) return;
    final block = _blocks[index];
    final title = TextEditingController(text: block.title);
    final body = TextEditingController(text: block.body);
    final items = TextEditingController(text: block.items.join('\n'));
    final playlist = TextEditingController(text: _playlistUrl);
    final link = TextEditingController(text: block.link);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF202124),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => _EditorSheet(
        title: 'Edit ${block.title}',
        child: Column(
          children: [
            _field(title, 'Title'),
            if (block.kind != 'playlist')
              _field(body, 'Your words', maxLines: 4),
            if (block.kind == 'desktop')
              _field(items, 'Things to show (one per line)', maxLines: 5),
            if (block.kind == 'playlist')
              _field(playlist, 'Spotify or YouTube link'),
            if (block.kind == 'video') _field(link, 'YouTube video link'),
            const SizedBox(height: 18),
            _applyButton('Save block', () async {
              setState(() {
                block.title = title.text.trim();
                if (block.kind == 'playlist') {
                  _playlistUrl = playlist.text.trim();
                } else if (block.kind == 'video') {
                  block.link = link.text.trim();
                } else {
                  block.body = body.text.trim();
                  if (block.kind == 'desktop') {
                    block.items = items.text
                        .split('\n')
                        .map((item) => item.trim())
                        .where((item) => item.isNotEmpty)
                        .take(6)
                        .toList();
                  }
                }
              });
              await _save();
              if (context.mounted) Navigator.pop(context);
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _addBlock() async {
    const options = <(String, String, IconData)>[
      ('about', 'Introduction', Icons.auto_awesome),
      ('interests', 'Interests', Icons.favorite_border),
      ('education', 'Education', Icons.school_outlined),
      ('projects', 'Projects', Icons.lightbulb_outline),
      ('achievement', 'Achievements', Icons.workspace_premium_outlined),
      ('free-photo', 'Photo', Icons.add_photo_alternate_outlined),
      ('free-text', 'Text', Icons.text_fields_rounded),
      ('free-sticker', 'Sticker', Icons.emoji_emotions_outlined),
      ('video', 'Video moment', Icons.play_circle_outline),
      ('playlist', 'Music player', Icons.music_note),
      ('guestbook', 'Guestbook', Icons.chat_bubble_outline),
      ('testimonial', 'Kind words', Icons.format_quote),
    ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF202124),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => _EditorSheet(
        title: 'Add a little something',
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: options
              .map(
                (option) => InkWell(
                  onTap: () async {
                    if (option.$1.startsWith('free-')) {
                      Navigator.pop(context);
                      _setEditing(true);
                      switch (option.$1) {
                        case 'free-photo':
                          await _addCanvasPhoto();
                        case 'free-text':
                          await _addCanvasText();
                        case 'free-sticker':
                          await _showCanvasStickers();
                      }
                      return;
                    }
                    final block = _SpaceBlock(
                      option.$1,
                      option.$2,
                      'tap to make this yours',
                    );
                    setState(() {
                      _blocks.add(block);
                    });
                    await _save();
                    if (context.mounted) Navigator.pop(context);
                    if (mounted) _editBlock(_blocks.length - 1);
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: (MediaQuery.of(context).size.width - 58) / 2,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.08),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          option.$3,
                          color: const Color(0xFF8FF04B),
                          size: 20,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            option.$2,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Future<void> _openDesign() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF202124),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, sheetSetState) => _EditorSheet(
          title: 'Make it feel like you',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PROFILE CARD STYLE',
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children:
                    [
                          (
                            'desktop',
                            'My little desktop',
                            Icons.desktop_windows_outlined,
                          ),
                          (
                            'board',
                            'Retro profile board',
                            Icons.web_asset_outlined,
                          ),
                        ]
                        .map(
                          (choice) => ChoiceChip(
                            avatar: Icon(choice.$3, size: 16),
                            label: Text(choice.$2),
                            selected: _profileCardStyle == choice.$1,
                            onSelected: (_) {
                              setState(() => _profileCardStyle = choice.$1);
                              sheetSetState(() {});
                              _save();
                            },
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 22),
              const Text(
                'START WITH A LOOK',
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    ['Sky Garden', 'Garden Archive', 'Retro 95', 'Soft Diary']
                        .map(
                          (template) => ChoiceChip(
                            label: Text(template),
                            selected: _template == template,
                            onSelected: (_) {
                              setState(() => _applyTemplate(template));
                              sheetSetState(() {});
                              _save();
                            },
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 22),
              const Text(
                'COLORS & MOOD',
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'BACKGROUND PHOTO',
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _sheetButton(
                      _backgroundPath.isEmpty ? 'Choose image' : 'Change image',
                      Icons.add_photo_alternate_outlined,
                      () => _pickImage(background: true),
                    ),
                  ),
                  if (_backgroundPath.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'Remove background image',
                      onPressed: () {
                        setState(() {
                          _backgroundPath = '';
                          _backgroundBlur = 0;
                        });
                        sheetSetState(() {});
                        _save();
                      },
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Publish Space publicly',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  _savingPublication
                      ? 'Saving…'
                      : _isPublished
                      ? 'Visible in Community Spaces'
                      : 'Private (only visible to you)',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                value: _isPublished,
                onChanged: _savingPublication
                    ? null
                    : (value) async {
                        final previousValue = _isPublished;
                        setState(() {
                          _isPublished = value;
                          _savingPublication = true;
                        });
                        sheetSetState(() {});

                        var confirmed = false;
                        try {
                          confirmed = await _save(
                            requireBackendConfirmation: true,
                          );
                        } catch (error) {
                          debugPrint('Could not publish Space: $error');
                        }
                        if (!mounted) return;

                        setState(() {
                          if (!confirmed) _isPublished = previousValue;
                          _savingPublication = false;
                        });
                        if (context.mounted) sheetSetState(() {});

                        if (!confirmed) {
                          await _save();
                          if (!mounted) return;
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Could not confirm the public setting. Please try again.',
                              ),
                            ),
                          );
                        }
                      },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Blur effect',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    _backgroundBlur == 0
                        ? 'Off'
                        : '${_backgroundBlur.toStringAsFixed(0)} px',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
              Slider(
                value: _backgroundBlur,
                min: 0,
                max: 20,
                divisions: 20,
                activeColor: const Color(0xFF8FF04B),
                inactiveColor: Colors.white24,
                onChanged: _backgroundPath.isEmpty
                    ? null
                    : (value) {
                        setState(() => _backgroundBlur = value);
                        sheetSetState(() {});
                      },
                onChangeEnd: (_) => _save(),
              ),
              if (_backgroundPath.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Text(
                    'Choose a photo to turn on background blur.',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 13,
                children: List.generate(
                  _palettes.length,
                  (i) => GestureDetector(
                    onTap: () {
                      setState(() => _palette = i);
                      sheetSetState(() {});
                      _save();
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: _palettes[i],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: _palette == i
                              ? Colors.white
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: _palette == i
                          ? const Icon(Icons.check, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'TYPE PERSONALITY',
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: ['Rounded', 'Serif', 'Mono', 'Typewriter']
                    .map(
                      (font) => ChoiceChip(
                        label: Text(font),
                        selected: _font == font,
                        onSelected: (_) {
                          setState(() => _font = font);
                          sheetSetState(() {});
                          _save();
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 24),
              const Text(
                'PLAYER SKIN',
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: ['Classic cassette', 'Soft player', 'Vinyl']
                    .asMap()
                    .entries
                    .map(
                      (entry) => ChoiceChip(
                        label: Text(entry.value),
                        selected: _playerStyle == entry.key,
                        onSelected: (_) {
                          setState(() => _playerStyle = entry.key);
                          sheetSetState(() {});
                          _save();
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Gentle motion',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Keep little details alive',
                  style: TextStyle(color: Colors.white60),
                ),
                value: _animated,
                activeColor: const Color(0xFF8FF04B),
                onChanged: (value) {
                  setState(() => _animated = value);
                  sheetSetState(() {});
                  _save();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _applyTemplate(String name) {
    _template = name;
    switch (name) {
      case 'Garden Archive':
        _palette = 3;
        _font = 'Serif';
        _playerStyle = 0;
        break;
      case 'Retro 95':
        _palette = 4;
        _font = 'Mono';
        _playerStyle = 0;
        break;
      case 'Soft Diary':
        _palette = 1;
        _font = 'Rounded';
        _playerStyle = 1;
        break;
      default:
        _palette = 0;
        _font = 'Rounded';
        _playerStyle = 1;
    }
  }

  void _moveBlock(int index, int delta) {
    final to = index + delta;
    if (to < 0 || to >= _blocks.length) return;
    setState(() {
      final block = _blocks.removeAt(index);
      _blocks.insert(to, block);
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // required by AutomaticKeepAliveClientMixin
    // Fade the Space in once it has loaded instead of popping in.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      child: _loading
          ? const Center(
              key: ValueKey('spaces-loading'),
              child: CircularProgressIndicator(),
            )
          : KeyedSubtree(
              key: const ValueKey('spaces-content'),
              child: Builder(builder: _buildLoaded),
            ),
    );
  }

  Widget _buildLoaded(BuildContext context) {
    if (_browseSpaces) return _communityBrowseScreen();
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFF071018),
      body: Stack(
        children: [
          Positioned.fill(child: _portfolioBackdrop()),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(.12),
                    Colors.transparent,
                    const Color(0xFF04100D).withOpacity(.42),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                if (_editing)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 7, 16, 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: () async {
                          _setEditing(false);
                          await _save();
                        },
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Done'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF8FF04B),
                          foregroundColor: const Color(0xFF17321A),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: _spaceDocument(size, showActions: !_isPublicSpaceView),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _editing && !_isPublicSpaceView
          ? FloatingActionButton.extended(
              onPressed: _addBlock,
              backgroundColor: const Color(0xFF8FF04B),
              foregroundColor: const Color(0xFF183414),
              icon: const Icon(Icons.add),
              label: const Text(
                'Add block',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
    );
  }

  Widget _spaceDocument(Size screenSize, {bool showActions = true}) =>
      LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _topBar(),
                _hero(screenSize),
                if (showActions && !_editing) _actionRow(),
                _profileCard(),
                for (var index = 0; index < _blocks.length; index++)
                  _blockTile(index),
                _footer(),
                SizedBox(height: showActions ? 22 : 210),
              ],
            ),
          ),
        ),
      );

  Widget _communityBrowseScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F3EF),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 23, 22, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Spaces',
                        style: GoogleFonts.fredoka(
                          color: const Color(0xFF18382F),
                          fontWeight: FontWeight.w700,
                          fontSize: 32,
                          letterSpacing: -.8,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Refresh community spaces',
                        onPressed: _loadingCommunitySpaces
                            ? null
                            : _loadCommunitySpaces,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Color(0xFF42614B),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 11, 22, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A portfolio,\nwith a pulse.',
                        style: GoogleFonts.fredoka(
                          fontSize: 31,
                          height: 1.04,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.45,
                          color: const Color(0xFF182522),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        'Your work, your interests, your little details — arranged your way.',
                        style: TextStyle(
                          color: Color(0xFF737B77),
                          fontSize: 13,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'YOUR PREVIEW',
                        style: TextStyle(
                          color: Color(0xFF78847A),
                          fontSize: 9,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadCommunitySpaces,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 3, 12, 24),
                      children: [
                        _myPortfolioCard(),
                        if (_loadingCommunitySpaces)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 34),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_communitySpacesLoadFailed)
                          _communitySpacesErrorState()
                        else if (_communitySpaces.isEmpty)
                          _communityEmptyState()
                        else ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                            child: Text(
                              'COMMUNITY SPACES',
                              style: TextStyle(
                                color: const Color(0xFF78847A),
                                fontSize: 10,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          for (
                            var index = 0;
                            index < _communitySpaces.length;
                            index++
                          )
                            _communitySpaceCard(_communitySpaces[index], index),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _portfolioBackdrop() {
    final hasCustomBackground = _imageExists(_backgroundPath);
    return ImageFiltered(
      imageFilter: ui.ImageFilter.blur(
        sigmaX: hasCustomBackground ? _backgroundBlur : 6,
        sigmaY: hasCustomBackground ? _backgroundBlur : 6,
      ),
      child: hasCustomBackground
          ? _spaceImage(_backgroundPath)
          : Image.asset(_defaultBackgroundAsset, fit: BoxFit.cover),
    );
  }

  Widget _myPortfolioCard() {
    final name = _name.trim().isEmpty ? 'Your name' : _name.trim();
    final intro = _intro.trim().isEmpty
        ? 'welcome to my little corner ✿'
        : _intro.trim();
    final hasAvatar = _imageExists(_avatarPath);
    final hasBackground = _imageExists(_backgroundPath);

    return InkWell(
      onTap: _openOwnPortfolio,
      borderRadius: BorderRadius.circular(27),
      child: SizedBox(
        height: 124,
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              margin: const EdgeInsets.only(right: 11),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _colors[0],
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 9,
                    offset: Offset(0, 3),
                  ),
                ],
                image: hasAvatar
                    ? DecorationImage(
                        image: _imageProvider(_avatarPath),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: hasAvatar
                  ? null
                  : Center(
                      child: Text(
                        name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFF17352D),
                          fontWeight: FontWeight.w900,
                          fontSize: 23,
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_colors[0], _colors[1], _colors[2]],
                  ),
                  borderRadius: BorderRadius.circular(27),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F182522),
                      blurRadius: 13,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasBackground)
                      ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        child: Opacity(
                          opacity: .53,
                          child: _spaceImage(_backgroundPath),
                        ),
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(.05),
                            Colors.black.withOpacity(.56),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(17, 14, 49, 13),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            intro,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 11,
                      child: Icon(
                        Icons.open_in_full_rounded,
                        color: Colors.white.withOpacity(.94),
                        size: 18,
                      ),
                    ),
                    Positioned(
                      right: 13,
                      bottom: 10,
                      child: Text(
                        _role.toUpperCase(),
                        style: TextStyle(
                          color: Colors.white.withOpacity(.76),
                          fontSize: 8,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openOwnPortfolio() {
    if (!_hasPortfolioAccess) {
      _showPortfolioCheckoutInfo();
      return;
    }
    setState(() {
      _browseSpaces = false;
      _editing = false;
    });
  }

  Widget _communitySpacesErrorState() => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFF829085),
            size: 36,
          ),
          const SizedBox(height: 10),
          const Text(
            'Couldn’t load community spaces.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF4D5D52),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF78847A), fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _loadCommunitySpaces,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  Widget _communityEmptyState() => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(34, 20, 34, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: 'A little illustrated postcard for the Spaces community',
            child: const CustomPaint(
              size: Size(112, 88),
              painter: _CommunityPostcardPainter(),
            ),
          ),
          const SizedBox(height: 11),
          const Text(
            'Your people are finding their space.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: Color(0xFF26352E),
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Be one of the first to make yours.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF78817B), fontSize: 13),
          ),
        ],
      ),
    ),
  );

  Widget _communitySpaceCard(Map<String, dynamic> space, int index) {
    final name = space['displayName']?.toString() ?? 'Learner';
    final subtitle = space['spaceSubtitle']?.toString() ?? 'A little about me';
    final image = _communityImageUrl(space['spaceImage']?.toString() ?? '');
    final palette = _palettes[(index + 1) % _palettes.length];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: () => _showCommunitySpace(space),
        borderRadius: BorderRadius.circular(28),
        child: SizedBox(
          height: 112,
          child: Row(
            children: [
              Container(
                width: 61,
                height: 61,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette[0],
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: image.isEmpty
                    ? Center(
                        child: Text(
                          name.isEmpty
                              ? '✦'
                              : name.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 21,
                            color: Color(0xFF22372D),
                          ),
                        ),
                      )
                    : Image.network(
                        image,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Text(
                            name.isEmpty
                                ? '✦'
                                : name.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 21,
                              color: Color(0xFF22372D),
                            ),
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [palette[0], palette[1], palette[2]],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(27),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (image.isNotEmpty)
                        ImageFiltered(
                          imageFilter: ui.ImageFilter.blur(
                            sigmaX: 6,
                            sigmaY: 6,
                          ),
                          child: Opacity(
                            opacity: .48,
                            child: Image.network(
                              image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withOpacity(.08),
                              Colors.black.withOpacity(.58),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(17, 14, 46, 13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 9,
                        top: 9,
                        child: Icon(
                          Icons.arrow_outward_rounded,
                          color: Colors.white.withOpacity(.92),
                          size: 20,
                        ),
                      ),
                      Positioned(
                        right: 14,
                        bottom: 11,
                        child: Text(
                          space['spaceRole']?.toString().toUpperCase() ??
                              'SPACE',
                          style: TextStyle(
                            color: Colors.white.withOpacity(.76),
                            fontSize: 8,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _communityImageUrl(String value) {
    if (value.startsWith('https://') || value.startsWith('http://'))
      return value;
    if (value.isEmpty) return '';
    return '${ApiConfig.baseUrl}/${value.replaceFirst(RegExp(r'^/+'), '')}';
  }

  Future<void> _showPortfolioCheckoutInfo() async {
    var processing = false;
    String? error;
    var price = '₹149';
    if (useApplePurchases) {
      const product = ApplePurchaseService.portfolioPassProduct;
      final prices = await ApplePurchaseService.instance.loadPrices({product});
      if (!mounted) return;
      price = prices[product] ?? price;
    }
    final purchased = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFEFA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Make this Space yours',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF1D3028),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE9F5DE),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'PORTFOLIO PASS',
                          style: TextStyle(
                            color: Color(0xFF3F7440),
                            fontSize: 8,
                            letterSpacing: .8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Unlock your full portfolio editor and publish your own Space.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: Color(0xFF69756E),
                    ),
                  ),
                  const SizedBox(height: 17),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        price,
                        style: GoogleFonts.fredoka(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1D3028),
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        '/ month',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF69756E),
                        ),
                      ),
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: const TextStyle(
                        color: Color(0xFFB13D34),
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: processing
                          ? null
                          : () => _startPortfolioPassCheckout(
                              sheetContext,
                              setSheetState,
                              (value) => processing = value,
                              (value) => error = value,
                            ),
                      icon: processing
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.lock_open_rounded, size: 19),
                      label: Text(
                        processing
                            ? 'Confirming payment…'
                            : 'Continue · $price/month',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF8FF04B),
                        foregroundColor: const Color(0xFF17321A),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        textStyle: GoogleFonts.fredoka(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Center(
                    child: Text(
                      'Editing unlocks only after secure payment confirmation.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF818780), fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (purchased == true && mounted) {
      setState(() {
        _portfolioPassActive = true;
        _browseSpaces = false;
        _editing = false;
      });
    }
  }

  Future<void> _startPortfolioPassCheckout(
    BuildContext sheetContext,
    StateSetter setSheetState,
    ValueChanged<bool> setProcessing,
    ValueChanged<String?> setError,
  ) async {
    setSheetState(() {
      setProcessing(true);
      setError(null);
    });
    if (useApplePurchases) {
      final result = await ApplePurchaseService.instance.buy(
        ApplePurchaseService.portfolioPassProduct,
      );
      if (!mounted || !sheetContext.mounted) return;
      if (result.isSuccess) {
        Navigator.of(sheetContext).pop(true);
      } else {
        setSheetState(() {
          setProcessing(false);
          setError(result.message);
        });
      }
      return;
    }
    final order = await _portfolioPassService.createOrder();
    if (!mounted || !sheetContext.mounted) return;
    if (order['success'] != true) {
      setSheetState(() {
        setProcessing(false);
        setError(order['error']?.toString() ?? 'Could not start checkout.');
      });
      return;
    }

    final rawAmount = int.tryParse(order['amount']?.toString() ?? '') ?? 0;
    final amount = rawAmount == 149 ? 14900 : rawAmount;
    if (amount != 14900) {
      setSheetState(() {
        setProcessing(false);
        setError(
          'The Portfolio Pass price could not be verified. Please try later.',
        );
      });
      return;
    }
    final orderId = order['orderId']?.toString() ?? '';
    final key = (order['key'] ?? order['razorpayKey'])?.toString() ?? '';
    if (orderId.isEmpty || key.isEmpty) {
      setSheetState(() {
        setProcessing(false);
        setError('The payment service returned an incomplete order.');
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    if (!mounted || !sheetContext.mounted) return;
    try {
      _portfolioPassService.openCheckout(
        orderId: orderId,
        amount: amount,
        razorpayKey: key,
        userName: prefs.getString('user_name') ?? _name,
        userEmail: prefs.getString('user_email') ?? '',
        onSuccess: (payment) async {
          if (!mounted || !sheetContext.mounted) return;
          setSheetState(() {
            setProcessing(true);
            setError(null);
          });
          final verified = await _portfolioPassService.verifyPayment(
            orderId: payment.orderId ?? orderId,
            paymentId: payment.paymentId ?? '',
            signature: payment.signature ?? '',
          );
          if (!mounted || !sheetContext.mounted) return;
          if (verified['success'] == true) {
            Navigator.of(sheetContext).pop(true);
          } else {
            setSheetState(() {
              setProcessing(false);
              setError(
                verified['error']?.toString() ??
                    'Payment verification failed. Editing remains locked.',
              );
            });
          }
        },
        onError: (paymentError) {
          if (!mounted || !sheetContext.mounted) return;
          setSheetState(() {
            setProcessing(false);
            setError(
              paymentError.message ?? 'Payment cancelled or unsuccessful.',
            );
          });
        },
      );
    } catch (error) {
      if (!mounted || !sheetContext.mounted) return;
      setSheetState(() {
        setProcessing(false);
        setError('Could not open secure checkout: $error');
      });
    }
  }

  /// Full community Spaces already opened this session, so reopening is instant.
  static final Map<String, Map<String, dynamic>> _openedSpaceCache = {};

  /// True while a community Space is being opened; extra taps are ignored so
  /// the same Space isn't pushed several times.
  bool _openingCommunitySpace = false;

  /// Small "Opening Space…" card over a dimmed screen. It also blocks taps
  /// and the back button until the Space is ready.
  void _showOpeningIndicator() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (dialogContext, _, __) => PopScope(
        canPop: false,
        child: Center(
          child: Material(
            color: Colors.white,
            elevation: 6,
            borderRadius: BorderRadius.circular(18),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  SizedBox(width: 14),
                  Text(
                    'Opening Space…',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _showCommunitySpace(Map<String, dynamic> space) async {
    if (_openingCommunitySpace) return;
    _openingCommunitySpace = true;
    HapticFeedback.selectionClick();
    var indicatorShown = false;
    void hideIndicator() {
      if (indicatorShown && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      indicatorShown = false;
    }

    try {
      final rawId = space['userId'] ?? space['_id'] ?? space['id'];
      final id = rawId is Map
          ? (rawId['_id'] ?? rawId['id'] ?? '').toString()
          : rawId?.toString() ?? '';
      Map<String, dynamic> profile = Map<String, dynamic>.from(space);
      final cached = id.isNotEmpty ? _openedSpaceCache[id] : null;
      if (cached != null) {
        profile = {...profile, ...cached};
      } else if (id.isNotEmpty) {
        _showOpeningIndicator();
        indicatorShown = true;
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('auth_token');
        final response = await http
            .get(
              Uri.parse(ApiConfig.spaceByUserId(id)),
              headers: {
                'Content-Type': 'application/json',
                if (token != null && token.isNotEmpty)
                  'Authorization': 'Bearer $token',
              },
            )
            .timeout(const Duration(seconds: 12));
        if (response.statusCode == 200) {
          final fullSpace = _spaceFromResponse(response.body);
          if (fullSpace != null) {
            profile = {...profile, ...fullSpace};
            _openedSpaceCache[id] = fullSpace;
          }
        }
      }
      hideIndicator();

      if (!profile.containsKey('blocks')) {
        _showImageUploadMessage(
          'This Space’s full portfolio is not available yet.',
        );
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SpacesScreen(publicSpace: profile),
        ),
      );
    } catch (error) {
      hideIndicator();
      debugPrint('Could not open community Space: $error');
      if (mounted) {
        _showImageUploadMessage('Could not load this Space. Please try again.');
      }
    } finally {
      _openingCommunitySpace = false;
    }
  }

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
    child: Row(
      children: [
        _glassIcon(Icons.arrow_back_ios_new_rounded, () {
          if (_isPublicSpaceView) {
            Navigator.of(context).pop();
            return;
          }
          setState(() {
            _browseSpaces = true;
            _editing = false;
          });
          widget.onEditingChanged?.call(false);
          _loadCommunitySpaces();
        }, size: 38),
        const Spacer(),
        Column(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFB8FF69),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isPublicSpaceView ? 'COMMUNITY SPACE' : 'YOUR SPACE',
              style: _text(
                size: 10,
                weight: FontWeight.w800,
                color: Colors.white,
              ).copyWith(letterSpacing: 2),
            ),
          ],
        ),
        const Spacer(),
        if (_isPublicSpaceView)
          UserSafetyMenu(
            userId: '${widget.publicSpace!['_id'] ?? ''}',
            userName: _name,
            contextType: 'space',
            iconColor: Colors.white,
            onBlocked: () {
              if (mounted) Navigator.of(context).pop();
            },
          )
        else
          _glassIcon(
            _editing || _hasPortfolioAccess
                ? Icons.more_horiz_rounded
                : Icons.lock_outline_rounded,
            _editing || _hasPortfolioAccess
                ? _openDesign
                : _showPortfolioCheckoutInfo,
            size: 42,
          ),
      ],
    ),
  );

  Widget _glassIcon(IconData icon, VoidCallback onTap, {double size = 42}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.14),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withOpacity(.34)),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      );

  Widget _hero(Size size) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
    child: SizedBox(
      height: math.max(270, size.height * .36),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            right: 0,
            child: GestureDetector(
              onTap: _editing
                  ? () => _pickImage(background: false)
                  : _isPublicSpaceView
                  ? null
                  : _requestProfileEdit,
              child: Container(
                width: 118,
                height: 138,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.18),
                  borderRadius: BorderRadius.circular(38),
                  border: Border.all(color: Colors.white, width: 2),
                  image: _imageExists(_avatarPath)
                      ? DecorationImage(
                          image: _imageProvider(_avatarPath),
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(.15),
                      blurRadius: 20,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: _imageExists(_avatarPath)
                    ? const SizedBox.expand()
                    : const Center(
                        child: Text(
                          '✿',
                          style: TextStyle(fontSize: 74, color: Colors.white),
                        ),
                      ),
              ),
            ),
          ),
          Positioned(
            left: 2,
            top: 58,
            right: 126,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      _text(
                        size: 38,
                        weight: FontWeight.w900,
                        color: Colors.white,
                      ).copyWith(
                        shadows: const [
                          Shadow(color: Colors.black26, blurRadius: 12),
                        ],
                      ),
                ),
                Text(
                  _handle,
                  style: _text(
                    size: 15,
                    weight: FontWeight.w700,
                    color: Colors.white.withOpacity(.88),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 166,
            child: GestureDetector(
              onTap: _isPublicSpaceView ? null : _editProfile,
              child: Text(
                _intro,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _text(
                  size: 22,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 2,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_website.isNotEmpty)
                  _linkPill(Icons.link, 'My website', _website),
                if (_website.isEmpty && _editing && !_isPublicSpaceView)
                  _linkPill(
                    Icons.add_link_rounded,
                    'Add website',
                    '',
                    onTap: _editProfile,
                  ),
                if (!_isPublicSpaceView && boostPurchaseEnabled) _boostPill(),
                if (_social.isNotEmpty)
                  _linkPill(Icons.camera_alt_outlined, 'Socials', _social),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _linkPill(
    IconData icon,
    String label,
    String url, {
    VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap ?? (url.isEmpty ? null : () => _launchLink(url)),
    borderRadius: BorderRadius.circular(30),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.13),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(.48)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 17),
          const SizedBox(width: 6),
          Text(
            label,
            style: _text(
              size: 13,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _boostPill() => InkWell(
    onTap: _showBoostPaywall,
    borderRadius: BorderRadius.circular(30),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFD66B).withOpacity(.96),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(.72)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFC94D).withOpacity(.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.rocket_launch_rounded,
            color: Color(0xFF392A12),
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            'Boost',
            style: _text(
              size: 13,
              weight: FontWeight.w900,
              color: const Color(0xFF392A12),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _showBoostPaywall() async {
    var selectedRadiusKm = 1;
    var selectedDays = 1;
    const pricePerKmPerDay = 55;
    const allowedRadii = [1, 2, 3, 5, 10];
    var processing = false;
    final statusResult = await BoostService().getStatus();
    final activeBoost = statusResult['success'] == true
        ? statusResult['boost'] as Map<String, dynamic>?
        : null;
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final totalPrice = selectedRadiusKm * selectedDays * pricePerKmPerDay;
          return SafeArea(
            top: false,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                22,
                12,
                22,
                22 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFFF8F7F2),
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCAC9C2),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFE7AA),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.rocket_launch_rounded,
                          color: Color(0xFF865A0B),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Boost My Profile',
                              style: GoogleFonts.fredoka(
                                color: const Color(0xFF20352C),
                                fontWeight: FontWeight.w600,
                                fontSize: 22,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              '₹55 per km per day • Separate from Premium',
                              style: TextStyle(
                                color: Color(0xFF68736E),
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                        color: const Color(0xFF526059),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (activeBoost != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE9F5DE),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF9AC98D)),
                      ),
                      child: Text(
                        'Your profile is currently boosted (${activeBoost['radiusKm']} km radius) until ${activeBoost['expiresAt'].toString().split('T').first}.',
                        style: const TextStyle(
                          color: Color(0xFF214A27),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const Text(
                    'Select Radius',
                    style: TextStyle(
                      color: Color(0xFF20352C),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: allowedRadii.map((km) {
                      final isSelected = selectedRadiusKm == km;
                      return ChoiceChip(
                        label: Text('$km km (₹${km * pricePerKmPerDay}/day)'),
                        selected: isSelected,
                        onSelected: (_) =>
                            setSheetState(() => selectedRadiusKm = km),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Duration (Days)',
                        style: TextStyle(
                          color: Color(0xFF20352C),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '$selectedDays day(s) · Total ₹$totalPrice',
                        style: const TextStyle(
                          color: Color(0xFFD93829),
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: selectedDays.toDouble(),
                    min: 1,
                    max: 30,
                    divisions: 29,
                    label: '$selectedDays day(s)',
                    onChanged: (value) =>
                        setSheetState(() => selectedDays = value.round()),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: (processing || activeBoost != null)
                          ? null
                          : () async {
                              setSheetState(() => processing = true);
                              final orderRes = await BoostService().createOrder(
                                radiusKm: selectedRadiusKm,
                                durationDays: selectedDays,
                              );
                              if (!mounted) return;
                              if (orderRes['success'] != true) {
                                setSheetState(() => processing = false);
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      orderRes['error']?.toString() ??
                                          'Could not start boost checkout',
                                    ),
                                  ),
                                );
                                return;
                              }

                              final prefs =
                                  await SharedPreferences.getInstance();
                              final email = prefs.getString('user_email') ?? '';
                              final boostId = orderRes['boostId'].toString();
                              final orderId = orderRes['orderId'].toString();
                              final amount = orderRes['amount'] as int;
                              final key = orderRes['key'].toString();

                              BoostService().openCheckout(
                                orderId: orderId,
                                amount: amount,
                                razorpayKey: key,
                                description:
                                    'Boost $selectedRadiusKm km for $selectedDays day(s)',
                                userEmail: email,
                                onSuccess: (res) async {
                                  final verified = await BoostService()
                                      .verifyPayment(
                                        boostId: boostId,
                                        orderId: res.orderId ?? orderId,
                                        paymentId: res.paymentId ?? '',
                                        signature: res.signature ?? '',
                                      );
                                  if (!mounted) return;
                                  setSheetState(() => processing = false);
                                  if (Navigator.canPop(sheetContext)) {
                                    Navigator.pop(sheetContext);
                                  }
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        verified['success'] == true
                                            ? (verified['message']
                                                      ?.toString() ??
                                                  'Profile boost activated!')
                                            : (verified['error']?.toString() ??
                                                  'Payment verification failed'),
                                      ),
                                    ),
                                  );
                                },
                                onError: (err) {
                                  if (!mounted) return;
                                  setSheetState(() => processing = false);
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        err.message ??
                                            'Payment cancelled or failed',
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                      icon: processing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.rocket_launch_rounded),
                      label: Text(
                        activeBoost != null
                            ? 'Boost Active'
                            : 'Boost Now · ₹$totalPrice ($selectedRadiusKm km · ${selectedDays}d)',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD93829),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Center(
                    child: Text(
                      'Your boost starts after secure payment confirmation.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF818780), fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _launchLink(String value) async {
    final link = value.startsWith('http') ? value : 'https://$value';
    final uri = Uri.tryParse(link);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _actionRow() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Row(
      children: [
        Expanded(
          child: _actionButton(
            'Inbox',
            Icons.mail_outline_rounded,
            true,
            () => widget.onOpenMessages?.call(),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _actionButton(
            _editing ? 'Done' : 'Edit space',
            _editing ? Icons.check_rounded : Icons.edit_outlined,
            false,
            () async {
              if (!_editing && !_hasPortfolioAccess) {
                await _showPortfolioCheckoutInfo();
                return;
              }
              _setEditing(!_editing);
              await _save();
            },
          ),
        ),
        const SizedBox(width: 9),
        _actionButton('', Icons.ios_share_rounded, false, () => _shareSpace()),
      ],
    ),
  );

  Widget _actionButton(
    String label,
    IconData icon,
    bool primary,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 48,
      padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 15 : 14),
      decoration: BoxDecoration(
        color: primary
            ? const Color(0xFFF8FBF5)
            : Colors.black.withOpacity(.24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withOpacity(primary ? .75 : .18),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: primary ? const Color(0xFF192124) : Colors.white,
            size: 19,
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _text(
                  size: 14,
                  weight: FontWeight.w800,
                  color: primary ? const Color(0xFF192124) : Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> _shareSpace() async {
    await SharePlus.instance.share(
      ShareParams(
        text: 'Take a peek at ${_name}\'s little corner on FindMyTutor ✿',
        subject: '${_name}\'s Space',
        sharePositionOrigin: shareOrigin(context),
      ),
    );
  }

  Widget _profileCard() {
    final desktop = _blocks.firstWhere(
      (block) => block.kind == 'desktop',
      orElse: () => _SpaceBlock(
        'desktop',
        'My little desktop',
        'a few things I love lately',
      ),
    );
    return Stack(
      children: [
        _profileCardStyle == 'desktop'
            ? _desktopWindow(desktop)
            : _retroProfileBoard(),
        if (_editing)
          Positioned(
            top: 11,
            right: 32,
            child: _editBubble(
              Icons.edit,
              () => _profileCardStyle == 'desktop'
                  ? _editBlock(_blocks.indexOf(desktop))
                  : _requestProfileEdit(),
            ),
          ),
      ],
    );
  }

  Widget _desktopWindow(_SpaceBlock block) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
    child: Container(
      height: 220,
      decoration: BoxDecoration(
        color: const Color(0xFFF4F4F2),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.26),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            height: 43,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            color: const Color(0xFFE5E6E5),
            child: Row(
              children: [
                const _WindowDot(const Color(0xFFFF6B63)),
                const SizedBox(width: 7),
                const _WindowDot(Color(0xFFFFC447)),
                const SizedBox(width: 7),
                const _WindowDot(Color(0xFF43C768)),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    block.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _darkLabel,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.search, color: Color(0xFF8A8D8E), size: 20),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 105,
                  color: const Color(0xFFEDEDEC),
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FAVORITES',
                        style: _text(
                          size: 9,
                          weight: FontWeight.w800,
                          color: const Color(0xFF7D8588),
                        ),
                      ),
                      const SizedBox(height: 9),
                      _desktopSide(Icons.airplay, 'Airdrop'),
                      _desktopSide(Icons.access_time, 'Recents'),
                      _desktopSide(Icons.folder_open, 'Things I love'),
                      _desktopSide(Icons.music_note, 'My music'),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RECENT',
                          style: _text(
                            size: 12,
                            weight: FontWeight.w800,
                            color: const Color(0xFF7D8588),
                          ),
                        ),
                        Text(
                          block.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _text(size: 16, weight: FontWeight.w900),
                        ),
                        const SizedBox(height: 9),
                        Expanded(
                          child: block.items.isEmpty
                              ? Center(
                                  child: Text(
                                    'edit card to add a note',
                                    style: _text(
                                      size: 10,
                                      color: const Color(0xFF858A8D),
                                    ),
                                  ),
                                )
                              : Align(
                                  alignment: Alignment.topLeft,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (
                                        var index = 0;
                                        index < math.min(3, block.items.length);
                                        index++
                                      ) ...[
                                        if (index > 0)
                                          Divider(
                                            height: 7,
                                            thickness: .6,
                                            color: const Color(
                                              0xFF8C9295,
                                            ).withOpacity(.3),
                                          ),
                                        Text(
                                          block.items[index],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: _text(
                                            size: 11,
                                            weight: FontWeight.w600,
                                            color: const Color(0xFF50585C),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  void _requestProfileEdit() {
    if (!_editing) {
      _showPortfolioCheckoutInfo();
    } else {
      _editProfile();
    }
  }

  Widget _retroProfileBoard() {
    final interests = _blocks.firstWhere(
      (block) => block.kind == 'interests',
      orElse: () => _SpaceBlock('interests', 'Interests', 'books · art · chai'),
    );
    final about = _blocks.firstWhere(
      (block) => block.kind == 'about',
      orElse: () => _SpaceBlock(
        'about',
        'What I do',
        'Learning something new every day.',
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFD6D8E0),
          border: Border.all(color: Colors.white.withOpacity(.48)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.23),
              blurRadius: 20,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.language, color: Color(0xFF6C9CA7), size: 18),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 14,
                      color: Color(0xFF333A42),
                    ),
                  ),
                ),
                InkWell(
                  onTap: _editing ? _editProfile : null,
                  child: Text(
                    'profile  |  links',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      decoration: TextDecoration.underline,
                      color: _editing
                          ? const Color(0xFF355EAE)
                          : const Color(0xFF333A42),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(child: _boardTabButton('ABOUT ME')),
                const SizedBox(width: 8),
                Expanded(child: _boardTabButton('INTERESTS')),
              ],
            ),
            Container(
              width: double.infinity,
              color: const Color(0xFFF8F8FA),
              padding: const EdgeInsets.all(9),
              child: _boardTab == 'ABOUT ME'
                  ? _boardAboutContents(about, interests)
                  : _boardInterestContents(interests),
            ),
          ],
        ),
      ),
    );
  }

  Widget _boardTabButton(String label) => InkWell(
    onTap: () => setState(() => _boardTab = label),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 5),
      decoration: BoxDecoration(
        color: _boardTab == label
            ? const Color(0xFFF8F8FA)
            : Colors.transparent,
        border: Border(
          bottom: BorderSide(
            color: _boardTab == label ? Colors.white : const Color(0xFFB9BBC3),
          ),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: _boardTab == label
              ? const Color(0xFF34383D)
              : const Color(0xFF777A82),
        ),
      ),
    ),
  );

  Widget _boardAboutContents(_SpaceBlock about, _SpaceBlock interests) =>
      Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 92,
                child: Column(
                  children: [
                    Text(
                      _handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        color: Color(0xFF555A65),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _role == 'teacher'
                          ? 'teacher · mentor'
                          : 'student · dreamer',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 9,
                        color: Color(0xFF6E7380),
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _editing
                          ? () => _pickImage(background: false)
                          : _requestProfileEdit,
                      child: Container(
                        height: 112,
                        width: 92,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: _colors[0].withOpacity(.55),
                          borderRadius: BorderRadius.circular(10),
                          image: _imageExists(_avatarPath)
                              ? DecorationImage(
                                  image: _imageProvider(_avatarPath),
                                  fit: BoxFit.cover,
                                  alignment: Alignment.center,
                                )
                              : null,
                        ),
                        child: _imageExists(_avatarPath)
                            ? const SizedBox.expand()
                            : const Center(
                                child: Text(
                                  '✿',
                                  style: TextStyle(
                                    fontSize: 42,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '▰  ARCHIVE\n↳  LINKS',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9,
                          height: 1.7,
                          color: Color(0xFF737986),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _boardTextBox(
                            'WHAT I ADORE',
                            _intro,
                            onTap: _editProfile,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _boardTextBox(
                            _role == 'teacher' ? 'WHAT I TEACH' : 'WHAT I DO',
                            about.body,
                            onTap: () => _editBlock(_blocks.indexOf(about)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(children: List.generate(3, _boardPhotoTile)),
                    const SizedBox(height: 8),
                    _boardTextBox(
                      'YES♡YES',
                      interests.body,
                      maxLines: 3,
                      onTap: () => _editBlock(_blocks.indexOf(interests)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _social.isNotEmpty
                  ? '■ find me at  $_social'
                  : '■ a tiny space made with ♡',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 9,
                color: Color(0xFF858993),
              ),
            ),
          ),
        ],
      );

  Widget _boardInterestContents(_SpaceBlock interests) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'THINGS I KEEP CLOSE',
        style: _text(
          size: 12,
          weight: FontWeight.w900,
          color: const Color(0xFF41454D),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        interests.body,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          height: 1.55,
          color: Color(0xFF5B5F68),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: List.generate(3, _boardPhotoTile)),
      const SizedBox(height: 8),
      Text(
        'currently collecting little moments and big ideas  ✧',
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          color: Color(0xFF737986),
        ),
      ),
    ],
  );

  Widget _boardTextBox(
    String title,
    String body, {
    int maxLines = 6,
    VoidCallback? onTap,
  }) => InkWell(
    onTap: _editing ? onTap : null,
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 79),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF9DA0A8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              fontWeight: FontWeight.w900,
              color: Color(0xFF444851),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              height: 1.25,
              color: Color(0xFF5E626B),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _boardPhotoTile(int index) => Expanded(
    child: Padding(
      padding: EdgeInsets.only(right: index == 2 ? 0 : 6),
      child: InkWell(
        onTap: _editing ? () => _pickBoardPhoto(index) : null,
        child: Container(
          height: 70,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _colors[index].withOpacity(.43),
            borderRadius: BorderRadius.circular(7),
          ),
          child: _imageExists(_boardPhotos[index])
              ? _spaceImage(_boardPhotos[index])
              : Center(
                  child: Icon(
                    _editing
                        ? Icons.add_photo_alternate_outlined
                        : Icons.auto_awesome,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
        ),
      ),
    ),
  );

  static const _darkLabel = TextStyle(
    color: Color(0xFF45494A),
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  Widget _desktopSide(IconData icon, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFF7E9FB5)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF70777A), fontSize: 10),
          ),
        ),
      ],
    ),
  );

  Widget _blockTile(int index) {
    final block = _blocks[index];
    final child = switch (block.kind) {
      'desktop' => const SizedBox.shrink(),
      'playlist' => _musicCard(block),
      'guestbook' => _guestbook(block),
      'element' || 'elements' => _elementBlockView(block),
      'sticker' => _sticker(block),
      'video' => _videoBlock(block),
      'interests' => _interestBlock(block),
      'testimonial' => _quoteBlock(block),
      _ => _textBlock(block),
    };
    if (block.kind == 'desktop') return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        block.kind == 'element' || block.kind == 'elements' ? 0 : 16,
      ),
      child: Stack(
        children: [
          Transform.rotate(
            angle: block.rotation,
            child: Transform.scale(scale: block.scale, child: child),
          ),
          if (_editing)
            Positioned(
              top: 7,
              right: 7,
              child: Row(
                children: [
                  if (block.kind != 'element' && block.kind != 'elements')
                    _editBubble(Icons.edit, () => _editBlock(index)),
                  const SizedBox(width: 5),
                  if (block.kind != 'element' && block.kind != 'elements')
                    _editBubble(Icons.rotate_right, () {
                      setState(
                        () => block.rotation = (block.rotation + .12) % 6.28,
                      );
                      _save();
                    }),
                  const SizedBox(width: 5),
                  if (block.kind != 'element' && block.kind != 'elements')
                    _editBubble(Icons.zoom_in, () {
                      setState(
                        () => block.scale = block.scale >= 1.12
                            ? .9
                            : block.scale + .06,
                      );
                      _save();
                    }),
                  const SizedBox(width: 5),
                  _editBubble(
                    Icons.keyboard_arrow_up,
                    () => _moveBlock(index, -1),
                  ),
                  const SizedBox(width: 5),
                  _editBubble(
                    Icons.keyboard_arrow_down,
                    () => _moveBlock(index, 1),
                  ),
                  if (block.kind != 'elements') ...[
                    const SizedBox(width: 5),
                    _editBubble(Icons.close, () {
                      setState(() => _blocks.removeAt(index));
                      _save();
                    }),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _editBubble(IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Container(
      width: 31,
      height: 31,
      decoration: BoxDecoration(
        color: const Color(0xFF17212A).withOpacity(.78),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 17, color: Colors.white),
    ),
  );

  Widget _textBlock(_SpaceBlock block) => _paperCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _blockKicker(block.kind),
        const SizedBox(height: 9),
        Text(block.title, style: _text(size: 22, weight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(
          block.body,
          style: _text(size: 14, color: const Color(0xFF525A5B)),
        ),
      ],
    ),
  );

  Widget _interestBlock(_SpaceBlock block) => _paperCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _blockKicker('interests'),
        const SizedBox(height: 7),
        Text(block.title, style: _text(size: 20, weight: FontWeight.w900)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: block.body
              .split(RegExp(r'[·,]'))
              .where((e) => e.trim().isNotEmpty)
              .take(8)
              .map(
                (tag) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _colors[0].withOpacity(.24),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tag.trim(),
                    style: _text(size: 12, weight: FontWeight.w700),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    ),
  );

  Widget _quoteBlock(_SpaceBlock block) => _paperCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '“',
          style: _text(size: 42, weight: FontWeight.w900, color: _colors[2]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                block.title,
                style: _text(size: 18, weight: FontWeight.w900),
              ),
              const SizedBox(height: 5),
              Text(
                block.body,
                style: _text(
                  size: 14,
                  color: const Color(0xFF525A5B),
                  italic: true,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _elementBlockView(_SpaceBlock block) {
    if (block.canvasItems.isEmpty) return const SizedBox.shrink();
    final selected = block.canvasItems
        .where((item) => item.id == _selectedCanvasItemId)
        .firstOrNull;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: block.elementSpace,
            width: constraints.maxWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: block.canvasItems
                  .map(
                    (item) =>
                        _positionCanvasItem(item, block, constraints.maxWidth),
                  )
                  .toList(),
            ),
          ),
          if (_editing && selected != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _paperCard(child: _canvasItemTools()),
            ),
        ],
      ),
    );
  }

  Widget _positionCanvasItem(
    _CanvasItem item,
    _SpaceBlock block,
    double documentWidth,
  ) {
    final dimensions = switch (item.type) {
      'photo' => const Size(190, 150),
      'sticker' => const Size(74, 74),
      _ => const Size(172, 92),
    };
    final selected = _editing && _selectedCanvasItemId == item.id;
    return Positioned(
      left: item.x * documentWidth - dimensions.width / 2,
      top: item.y - dimensions.height / 2,
      width: dimensions.width,
      height: dimensions.height,
      child: Listener(
        onPointerDown: !_editing
            ? null
            : (event) {
                _elementPointers[event.pointer] = event.localPosition;
                if (_elementPointers.length == 2) {
                  final points = _elementPointers.values.take(2).toList();
                  final vector = points[1] - points[0];
                  _pinchStarts[item.id] = (
                    vector.distance,
                    math.atan2(vector.dy, vector.dx),
                    item.scale,
                    item.rotation,
                  );
                }
                setState(() => _bringElementToFront(block, item));
              },
        onPointerMove: !_editing
            ? null
            : (event) {
                if (!_elementPointers.containsKey(event.pointer)) return;
                _elementPointers[event.pointer] = event.localPosition;
                if (_elementPointers.length < 2) return;
                final start = _pinchStarts[item.id];
                if (start == null) return;
                final points = _elementPointers.values.take(2).toList();
                final vector = points[1] - points[0];
                final distance = vector.distance;
                final angle = math.atan2(vector.dy, vector.dx);
                if (start.$1 == 0) return;
                setState(() {
                  item.scale = (start.$3 * distance / start.$1)
                      .clamp(.35, 3.2)
                      .toDouble();
                  item.rotation = start.$4 + angle - start.$2;
                  _refreshElementsSpace(block);
                });
              },
        onPointerUp: !_editing
            ? null
            : (event) {
                _elementPointers.remove(event.pointer);
                _pinchStarts.remove(item.id);
                if (_elementPointers.isEmpty) _save();
              },
        onPointerCancel: !_editing
            ? null
            : (event) {
                _elementPointers.remove(event.pointer);
                _pinchStarts.remove(item.id);
                if (_elementPointers.isEmpty) _save();
              },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _editing
              ? () => setState(() => _bringElementToFront(block, item))
              : null,
          onPanStart: !_editing
              ? null
              : (_) => setState(() => _selectedCanvasItemId = item.id),
          onPanUpdate: !_editing
              ? null
              : (details) {
                  if (_elementPointers.length > 1) return;
                  setState(() {
                    item.x = (item.x + details.delta.dx / documentWidth)
                        .clamp(.03, .97)
                        .toDouble();
                    item.y = math.max(
                      dimensions.height * item.scale / 2 + 15,
                      item.y + details.delta.dy,
                    );
                    _refreshElementsSpace(block);
                  });
                },
          onPanEnd: !_editing ? null : (_) => _save(),
          child: Transform.rotate(
            angle: item.rotation,
            child: Transform.scale(
              scale: item.scale,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: _canvasElement(item, selected)),
                  if (selected) ...[
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _DottedSelectionPainter()),
                      ),
                    ),
                    Positioned(
                      top: -15,
                      left: -15,
                      child: _transformHandle(Icons.close_rounded, () {
                        setState(() {
                          block.canvasItems.remove(item);
                          _refreshElementsSpace(block);
                          if (block.canvasItems.isEmpty) _blocks.remove(block);
                          _selectedCanvasItemId = null;
                        });
                        _save();
                      }),
                    ),
                    Positioned(
                      top: -15,
                      right: -15,
                      child: _transformHandle(
                        Icons.autorenew_rounded,
                        () {},
                        onDrag: (delta) {
                          setState(() => item.rotation += delta.dx * .012);
                        },
                      ),
                    ),
                    Positioned(
                      right: -15,
                      bottom: -15,
                      child: _transformHandle(
                        Icons.open_in_full_rounded,
                        () {},
                        onDrag: (delta) {
                          setState(() {
                            item.scale =
                                (item.scale + (delta.dx + delta.dy) * .004)
                                    .clamp(.35, 3.2)
                                    .toDouble();
                            _refreshElementsSpace(block);
                          });
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _transformHandle(
    IconData icon,
    VoidCallback onTap, {
    ValueChanged<Offset>? onDrag,
  }) => GestureDetector(
    onPanUpdate: onDrag == null ? null : (details) => onDrag(details.delta),
    onPanEnd: onDrag == null ? null : (_) => _save(),
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFB9C4CF)),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5)],
        ),
        child: Icon(icon, size: 17, color: const Color(0xFF263238)),
      ),
    ),
  );

  Widget _canvasElement(_CanvasItem item, bool selected) {
    if (item.type == 'photo') {
      final image = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: item.blur, sigmaY: item.blur),
        child: Transform.scale(
          scale: item.cropZoom,
          child: Image(
            image: _imageProvider(item.imagePath),
            width: 190,
            height: 150,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) => const ColoredBox(
              color: Color(0xFFE5E5E5),
              child: Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
      );
      final clipped = switch (item.shape) {
        'circle' => ClipOval(child: image),
        'heart' => ClipPath(clipper: _HeartClipper(), child: image),
        'square' => ClipRect(child: image),
        _ => ClipRRect(borderRadius: BorderRadius.circular(18), child: image),
      };
      return Container(
        width: 190,
        height: 150,
        decoration: BoxDecoration(
          shape: item.shape == 'circle' ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: item.shape == 'circle'
              ? null
              : BorderRadius.circular(18),
          border: selected
              ? Border.all(color: const Color(0xFF278DFF), width: 3)
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.2),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: clipped,
      );
    }
    if (item.type == 'sticker') {
      return Center(
        child: Container(
          decoration: selected
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF278DFF), width: 2),
                )
              : null,
          padding: const EdgeInsets.all(4),
          child: Text(
            item.content,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 50, color: Color(item.colorValue)),
          ),
        ),
      );
    }
    final textStyle = TextStyle(
      fontFamily: _font == 'Mono'
          ? 'monospace'
          : _font == 'Serif'
          ? 'Georgia'
          : null,
      fontSize: 16,
      height: 1.15,
      fontWeight: FontWeight.w700,
      color: Color(item.colorValue),
    );
    final text = Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          item.content,
          textAlign: TextAlign.center,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: textStyle,
        ),
      ),
    );
    final decoration = switch (item.shape) {
      'pill' => BoxDecoration(
        color: const Color(0xFFF9F6E9).withOpacity(.95),
        borderRadius: BorderRadius.circular(40),
      ),
      'note' => BoxDecoration(
        color: const Color(0xFFFFF4BB).withOpacity(.96),
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(1, 3)),
        ],
      ),
      'bubble' => BoxDecoration(
        color: const Color(0xFFF5F7FF).withOpacity(.96),
        borderRadius: BorderRadius.circular(18),
      ),
      _ => null,
    };
    return Container(
      width: 172,
      height: 92,
      decoration: BoxDecoration(
        color: decoration?.color,
        borderRadius: decoration?.borderRadius,
        border: selected
            ? Border.all(color: const Color(0xFF278DFF), width: 2)
            : null,
        boxShadow: decoration?.boxShadow,
      ),
      child: text,
    );
  }

  _SpaceBlock? _selectedCanvasBlock() {
    for (final block in _blocks) {
      if ((block.kind == 'element' || block.kind == 'elements') &&
          block.canvasItems.any((item) => item.id == _selectedCanvasItemId)) {
        return block;
      }
    }
    return null;
  }

  Widget _canvasItemTools() {
    final block = _selectedCanvasBlock();
    if (block == null || block.canvasItems.isEmpty) {
      return const SizedBox.shrink();
    }
    final item = block.canvasItems.firstWhere(
      (entry) => entry.id == _selectedCanvasItemId,
    );
    final photo = item.type == 'photo';
    final text = item.type == 'text';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                photo
                    ? 'PHOTO OPTIONS'
                    : text
                    ? 'TEXT OPTIONS'
                    : 'STICKER OPTIONS',
                style: _text(
                  size: 10,
                  weight: FontWeight.w900,
                  color: const Color(0xFF657075),
                ).copyWith(letterSpacing: 1),
              ),
              const Spacer(),
              if (text)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Edit text',
                  onPressed: () => _editCanvasText(item),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Delete',
                onPressed: () {
                  setState(() {
                    block.canvasItems.removeWhere(
                      (entry) => entry.id == item.id,
                    );
                    _refreshElementsSpace(block);
                    if (block.canvasItems.isEmpty) _blocks.remove(block);
                  });
                  _selectedCanvasItemId = null;
                  _save();
                },
                icon: const Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: Color(0xFFB94150),
                ),
              ),
            ],
          ),
          if (photo) ...[
            Wrap(
              spacing: 6,
              children: [
                for (final shape in ['rounded', 'circle', 'square', 'heart'])
                  ChoiceChip(
                    label: Text(shape),
                    selected: item.shape == shape,
                    onSelected: (_) {
                      setState(() => item.shape = shape);
                      _save();
                    },
                  ),
              ],
            ),
            _canvasSlider(
              'Crop / zoom',
              item.cropZoom,
              1,
              2.5,
              (value) => item.cropZoom = value,
              item,
            ),
            _canvasSlider(
              'Blur',
              item.blur,
              0,
              12,
              (value) => item.blur = value,
              item,
            ),
          ] else if (text) ...[
            Wrap(
              spacing: 6,
              children: [
                for (final shape in ['plain', 'note', 'pill', 'bubble'])
                  ChoiceChip(
                    label: Text(shape),
                    selected: item.shape == shape,
                    onSelected: (_) {
                      setState(() => item.shape = shape);
                      _save();
                    },
                  ),
              ],
            ),
            Wrap(
              spacing: 9,
              children: [
                for (final color in [
                  Colors.black,
                  Colors.white,
                  const Color(0xFF3278B7),
                  const Color(0xFFB84768),
                  const Color(0xFF754E9D),
                ])
                  InkWell(
                    onTap: () {
                      setState(() => item.colorValue = color.value);
                      _save();
                    },
                    child: Container(
                      width: 25,
                      height: 25,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black26, width: 1),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 3),
          Text(
            'Drag to move · pinch to resize · twist to rotate',
            style: _text(size: 11, color: const Color(0xFF687176)),
          ),
        ],
      ),
    );
  }

  Widget _canvasSlider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> update,
    _CanvasItem item,
  ) => Row(
    children: [
      SizedBox(
        width: 82,
        child: Text(label, style: _text(size: 12, weight: FontWeight.w600)),
      ),
      Expanded(
        child: Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          onChanged: (next) => setState(() => update(next)),
          onChangeEnd: (_) => _save(),
        ),
      ),
      SizedBox(
        width: 32,
        child: Text(
          value.toStringAsFixed(1),
          textAlign: TextAlign.end,
          style: _text(size: 10, color: const Color(0xFF687176)),
        ),
      ),
    ],
  );

  Future<void> _addCanvasPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 2200,
    );
    if (picked == null) return;
    final item = _CanvasItem.photo(picked.path);
    late final _SpaceBlock layer;
    setState(() {
      layer = _addElementToLayer(item);
      _selectedCanvasItemId = item.id;
    });
    await _uploadAndPersistImage(
      localPath: picked.path,
      onUploaded: (url) => item.imagePath = url,
      onFailure: () {
        layer.canvasItems.remove(item);
        _refreshElementsSpace(layer);
        if (layer.canvasItems.isEmpty) _blocks.remove(layer);
        _selectedCanvasItemId = null;
      },
    );
  }

  Future<void> _addCanvasText() async {
    final controller = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add a little note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Write anything you like…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (content == null || content.isEmpty) return;
    final item = _CanvasItem.text(content);
    setState(() {
      _addElementToLayer(item);
      _selectedCanvasItemId = item.id;
    });
    await _save();
  }

  Future<void> _editCanvasText(_CanvasItem item) async {
    final controller = TextEditingController(text: item.content);
    final content = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit your note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (content == null || content.isEmpty) return;
    setState(() => item.content = content);
    await _save();
  }

  Future<void> _showCanvasStickers() async {
    const stickers = [
      '✦',
      '♡',
      '☁',
      '🌸',
      '⭐',
      '🔥',
      '📚',
      '🦋',
      '✿',
      '☀',
      '🎧',
      '🍓',
      '🌙',
      '🪴',
      '💫',
      '🧸',
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF202124),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => _EditorSheet(
        title: 'Pick a sticker',
        child: GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: stickers
              .map(
                (sticker) => InkWell(
                  onTap: () {
                    final item = _CanvasItem.sticker(sticker);
                    setState(() {
                      _addElementToLayer(item);
                      _selectedCanvasItemId = item.id;
                    });
                    _save();
                    Navigator.pop(sheetContext);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.08),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(
                        sticker,
                        style: const TextStyle(fontSize: 34),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Widget _videoBlock(_SpaceBlock block) => InkWell(
    onTap: () {
      if (block.link.isNotEmpty) _launchLink(block.link);
    },
    child: _paperCard(
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: _colors[1].withOpacity(.52),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              size: 42,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  block.title,
                  style: _text(size: 18, weight: FontWeight.w900),
                ),
                const SizedBox(height: 5),
                Text(
                  block.body,
                  style: _text(size: 13, color: const Color(0xFF5B6263)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _sticker(_SpaceBlock block) => Center(
    child: Container(
      padding: const EdgeInsets.all(8),
      child: Text(
        block.body.isEmpty ? '✦' : block.body,
        style: const TextStyle(fontSize: 54),
      ),
    ),
  );

  Widget _musicCard(_SpaceBlock block) {
    final cassette = _playerStyle == 0;
    final vinyl = _playerStyle == 2;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cassette
            ? const Color(0xFF5D6655)
            : vinyl
            ? const Color(0xFF222529)
            : const Color(0xFFF4F1E9),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withOpacity(.48),
          width: cassette ? 2 : 0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.12),
            blurRadius: 15,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.music_note,
                color: cassette || vinyl ? Colors.white : _colors[2],
                size: 18,
              ),
              const SizedBox(width: 7),
              Text(
                block.title,
                style: _text(
                  size: 17,
                  weight: FontWeight.w900,
                  color: cassette || vinyl
                      ? Colors.white
                      : const Color(0xFF202629),
                ),
              ),
              const Spacer(),
              Text(
                'ON REPEAT',
                style: _text(
                  size: 9,
                  weight: FontWeight.w800,
                  color: cassette || vinyl
                      ? Colors.white70
                      : const Color(0xFF737779),
                ).copyWith(letterSpacing: 1.4),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Container(
            height: 126,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: cassette
                    ? [const Color(0xFFFFC1CE), const Color(0xFFEA7187)]
                    : [_colors[0], _colors[1]],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.16),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: vinyl
                  ? Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF161719),
                        border: Border.all(
                          color: Colors.white.withOpacity(.28),
                          width: 7,
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _colors[0],
                          ),
                        ),
                      ),
                    )
                  : cassette
                  ? _cassetteDrawing()
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.album, size: 55, color: Colors.white),
                        const SizedBox(width: 13),
                        Text(
                          'your soundtrack',
                          style: _text(
                            size: 17,
                            weight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  _playlistUrl.isEmpty
                      ? 'Add a Spotify or YouTube playlist'
                      : 'Your soundtrack · tap to listen',
                  style: _text(
                    size: 12,
                    weight: FontWeight.w600,
                    color: cassette || vinyl
                        ? Colors.white70
                        : const Color(0xFF696F70),
                  ),
                ),
              ),
              InkWell(
                onTap: _playlistUrl.isEmpty
                    ? () => _editBlock(_blocks.indexOf(block))
                    : () => _launchLink(_playlistUrl),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: cassette || vinyl
                        ? Colors.white.withOpacity(.16)
                        : _colors[1].withOpacity(.35),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _playlistUrl.isEmpty ? Icons.add : Icons.play_arrow_rounded,
                    color: cassette || vinyl
                        ? Colors.white
                        : const Color(0xFF202629),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cassetteDrawing() => Container(
    width: 214,
    height: 94,
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFF1E4), Color(0xFFFFC1C7)],
      ),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: Colors.white.withOpacity(.9), width: 3),
    ),
    child: Column(
      children: [
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _reel(),
              Container(
                width: 58,
                height: 23,
                decoration: BoxDecoration(
                  color: const Color(0xFF7C6E72),
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              _reel(),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'YOUR MIXTAPE  ·  SIDE A',
          style: _text(
            size: 8,
            weight: FontWeight.w900,
            color: const Color(0xFF8A4F5B),
          ).copyWith(letterSpacing: 1.2),
        ),
      ],
    ),
  );

  Widget _reel() => Container(
    width: 31,
    height: 31,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFFF2F0E9),
      border: Border.all(color: const Color(0xFFB89EA1), width: 3),
    ),
    child: const Center(
      child: Icon(Icons.circle, size: 9, color: Color(0xFF8E7477)),
    ),
  );

  Widget _guestbook(_SpaceBlock block) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Colors.black.withOpacity(.42),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withOpacity(.28)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.chat_bubble_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              block.title,
              style: _text(
                size: 19,
                weight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const Spacer(),
            Text(
              'OPEN WALL',
              style: _text(
                size: 9,
                weight: FontWeight.w800,
                color: Colors.white70,
              ).copyWith(letterSpacing: 1.3),
            ),
          ],
        ),
        const SizedBox(height: 15),
        _guestLine('✿', _name, block.body),
        const SizedBox(height: 12),
        _guestLine('☁', 'a friend', 'your space feels like you ♡'),
        if (!_isPublicSpaceView) ...[
          const SizedBox(height: 14),
          InkWell(
            onTap: () => _leaveNote(block),
            child: Row(
              children: [
                const Icon(
                  Icons.edit_outlined,
                  color: Colors.white70,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Leave a little note',
                  style: _text(
                    size: 14,
                    weight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  Widget _guestLine(String face, String name, String message) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _colors[0].withOpacity(.75),
        ),
        child: Center(child: Text(face, style: const TextStyle(fontSize: 18))),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: _text(
                size: 14,
                weight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              message,
              style: _text(size: 13, color: Colors.white.withOpacity(.9)),
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> _leaveNote(_SpaceBlock block) async {
    final note = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave a little note'),
        content: TextField(
          controller: note,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Say something kind…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              setState(
                () => block.body = note.text.trim().isEmpty
                    ? block.body
                    : note.text.trim(),
              );
              Navigator.pop(context);
              _save();
            },
            child: const Text('Post'),
          ),
        ],
      ),
    );
  }

  Widget _blockKicker(String kind) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: _colors[0].withOpacity(.25),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      switch (kind) {
        'education' => 'LEARNING LOG',
        'projects' => 'MADE WITH LOVE',
        'achievement' => 'LITTLE WINS',
        _ => 'ABOUT ME',
      },
      style: _text(
        size: 9,
        weight: FontWeight.w900,
        color: const Color(0xFF354548),
      ).copyWith(letterSpacing: 1.1),
    ),
  );

  Widget _paperCard({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: const Color(0xFFF6F5EF),
      borderRadius: BorderRadius.circular(21),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(.16),
          blurRadius: 15,
          offset: const Offset(0, 9),
        ),
      ],
    ),
    child: child,
  );

  Widget _footer() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
    child: Center(
      child: Text(
        'thanks for visiting',
        style: _text(
          size: 15,
          weight: FontWeight.w800,
          color: Colors.white.withOpacity(.9),
        ),
      ),
    ),
  );
}

class _CommunityPostcardPainter extends CustomPainter {
  const _CommunityPostcardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 112, size.height / 88);
    canvas.save();
    canvas.translate(
      (size.width - 112 * scale) / 2,
      (size.height - 88 * scale) / 2,
    );
    canvas.scale(scale);

    final shadow = Paint()
      ..color = const Color(0x252C382F)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(const Rect.fromLTWH(21, 71, 73, 10), shadow);

    // A tucked note peeking from behind the postcard.
    canvas.save();
    canvas.translate(66, 43);
    canvas.rotate(.11);
    final back = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-21, -31, 45, 59),
      const Radius.circular(5),
    );
    canvas.drawRRect(back, Paint()..color = const Color(0xFFF3BDA5));
    canvas.drawRRect(
      back,
      Paint()
        ..color = const Color(0xFF9A604C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(48, 43);
    canvas.rotate(-.075);
    final card = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-23, -32, 49, 64),
      const Radius.circular(5),
    );
    canvas.drawShadow(Path()..addRRect(card), const Color(0x44304034), 4, true);
    canvas.drawRRect(card, Paint()..color = const Color(0xFFFFFEF8));
    canvas.drawRRect(
      card,
      Paint()
        ..color = const Color(0xFF315747)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final photo = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-18, -26, 39, 25),
      const Radius.circular(3),
    );
    canvas.save();
    canvas.clipRRect(photo);
    canvas.drawRect(
      photo.outerRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB9D8DE), Color(0xFFE7D5A7)],
        ).createShader(photo.outerRect),
    );
    canvas.drawCircle(
      const Offset(11, -19),
      4,
      Paint()..color = const Color(0xFFFFD276),
    );
    final hill = Path()
      ..moveTo(-19, -4)
      ..quadraticBezierTo(-7, -20, 1, -8)
      ..quadraticBezierTo(10, -19, 22, -5)
      ..lineTo(22, 0)
      ..lineTo(-19, 0)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF668A69));
    canvas.restore();

    final ink = Paint()
      ..color = const Color(0xFF426653)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-17, 7), const Offset(16, 7), ink);
    canvas.drawLine(
      const Offset(-17, 12),
      const Offset(7, 12),
      ink..color = const Color(0xFFB8C4B4),
    );
    canvas.drawCircle(
      const Offset(-16, 23),
      2.1,
      Paint()..color = const Color(0xFF92B76E),
    );
    canvas.drawLine(
      const Offset(-10, 23),
      const Offset(15, 23),
      ink..color = const Color(0xFFB8C4B4),
    );
    canvas.restore();

    // Tiny leaf sprig and hand-drawn star give the postcard its own flourish.
    final sprig = Paint()
      ..color = const Color(0xFF416D49)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(15, 67), const Offset(25, 50), sprig);
    final leafPaint = Paint()..color = const Color(0xFF8CAF72);
    canvas.drawOval(const Rect.fromLTWH(12, 55, 8, 4), leafPaint);
    canvas.drawOval(const Rect.fromLTWH(20, 48, 8, 4), leafPaint);
    final star = Path()
      ..moveTo(91, 9)
      ..lineTo(94, 17)
      ..lineTo(102, 20)
      ..lineTo(94, 23)
      ..lineTo(91, 31)
      ..lineTo(88, 23)
      ..lineTo(80, 20)
      ..lineTo(88, 17)
      ..close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFF0B94D));
    canvas.drawCircle(
      const Offset(76, 58),
      2.2,
      Paint()..color = const Color(0xFFD9876C),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CommunityPostcardPainter oldDelegate) => false;
}

class _SpaceBlock {
  String kind;
  String title;
  String body;
  String imagePath;
  String link;
  List<String> items;
  List<_CanvasItem> canvasItems;
  double elementSpace;
  double scale;
  double rotation;
  _SpaceBlock(
    this.kind,
    this.title,
    this.body, {
    this.imagePath = '',
    this.link = '',
    this.items = const [],
    List<_CanvasItem>? canvasItems,
    this.elementSpace = 230,
    this.scale = 1,
    this.rotation = 0,
  }) : canvasItems = canvasItems ?? <_CanvasItem>[];
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'title': title,
    'body': body,
    'imagePath': imagePath,
    'link': link,
    'items': items,
    'canvasItems': canvasItems.map((item) => item.toJson()).toList(),
    'elementSpace': elementSpace,
    'scale': scale,
    'rotation': rotation,
  };
  factory _SpaceBlock.fromJson(Map<String, dynamic> json) {
    final originalKind = json['kind'] as String? ?? 'about';
    final imagePath = json['imagePath'] as String? ?? '';
    final canvasItems =
        (json['canvasItems'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map(_CanvasItem.fromJson)
            .toList() ??
        <_CanvasItem>[];
    if (originalKind == 'photos' &&
        canvasItems.isEmpty &&
        imagePath.isNotEmpty) {
      canvasItems.add(_CanvasItem.photo(imagePath));
    }
    return _SpaceBlock(
      originalKind,
      json['title'] as String? ?? 'A little something',
      json['body'] as String? ?? 'Make this yours',
      imagePath: imagePath,
      link: json['link'] as String? ?? '',
      items:
          (json['items'] as List<dynamic>?)?.whereType<String>().toList() ??
          const [],
      canvasItems: canvasItems,
      elementSpace: (json['elementSpace'] as num?)?.toDouble() ?? 230,
      scale: (json['scale'] as num?)?.toDouble() ?? 1,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
    );
  }
}

class _CanvasItem {
  final String id;
  final String type;
  String content;
  String imagePath;
  double x;
  double y;
  double scale;
  double rotation;
  double blur;
  double cropZoom;
  String shape;
  int colorValue;

  _CanvasItem({
    String? id,
    required this.type,
    this.content = '',
    this.imagePath = '',
    this.x = .5,
    this.y = 500,
    this.scale = 1,
    this.rotation = 0,
    this.blur = 0,
    this.cropZoom = 1,
    this.shape = 'rounded',
    this.colorValue = 0xFFFFFFFF,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  factory _CanvasItem.photo(String path) =>
      _CanvasItem(type: 'photo', imagePath: path);
  factory _CanvasItem.text(String text) => _CanvasItem(
    type: 'text',
    content: text,
    shape: 'plain',
    colorValue: 0xFF263238,
  );
  factory _CanvasItem.sticker(String sticker) =>
      _CanvasItem(type: 'sticker', content: sticker, shape: 'plain');

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'content': content,
    'imagePath': imagePath,
    'x': x,
    'y': y,
    'scale': scale,
    'rotation': rotation,
    'blur': blur,
    'cropZoom': cropZoom,
    'shape': shape,
    'colorValue': colorValue,
  };

  factory _CanvasItem.fromJson(Map<String, dynamic> json) {
    final savedY = (json['y'] as num?)?.toDouble() ?? 500;
    return _CanvasItem(
      id: json['id'] as String?,
      type: json['type'] as String? ?? 'text',
      content: json['content'] as String? ?? '',
      imagePath: json['imagePath'] as String? ?? '',
      x: (json['x'] as num?)?.toDouble() ?? .5,
      // Older canvas positions were normalized inside a small box.
      y: savedY <= 1 ? 470 + savedY * 260 : savedY,
      scale: (json['scale'] as num?)?.toDouble() ?? 1,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
      blur: (json['blur'] as num?)?.toDouble() ?? 0,
      cropZoom: (json['cropZoom'] as num?)?.toDouble() ?? 1,
      shape: json['shape'] as String? ?? 'rounded',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
    );
  }
}

class _HeartClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width / 2, size.height * .92);
    path.cubicTo(
      size.width * .38,
      size.height * .78,
      size.width * .02,
      size.height * .48,
      size.width * .02,
      size.height * .27,
    );
    path.cubicTo(
      size.width * .02,
      size.height * .03,
      size.width * .34,
      size.height * .02,
      size.width / 2,
      size.height * .24,
    );
    path.cubicTo(
      size.width * .66,
      size.height * .02,
      size.width * .98,
      size.height * .03,
      size.width * .98,
      size.height * .27,
    );
    path.cubicTo(
      size.width * .98,
      size.height * .48,
      size.width * .62,
      size.height * .78,
      size.width / 2,
      size.height * .92,
    );
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DottedSelectionPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF263238)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const dash = 5.0;
    const gap = 4.0;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + dash, size.width), 0),
        paint,
      );
      canvas.drawLine(
        Offset(x, size.height),
        Offset(math.min(x + dash, size.width), size.height),
        paint,
      );
    }
    for (double y = 0; y < size.height; y += dash + gap) {
      canvas.drawLine(
        Offset(0, y),
        Offset(0, math.min(y + dash, size.height)),
        paint,
      );
      canvas.drawLine(
        Offset(size.width, y),
        Offset(size.width, math.min(y + dash, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DottedSelectionPainter oldDelegate) => false;
}

class _EditorSheet extends StatelessWidget {
  final String title;
  final Widget child;
  const _EditorSheet({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        22 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white38,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: 7),
            child,
          ],
        ),
      ),
    ),
  );
}

class _WindowDot extends StatelessWidget {
  final Color color;
  const _WindowDot(this.color);
  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
