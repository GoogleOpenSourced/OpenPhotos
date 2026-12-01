import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'browser_oauth.dart';
import 'glass_surface.dart';
import 'svg_icons.dart';

const String _envOAuthClientId = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID', defaultValue: '');
const String _envOAuthClientSecret = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_SECRET', defaultValue: '');
const MethodChannel _sysChannel = MethodChannel('org.openphotos/system');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  ));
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
  String layoutMode = 'new';
  String bgMode = 'default';
  String liquidEngine = 'vitro';
  String glassScope = 'hover';
  Set<String> glassCustomElements = {'hover_nav', 'hover_date', 'appbar', 'viewer'};
  double kyantBlur = 20.0;
  double kyantRefraction = 0.55;
  double kyantDispersion = 0.45;
  double kyantVibrancy = 1.25;
  double kyantHighlight = 0.78;
  double kyantTintOpacity = 0.24;
  String wallpaperPath = '';
  double wallpaperDim = 0.28;
  String glassBorderStyle = 'ios';
  bool askWhenDeleting = true;
  int deleteAskThreshold = 50;

  GlassConfig get glassConfig => GlassConfig(
    bgMode: bgMode,
    liquidEngine: liquidEngine,
    borderStyle: glassBorderStyle,
    scope: glassScope,
    customElements: glassCustomElements,
    kyantBlur: kyantBlur,
    kyantRefraction: kyantRefraction,
    kyantDispersion: kyantDispersion,
    kyantVibrancy: kyantVibrancy,
    kyantHighlight: kyantHighlight,
    kyantTintOpacity: kyantTintOpacity,
  );
  bool showDatesInGrid = false;
  bool stackSimilarPhotos = true;
  bool featurePhotos = true;
  bool showShimmer = true;
  bool showMotionPreview = true;
  String aiProvider = 'google';
  String aiApiKey = '';
  String oauthClientId = _envOAuthClientId;
  String oauthClientSecret = _envOAuthClientSecret;
  GoogleProfile? googleUser;
  String? authError;
  Set<String> favorites = {};
  Set<String> archived = {};
  Set<String> locked = {};
  Set<String> trashed = {};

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
    layoutMode = p.getString('layoutMode') ?? 'new';
    bgMode = p.getString('bgMode') ?? 'default';
    liquidEngine = p.getString('liquidEngine') ?? 'vitro';
    glassScope = p.getString('glassScope') ?? 'hover';
    glassCustomElements = (p.getStringList('glassCustomElements') ?? ['hover_nav', 'hover_date', 'appbar', 'viewer']).toSet();
    kyantBlur = p.getDouble('kyantBlur') ?? 20.0;
    kyantRefraction = p.getDouble('kyantRefraction') ?? 0.55;
    kyantDispersion = p.getDouble('kyantDispersion') ?? 0.45;
    kyantVibrancy = p.getDouble('kyantVibrancy') ?? 1.25;
    kyantHighlight = p.getDouble('kyantHighlight') ?? 0.78;
    kyantTintOpacity = p.getDouble('kyantTintOpacity') ?? 0.24;
    wallpaperPath = p.getString('wallpaperPath') ?? '';
    wallpaperDim = p.getDouble('wallpaperDim') ?? 0.28;
    glassBorderStyle = p.getString('glassBorderStyle') ?? 'ios';
    askWhenDeleting = p.getBool('askWhenDeleting') ?? true;
    deleteAskThreshold = p.getInt('deleteAskThreshold') ?? 50;
    showDatesInGrid = p.getBool('showDatesInGrid') ?? false;
    stackSimilarPhotos = p.getBool('stackSimilarPhotos') ?? true;
    featurePhotos = p.getBool('featurePhotos') ?? true;
    showShimmer = p.getBool('showShimmer') ?? true;
    showMotionPreview = p.getBool('showMotionPreview') ?? true;
    aiProvider = p.getString('aiProvider') ?? 'google';
    aiApiKey = p.getString('aiApiKey') ?? '';
    final savedId = p.getString('oauthClientId') ?? '';
    final savedSec = p.getString('oauthClientSecret') ?? '';
    if (savedId.isNotEmpty) oauthClientId = savedId;
    if (savedSec.isNotEmpty) oauthClientSecret = savedSec;

    final uName = p.getString('googleName');
    final uEmail = p.getString('googleEmail');
    if (uName != null && uEmail != null && uEmail.isNotEmpty) {
      googleUser = GoogleProfile(name: uName, email: uEmail, photoUrl: p.getString('googlePhoto'));
    }
    favorites = (p.getStringList('favorites') ?? []).toSet();
    archived = (p.getStringList('archived') ?? []).toSet();
    locked = (p.getStringList('locked') ?? []).toSet();
    trashed = (p.getStringList('trashed') ?? []).toSet();
    notifyListeners();
  }

  Future<String?> signInBrowser({bool switchAccount = false}) async {
    if (oauthClientId.trim().isEmpty) return 'NEED_CLIENT_ID';
    try {
      authError = null;
      final profile = await BrowserGoogleOAuth.signIn(
        clientId: oauthClientId.trim(),
        clientSecret: oauthClientSecret.trim(),
        forceAccountChooser: switchAccount,
      );
      if (profile != null) {
        googleUser = profile;
        await save();
      }
      notifyListeners();
      return null;
    } catch (e) {
      authError = e.toString();
      notifyListeners();
      return authError;
    }
  }

  Future<void> signOutGoogle() async {
    googleUser = null;
    authError = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('googleName');
    await p.remove('googleEmail');
    await p.remove('googlePhoto');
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
    await p.setString('layoutMode', layoutMode);
    await p.setString('bgMode', bgMode);
    await p.setString('liquidEngine', liquidEngine);
    await p.setString('glassScope', glassScope);
    await p.setStringList('glassCustomElements', glassCustomElements.toList());
    await p.setDouble('kyantBlur', kyantBlur);
    await p.setDouble('kyantRefraction', kyantRefraction);
    await p.setDouble('kyantDispersion', kyantDispersion);
    await p.setDouble('kyantVibrancy', kyantVibrancy);
    await p.setDouble('kyantHighlight', kyantHighlight);
    await p.setDouble('kyantTintOpacity', kyantTintOpacity);
    await p.setString('wallpaperPath', wallpaperPath);
    await p.setDouble('wallpaperDim', wallpaperDim);
    await p.setString('glassBorderStyle', glassBorderStyle);
    await p.setBool('askWhenDeleting', askWhenDeleting);
    await p.setInt('deleteAskThreshold', deleteAskThreshold);
    await p.setBool('showDatesInGrid', showDatesInGrid);
    await p.setBool('stackSimilarPhotos', stackSimilarPhotos);
    await p.setBool('featurePhotos', featurePhotos);
    await p.setBool('showShimmer', showShimmer);
    await p.setBool('showMotionPreview', showMotionPreview);
    await p.setString('aiProvider', aiProvider);
    await p.setString('aiApiKey', aiApiKey);
    await p.setString('oauthClientId', oauthClientId);
    await p.setString('oauthClientSecret', oauthClientSecret);
    if (googleUser != null) {
      await p.setString('googleName', googleUser!.name);
      await p.setString('googleEmail', googleUser!.email);
      if (googleUser!.photoUrl != null) await p.setString('googlePhoto', googleUser!.photoUrl!);
    }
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

        ThemeData buildTheme(ColorScheme cs, Brightness br) {
          return ThemeData(
            useMaterial3: true,
            colorScheme: cs,
            scaffoldBackgroundColor: cs.surface,
            appBarTheme: AppBarTheme(
              backgroundColor: cs.surface,
              foregroundColor: cs.onSurface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              systemOverlayStyle: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: br == Brightness.dark ? Brightness.light : Brightness.dark,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarIconBrightness: br == Brightness.dark ? Brightness.light : Brightness.dark,
                systemNavigationBarContrastEnforced: false,
              ),
            ),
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
          theme: buildTheme(lightScheme, Brightness.light),
          darkTheme: buildTheme(darkScheme, Brightness.dark),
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

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _navIndex = 0;
  bool _loading = true;
  bool _permissionDenied = false;
  List<MediaItem> _allItems = [];
  Map<String, List<MediaItem>> _albums = {};
  final Set<String> _selectedIds = {};
  String _searchQuery = '';
  String? _openAlbum;
  final ScrollController _photosScrollCtrl = ScrollController();
  final ValueNotifier<String> _activeScrollDate = ValueNotifier('');
  bool _showFastScroll = false;
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool get _isMobileGallery => Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_isMobileGallery) {
      PhotoManager.addChangeCallback(_onMediaStoreChanged);
      PhotoManager.startChangeNotify();
    }
    _loadDeviceMedia();
  }

  @override
  void dispose() {
    _photosScrollCtrl.dispose();
    _activeScrollDate.dispose();
    WidgetsBinding.instance.removeObserver(this);
    if (_isMobileGallery) {
      PhotoManager.removeChangeCallback(_onMediaStoreChanged);
      PhotoManager.stopChangeNotify();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadDeviceMedia(silent: true);
    }
  }

  void _onMediaStoreChanged(MethodCall call) {
    _loadDeviceMedia(silent: true);
  }

  Future<void> _loadDeviceMedia({bool silent = false}) async {
    if (!silent) {
      setState(() { _loading = true; _permissionDenied = false; });
    }
    final items = <MediaItem>[];
    final albums = <String, List<MediaItem>>{};

    if (_isMobileGallery) {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        if (mounted) setState(() { _loading = false; _permissionDenied = true; });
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
    if (mounted) {
      setState(() { _allItems = items; _albums = albums; _loading = false; });
    }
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

  Future<void> _moveItemsToSystemTrash(List<String> ids) async {
    if (ids.isEmpty) return;
    final s = widget.settings;
    if (s.askWhenDeleting && ids.length > s.deleteAskThreshold && mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Move ${ids.length} items to Trash?'),
          content: Text('You are deleting more than ${s.deleteAskThreshold} items at once. They will be moved to Trash.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Move to Trash')),
          ],
        ),
      );
      if (ok != true) return;
    }

    if (Platform.isAndroid) {
      final entities = _allItems.where((m) => ids.contains(m.id) && m.asset != null).map((m) => m.asset!).toList();
      if (entities.isNotEmpty) {
        try {
          final trashedIds = await PhotoManager.editor.android.moveToTrash(entities);
          if (trashedIds.isNotEmpty) {
            if (mounted) {
              setState(() {
                _allItems.removeWhere((m) => trashedIds.contains(m.id) || ids.contains(m.id));
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Moved ${trashedIds.length} item(s) to system Trash')),
              );
            }
            await _loadDeviceMedia(silent: true);
            return;
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('System Trash failed ($e) — grant Media Management in Settings')),
            );
          }
        }
      }
    }
    s.trashed.addAll(ids);
    await s.save();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved ${ids.length} item(s) to Trash')),
      );
    }
  }

  void _openLayoutSheet(BuildContext context) {
    final s = widget.settings;
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 16),
                const Text('Layout & Sorting', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ChoiceChip(label: const Text('2× Comfortable'), selected: s.gridColumns == 2, onSelected: (_) { s.gridColumns = 2; s.save(); setSheet(() {}); }),
                    const SizedBox(width: 8),
                    ChoiceChip(label: const Text('3× Day'), selected: s.gridColumns == 3, onSelected: (_) { s.gridColumns = 3; s.save(); setSheet(() {}); }),
                    const SizedBox(width: 8),
                    ChoiceChip(label: const Text('4× Month'), selected: s.gridColumns >= 4, onSelected: (_) { s.gridColumns = 4; s.save(); setSheet(() {}); }),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final k in const ['date', 'month', 'year'])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(label: Text('By $k'), selected: s.sortBy == k, onSelected: (_) { setState(() => s.sortBy = k); setSheet(() {}); }),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Newest first (To → From)'),
                  value: s.sortNewestFirst,
                  onChanged: (v) { s.sortNewestFirst = v; s.save(); setSheet(() {}); },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }


  void _openPhotosViewSheet(BuildContext context) {
    final s = widget.settings;
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 14),
                Row(
                  children: [
                    IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(ctx)),
                    const SizedBox(width: 4),
                    const Text('Photos view', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Layout', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: cs.onSurfaceVariant)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    children: [
                      for (final opt in [
                        (cols: 2, label: 'Comfortable', svg: AppSvg.layoutComfortable),
                        (cols: 3, label: 'Day', svg: AppSvg.layoutDay),
                        (cols: 4, label: 'Month', svg: AppSvg.layoutMonth),
                      ])
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => s.gridColumns = opt.cols);
                              s.save();
                              setSheet(() {});
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: s.gridColumns == opt.cols ? cs.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                children: [
                                  AppSvg.icon(opt.svg, size: 22, color: s.gridColumns == opt.cols ? cs.primary : cs.onSurfaceVariant),
                                  const SizedBox(height: 8),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: s.gridColumns == opt.cols ? cs.primary : Colors.transparent,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      opt.label,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: s.gridColumns == opt.cols ? cs.onPrimary : cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Stack similar photos', style: TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('Automatically group similar photos that were taken together', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  value: s.stackSimilarPhotos,
                  onChanged: (v) { setState(() => s.stackSimilarPhotos = v); s.save(); setSheet(() {}); },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show dates in grid', style: TextStyle(fontWeight: FontWeight.w500)),
                  value: s.showDatesInGrid,
                  onChanged: (v) { setState(() => s.showDatesInGrid = v); s.save(); setSheet(() {}); },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Feature photos', style: TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('Automatically enlarge photos in your grid to highlight notable moments', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  value: s.featurePhotos,
                  onChanged: (v) { setState(() => s.featurePhotos = v); s.save(); setSheet(() {}); },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show shimmer', style: TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('Outlines people or objects in your photos that you can take action on', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  value: s.showShimmer,
                  onChanged: (v) { setState(() => s.showShimmer = v); s.save(); setSheet(() {}); },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show motion preview', style: TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('Auto-play a preview when swiping through motion photos', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  value: s.showMotionPreview,
                  onChanged: (v) { setState(() => s.showMotionPreview = v); s.save(); setSheet(() {}); },
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
        pageBuilder: (_, __, ___) => PhotoViewerScreen(items: list, initialIndex: index, settings: widget.settings, onSystemTrash: (id) => _moveItemsToSystemTrash([id])),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _triggerBrowserSignIn({bool switchAccount = false}) async {
    final s = widget.settings;
    if (s.oauthClientId.trim().isEmpty) {
      final idCtrl = TextEditingController(text: s.oauthClientId);
      final secCtrl = TextEditingController(text: s.oauthClientSecret);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Google OAuth Client ID'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: idCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'OAuth Client ID')),
              const SizedBox(height: 10),
              TextField(controller: secCtrl, obscureText: true, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Client Secret')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save & Sign In')),
          ],
        ),
      );
      if (ok != true || idCtrl.text.trim().isEmpty) return;
      s.oauthClientId = idCtrl.text.trim();
      s.oauthClientSecret = secCtrl.text.trim();
      await s.save();
    }
    await s.signInBrowser(switchAccount: switchAccount);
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
                          ? Text((user?.name ?? 'L')[0].toUpperCase(), style: TextStyle(color: cs.onSecondaryContainer, fontWeight: FontWeight.bold))
                          : null,
                    ),
                    title: Text(user?.name ?? 'Local Device Mode', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(user?.email ?? 'Signed out · Tap below to sign in with Google'),
                  ),
                  if (s.authError != null)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                      child: Text(s.authError!, style: TextStyle(fontSize: 11.5, color: cs.error)),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (user == null)
                        Expanded(child: FilledButton.icon(onPressed: () => _triggerBrowserSignIn(), icon: const Icon(Icons.login), label: const Text('Sign in with Google')))
                      else ...[
                        Expanded(child: FilledButton.tonalIcon(onPressed: () => _triggerBrowserSignIn(switchAccount: true), icon: const Icon(Icons.switch_account_outlined), label: const Text('Switch Account'))),
                        const SizedBox(width: 10),
                        Expanded(child: OutlinedButton.icon(onPressed: () async => await s.signOutGoogle(), icon: const Icon(Icons.logout), label: const Text('Sign out'))),
                      ],
                    ],
                  ),
                  const Divider(height: 24),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('OpenPhotos Settings'),
                    subtitle: const Text('Theme, Preferences, Notifications, AI Keys'),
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
    final isNew = widget.settings.layoutMode == 'new';

    return PopScope(
      canPop: !selecting && _openAlbum == null && _navIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) { setState(() => _selectedIds.clear()); }
        else if (_openAlbum != null) { setState(() => _openAlbum = null); }
        else if (_navIndex != 0) { setState(() => _navIndex = 0); }
      },
      child: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: widget.settings.glassConfig.appliesTo('appbar') || widget.settings.wallpaperPath.isNotEmpty,
        appBar: selecting
            ? AppBar(
                backgroundColor: widget.settings.glassConfig.appliesTo('appbar') ? Colors.transparent : null,
                flexibleSpace: widget.settings.glassConfig.appliesTo('appbar')
                    ? GlassSurface(config: widget.settings.glassConfig, elementKey: 'appbar', borderRadius: BorderRadius.zero, fallbackElevation: 0, child: const SizedBox.expand())
                    : null,
                leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _selectedIds.clear())),
                title: Text('${_selectedIds.length} selected'),
                actions: [
                  IconButton(icon: AppSvg.icon(AppSvg.archive, color: cs.onSurface), onPressed: () { widget.settings.archived.addAll(_selectedIds); widget.settings.save(); setState(() => _selectedIds.clear()); }),
                  IconButton(icon: AppSvg.icon(AppSvg.locked, color: cs.onSurface), onPressed: () { widget.settings.locked.addAll(_selectedIds); widget.settings.save(); setState(() => _selectedIds.clear()); }),
                  IconButton(icon: AppSvg.icon(AppSvg.trash, color: cs.onSurface), onPressed: () async { final ids = _selectedIds.toList(); setState(() => _selectedIds.clear()); await _moveItemsToSystemTrash(ids); }),
                ],
              )
            : AppBar(
                backgroundColor: (widget.settings.glassConfig.appliesTo('appbar') || widget.settings.wallpaperPath.isNotEmpty) ? Colors.transparent : null,
                flexibleSpace: widget.settings.glassConfig.appliesTo('appbar')
                    ? GlassSurface(config: widget.settings.glassConfig, elementKey: 'appbar', borderRadius: BorderRadius.zero, fallbackElevation: 0, child: const SizedBox.expand())
                    : null,
                title: isNew
                    ? Row(
                        children: [
                          AppSvg.raw(AppSvg.openPhotosPinwheel, size: 24),
                          const SizedBox(width: 10),
                          const Text('OpenPhotos', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 20)),
                        ],
                      )
                    : const Text('OpenPhotos', style: TextStyle(fontWeight: FontWeight.w600)),
                actions: [
                  if (isNew)
                    IconButton(icon: const Icon(Icons.add, size: 25), tooltip: 'Create', onPressed: () => setState(() { _navIndex = 2; _openAlbum = null; })),
                  IconButton(icon: AppSvg.icon(AppSvg.creations, color: cs.onSurface), tooltip: 'AI Agent', onPressed: () => _openAiSheet(context)),
                  if (!isNew)
                    IconButton(icon: const Icon(Icons.tune), tooltip: 'Layout & Sort', onPressed: () => _openLayoutSheet(context)),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: () => _openAccountSheet(context),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: cs.secondaryContainer,
                        backgroundImage: user?.photoUrl != null ? NetworkImage(user!.photoUrl!) : null,
                        child: user?.photoUrl == null
                            ? Text((user?.name ?? 'G')[0].toUpperCase(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: cs.onSecondaryContainer))
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.settings.wallpaperPath.isNotEmpty && File(widget.settings.wallpaperPath).existsSync())
              Positioned.fill(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(File(widget.settings.wallpaperPath), fit: BoxFit.cover),
                    Container(color: cs.surface.withValues(alpha: widget.settings.wallpaperDim)),
                  ],
                ),
              ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              child: KeyedSubtree(key: ValueKey('$_navIndex-$_openAlbum-$_loading-${widget.settings.layoutMode}'), child: _buildBody(cs)),
            ),
            if (isNew)
              Positioned(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).padding.bottom + 14,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  offset: selecting ? const Offset(0, 1.8) : Offset.zero,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: selecting ? 0 : 1,
                    child: IgnorePointer(
                      ignoring: selecting,
                      child: _buildFloatingNav(cs),
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: (selecting || isNew)
            ? null
            : GlassSurface(
                config: widget.settings.glassConfig,
                elementKey: 'hover_nav',
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                fallbackColor: cs.surfaceContainer,
                fallbackElevation: 0,
                child: NavigationBar(
                  backgroundColor: widget.settings.glassConfig.appliesTo('hover_nav') ? Colors.transparent : cs.surfaceContainer,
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
      ),
    );
  }

  Widget _buildFloatingNav(ColorScheme cs) {
    final g = widget.settings.glassConfig;
    final tabs = [
      (idx: 0, label: 'Photos', icon: AppSvg.photosOutline, selIcon: AppSvg.photos),
      (idx: 1, label: 'Collections', icon: AppSvg.collections, selIcon: AppSvg.collections),
      (idx: 2, label: 'Create', icon: AppSvg.create, selIcon: AppSvg.create),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GlassSurface(
          config: g,
          elementKey: 'hover_nav',
          borderRadius: BorderRadius.circular(36),
          fallbackElevation: 8,
          padding: const EdgeInsets.all(6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final t in tabs)
                GestureDetector(
                  onTap: () => setState(() { _navIndex = t.idx; _openAlbum = null; }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(horizontal: _navIndex == t.idx ? 18 : 16, vertical: 11),
                    decoration: BoxDecoration(
                      color: _navIndex == t.idx
                          ? (g.appliesTo('hover_nav') && g.bgMode == 'nothing'
                              ? cs.secondaryContainer.withValues(alpha: 0.7)
                              : cs.secondaryContainer.withValues(alpha: g.appliesTo('hover_nav') ? 0.65 : 1.0))
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppSvg.icon(
                            _navIndex == t.idx ? t.selIcon : t.icon,
                            size: 21,
                            color: _navIndex == t.idx ? cs.onSecondaryContainer : cs.onSurfaceVariant,
                          ),
                          if (_navIndex == t.idx) ...[
                            const SizedBox(width: 8),
                            Text(
                              t.label,
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: cs.onSecondaryContainer),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        GlassSurface(
          config: g,
          elementKey: 'hover_nav',
          isCircle: true,
          fallbackElevation: 8,
          fallbackColor: _navIndex == 3 ? cs.secondaryContainer : cs.surfaceContainer,
          onTap: () => setState(() { _navIndex = 3; _openAlbum = null; }),
          child: SizedBox(
            width: 56,
            height: 56,
            child: Center(
              child: AppSvg.icon(
                AppSvg.search,
                size: 23,
                color: _navIndex == 3 ? cs.onSecondaryContainer : cs.onSurface,
              ),
            ),
          ),
        ),
      ],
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
    final isNew = widget.settings.layoutMode == 'new';
    final cols = widget.settings.gridColumns;
    final screenW = MediaQuery.of(context).size.width;
    final tileH = (screenW - (cols - 1) * 2.0) / cols;
    final topInset = (widget.settings.glassConfig.appliesTo('appbar') || widget.settings.wallpaperPath.isNotEmpty)
        ? MediaQuery.of(context).padding.top + kToolbarHeight
        : 0.0;

    if (!isNew) {
      return CustomScrollView(
        slivers: [
          if (topInset > 0) SliverToBoxAdapter(child: SizedBox(height: topInset)),
          for (final entry in grouped.entries) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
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
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 2, mainAxisSpacing: 2),
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final item = entry.value[i];
                  return _MediaTile(
                    item: item,
                    selected: _selectedIds.contains(item.id),
                    glassConfig: widget.settings.glassConfig,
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
          SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 92)),
        ],
      );
    }

    if (_activeScrollDate.value.isEmpty && grouped.isNotEmpty) {
      _activeScrollDate.value = grouped.keys.first;
    }

    void updateActiveDate(double offset) {
      double y = topInset + 52.0;
      final hdrH = widget.settings.showDatesInGrid ? 44.0 : 0.0;
      for (final entry in grouped.entries) {
        final rows = (entry.value.length / cols).ceil();
        final groupH = hdrH + rows * (tileH + 2.0);
        if (y + groupH > offset + 28) {
          if (_activeScrollDate.value != entry.key) {
            _activeScrollDate.value = entry.key;
          }
          return;
        }
        y += groupH;
      }
    }

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n is ScrollUpdateNotification) {
              updateActiveDate(n.metrics.pixels);
              if (!_showFastScroll) setState(() => _showFastScroll = true);
            } else if (n is ScrollEndNotification) {
              Future.delayed(const Duration(seconds: 2), () {
                if (mounted && _showFastScroll) setState(() => _showFastScroll = false);
              });
            }
            return false;
          },
          child: CustomScrollView(
            controller: _photosScrollCtrl,
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: topInset + 52)),
              for (final entry in grouped.entries) ...[
                if (widget.settings.showDatesInGrid)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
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
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 2, mainAxisSpacing: 2),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final item = entry.value[i];
                      return _MediaTile(
                        item: item,
                        selected: _selectedIds.contains(item.id),
                        glassConfig: widget.settings.glassConfig,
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
              SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 104)),
            ],
          ),
        ),
        Positioned(
          top: topInset + 8,
          left: 12,
          right: 12,
          child: Row(
            children: [
              const SizedBox(width: 40),
              Expanded(
                child: Center(
                  child: ValueListenableBuilder<String>(
                    valueListenable: _activeScrollDate,
                    builder: (_, dateLabel, __) {
                      final activeDate = dateLabel.isEmpty ? (grouped.keys.isNotEmpty ? grouped.keys.first : '') : dateLabel;
                      return GlassSurface(
                        config: widget.settings.glassConfig,
                        elementKey: 'hover_date',
                        borderRadius: BorderRadius.circular(24),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        onTap: () {
                          final items = grouped[activeDate] ?? [];
                          if (items.isNotEmpty) {
                            setState(() {
                              for (final item in items) { _selectedIds.add(item.id); }
                            });
                          }
                        },
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          child: Text(
                            activeDate,
                            key: ValueKey(activeDate),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              GlassSurface(
                config: widget.settings.glassConfig,
                elementKey: 'hover_date',
                isCircle: true,
                onTap: () => _openPhotosViewSheet(context),
                child: const SizedBox(width: 40, height: 40, child: Icon(Icons.more_vert, size: 20)),
              ),
            ],
          ),
        ),
        if (_showFastScroll)
          Positioned(
            right: 4,
            top: topInset + 90,
            child: GestureDetector(
              onVerticalDragUpdate: (d) {
                if (!_photosScrollCtrl.hasClients) return;
                final max = _photosScrollCtrl.position.maxScrollExtent;
                final next = (_photosScrollCtrl.offset + d.delta.dy * (max / 300)).clamp(0.0, max);
                _photosScrollCtrl.jumpTo(next);
              },
              child: Material(
                elevation: 4,
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Icon(Icons.unfold_more, size: 20),
                ),
              ),
            ),
          ),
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
          ),
          Expanded(
            child: list.isEmpty
                ? Center(child: Text('No items in $_openAlbum', style: TextStyle(color: cs.onSurfaceVariant)))
                : GridView.builder(
                    padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 80),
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
    final isNew = widget.settings.layoutMode == 'new';

    if (isNew) {
      return ListView(
        padding: EdgeInsets.fromLTRB(14, ((widget.settings.glassConfig.appliesTo('appbar') || widget.settings.wallpaperPath.isNotEmpty) ? MediaQuery.of(context).padding.top + kToolbarHeight : 0) + 8, 14, MediaQuery.of(context).padding.bottom + 104),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Pinned', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
              TextButton(onPressed: () {}, child: const Text('Edit')),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: _pinnedCard(cs, AppSvg.favorites, 'Favorites', () => setState(() => _openAlbum = 'Favorites'))),
              const SizedBox(width: 10),
              Expanded(child: _pinnedCard(cs, AppSvg.screenshots, 'Screenshots', () { final ss = albumEntries.where((e) => e.key.toLowerCase().contains('screenshot')).firstOrNull; setState(() => _openAlbum = ss?.key ?? 'Screenshots'); })),
              const SizedBox(width: 10),
              Expanded(child: _pinnedCard(cs, AppSvg.trash, 'Trash', () => setState(() => _openAlbum = 'Trash'))),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('On this device', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
              TextButton(onPressed: () {}, child: const Text('View all')),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.78),
            itemCount: albumEntries.length,
            itemBuilder: (_, i) {
              final e = albumEntries[i];
              return GestureDetector(
                onTap: () => setState(() => _openAlbum = e.key),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(22)),
                  child: Column(
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(borderRadius: BorderRadius.circular(16), child: _AlbumCoverThumb(item: e.value.first)),
                            Positioned(top: 8, right: 8, child: AppSvg.icon(AppSvg.backupOff, size: 18, color: Colors.white)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      Text('${e.value.length} items', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('People', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
              TextButton(onPressed: () {}, child: const Text('View all')),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(22)),
            child: Row(
              children: [
                AppSvg.raw(AppSvg.peopleIllustration, size: 68),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.settings.groupFaces ? 'Face grouping active' : 'No people', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        widget.settings.groupFaces ? 'Faces are grouped locally on your device' : 'Face grouping must be enabled in order to see people here',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.tonal(
                        onPressed: () { widget.settings.groupFaces = !widget.settings.groupFaces; widget.settings.save(); setState(() {}); },
                        child: Text(widget.settings.groupFaces ? 'Disable face grouping' : 'Enable face grouping'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Places', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
              TextButton(onPressed: () {}, child: const Text('View all')),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(22)),
            child: Row(
              children: [
                AppSvg.raw(AppSvg.placesIllustration, size: 68),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Places', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text('Your photos are organized by the location where they were taken', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Center(child: Text('Other Collections', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500))),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.9,
            children: [
              _otherCollTile(cs, AppSvg.favorites, 'Favorites', () => setState(() => _openAlbum = 'Favorites')),
              _otherCollTile(cs, AppSvg.screenshots, 'Screenshots', () { final ss = albumEntries.where((e) => e.key.toLowerCase().contains('screenshot')).firstOrNull; setState(() => _openAlbum = ss?.key ?? 'Screenshots'); }),
              _otherCollTile(cs, AppSvg.videos, 'Videos', () => setState(() => _openAlbum = 'Videos')),
              _otherCollTile(cs, AppSvg.recentlyAdded, 'Recently Added', () => setState(() => _openAlbum = 'Recently Added')),
              _otherCollTile(cs, AppSvg.archive, 'Archive', () => setState(() => _openAlbum = 'Archive')),
              _otherCollTile(cs, AppSvg.locked, 'Locked', _unlockLockedFolder),
              _otherCollTile(cs, AppSvg.trash, 'Trash', () => setState(() => _openAlbum = 'Trash')),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton.icon(
              onPressed: () {},
              icon: AppSvg.icon(AppSvg.reorder, size: 18, color: cs.onSurface),
              label: const Text('Reorder'),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(14, ((widget.settings.glassConfig.appliesTo('appbar') || widget.settings.wallpaperPath.isNotEmpty) ? MediaQuery.of(context).padding.top + kToolbarHeight : 0) + 10, 14, MediaQuery.of(context).padding.bottom + 84),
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

  Widget _pinnedCard(ColorScheme cs, String svg, String label, VoidCallback onTap) {
    return GlassSurface(
      config: widget.settings.glassConfig,
      elementKey: 'collections',
      borderRadius: BorderRadius.circular(22),
      fallbackColor: cs.surfaceContainerHighest,
      fallbackElevation: 0,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: SizedBox(
        height: 104,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle),
              child: Center(child: AppSvg.icon(svg, size: 22, color: cs.onSurface)),
            ),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _otherCollTile(ColorScheme cs, String svg, String label, VoidCallback onTap) {
    return GlassSurface(
      config: widget.settings.glassConfig,
      elementKey: 'collections',
      borderRadius: BorderRadius.circular(18),
      fallbackColor: cs.surfaceContainerHighest,
      fallbackElevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      onTap: onTap,
      child: Row(
        children: [
          AppSvg.icon(svg, size: 20, color: cs.onSurface),
          const SizedBox(width: 10),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5))),
        ],
      ),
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
              ClipOval(child: Container(width: 34, height: 34, color: cs.surfaceContainer, alignment: Alignment.center, child: thumbItem != null ? _AlbumCoverThumb(item: thumbItem) : AppSvg.icon(svg, size: 19, color: cs.onSurface))),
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
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 15), child: Row(children: [AppSvg.icon(svg, size: 22, color: cs.onSurfaceVariant), const SizedBox(width: 20), Text(label, style: const TextStyle(fontSize: 15.5))])),
    );
  }

  Widget _buildCreateTab(ColorScheme cs) {
    final tools = [(AppSvg.creations, 'Remix'), (AppSvg.collections, 'Collage'), (AppSvg.videos, 'Highlight video'), (AppSvg.create, 'Animation')];
    return GridView.count(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).padding.bottom + 84),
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
                  padding: EdgeInsets.fromLTRB(14, 0, 14, MediaQuery.of(context).padding.bottom + 84),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      child: Row(
                        children: [
                          AppSvg.icon(AppSvg.backupOff, size: 22, color: cs.onSurfaceVariant),
                          const SizedBox(width: 18),
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${_allItems.length} local photos indexed', style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)), const SizedBox(height: 2), Text('Auto-sync active', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: cs.primary))]),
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
                  padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 84),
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
  final GlassConfig? glassConfig;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _MediaTile({required this.item, required this.selected, this.glassConfig, required this.onTap, required this.onLongPress});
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
            if (widget.selected)
              Positioned.fill(
                child: (widget.glassConfig != null && widget.glassConfig!.appliesTo('viewer'))
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white.withValues(alpha: 0.78), width: 3.5),
                              boxShadow: [BoxShadow(color: cs.primary.withValues(alpha: 0.35), blurRadius: 8, spreadRadius: 1)],
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: GlassSurface(
                              config: widget.glassConfig!,
                              elementKey: 'viewer',
                              isCircle: true,
                              fallbackColor: cs.primary,
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: Icon(Icons.check, size: 15, color: cs.onSurface),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Container(
                        decoration: BoxDecoration(border: Border.all(color: cs.primary, width: 3), color: Colors.black26),
                        alignment: Alignment.topLeft,
                        padding: const EdgeInsets.all(6),
                        child: CircleAvatar(radius: 11, backgroundColor: cs.primary, child: Icon(Icons.check, size: 14, color: cs.onPrimary)),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class PhotoViewerScreen extends StatefulWidget {
  final List<MediaItem> items;
  final int initialIndex;
  final AppSettings settings;
  final Future<void> Function(String id) onSystemTrash;
  const PhotoViewerScreen({super.key, required this.items, required this.initialIndex, required this.settings, required this.onSystemTrash});
  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageCtrl;
  late int _currentIndex;
  bool _isZoomed = false;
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
        physics: _isZoomed ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(),
        itemCount: widget.items.length,
        onPageChanged: (i) { setState(() { _currentIndex = i; _isZoomed = false; }); _ensureFileLoaded(widget.items[i]); },
        itemBuilder: (_, i) {
          final m = widget.items[i];
          _ensureFileLoaded(m);
          final f = _fileCache[m.id];
          if (f == null) return const Center(child: CircularProgressIndicator(color: Colors.white));
          return Hero(tag: 'photo_${m.id}', child: _ZoomableImagePage(file: f, onZoomChanged: (z) { if (z != _isZoomed) setState(() => _isZoomed = z); }));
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
              _viewerBtn(Icons.delete_outline, 'Trash', () async { await widget.onSystemTrash(item.id); if (context.mounted) Navigator.pop(context); }),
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
  final ValueChanged<bool> onZoomChanged;
  const _ZoomableImagePage({required this.file, required this.onZoomChanged});
  @override
  State<_ZoomableImagePage> createState() => _ZoomableImagePageState();
}

class _ZoomableImagePageState extends State<_ZoomableImagePage> {
  final TransformationController _ctrl = TransformationController();
  Offset _doubleTapPos = Offset.zero;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => widget.onZoomChanged(_ctrl.value.getMaxScaleOnAxis() > 1.05));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
      onDoubleTap: () {
        if (_ctrl.value.getMaxScaleOnAxis() > 1.05) {
          _ctrl.value = Matrix4.identity();
        } else {
          _ctrl.value = Matrix4.identity()..translate(-_doubleTapPos.dx * 1.6, -_doubleTapPos.dy * 1.6)..scale(2.6);
        }
      },
      child: InteractiveViewer(transformationController: _ctrl, minScale: 1.0, maxScale: 6.0, panEnabled: true, scaleEnabled: true, child: SizedBox.expand(child: Image.file(widget.file, fit: BoxFit.contain))),
    );
  }
}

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
  _EditSnapshot({required this.vals, required this.quarterTurns, required this.mirror, required this.straighten, required this.aspect, required this.activeFilter, required this.strokes, required this.texts});
}

class _MarkupPainter extends CustomPainter {
  final List<_Stroke> strokes;
  _MarkupPainter(this.strokes);
  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final p = Paint()..color = s.color..strokeWidth = s.width..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
      for (int i = 0; i < s.points.length - 1; i++) { canvas.drawLine(s.points[i] + s.offset, s.points[i + 1] + s.offset, p); }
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
  String _markupMode = 'Pen';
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

  _EditSnapshot _captureSnapshot() => _EditSnapshot(vals: Map<String, double>.from(_vals), quarterTurns: _quarterTurns, mirror: _mirror, straighten: _straighten, aspect: _aspect, activeFilter: _activeFilter, strokes: _strokes.map((s) => s.clone()).toList(), texts: _texts.map((t) => t.clone()).toList());
  void _pushUndo() { _undoStack.add(_captureSnapshot()); if (_undoStack.length > 40) _undoStack.removeAt(0); _redoStack.clear(); }
  void _restoreSnapshot(_EditSnapshot snap) { _vals = Map<String, double>.from(snap.vals); _quarterTurns = snap.quarterTurns; _mirror = snap.mirror; _straighten = snap.straighten; _aspect = snap.aspect; _activeFilter = snap.activeFilter; _strokes = snap.strokes.map((s) => s.clone()).toList(); _texts = snap.texts.map((t) => t.clone()).toList(); }
  void _undo() { if (_undoStack.isEmpty) return; setState(() { _redoStack.add(_captureSnapshot()); _restoreSnapshot(_undoStack.removeLast()); }); }
  void _redo() { if (_redoStack.isEmpty) return; setState(() { _undoStack.add(_captureSnapshot()); _restoreSnapshot(_redoStack.removeLast()); }); }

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
    final sr = (1 - s) * 0.2126; final sg = (1 - s) * 0.7152; final sb = (1 - s) * 0.0722;
    return [c * (sr + s), c * sg, c * sb, 0, t + rShift, c * sr, c * (sg + s), c * sb, 0, t + gShift, c * sr, c * sg, c * (sb + s), 0, t + bShift, 0, 0, 0, 1, 0];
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
              Row(children: [const Text('Size', style: TextStyle(fontSize: 12)), Expanded(child: Slider(value: size, min: 14, max: 44, onChanged: (v) => setDlg(() => size = v)))]),
              Wrap(spacing: 8, children: const [Color(0xFFF0BD68), Colors.white, Colors.black, Colors.redAccent, Colors.lightBlueAccent, Colors.greenAccent, Colors.purpleAccent].map((c) => GestureDetector(onTap: () => setDlg(() => col = c), child: CircleAvatar(radius: 13, backgroundColor: c, child: col.value == c.value ? const Icon(Icons.check, size: 14, color: Colors.grey) : null))).toList()),
            ],
          ),
          actions: [
            if (existing != null) TextButton(onPressed: () { _pushUndo(); setState(() => _texts.remove(existing)); Navigator.pop(ctx, false); }, child: const Text('Delete', style: TextStyle(color: Colors.redAccent))),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apply')),
          ],
        ),
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      _pushUndo();
      setState(() {
        if (existing != null) { existing.text = ctrl.text.trim(); existing.color = col; existing.fontSize = size; }
        else { _texts.add(_TextOverlay(ctrl.text.trim(), col, size, const Offset(80, 120))); }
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
          IconButton(icon: Icon(Icons.undo, color: _undoStack.isNotEmpty ? Colors.white : Colors.white24), onPressed: _undoStack.isNotEmpty ? _undo : null),
          IconButton(icon: Icon(Icons.redo, color: _redoStack.isNotEmpty ? Colors.white : Colors.white24), onPressed: _redoStack.isNotEmpty ? _redo : null),
          TextButton(onPressed: () { _pushUndo(); setState(() { for (final k in _vals.keys) { _vals[k] = 0; } _quarterTurns = 0; _mirror = false; _straighten = 0; _activeFilter = 'None'; _strokes.clear(); _texts.clear(); }); }, child: const Text('Reset', style: TextStyle(color: Colors.white70))),
          Padding(padding: const EdgeInsets.only(right: 10), child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF0BD68), foregroundColor: const Color(0xFF1A1108)), onPressed: () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Edits applied'))); Navigator.pop(context); }, child: const Text('Save'))),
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
                    GestureDetector(onTap: () { _pushUndo(); const map = {'Free': '1:1', '1:1': '4:3', '4:3': '16:9', '16:9': 'Free'}; setState(() => _aspect = map[_aspect]!); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: const Color(0xFF271E15), borderRadius: BorderRadius.circular(20)), child: Text(_aspect, style: const TextStyle(color: Colors.white, fontSize: 12)))),
                    const SizedBox(width: 8),
                    _circleBtn(Icons.flip, () { _pushUndo(); setState(() => _mirror = !_mirror); }),
                    const SizedBox(width: 8),
                    _circleBtn(Icons.rotate_90_degrees_cw, () { _pushUndo(); setState(() => _quarterTurns = (_quarterTurns + 1) % 4); }),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: GestureDetector(
                  onPanStart: _cat == 'markup' ? (d) {
                    _pushUndo();
                    if (_markupMode != 'Move') {
                      final alpha = _markupMode == 'Highlighter' ? (_brushOpacity * 0.45) : _markupMode == 'Marker' ? (_brushOpacity * 0.8) : _brushOpacity;
                      final w = _markupMode == 'Highlighter' ? (_brushSize * 2.6) : _markupMode == 'Marker' ? (_brushSize * 1.6) : _brushSize;
                      setState(() => _strokes.add(_Stroke([d.localPosition], _markupColor.withAlpha((alpha * 255).round().clamp(25, 255)), w)));
                    }
                  } : null,
                  onPanUpdate: _cat == 'markup' ? (d) {
                    setState(() {
                      if (_markupMode == 'Move' && _strokes.isNotEmpty) { _strokes.last.offset += d.delta; }
                      else if (_markupMode != 'Move' && _strokes.isNotEmpty) { _strokes.last.points.add(d.localPosition); }
                    });
                  } : null,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateZ(_straighten * 3.14159 / 180)..scale(_mirror ? -1.0 : 1.0, 1.0),
                        child: RotatedBox(quarterTurns: _quarterTurns, child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma), child: ColorFiltered(colorFilter: ColorFilter.matrix(_buildColorMatrix()), child: Image.file(widget.file, fit: BoxFit.contain)))),
                      ),
                      if (vignette > 0.01) Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.transparent, Colors.black.withAlpha((vignette * 190).round())], stops: const [0.45, 1.0]))))),
                      if (_strokes.isNotEmpty) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _MarkupPainter(_strokes)))),
                      for (final txt in _texts)
                        Positioned(
                          left: txt.position.dx, top: txt.position.dy,
                          child: GestureDetector(
                            onTap: () => _editOrAddText(existing: txt),
                            onPanStart: (_) => _pushUndo(),
                            onPanUpdate: (d) => setState(() => txt.position += d.delta),
                            child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24)), child: Text(txt.text, style: TextStyle(color: txt.color, fontSize: txt.fontSize, fontWeight: FontWeight.bold))),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_cat == 'markup')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Color(0xFFF0BD68), Colors.white, Colors.black, Colors.redAccent, Colors.lightBlueAccent, Colors.greenAccent, Colors.yellowAccent, Colors.purpleAccent].map((c) => GestureDetector(onTap: () => setState(() => _markupColor = c), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: CircleAvatar(radius: 12, backgroundColor: c, child: _markupColor.value == c.value ? const Icon(Icons.check, size: 13, color: Colors.grey) : null)))).toList()),
                  Row(children: [const Text('Size', style: TextStyle(color: Colors.white70, fontSize: 11)), Expanded(child: Slider(value: _brushSize, min: 2, max: 24, activeColor: const Color(0xFFF0BD68), onChanged: (v) => setState(() => _brushSize = v))), const Text('Intensity', style: TextStyle(color: Colors.white70, fontSize: 11)), Expanded(child: Slider(value: _brushOpacity, min: 0.2, max: 1.0, activeColor: const Color(0xFFF0BD68), onChanged: (v) => setState(() => _brushOpacity = v)))]),
                ],
              ),
            ),
          if (showSlider)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(_activeTool, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  Expanded(child: Slider(value: _activeTool == 'Straighten' ? _straighten : (_vals[_activeTool] ?? 0), min: _activeTool == 'Straighten' ? -45 : -100, max: _activeTool == 'Straighten' ? 45 : 100, activeColor: const Color(0xFFF0BD68), inactiveColor: const Color(0xFF3D2E20), onChangeStart: (_) => _pushUndo(), onChanged: (v) => setState(() { if (_activeTool == 'Straighten') { _straighten = v; } else { _vals[_activeTool] = v; } }))),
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
                        onTap: () => setState(() { _cat = c; if (c == 'adjust') _activeTool = 'Brightness'; if (c == 'actions') _activeTool = 'Portrait blur'; }),
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: _cat == c ? Border.all(color: Colors.white, width: 1.2) : null), child: Text(c[0].toUpperCase() + c.substring(1), style: TextStyle(color: _cat == c ? Colors.white : Colors.white60, fontWeight: _cat == c ? FontWeight.w600 : FontWeight.w400, fontSize: 13))),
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
  Widget _toolBox(String label, IconData icon, bool active, VoidCallback onTap) => GestureDetector(onTap: onTap, child: Padding(padding: const EdgeInsets.only(right: 10), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(label, style: TextStyle(color: active ? const Color(0xFFF0BD68) : Colors.white, fontSize: 11.5)), const SizedBox(height: 6), Container(width: 78, height: 54, decoration: BoxDecoration(color: active ? const Color(0xFF3D2B16) : const Color(0xFF271E15), borderRadius: BorderRadius.circular(14), border: active ? Border.all(color: const Color(0xFFF0BD68), width: 1.2) : null), child: Icon(icon, color: active ? const Color(0xFFF0BD68) : Colors.white, size: 22))])));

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
  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(text: widget.settings.aiApiKey);
  }

  Widget _labeledSlider({
    required String title,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
              Text(valueLabel, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
            ],
          ),
        ),
        Slider(value: value, min: min, max: max, divisions: divisions, label: valueLabel, onChanged: onChanged),
      ],
    );
  }

  Future<void> _pickWallpaperFromGallery(BuildContext context) async {
    final albums = await PhotoManager.getAssetPathList(type: RequestType.image, hasAll: true);
    if (albums.isEmpty || !context.mounted) return;
    final assets = await albums.first.getAssetListPaged(page: 0, size: 60);
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Choose Wallpaper Photo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 4, mainAxisSpacing: 4),
                itemCount: assets.length,
                itemBuilder: (_, i) => FutureBuilder<Uint8List?>(
                  future: assets[i].thumbnailDataWithSize(const ThumbnailSize.square(260)),
                  builder: (_, snap) => GestureDetector(
                    onTap: () async {
                      final f = await assets[i].file;
                      if (f != null && mounted) {
                        setState(() => widget.settings.wallpaperPath = f.path);
                        await widget.settings.save();
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    },
                    child: snap.hasData
                        ? ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(snap.data!, fit: BoxFit.cover))
                        : Container(color: Theme.of(context).colorScheme.surfaceContainerHighest),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Layouts', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final opt in [
                (mode: 'new', title: 'New layout', desc: 'Floating pill nav & sticky date'),
                (mode: 'old', title: 'Old layout', desc: 'Classic bar & inline dates'),
              ])
                Expanded(
                  flex: s.layoutMode == opt.mode ? 13 : 9,
                  child: Padding(
                    padding: EdgeInsets.only(right: opt.mode == 'new' ? 8 : 0),
                    child: GestureDetector(
                      onTap: () { setState(() => s.layoutMode = opt.mode); s.save(); },
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutBack,
                        scale: s.layoutMode == opt.mode ? 1.0 : 0.94,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          padding: EdgeInsets.all(s.layoutMode == opt.mode ? 14 : 11),
                          decoration: BoxDecoration(
                            color: s.layoutMode == opt.mode ? cs.secondaryContainer : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: s.layoutMode == opt.mode ? cs.primary : Colors.transparent,
                              width: 1.8,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(child: Text(opt.title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: s.layoutMode == opt.mode ? 15 : 13.5))),
                                  if (s.layoutMode == opt.mode) Icon(Icons.check_circle, size: 18, color: cs.primary),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(opt.desc, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 28),
          const Text('Background', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final b in [
                (id: 'default', label: 'Default'),
                (id: 'liquid_glass', label: 'Liquid Glass'),
                (id: 'prismal', label: 'Prismal AGSL'),
                (id: 'glass_blur', label: 'Glass Blur'),
                (id: 'nothing', label: 'Nothing'),
              ])
                AnimatedScale(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  scale: s.bgMode == b.id ? 1.08 : 0.94,
                  child: ChoiceChip(
                    label: Text(b.label),
                    selected: s.bgMode == b.id,
                    onSelected: (_) { setState(() => s.bgMode = b.id); s.save(); },
                  ),
                ),
            ],
          ),
          if (s.bgMode == 'liquid_glass') ...[
            const SizedBox(height: 14),
            Text('Liquid Glass Engine', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.primary)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final eng in [
                  (id: 'vitro', title: 'Vitro Liquid Glass', sub: 'iOS 26 calibrated rim & tint'),
                  (id: 'kyant', title: 'Kyant Liquid Glass', sub: 'Full shader sliders & tuning'),
                ])
                  Expanded(
                    flex: s.liquidEngine == eng.id ? 13 : 9,
                    child: Padding(
                      padding: EdgeInsets.only(right: eng.id == 'vitro' ? 8 : 0),
                      child: GestureDetector(
                        onTap: () { setState(() => s.liquidEngine = eng.id); s.save(); },
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutBack,
                          scale: s.liquidEngine == eng.id ? 1.0 : 0.94,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            padding: EdgeInsets.all(s.liquidEngine == eng.id ? 12 : 9),
                            decoration: BoxDecoration(
                              color: s.liquidEngine == eng.id ? cs.secondaryContainer : cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: s.liquidEngine == eng.id ? cs.primary : Colors.transparent, width: 1.6),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(eng.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                const SizedBox(height: 2),
                                Text(eng.sub, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (s.liquidEngine == 'kyant') ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kyant0 Backdrop Tuning', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    _labeledSlider(title: 'Blur Radius', valueLabel: '${s.kyantBlur.round()}px', value: s.kyantBlur, min: 4, max: 32, divisions: 28, onChanged: (v) { setState(() => s.kyantBlur = v); s.save(); }),
                    _labeledSlider(title: 'Refraction & Lens', valueLabel: '${(s.kyantRefraction * 100).round()}%', value: s.kyantRefraction, min: 0, max: 1, divisions: 20, onChanged: (v) { setState(() => s.kyantRefraction = v); s.save(); }),
                    _labeledSlider(title: 'Chromatic Dispersion', valueLabel: '${(s.kyantDispersion * 100).round()}%', value: s.kyantDispersion, min: 0, max: 1, divisions: 20, onChanged: (v) { setState(() => s.kyantDispersion = v); s.save(); }),
                    _labeledSlider(title: 'Rim Highlight', valueLabel: '${(s.kyantHighlight * 100).round()}%', value: s.kyantHighlight, min: 0, max: 1, divisions: 20, onChanged: (v) { setState(() => s.kyantHighlight = v); s.save(); }),
                    _labeledSlider(title: 'Surface Tint Opacity', valueLabel: '${(s.kyantTintOpacity * 100).round()}%', value: s.kyantTintOpacity, min: 0, max: 0.6, divisions: 12, onChanged: (v) { setState(() => s.kyantTintOpacity = v); s.save(); }),
                  ],
                ),
              ),
            ],
          ],
          if (s.bgMode != 'default') ...[
            const SizedBox(height: 14),
            Text('Glass Borders', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.primary)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final brd in [
                  (id: 'ios', title: 'iOS', sub: 'Crisp catchlight rim (best on white & dark)'),
                  (id: 'default', title: 'Default', sub: 'Soft full-edge rim & spectral glow'),
                ])
                  Expanded(
                    flex: s.glassBorderStyle == brd.id ? 13 : 9,
                    child: Padding(
                      padding: EdgeInsets.only(right: brd.id == 'ios' ? 8 : 0),
                      child: GestureDetector(
                        onTap: () { setState(() => s.glassBorderStyle = brd.id); s.save(); },
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutBack,
                          scale: s.glassBorderStyle == brd.id ? 1.0 : 0.94,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            padding: EdgeInsets.all(s.glassBorderStyle == brd.id ? 12 : 9),
                            decoration: BoxDecoration(
                              color: s.glassBorderStyle == brd.id ? cs.secondaryContainer : cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: s.glassBorderStyle == brd.id ? cs.primary : Colors.transparent, width: 1.6),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(brd.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                                const SizedBox(height: 2),
                                Text(brd.sub, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Apply Background To', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.primary)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'hover', label: Text('Hover elements')),
                ButtonSegment(value: 'all', label: Text('All elements')),
                ButtonSegment(value: 'custom', label: Text('Custom')),
              ],
              selected: {s.glassScope},
              onSelectionChanged: (v) { setState(() => s.glassScope = v.first); s.save(); },
            ),
            if (s.glassScope == 'custom') ...[
              const SizedBox(height: 6),
              for (final el in [
                (k: 'hover_nav', label: 'Floating nav bar & Search'),
                (k: 'hover_date', label: 'Sticky date pill & 3-dots'),
                (k: 'appbar', label: 'Top AppBar'),
                (k: 'collections', label: 'Collections cards & tiles'),
                (k: 'viewer', label: 'Selected tiles & viewer controls'),
              ])
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(el.label, style: const TextStyle(fontSize: 13.5)),
                  value: s.glassCustomElements.contains(el.k),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) { s.glassCustomElements.add(el.k); } else { s.glassCustomElements.remove(el.k); }
                    });
                    s.save();
                  },
                ),
            ],
          ],
          const Divider(height: 28),
          const Text('Wallpaper (Behind Tabs & Collections)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _pickWallpaperFromGallery(context),
                  icon: const Icon(Icons.wallpaper),
                  label: Text(s.wallpaperPath.isEmpty ? 'Select Wallpaper' : 'Change Wallpaper'),
                ),
              ),
              if (s.wallpaperPath.isNotEmpty) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () { setState(() => s.wallpaperPath = ''); s.save(); },
                  child: const Text('Clear'),
                ),
              ],
            ],
          ),
          if (s.wallpaperPath.isNotEmpty)
            _labeledSlider(title: 'Wallpaper Dimming', valueLabel: '${(s.wallpaperDim * 100).round()}%', value: s.wallpaperDim, min: 0.0, max: 0.75, divisions: 15, onChanged: (v) { setState(() => s.wallpaperDim = v); s.save(); }),
          const Divider(height: 28),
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
          _labeledSlider(title: 'Font Scale', valueLabel: '${(s.fontScale * 100).round()}%', value: s.fontScale, min: 0.85, max: 1.3, divisions: 9, onChanged: (v) { setState(() => s.fontScale = v); s.save(); }),
          const Divider(height: 28),
          const Text('Delete & Trash', style: TextStyle(fontWeight: FontWeight.w600)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ask when deleting'),
            subtitle: Text(
              s.askWhenDeleting
                  ? 'Only ask for confirmation above ${s.deleteAskThreshold} images'
                  : 'Move to Trash immediately without asking',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            value: s.askWhenDeleting,
            onChanged: (v) { setState(() => s.askWhenDeleting = v); s.save(); },
          ),
          if (s.askWhenDeleting)
            _labeledSlider(
              title: 'Only ask permission above',
              valueLabel: '${s.deleteAskThreshold} images',
              value: s.deleteAskThreshold.toDouble().clamp(1, 500),
              min: 1,
              max: 500,
              divisions: 499,
              onChanged: (v) { setState(() => s.deleteAskThreshold = v.round()); s.save(); },
            ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 6),
            FilledButton.tonalIcon(
              onPressed: () async {
                try {
                  await _sysChannel.invokeMethod('openManageMediaSettings');
                } catch (_) {
                  await PhotoManager.openSetting();
                }
              },
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Allow Trash without Android popups (Media Management)'),
            ),
          ],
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
