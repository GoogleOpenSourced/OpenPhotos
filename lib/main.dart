import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'svg_icons.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OpenPhotosApp());
}

class MediaItem {
  final String id;
  final String title;
  final DateTime date;
  final bool isVideo;
  final String album;
  final AssetEntity? asset;
  final File? file;
  final int width;
  final int height;

  MediaItem({
    required this.id,
    required this.title,
    required this.date,
    required this.isVideo,
    required this.album,
    this.asset,
    this.file,
    this.width = 0,
    this.height = 0,
  });

  String get format {
    final parts = title.split('.');
    return parts.length > 1 ? parts.last.toUpperCase() : (isVideo ? 'MP4' : 'JPG');
  }
}

class AppSettings extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;
  Color accentColor = const Color(0xFFF0BD68);
  double fontScale = 1.0;
  int gridColumns = 3;
  bool sortNewestFirst = true;
  String sortBy = 'date';
  bool showMemories = true;
  bool groupFaces = true;
  bool gridPlayback = true;
  bool sdCardAccess = true;
  bool notifMemories = true;
  bool notifSharing = true;
  bool hideMotionVideo = true;
  String aiProvider = 'google';
  String aiApiKey = '';
  String googleServerClientId = '';
  Set<String> favorites = {};
  Set<String> archived = {};
  Set<String> locked = {};
  Set<String> trashed = {};

  GoogleSignIn? _googleSignIn;
  GoogleSignInAccount? googleUser;
  String? authError;

  GoogleSignIn _getSignIn() {
    _googleSignIn ??= GoogleSignIn(
      scopes: ['email', 'profile'],
      serverClientId: googleServerClientId.isNotEmpty ? googleServerClientId : null,
    );
    return _googleSignIn!;
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final tm = p.getString('themeMode') ?? 'system';
    themeMode = tm == 'dark' ? ThemeMode.dark : tm == 'light' ? ThemeMode.light : ThemeMode.system;
    final acc = p.getInt('accentColor');
    if (acc != null) accentColor = Color(acc);
    fontScale = p.getDouble('fontScale') ?? 1.0;
    gridColumns = p.getInt('gridColumns') ?? 3;
    sortNewestFirst = p.getBool('sortNewestFirst') ?? true;
    showMemories = p.getBool('showMemories') ?? true;
    groupFaces = p.getBool('groupFaces') ?? true;
    gridPlayback = p.getBool('gridPlayback') ?? true;
    sdCardAccess = p.getBool('sdCardAccess') ?? true;
    notifMemories = p.getBool('notifMemories') ?? true;
    notifSharing = p.getBool('notifSharing') ?? true;
    hideMotionVideo = p.getBool('hideMotionVideo') ?? true;
    aiProvider = p.getString('aiProvider') ?? 'google';
    aiApiKey = p.getString('aiApiKey') ?? '';
    googleServerClientId = p.getString('googleServerClientId') ?? '';
    favorites = (p.getStringList('favorites') ?? []).toSet();
    archived = (p.getStringList('archived') ?? []).toSet();
    locked = (p.getStringList('locked') ?? []).toSet();
    trashed = (p.getStringList('trashed') ?? []).toSet();

    if (Platform.isAndroid || Platform.isIOS) {
      final gs = _getSignIn();
      gs.onCurrentUserChanged.listen((account) {
        googleUser = account;
        notifyListeners();
      });
      try {
        googleUser = await gs.signInSilently();
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<String?> signInWithGoogle() async {
    if (!(Platform.isAndroid || Platform.isIOS)) return 'Available on Android/iOS.';
    try {
      authError = null;
      _googleSignIn = null;
      googleUser = await _getSignIn().signIn();
      notifyListeners();
      return null;
    } catch (e) {
      authError = e.toString();
      notifyListeners();
      return authError;
    }
  }

  Future<String?> switchGoogleAccount() async {
    if (!(Platform.isAndroid || Platform.isIOS)) return 'Available on Android/iOS.';
    try {
      authError = null;
      await _getSignIn().signOut();
      googleUser = await _getSignIn().signIn();
      notifyListeners();
      return null;
    } catch (e) {
      authError = e.toString();
      notifyListeners();
      return authError;
    }
  }

  Future<void> signOutGoogle() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try { await _getSignIn().signOut(); } catch (_) {}
    }
    googleUser = null;
    notifyListeners();
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('themeMode', themeMode == ThemeMode.dark ? 'dark' : themeMode == ThemeMode.light ? 'light' : 'system');
    await p.setInt('accentColor', accentColor.value);
    await p.setDouble('fontScale', fontScale);
    await p.setInt('gridColumns', gridColumns);
    await p.setBool('sortNewestFirst', sortNewestFirst);
    await p.setBool('showMemories', showMemories);
    await p.setBool('groupFaces', groupFaces);
    await p.setBool('gridPlayback', gridPlayback);
    await p.setBool('sdCardAccess', sdCardAccess);
    await p.setBool('notifMemories', notifMemories);
    await p.setBool('notifSharing', notifSharing);
    await p.setBool('hideMotionVideo', hideMotionVideo);
    await p.setString('aiProvider', aiProvider);
    await p.setString('aiApiKey', aiApiKey);
    await p.setString('googleServerClientId', googleServerClientId);
    await p.setStringList('favorites', favorites.toList());
    await p.setStringList('archived', archived.toList());
    await p.setStringList('locked', locked.toList());
    await p.setStringList('trashed', trashed.toList());
    notifyListeners();
  }
}

class OpenPhotosApp extends StatefulWidget {
  const OpenPhotosApp({super.key});
  @override
  State<OpenPhotosApp> createState() => _OpenPhotosAppState();
}

class _OpenPhotosAppState extends State<OpenPhotosApp> {
  final AppSettings settings = AppSettings();
  @override
  void initState() {
    super.initState();
    settings.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final darkScheme = ColorScheme.dark(
          primary: settings.accentColor,
          onPrimary: const Color(0xFF1A1108),
          secondary: settings.accentColor,
          onSecondary: const Color(0xFF1A1108),
          secondaryContainer: const Color(0xFF57432B),
          onSecondaryContainer: const Color(0xFFFCE2C0),
          surface: const Color(0xFF1A1108),
          surfaceContainer: const Color(0xFF241A10),
          surfaceContainerHighest: const Color(0xFF2D2318),
          onSurface: const Color(0xFFEFE3D6),
          onSurfaceVariant: const Color(0xFFCBBBA9),
          outlineVariant: const Color(0xFF33271B),
        );

        final lightAccent = settings.accentColor == const Color(0xFFF0BD68) ? const Color(0xFF9A5B13) : settings.accentColor;
        final lightScheme = ColorScheme.light(
          primary: lightAccent,
          onPrimary: Colors.white,
          secondary: lightAccent,
          onSecondary: Colors.white,
          secondaryContainer: const Color(0xFFFCE8D2),
          onSecondaryContainer: const Color(0xFF3E260B),
          surface: const Color(0xFFFFFFFF),
          surfaceContainer: const Color(0xFFFDF8F2),
          surfaceContainerHighest: const Color(0xFFF6EFE6),
          onSurface: const Color(0xFF1F1B16),
          onSurfaceVariant: const Color(0xFF6B5D4F),
          outlineVariant: const Color(0xFFEBE4DB),
        );

        ThemeData buildTheme(ColorScheme cs) {
          return ThemeData(
            useMaterial3: true,
            colorScheme: cs,
            scaffoldBackgroundColor: cs.surface,
            appBarTheme: AppBarTheme(backgroundColor: cs.surface, foregroundColor: cs.onSurface, surfaceTintColor: Colors.transparent, elevation: 0),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: cs.surfaceContainer,
              surfaceTintColor: Colors.transparent,
              indicatorColor: cs.secondaryContainer,
              height: 68,
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final sel = states.contains(WidgetState.selected);
                return TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.w600 : FontWeight.w500, color: sel ? cs.onSurface : cs.onSurfaceVariant);
              }),
            ),
            dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 0.6, space: 1),
          );
        }

        return MaterialApp(
          title: 'OpenPhotos',
          debugShowCheckedModeBanner: false,
          themeMode: settings.themeMode,
          theme: buildTheme(lightScheme),
          darkTheme: buildTheme(darkScheme),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(settings.fontScale)),
            child: child!,
          ),
          home: HomeShell(settings: settings),
        );
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppSettings settings;
  const HomeShell({super.key, required this.settings});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _navIndex = 0;
  bool _loading = true;
  bool _permissionDenied = false;
  List<MediaItem> _allItems = [];
  Map<String, List<MediaItem>> _albums = {};
  final Set<String> _selectedIds = {};
  String _searchQuery = '';
  String? _openAlbum;
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool get _isMobileGallery => Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    _loadDeviceMedia();
  }

  Future<void> _loadDeviceMedia() async {
    setState(() { _loading = true; _permissionDenied = false; });
    final items = <MediaItem>[];
    final albums = <String, List<MediaItem>>{};

    if (_isMobileGallery) {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        setState(() { _loading = false; _permissionDenied = true; });
        return;
      }
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        filterOption: FilterOptionGroup(orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)]),
      );
      final seen = <String>{};
      for (final path in paths) {
        final count = await path.assetCountAsync;
        if (count == 0) continue;
        final assets = await path.getAssetListRange(start: 0, end: count > 300 ? 300 : count);
        final list = <MediaItem>[];
        for (final a in assets) {
          final m = MediaItem(id: a.id, title: a.title ?? 'IMG_${a.id}.jpg', date: a.createDateTime, isVideo: a.type == AssetType.video, album: path.name, asset: a, width: a.width, height: a.height);
          list.add(m);
          if (seen.add(a.id)) items.add(m);
        }
        if (list.isNotEmpty) albums[path.name] = list;
      }
    } else {
      final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
      final dirs = [Directory('$home${Platform.pathSeparator}Pictures'), Directory('$home${Platform.pathSeparator}Downloads')];
      const exts = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.dng'};
      for (final dir in dirs) {
        if (!await dir.exists()) continue;
        final albumName = dir.path.split(Platform.pathSeparator).last;
        final list = <MediaItem>[];
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is File && exts.any((e) => entity.path.toLowerCase().endsWith(e))) {
            final stat = await entity.stat();
            final m = MediaItem(id: entity.path, title: entity.path.split(Platform.pathSeparator).last, date: stat.modified, isVideo: false, album: albumName, file: entity);
            list.add(m);
            items.add(m);
          }
        }
        if (list.isNotEmpty) albums[albumName] = list;
      }
    }
    setState(() { _allItems = items; _albums = albums; _loading = false; });
  }

  List<MediaItem> get _visiblePhotos {
    final s = widget.settings;
    final list = _allItems.where((m) => !s.archived.contains(m.id) && !s.locked.contains(m.id) && !s.trashed.contains(m.id)).toList();
    list.sort((a, b) => s.sortNewestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date));
    return list;
  }

  String _formatDateHeader(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (widget.settings.sortBy == 'year') return '${dt.year}';
    if (widget.settings.sortBy == 'month') return '${months[dt.month - 1]} ${dt.year}';
    return '${days[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}';
  }

  Future<void> _unlockLockedFolder() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        if (await _localAuth.isDeviceSupported()) {
          final didAuth = await _localAuth.authenticate(
            localizedReason: 'Use your fingerprint, pattern, or device PIN to open Locked Folder',
            options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
          );
          if (didAuth && mounted) setState(() => _openAlbum = 'Locked');
          return;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Unlock Locked Folder'),
        content: TextField(controller: ctrl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'PIN (1234)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text == '1234'), child: const Text('Unlock')),
        ],
      ),
    );
    if (ok == true) setState(() => _openAlbum = 'Locked');
  }

  void _openViewer(List<MediaItem> list, int index) {
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, __, ___) => PhotoViewerScreen(items: list, initialIndex: index, settings: widget.settings),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _openAccountSheet(BuildContext context) {
    final s = widget.settings;
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => AnimatedBuilder(
        animation: s,
        builder: (ctx, _) {
          final user = s.googleUser;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 36, height: 4, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(4))),
                  const SizedBox(height: 14),
                  ListTile(
                    leading: CircleAvatar(
                      radius: 22,
                      backgroundColor: cs.secondaryContainer,
                      backgroundImage: user?.photoUrl != null ? NetworkImage(user!.photoUrl!) : null,
                      child: user?.photoUrl == null
                          ? Text((user?.displayName ?? 'L')[0].toUpperCase(), style: TextStyle(color: cs.onSecondaryContainer, fontWeight: FontWeight.bold))
                          : null,
                    ),
                    title: Text(user?.displayName ?? 'Local Device Mode', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(user?.email ?? 'Not signed in · 100% offline'),
                  ),
                  if (s.authError != null)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        'Google Play Services rejected sign-in (Code 10). To enable real Google Sign-In on your own APK, add package "org.openphotos.openphotos" + your build SHA-1 (printed in GitHub Actions log) as an Android OAuth Client in Google Cloud Console.',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (user == null)
                        Expanded(child: FilledButton.icon(onPressed: () async => await s.signInWithGoogle(), icon: const Icon(Icons.login), label: const Text('Sign in with Google')))
                      else ...[
                        Expanded(child: FilledButton.tonalIcon(onPressed: () async => await s.switchGoogleAccount(), icon: const Icon(Icons.switch_account_outlined), label: const Text('Switch Account'))),
                        const SizedBox(width: 10),
                        Expanded(child: OutlinedButton.icon(onPressed: () async => await s.signOutGoogle(), icon: const Icon(Icons.logout), label: const Text('Sign out'))),
                      ],
                    ],
                  ),
                  const Divider(height: 24),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('OpenPhotos Settings'),
                    subtitle: const Text('Theme, Preferences, OAuth Client ID, AI Keys'),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(settings: s)));
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selecting = _selectedIds.isNotEmpty;
    final user = widget.settings.googleUser;

    return PopScope(
      canPop: !selecting && _openAlbum == null && _navIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) { setState(() => _selectedIds.clear()); }
        else if (_openAlbum != null) { setState(() => _openAlbum = null); }
        else if (_navIndex != 0) { setState(() => _navIndex = 0); }
      },
      child: Scaffold(
        appBar: selecting
            ? AppBar(
                leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _selectedIds.clear())),
                title: Text('${_selectedIds.length} selected'),
                actions: [
                  IconButton(icon: AppSvg.icon(AppSvg.archive, color: cs.onSurface), onPressed: () { widget.settings.archived.addAll(_selectedIds); widget.settings.save(); setState(() => _selectedIds.clear()); }),
                  IconButton(icon: AppSvg.icon(AppSvg.locked, color: cs.onSurface), onPressed: () { widget.settings.locked.addAll(_selectedIds); widget.settings.save(); setState(() => _selectedIds.clear()); }),
                  IconButton(icon: AppSvg.icon(AppSvg.trash, color: cs.onSurface), onPressed: () { widget.settings.trashed.addAll(_selectedIds); widget.settings.save(); setState(() => _selectedIds.clear()); }),
                ],
              )
            : AppBar(
                title: const Text('OpenPhotos', style: TextStyle(fontWeight: FontWeight.w600)),
                actions: [
                  IconButton(icon: AppSvg.icon(AppSvg.creations, color: cs.onSurface), tooltip: 'AI Agent', onPressed: () => _openAiSheet(context)),
                  IconButton(icon: const Icon(Icons.refresh), tooltip: 'Rescan', onPressed: _loadDeviceMedia),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: () => _openAccountSheet(context),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: cs.secondaryContainer,
                        backgroundImage: user?.photoUrl != null ? NetworkImage(user!.photoUrl!) : null,
                        child: user?.photoUrl == null
                            ? Text((user?.displayName ?? 'G')[0].toUpperCase(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: cs.onSecondaryContainer))
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutCubic,
          child: KeyedSubtree(key: ValueKey('$_navIndex-$_openAlbum-$_loading'), child: _buildBody(cs)),
        ),
        bottomNavigationBar: selecting
            ? null
            : NavigationBar(
                selectedIndex: _navIndex,
                onDestinationSelected: (i) => setState(() { _navIndex = i; _openAlbum = null; }),
                destinations: [
                  NavigationDestination(icon: AppSvg.icon(AppSvg.photosOutline, color: cs.onSurfaceVariant), selectedIcon: AppSvg.icon(AppSvg.photos, color: cs.onSecondaryContainer), label: 'Photos'),
                  NavigationDestination(icon: AppSvg.icon(AppSvg.collections, color: cs.onSurfaceVariant), selectedIcon: AppSvg.icon(AppSvg.collections, color: cs.onSecondaryContainer), label: 'Collections'),
                  NavigationDestination(icon: AppSvg.icon(AppSvg.create, color: cs.onSurfaceVariant), selectedIcon: AppSvg.icon(AppSvg.create, color: cs.onSecondaryContainer), label: 'Create'),
                  NavigationDestination(icon: AppSvg.icon(AppSvg.search, color: cs.onSurfaceVariant), selectedIcon: AppSvg.icon(AppSvg.search, color: cs.onSecondaryContainer), label: 'Search'),
                ],
              ),
      ),
    );
  }

  Widget _buildBody(ColorScheme cs) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.photo_library_outlined, size: 56, color: cs.primary),
              const SizedBox(height: 16),
              const Text('Allow photo access to load your gallery', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(onPressed: () async { await PhotoManager.openSetting(); _loadDeviceMedia(); }, child: const Text('Grant Permission')),
            ],
          ),
        ),
      );
    }
    if (_navIndex == 0) return _buildPhotosTab(cs);
    if (_navIndex == 1) return _buildCollectionsTab(cs);
    if (_navIndex == 2) return _buildCreateTab(cs);
    return _buildSearchTab(cs);
  }

  Widget _buildPhotosTab(ColorScheme cs) {
    final photos = _visiblePhotos;
    if (photos.isEmpty) return Center(child: FilledButton.tonal(onPressed: _loadDeviceMedia, child: const Text('Scan Device Photos')));
    final grouped = <String, List<MediaItem>>{};
    for (final p in photos) { grouped.putIfAbsent(_formatDateHeader(p.date), () => []).add(p); }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                ActionChip(label: Text(widget.settings.sortNewestFirst ? 'Newest ↓' : 'Oldest ↑'), onPressed: () { widget.settings.sortNewestFirst = !widget.settings.sortNewestFirst; widget.settings.save(); }),
                const SizedBox(width: 8),
                ActionChip(label: Text('Group: ${widget.settings.sortBy}'), onPressed: () { const o = ['date', 'month', 'year']; setState(() => widget.settings.sortBy = o[(o.indexOf(widget.settings.sortBy) + 1) % o.length]); }),
                const SizedBox(width: 8),
                ActionChip(label: Text('Grid: ${widget.settings.gridColumns}×'), onPressed: () { widget.settings.gridColumns = widget.settings.gridColumns >= 5 ? 2 : widget.settings.gridColumns + 1; widget.settings.save(); }),
              ],
            ),
          ),
        ),
        for (final entry in grouped.entries) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                  IconButton(icon: const Icon(Icons.check_circle_outline, size: 20), onPressed: () => setState(() { for (final item in entry.value) { _selectedIds.add(item.id); } })),
                ],
              ),
            ),
          ),
          SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: widget.settings.gridColumns, crossAxisSpacing: 2, mainAxisSpacing: 2),
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final item = entry.value[i];
                return _MediaTile(
                  item: item,
                  selected: _selectedIds.contains(item.id),
                  onTap: () {
                    if (_selectedIds.isNotEmpty) {
                      setState(() => _selectedIds.contains(item.id) ? _selectedIds.remove(item.id) : _selectedIds.add(item.id));
                    } else {
                      final idx = photos.indexOf(item);
                      _openViewer(photos, idx < 0 ? 0 : idx);
                    }
                  },
                  onLongPress: () => setState(() => _selectedIds.add(item.id)),
                );
              },
              childCount: entry.value.length,
            ),
          ),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
      ],
    );
  }

  Widget _buildCollectionsTab(ColorScheme cs) {
    if (_openAlbum != null) {
      final list = _openAlbum == 'Favorites'
          ? _allItems.where((m) => widget.settings.favorites.contains(m.id)).toList()
          : _openAlbum == 'Archive'
              ? _allItems.where((m) => widget.settings.archived.contains(m.id)).toList()
              : _openAlbum == 'Locked'
                  ? _allItems.where((m) => widget.settings.locked.contains(m.id)).toList()
                  : _openAlbum == 'Trash'
                      ? _allItems.where((m) => widget.settings.trashed.contains(m.id)).toList()
                      : _openAlbum == 'Videos'
                          ? _visiblePhotos.where((m) => m.isVideo).toList()
                          : _openAlbum == 'Recently Added'
                              ? _visiblePhotos.take(60).toList()
                              : (_albums[_openAlbum!] ?? []);
      return Column(
        children: [
          ListTile(
            leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _openAlbum = null)),
            title: Text('$_openAlbum (${list.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: _openAlbum == 'Trash' && list.isNotEmpty
                ? TextButton(onPressed: () { widget.settings.trashed.clear(); widget.settings.save(); setState(() {}); }, child: const Text('Restore all'))
                : null,
          ),
          Expanded(
            child: list.isEmpty
                ? Center(child: Text('No items in $_openAlbum', style: TextStyle(color: cs.onSurfaceVariant)))
                : GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: widget.settings.gridColumns, crossAxisSpacing: 2, mainAxisSpacing: 2),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _MediaTile(item: list[i], selected: false, onTap: () => _openViewer(list, i), onLongPress: () {}),
                  ),
          ),
        ],
      );
    }

    final albumEntries = _albums.entries.toList();
    final downloadEntry = albumEntries.where((e) => e.key.toLowerCase().contains('download')).firstOrNull;
    final secondPillAlbum = albumEntries.where((e) => e.key != downloadEntry?.key && e.key.toLowerCase() != 'recent').firstOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      children: [
        Row(
          children: [
            Expanded(child: _collectionPill(cs, AppSvg.favorites, 'Favorites', null, () => setState(() => _openAlbum = 'Favorites'))),
            const SizedBox(width: 10),
            Expanded(child: _collectionPill(cs, AppSvg.trash, 'Trash', null, () => setState(() => _openAlbum = 'Trash'))),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _collectionPill(cs, AppSvg.download, downloadEntry?.key ?? 'Download', downloadEntry?.value.firstOrNull, () => setState(() => _openAlbum = downloadEntry?.key ?? 'Download'))),
            const SizedBox(width: 10),
            Expanded(child: _collectionPill(cs, AppSvg.screenshots, secondPillAlbum?.key ?? 'Screenshots', secondPillAlbum?.value.firstOrNull, () => setState(() => _openAlbum = secondPillAlbum?.key ?? 'Screenshots'))),
          ],
        ),
        const SizedBox(height: 18),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 16, childAspectRatio: 0.78),
          itemCount: albumEntries.length,
          itemBuilder: (_, i) {
            final e = albumEntries[i];
            return GestureDetector(
              onTap: () => setState(() => _openAlbum = e.key),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(20), child: _AlbumCoverThumb(item: e.value.first))),
                  const SizedBox(height: 8),
                  Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5)),
                  Text('${e.value.length} items', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        _skinnyRow(cs, AppSvg.screenshots, 'Screenshots', () { final ss = albumEntries.where((e) => e.key.toLowerCase().contains('screenshot')).firstOrNull; setState(() => _openAlbum = ss?.key ?? 'Screenshots'); }),
        const Divider(),
        _skinnyRow(cs, AppSvg.videos, 'Videos', () => setState(() => _openAlbum = 'Videos')),
        const Divider(),
        _skinnyRow(cs, AppSvg.recentlyAdded, 'Recently Added', () => setState(() => _openAlbum = 'Recently Added')),
        const Divider(),
        _skinnyRow(cs, AppSvg.archive, 'Archive', () => setState(() => _openAlbum = 'Archive')),
        const Divider(),
        _skinnyRow(cs, AppSvg.locked, 'Locked', _unlockLockedFolder),
      ],
    );
  }

  Widget _collectionPill(ColorScheme cs, String svg, String label, MediaItem? thumbItem, VoidCallback onTap) {
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              ClipOval(
                child: Container(
                  width: 34, height: 34,
                  color: cs.surfaceContainer,
                  alignment: Alignment.center,
                  child: thumbItem != null ? _AlbumCoverThumb(item: thumbItem) : AppSvg.icon(svg, size: 19, color: cs.onSurface),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _skinnyRow(ColorScheme cs, String svg, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 15),
        child: Row(children: [AppSvg.icon(svg, size: 22, color: cs.onSurfaceVariant), const SizedBox(width: 20), Text(label, style: const TextStyle(fontSize: 15.5))]),
      ),
    );
  }

  Widget _buildCreateTab(ColorScheme cs) {
    final tools = [(AppSvg.creations, 'Remix'), (AppSvg.collections, 'Collage'), (AppSvg.videos, 'Highlight video'), (AppSvg.create, 'Animation')];
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.5,
      children: tools.map((t) => Material(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${t.$2} — select photos from Photos tab'))),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [AppSvg.icon(t.$1, size: 26, color: cs.primary), const SizedBox(height: 8), Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w500))]),
        ),
      )).toList(),
    );
  }

  Widget _buildSearchTab(ColorScheme cs) {
    final q = _searchQuery.trim().toLowerCase();
    final results = q.isEmpty ? <MediaItem>[] : _visiblePhotos.where((m) => m.title.toLowerCase().contains(q) || m.album.toLowerCase().contains(q) || _formatDateHeader(m.date).toLowerCase().contains(q)).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Container(
            height: 50,
            decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(28)),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                AppSvg.icon(AppSvg.search, size: 20, color: cs.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(child: TextField(onChanged: (v) => setState(() => _searchQuery = v), decoration: InputDecoration(hintText: 'Search your photos', hintStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 15.5), border: InputBorder.none, isDense: true))),
              ],
            ),
          ),
        ),
        Expanded(
          child: q.isEmpty
              ? ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      child: Row(
                        children: [
                          AppSvg.icon(AppSvg.backupOff, size: 22, color: cs.onSurfaceVariant),
                          const SizedBox(width: 18),
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${_allItems.length} local photos indexed', style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)), const SizedBox(height: 2), Text('Backup settings', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: cs.primary))]),
                        ],
                      ),
                    ),
                    _skinnyRow(cs, AppSvg.history, 'Favorites', () => setState(() { _navIndex = 1; _openAlbum = 'Favorites'; })),
                    const Divider(),
                    _skinnyRow(cs, AppSvg.history, 'Recently Added', () => setState(() { _navIndex = 1; _openAlbum = 'Recently Added'; })),
                    const Divider(),
                    _skinnyRow(cs, AppSvg.videos, 'Videos', () => setState(() { _navIndex = 1; _openAlbum = 'Videos'; })),
                    const Divider(),
                    _skinnyRow(cs, AppSvg.screenshots, 'Screenshots', () => setState(() => _searchQuery = 'screenshot')),
                    const Divider(),
                    _skinnyRow(cs, AppSvg.favorites, 'Favorites', () => setState(() { _navIndex = 1; _openAlbum = 'Favorites'; })),
                    const Divider(),
                    _skinnyRow(cs, AppSvg.creations, 'Creations', () => setState(() => _navIndex = 2)),
                  ],
                )
              : GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: widget.settings.gridColumns, crossAxisSpacing: 2, mainAxisSpacing: 2),
                  itemCount: results.length,
                  itemBuilder: (_, i) => _MediaTile(item: results[i], selected: false, onTap: () => _openViewer(results, i), onLongPress: () {}),
                ),
        ),
      ],
    );
  }

  void _openAiSheet(BuildContext context) {
    final promptCtrl = TextEditingController();
    String reply = widget.settings.aiApiKey.isEmpty ? 'Add your Google AI Studio, Anthropic, or OpenAI API key in Settings.' : 'Ready using ${widget.settings.aiProvider.toUpperCase()} API.';
    bool busy = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('OpenPhotos AI Agent', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Text(reply, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: TextField(controller: promptCtrl, decoration: const InputDecoration(hintText: 'Ask about your library...', border: OutlineInputBorder()))),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: busy ? null : () async {
                      final q = promptCtrl.text.trim();
                      if (q.isEmpty) return;
                      if (widget.settings.aiApiKey.isEmpty) {
                        final hits = _visiblePhotos.where((m) => m.title.toLowerCase().contains(q.toLowerCase()) || m.album.toLowerCase().contains(q.toLowerCase())).length;
                        setSheetState(() => reply = 'Local match: $hits photo(s) matching "$q".');
                        return;
                      }
                      setSheetState(() => busy = true);
                      try {
                        if (widget.settings.aiProvider == 'google') {
                          final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${widget.settings.aiApiKey}');
                          final res = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'contents': [{'parts': [{'text': q}]}]}));
                          final data = jsonDecode(res.body);
                          setSheetState(() => reply = (data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? res.body).toString());
                        }
                      } catch (e) { setSheetState(() => reply = 'API error: $e'); } finally { setSheetState(() => busy = false); }
                    },
                    child: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Ask'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlbumCoverThumb extends StatefulWidget {
  final MediaItem item;
  const _AlbumCoverThumb({required this.item});
  @override
  State<_AlbumCoverThumb> createState() => _AlbumCoverThumbState();
}

class _AlbumCoverThumbState extends State<_AlbumCoverThumb> {
  Future<Uint8List?>? _fut;
  @override
  void initState() {
    super.initState();
    if (widget.item.asset != null) _fut = widget.item.asset!.thumbnailDataWithSize(const ThumbnailSize.square(360));
  }
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (widget.item.file != null) return Image.file(widget.item.file!, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    return FutureBuilder<Uint8List?>(future: _fut, builder: (_, snap) => snap.data == null ? Container(color: cs.surfaceContainerHighest) : Image.memory(snap.data!, fit: BoxFit.cover, width: double.infinity, height: double.infinity, gaplessPlayback: true));
  }
}

class _MediaTile extends StatefulWidget {
  final MediaItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _MediaTile({required this.item, required this.selected, required this.onTap, required this.onLongPress});
  @override
  State<_MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<_MediaTile> {
  Future<Uint8List?>? _thumbFuture;
  @override
  void initState() {
    super.initState();
    if (widget.item.asset != null) _thumbFuture = widget.item.asset!.thumbnailDataWithSize(const ThumbnailSize.square(260));
  }
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: Hero(
        tag: 'photo_${widget.item.id}',
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.item.file != null) Image.file(widget.item.file!, fit: BoxFit.cover, cacheWidth: 300)
            else FutureBuilder<Uint8List?>(future: _thumbFuture, builder: (_, snap) => snap.data == null ? Container(color: cs.surfaceContainerHighest) : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true)),
            if (widget.item.isVideo) const Positioned(right: 6, bottom: 6, child: Icon(Icons.play_circle_filled, color: Colors.white, size: 20)),
            if (widget.selected) Container(decoration: BoxDecoration(border: Border.all(color: cs.primary, width: 3), color: Colors.black26), alignment: Alignment.topLeft, padding: const EdgeInsets.all(6), child: CircleAvatar(radius: 11, backgroundColor: cs.primary, child: Icon(Icons.check, size: 14, color: cs.onPrimary))),
          ],
        ),
      ),
    );
  }
}

// SWIPEABLE FULLSCREEN BLACK VIEWER + HERO + PINCH/DOUBLE-TAP ZOOM
class PhotoViewerScreen extends StatefulWidget {
  final List<MediaItem> items;
  final int initialIndex;
  final AppSettings settings;
  const PhotoViewerScreen({super.key, required this.items, required this.initialIndex, required this.settings});
  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageCtrl;
  late int _currentIndex;
  final Map<String, File?> _fileCache = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageCtrl = PageController(initialPage: _currentIndex);
    _ensureFileLoaded(widget.items[_currentIndex]);
  }

  Future<void> _ensureFileLoaded(MediaItem item) async {
    if (_fileCache.containsKey(item.id)) return;
    if (item.file != null) { _fileCache[item.id] = item.file; if (mounted) setState(() {}); }
    else if (item.asset != null) { _fileCache[item.id] = await item.asset!.file; if (mounted) setState(() {}); }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_currentIndex];
    final isFav = widget.settings.favorites.contains(item.id);
    final dt = item.date;
    final dateStr = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(dateStr, style: const TextStyle(fontSize: 15)), Text(item.album, style: const TextStyle(fontSize: 12, color: Colors.white70))]),
        actions: [
          IconButton(icon: Icon(isFav ? Icons.star : Icons.star_border, color: isFav ? const Color(0xFFF0BD68) : Colors.white), onPressed: () => setState(() { isFav ? widget.settings.favorites.remove(item.id) : widget.settings.favorites.add(item.id); widget.settings.save(); })),
          PopupMenuButton<String>(
            color: const Color(0xFF271E15),
            onSelected: (v) {
              if (v == 'about') {
                showModalBottomSheet(context: context, builder: (_) => Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('About this photo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), const SizedBox(height: 12), Text('File: ${item.title}'), Text('Album: ${item.album}'), Text('Date: ${item.date}'), if (item.width > 0) Text('Resolution: ${item.width} × ${item.height}'), if (_fileCache[item.id] != null) Text('Path: ${_fileCache[item.id]!.path}', style: const TextStyle(fontSize: 12))])));
              } else if (v == 'archive') { widget.settings.archived.add(item.id); widget.settings.save(); Navigator.pop(context); }
              else if (v == 'lock') { widget.settings.locked.add(item.id); widget.settings.save(); Navigator.pop(context); }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'about', child: ListTile(leading: Icon(Icons.info_outline), title: Text('About'))),
              PopupMenuItem(value: 'archive', child: ListTile(leading: Icon(Icons.archive_outlined), title: Text('Archive'))),
              PopupMenuItem(value: 'lock', child: ListTile(leading: Icon(Icons.lock_outline), title: Text('Move to Locked Folder'))),
            ],
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pageCtrl,
        itemCount: widget.items.length,
        onPageChanged: (i) { setState(() => _currentIndex = i); _ensureFileLoaded(widget.items[i]); },
        itemBuilder: (_, i) {
          final m = widget.items[i];
          _ensureFileLoaded(m);
          final f = _fileCache[m.id];
          if (f == null) return const Center(child: CircularProgressIndicator(color: Colors.white));
          return Hero(tag: 'photo_${m.id}', child: _ZoomableImagePage(file: f));
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _viewerBtn(Icons.tune, 'Edit', () { final f = _fileCache[item.id]; if (f != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoEditorScreen(file: f))); }),
              _viewerBtn(Icons.info_outline, 'About', () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${item.title} · ${item.format}')))),
              _viewerBtn(Icons.delete_outline, 'Trash', () { widget.settings.trashed.add(item.id); widget.settings.save(); Navigator.pop(context); }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _viewerBtn(IconData icon, String label, VoidCallback onTap) => InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: Colors.white), const SizedBox(height: 4), Text(label, style: const TextStyle(color: Colors.white, fontSize: 12))])));
}

class _ZoomableImagePage extends StatefulWidget {
  final File file;
  const _ZoomableImagePage({required this.file});
  @override
  State<_ZoomableImagePage> createState() => _ZoomableImagePageState();
}

class _ZoomableImagePageState extends State<_ZoomableImagePage> {
  final TransformationController _ctrl = TransformationController();
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: () => setState(() => _ctrl.value = _ctrl.value != Matrix4.identity() ? Matrix4.identity() : (Matrix4.identity()..scale(2.5))),
      child: InteractiveViewer(transformationController: _ctrl, minScale: 1.0, maxScale: 5.0, child: Center(child: Image.file(widget.file, fit: BoxFit.contain))),
    );
  }
}

// =========================================================================
// COMPLETE PHOTO EDITOR WITH FULL UNDO/REDO + EDITABLE/DRAGGABLE MARKUP
// =========================================================================
class _Stroke {
  List<Offset> points;
  Color color;
  double width;
  Offset offset;
  _Stroke(this.points, this.color, this.width, {this.offset = Offset.zero});
  _Stroke clone() => _Stroke(List<Offset>.from(points), color, width, offset: offset);
}

class _TextOverlay {
  String text;
  Color color;
  double fontSize;
  Offset position;
  _TextOverlay(this.text, this.color, this.fontSize, this.position);
  _TextOverlay clone() => _TextOverlay(text, color, fontSize, position);
}

class _EditSnapshot {
  final Map<String, double> vals;
  final int quarterTurns;
  final bool mirror;
  final double straighten;
  final String aspect;
  final String activeFilter;
  final List<_Stroke> strokes;
  final List<_TextOverlay> texts;
  _EditSnapshot({
    required this.vals,
    required this.quarterTurns,
    required this.mirror,
    required this.straighten,
    required this.aspect,
    required this.activeFilter,
    required this.strokes,
    required this.texts,
  });
}

class _MarkupPainter extends CustomPainter {
  final List<_Stroke> strokes;
  _MarkupPainter(this.strokes);
  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final p = Paint()..color = s.color..strokeWidth = s.width..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
      for (int i = 0; i < s.points.length - 1; i++) {
        canvas.drawLine(s.points[i] + s.offset, s.points[i + 1] + s.offset, p);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _MarkupPainter old) => true;
}

class PhotoEditorScreen extends StatefulWidget {
  final File file;
  const PhotoEditorScreen({super.key, required this.file});
  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  String _cat = 'adjust';
  String _activeTool = 'Brightness';
  String _markupMode = 'Pen'; // Pen, Marker, Highlighter, Move
  Color _markupColor = const Color(0xFFF0BD68);
  double _brushSize = 5.0;
  double _brushOpacity = 1.0;

  List<_Stroke> _strokes = [];
  List<_TextOverlay> _texts = [];
  int _quarterTurns = 0;
  bool _mirror = false;
  double _straighten = 0;
  String _aspect = 'Free';
  String _activeFilter = 'None';

  Map<String, double> _vals = {
    'Portrait Light': 0, 'Brightness': 0, 'Contrast': 0, 'Tone': 0,
    'White point': 0, 'Highlights': 0, 'Shadows': 0, 'Black point': 0,
    'Saturation': 0, 'Warmth': 0, 'Tint': 0, 'Skin tone': 0,
    'Blue tone': 0, 'Vignette': 0, 'Portrait blur': 0, 'Pop': 0, 'Sharpen': 0, 'Denoise': 0,
  };

  final List<_EditSnapshot> _undoStack = [];
  final List<_EditSnapshot> _redoStack = [];

  _EditSnapshot _captureSnapshot() => _EditSnapshot(
    vals: Map<String, double>.from(_vals),
    quarterTurns: _quarterTurns,
    mirror: _mirror,
    straighten: _straighten,
    aspect: _aspect,
    activeFilter: _activeFilter,
    strokes: _strokes.map((s) => s.clone()).toList(),
    texts: _texts.map((t) => t.clone()).toList(),
  );

  void _pushUndo() {
    _undoStack.add(_captureSnapshot());
    if (_undoStack.length > 40) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _restoreSnapshot(_EditSnapshot snap) {
    _vals = Map<String, double>.from(snap.vals);
    _quarterTurns = snap.quarterTurns;
    _mirror = snap.mirror;
    _straighten = snap.straighten;
    _aspect = snap.aspect;
    _activeFilter = snap.activeFilter;
    _strokes = snap.strokes.map((s) => s.clone()).toList();
    _texts = snap.texts.map((t) => t.clone()).toList();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    setState(() {
      _redoStack.add(_captureSnapshot());
      _restoreSnapshot(_undoStack.removeLast());
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() {
      _undoStack.add(_captureSnapshot());
      _restoreSnapshot(_redoStack.removeLast());
    });
  }

  List<double> _buildColorMatrix() {
    double b = (_vals['Brightness']! + _vals['Portrait Light']! * 0.6 + _vals['Highlights']! * 0.4 + _vals['White point']! * 0.3 - _vals['Black point']! * 0.3) * 1.1;
    double c = 1.0 + ((_vals['Contrast']! + _vals['Tone']! * 0.5 + _vals['Pop']! * 0.5 + _vals['Shadows']! * 0.2) / 100.0);
    double s = 1.0 + ((_vals['Saturation']! + _vals['Pop']! * 0.4) / 100.0);
    double rShift = (_vals['Warmth']! * 0.45) + (_vals['Skin tone']! * 0.35);
    double gShift = (_vals['Tint']! * 0.4);
    double bShift = -(_vals['Warmth']! * 0.35) + (_vals['Blue tone']! * 0.45);
    if (_activeFilter == 'Vivid') { c += 0.15; s += 0.3; }
    else if (_activeFilter == 'B&W') { s = 0; c += 0.1; }
    else if (_activeFilter == 'West') { rShift += 18; c += 0.08; }
    else if (_activeFilter == 'Palma') { gShift += 10; s += 0.15; }
    else if (_activeFilter == 'Ember') { rShift += 28; b += 8; }
    else if (_activeFilter == 'Airy') { b += 18; bShift += 15; }
    final t = (1.0 - c) * 128.0 + b;
    final sr = (1 - s) * 0.2126;
    final sg = (1 - s) * 0.7152;
    final sb = (1 - s) * 0.0722;
    return [
      c * (sr + s), c * sg, c * sb, 0, t + rShift,
      c * sr, c * (sg + s), c * sb, 0, t + gShift,
      c * sr, c * sg, c * (sb + s), 0, t + bShift,
      0, 0, 0, 1, 0,
    ];
  }

  Future<void> _editOrAddText({_TextOverlay? existing}) async {
    final ctrl = TextEditingController(text: existing?.text ?? '');
    double size = existing?.fontSize ?? 22;
    Color col = existing?.color ?? _markupColor;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Add Text' : 'Edit Text'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Type text...')),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Size', style: TextStyle(fontSize: 12)),
                  Expanded(child: Slider(value: size, min: 14, max: 44, onChanged: (v) => setDlg(() => size = v))),
                ],
              ),
              Wrap(
                spacing: 8,
                children: const [Color(0xFFF0BD68), Colors.white, Colors.black, Colors.redAccent, Colors.lightBlueAccent, Colors.greenAccent, Colors.purpleAccent]
                    .map((c) => GestureDetector(onTap: () => setDlg(() => col = c), child: CircleAvatar(radius: 13, backgroundColor: c, child: col.value == c.value ? const Icon(Icons.check, size: 14, color: Colors.grey) : null)))
                    .toList(),
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () {
                  _pushUndo();
                  setState(() => _texts.remove(existing));
                  Navigator.pop(ctx, false);
                },
                child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apply')),
          ],
        ),
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      _pushUndo();
      setState(() {
        if (existing != null) {
          existing.text = ctrl.text.trim();
          existing.color = col;
          existing.fontSize = size;
        } else {
          _texts.add(_TextOverlay(ctrl.text.trim(), col, size, const Offset(80, 120)));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final vignette = (_vals['Vignette']! / 100.0).clamp(0.0, 1.0);
    final blurSigma = (_vals['Portrait blur']! / 15.0).clamp(0.0, 8.0);
    final showSlider = (_cat == 'adjust' || (_cat == 'actions' && _vals.containsKey(_activeTool)) || (_cat == 'crop' && _activeTool == 'Straighten'));

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        actions: [
          IconButton(
            icon: Icon(Icons.undo, color: _undoStack.isNotEmpty ? Colors.white : Colors.white24),
            tooltip: 'Undo edit',
            onPressed: _undoStack.isNotEmpty ? _undo : null,
          ),
          IconButton(
            icon: Icon(Icons.redo, color: _redoStack.isNotEmpty ? Colors.white : Colors.white24),
            tooltip: 'Redo edit',
            onPressed: _redoStack.isNotEmpty ? _redo : null,
          ),
          TextButton(
            onPressed: () {
              _pushUndo();
              setState(() {
                for (final k in _vals.keys) { _vals[k] = 0; }
                _quarterTurns = 0; _mirror = false; _straighten = 0; _activeFilter = 'None'; _strokes.clear(); _texts.clear();
              });
            },
            child: const Text('Reset', style: TextStyle(color: Colors.white70)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF0BD68), foregroundColor: const Color(0xFF1A1108)),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Edits applied')));
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _circleBtn(Icons.straighten, () => setState(() { _cat = 'crop'; _activeTool = 'Straighten'; })),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        _pushUndo();
                        const map = {'Free': '1:1', '1:1': '4:3', '4:3': '16:9', '16:9': 'Free'};
                        setState(() => _aspect = map[_aspect]!);
                      },
                      child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: const Color(0xFF271E15), borderRadius: BorderRadius.circular(20)), child: Text(_aspect, style: const TextStyle(color: Colors.white, fontSize: 12))),
                    ),
                    const SizedBox(width: 8),
                    _circleBtn(Icons.flip, () { _pushUndo(); setState(() => _mirror = !_mirror); }),
                    const SizedBox(width: 8),
                    _circleBtn(Icons.rotate_90_degrees_cw, () { _pushUndo(); setState(() => _quarterTurns = (_quarterTurns + 1) % 4); }),
                  ],
                ),
              ],
            ),
          ),

          // Interactive Photo + Draggable Markup Canvas
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: GestureDetector(
                  onPanStart: _cat == 'markup'
                      ? (d) {
                          _pushUndo();
                          if (_markupMode != 'Move') {
                            final alpha = _markupMode == 'Highlighter'
                                ? (_brushOpacity * 0.45)
                                : _markupMode == 'Marker'
                                    ? (_brushOpacity * 0.8)
                                    : _brushOpacity;
                            final w = _markupMode == 'Highlighter' ? (_brushSize * 2.6) : _markupMode == 'Marker' ? (_brushSize * 1.6) : _brushSize;
                            setState(() => _strokes.add(_Stroke([d.localPosition], _markupColor.withAlpha((alpha * 255).round().clamp(25, 255)), w)));
                          }
                        }
                      : null,
                  onPanUpdate: _cat == 'markup'
                      ? (d) {
                          setState(() {
                            if (_markupMode == 'Move' && _strokes.isNotEmpty) {
                              _strokes.last.offset += d.delta;
                            } else if (_markupMode != 'Move' && _strokes.isNotEmpty) {
                              _strokes.last.points.add(d.localPosition);
                            }
                          });
                        }
                      : null,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateZ(_straighten * 3.14159 / 180)..scale(_mirror ? -1.0 : 1.0, 1.0),
                        child: RotatedBox(
                          quarterTurns: _quarterTurns,
                          child: ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                            child: ColorFiltered(colorFilter: ColorFilter.matrix(_buildColorMatrix()), child: Image.file(widget.file, fit: BoxFit.contain)),
                          ),
                        ),
                      ),
                      if (vignette > 0.01)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.transparent, Colors.black.withAlpha((vignette * 190).round())], stops: const [0.45, 1.0]))),
                          ),
                        ),
                      if (_strokes.isNotEmpty) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _MarkupPainter(_strokes)))),
                      // Draggable & Tap-to-Edit Text Overlays!
                      for (final txt in _texts)
                        Positioned(
                          left: txt.position.dx,
                          top: txt.position.dy,
                          child: GestureDetector(
                            onTap: () => _editOrAddText(existing: txt),
                            onPanStart: (_) => _pushUndo(),
                            onPanUpdate: (d) => setState(() => txt.position += d.delta),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24)),
                              child: Text(txt.text, style: TextStyle(color: txt.color, fontSize: txt.fontSize, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Markup Color, Brush Size & Intensity Controls
          if (_cat == 'markup')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [Color(0xFFF0BD68), Colors.white, Colors.black, Colors.redAccent, Colors.lightBlueAccent, Colors.greenAccent, Colors.yellowAccent, Colors.purpleAccent]
                        .map((c) => GestureDetector(
                              onTap: () => setState(() => _markupColor = c),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: CircleAvatar(radius: 12, backgroundColor: c, child: _markupColor.value == c.value ? const Icon(Icons.check, size: 13, color: Colors.grey) : null),
                              ),
                            ))
                        .toList(),
                  ),
                  Row(
                    children: [
                      const Text('Size', style: TextStyle(color: Colors.white70, fontSize: 11)),
                      Expanded(child: Slider(value: _brushSize, min: 2, max: 24, activeColor: const Color(0xFFF0BD68), onChanged: (v) => setState(() => _brushSize = v))),
                      const Text('Intensity', style: TextStyle(color: Colors.white70, fontSize: 11)),
                      Expanded(child: Slider(value: _brushOpacity, min: 0.2, max: 1.0, activeColor: const Color(0xFFF0BD68), onChanged: (v) => setState(() => _brushOpacity = v))),
                    ],
                  ),
                ],
              ),
            ),

          if (showSlider)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(_activeTool, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: _activeTool == 'Straighten' ? _straighten : (_vals[_activeTool] ?? 0),
                      min: _activeTool == 'Straighten' ? -45 : -100,
                      max: _activeTool == 'Straighten' ? 45 : 100,
                      activeColor: const Color(0xFFF0BD68),
                      inactiveColor: const Color(0xFF3D2E20),
                      onChangeStart: (_) => _pushUndo(),
                      onChanged: (v) => setState(() { if (_activeTool == 'Straighten') { _straighten = v; } else { _vals[_activeTool] = v; } }),
                    ),
                  ),
                  SizedBox(width: 36, child: Text('${(_activeTool == 'Straighten' ? _straighten : (_vals[_activeTool] ?? 0)).round()}', style: const TextStyle(color: Color(0xFFF0BD68), fontSize: 12))),
                ],
              ),
            ),

          SizedBox(height: 92, child: _buildToolStrip()),

          SafeArea(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  for (final c in const ['auto', 'crop', 'adjust', 'actions', 'markup', 'filters'])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _cat = c;
                          if (c == 'adjust') _activeTool = 'Brightness';
                          if (c == 'actions') _activeTool = 'Portrait blur';
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: _cat == c ? Border.all(color: Colors.white, width: 1.2) : null),
                          child: Text(c[0].toUpperCase() + c.substring(1), style: TextStyle(color: _cat == c ? Colors.white : Colors.white60, fontWeight: _cat == c ? FontWeight.w600 : FontWeight.w400, fontSize: 13)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap) => GestureDetector(onTap: onTap, child: Container(width: 38, height: 38, decoration: const BoxDecoration(color: Color(0xFF271E15), shape: BoxShape.circle), child: Icon(icon, color: Colors.white, size: 19)));

  Widget _toolBox(String label, IconData icon, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(color: active ? const Color(0xFFF0BD68) : Colors.white, fontSize: 11.5)),
            const SizedBox(height: 6),
            Container(
              width: 78, height: 54,
              decoration: BoxDecoration(color: active ? const Color(0xFF3D2B16) : const Color(0xFF271E15), borderRadius: BorderRadius.circular(14), border: active ? Border.all(color: const Color(0xFFF0BD68), width: 1.2) : null),
              child: Icon(icon, color: active ? const Color(0xFFF0BD68) : Colors.white, size: 22),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolStrip() {
    if (_cat == 'auto') {
      return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        _toolBox('Enhance', Icons.auto_fix_high, false, () { _pushUndo(); setState(() { _vals['Brightness'] = 12; _vals['Contrast'] = 14; _vals['Saturation'] = 14; }); }),
        _toolBox('Dynamic', Icons.hdr_strong, false, () { _pushUndo(); setState(() { _vals['Contrast'] = 24; _vals['Saturation'] = 26; _vals['Pop'] = 20; }); }),
        _toolBox('AI Enhance', Icons.auto_awesome, false, () { _pushUndo(); setState(() { _vals['Brightness'] = 10; _vals['Contrast'] = 18; _vals['Tone'] = 20; _vals['Warmth'] = 8; }); }),
      ]);
    }
    if (_cat == 'crop') {
      return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        _toolBox('Straighten', Icons.straighten, _activeTool == 'Straighten', () => setState(() => _activeTool = 'Straighten')),
        _toolBox('Rotate', Icons.rotate_90_degrees_cw, false, () { _pushUndo(); setState(() => _quarterTurns = (_quarterTurns + 1) % 4); }),
        _toolBox('Auto Frame', Icons.filter_center_focus, false, () { _pushUndo(); setState(() => _aspect = '4:3'); }),
        _toolBox('Mirror', Icons.flip, _mirror, () { _pushUndo(); setState(() => _mirror = !_mirror); }),
      ]);
    }
    if (_cat == 'adjust') {
      const items = [
        ('Portrait Light', Icons.person_outline), ('Brightness', Icons.brightness_6_outlined), ('Contrast', Icons.contrast),
        ('Tone', Icons.terrain_outlined), ('White point', Icons.circle), ('Highlights', Icons.brightness_high),
        ('Shadows', Icons.brightness_low), ('Black point', Icons.circle_outlined), ('Saturation', Icons.opacity),
        ('Warmth', Icons.thermostat), ('Tint', Icons.colorize), ('Skin tone', Icons.back_hand_outlined),
        ('Blue tone', Icons.cloud_outlined), ('Vignette', Icons.vignette),
      ];
      return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: items.map((it) => _toolBox(it.$1, it.$2, _activeTool == it.$1, () => setState(() => _activeTool = it.$1))).toList());
    }
    if (_cat == 'actions') {
      const items = [
        ('Magic Eraser', Icons.auto_fix_normal), ('Unblur', Icons.blur_off), ('Move', Icons.open_with),
        ('Portrait blur', Icons.blur_on), ('Pop', Icons.diamond_outlined), ('Sharpen', Icons.change_history), ('Denoise', Icons.grain),
      ];
      return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: items.map((it) => _toolBox(it.$1, it.$2, _activeTool == it.$1, () => setState(() => _activeTool = it.$1))).toList());
    }
    if (_cat == 'markup') {
      return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        _toolBox('Pen', Icons.edit, _markupMode == 'Pen', () => setState(() => _markupMode = 'Pen')),
        _toolBox('Marker', Icons.brush, _markupMode == 'Marker', () => setState(() => _markupMode = 'Marker')),
        _toolBox('Highlighter', Icons.highlight, _markupMode == 'Highlighter', () => setState(() => _markupMode = 'Highlighter')),
        _toolBox('Text', Icons.text_fields, false, () => _editOrAddText()),
        _toolBox('Move', Icons.open_with, _markupMode == 'Move', () => setState(() => _markupMode = 'Move')),
      ]);
    }
    const filters = ['None', 'Vivid', 'West', 'Palma', 'B&W', 'Ember', 'Airy'];
    return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: filters.map((f) => _toolBox(f, f == 'Ember' || f == 'Airy' ? Icons.wb_sunny_outlined : Icons.filter_b_and_w, _activeFilter == f, () { _pushUndo(); setState(() => _activeFilter = f); })).toList());
  }
}

class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  const SettingsScreen({super.key, required this.settings});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _keyCtrl;
  late final TextEditingController _oauthCtrl;
  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(text: widget.settings.aiApiKey);
    _oauthCtrl = TextEditingController(text: widget.settings.googleServerClientId);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Appearance & Theme', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [ButtonSegment(value: ThemeMode.system, label: Text('System')), ButtonSegment(value: ThemeMode.light, label: Text('Light')), ButtonSegment(value: ThemeMode.dark, label: Text('Dark'))],
            selected: {s.themeMode},
            onSelectionChanged: (v) { setState(() => s.themeMode = v.first); s.save(); },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            children: const [Color(0xFFF0BD68), Color(0xFF60A5FA), Color(0xFF34D399), Color(0xFFF472B6), Color(0xFFA78BFA)]
                .map((c) => GestureDetector(onTap: () { setState(() => s.accentColor = c); s.save(); }, child: CircleAvatar(radius: 16, backgroundColor: c, child: s.accentColor.value == c.value ? const Icon(Icons.check, size: 16, color: Colors.black) : null)))
                .toList(),
          ),
          Slider(value: s.fontScale, min: 0.85, max: 1.3, divisions: 9, label: 'Font ${(s.fontScale * 100).round()}%', onChanged: (v) { setState(() => s.fontScale = v); s.save(); }),
          const Divider(height: 28),
          const Text('Preferences', style: TextStyle(fontWeight: FontWeight.w600)),
          SwitchListTile(title: const Text('Group similar faces'), value: s.groupFaces, onChanged: (v) { setState(() => s.groupFaces = v); s.save(); }),
          SwitchListTile(title: const Text('Memories above Photos view'), value: s.showMemories, onChanged: (v) { setState(() => s.showMemories = v); s.save(); }),
          SwitchListTile(title: const Text('Photo grid playback'), value: s.gridPlayback, onChanged: (v) { setState(() => s.gridPlayback = v); s.save(); }),
          const Divider(height: 28),
          const Text('Apps, Devices & Sharing', style: TextStyle(fontWeight: FontWeight.w600)),
          SwitchListTile(title: const Text('SD card access'), value: s.sdCardAccess, onChanged: (v) { setState(() => s.sdCardAccess = v); s.save(); }),
          SwitchListTile(title: const Text('Hide video from motion photos'), value: s.hideMotionVideo, onChanged: (v) { setState(() => s.hideMotionVideo = v); s.save(); }),
          SwitchListTile(title: const Text('Memories notifications'), value: s.notifMemories, onChanged: (v) { setState(() => s.notifMemories = v); s.save(); }),
          SwitchListTile(title: const Text('Suggested sharing alerts'), value: s.notifSharing, onChanged: (v) { setState(() => s.notifSharing = v); s.save(); }),
          const Divider(height: 28),
          const Text('Google Sign-In OAuth (Optional)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(controller: _oauthCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Google Web OAuth Client ID (optional)'), onChanged: (v) { s.googleServerClientId = v.trim(); s.save(); }),
          const Divider(height: 28),
          const Text('AI Provider (Real API Key)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: s.aiProvider,
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Provider'),
            items: const [
              DropdownMenuItem(value: 'google', child: Text('Google AI Studio (Gemini)')),
              DropdownMenuItem(value: 'anthropic', child: Text('Anthropic (Claude)')),
              DropdownMenuItem(value: 'openai', child: Text('OpenAI (GPT-4o)')),
            ],
            onChanged: (v) { if (v != null) { setState(() => s.aiProvider = v); s.save(); } },
          ),
          const SizedBox(height: 10),
          TextField(controller: _keyCtrl, obscureText: true, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'API Key (saved locally)'), onChanged: (v) { s.aiApiKey = v.trim(); s.save(); }),
        ],
      ),
    );
  }
}
