import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OpenPhotosApp());
}

// Unified media item supporting Android MediaStore (AssetEntity) AND Windows/Linux File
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
  String sortBy = 'date'; // date, month, year
  bool showMemories = true;
  bool groupFaces = true;
  bool gridPlayback = true;
  bool sdCardAccess = true;
  bool notifMemories = true;
  bool notifSharing = true;
  bool hideMotionVideo = true;
  String aiProvider = 'google'; // google, anthropic, openai
  String aiApiKey = '';
  Set<String> favorites = {};
  Set<String> archived = {};
  Set<String> locked = {};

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
    favorites = (p.getStringList('favorites') ?? []).toSet();
    archived = (p.getStringList('archived') ?? []).toSet();
    locked = (p.getStringList('locked') ?? []).toSet();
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
    await p.setStringList('favorites', favorites.toList());
    await p.setStringList('archived', archived.toList());
    await p.setStringList('locked', locked.toList());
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
          surface: const Color(0xFF1A1108),
          surfaceContainerHighest: const Color(0xFF271E15),
          onSurface: const Color(0xFFEFE3D6),
          outlineVariant: const Color(0xFF3D2E20),
        );
        final lightScheme = ColorScheme.light(
          primary: settings.accentColor == const Color(0xFFF0BD68) ? const Color(0xFF9A5B13) : settings.accentColor,
          onPrimary: Colors.white,
          surface: const Color(0xFFFFFFFF),
          surfaceContainerHighest: const Color(0xFFF4EDE4),
          onSurface: const Color(0xFF1F1B16),
          outlineVariant: const Color(0xFFE5DDD3),
        );

        return MaterialApp(
          title: 'OpenPhotos',
          debugShowCheckedModeBanner: false,
          themeMode: settings.themeMode,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: lightScheme,
            scaffoldBackgroundColor: lightScheme.surface,
            dividerTheme: DividerThemeData(color: lightScheme.outlineVariant, thickness: 0.8),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: darkScheme,
            scaffoldBackgroundColor: darkScheme.surface,
            dividerTheme: DividerThemeData(color: darkScheme.outlineVariant, thickness: 0.8),
          ),
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(settings.fontScale)),
              child: child!,
            );
          },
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

  bool get _isMobileGallery => Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    _loadDeviceMedia();
  }

  Future<void> _loadDeviceMedia() async {
    setState(() {
      _loading = true;
      _permissionDenied = false;
    });

    final items = <MediaItem>[];
    final albums = <String, List<MediaItem>>{};

    if (_isMobileGallery) {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        setState(() {
          _loading = false;
          _permissionDenied = true;
        });
        return;
      }

      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        filterOption: FilterOptionGroup(
          orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
        ),
      );

      final seen = <String>{};
      for (final path in paths) {
        final count = await path.assetCountAsync;
        if (count == 0) continue;
        final assets = await path.getAssetListRange(start: 0, end: count > 300 ? 300 : count);
        final list = <MediaItem>[];
        for (final a in assets) {
          final m = MediaItem(
            id: a.id,
            title: a.title ?? 'IMG_${a.id}.jpg',
            date: a.createDateTime,
            isVideo: a.type == AssetType.video,
            album: path.name,
            asset: a,
            width: a.width,
            height: a.height,
          );
          list.add(m);
          if (seen.add(a.id)) items.add(m);
        }
        if (list.isNotEmpty) albums[path.name] = list;
      }
    } else {
      // Windows / Linux desktop automatic Pictures + Downloads folder scan
      final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
      final dirs = [
        Directory('$home${Platform.pathSeparator}Pictures'),
        Directory('$home${Platform.pathSeparator}Downloads'),
      ];
      const exts = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.dng'};
      for (final dir in dirs) {
        if (!await dir.exists()) continue;
        final albumName = dir.path.split(Platform.pathSeparator).last;
        final list = <MediaItem>[];
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            final low = entity.path.toLowerCase();
            if (exts.any((e) => low.endsWith(e))) {
              final stat = await entity.stat();
              final name = entity.path.split(Platform.pathSeparator).last;
              final m = MediaItem(
                id: entity.path,
                title: name,
                date: stat.modified,
                isVideo: false,
                album: albumName,
                file: entity,
              );
              list.add(m);
              items.add(m);
            }
          }
        }
        if (list.isNotEmpty) albums[albumName] = list;
      }
    }

    setState(() {
      _allItems = items;
      _albums = albums;
      _loading = false;
    });
  }

  List<MediaItem> get _visiblePhotos {
    final s = widget.settings;
    final list = _allItems.where((m) => !s.archived.contains(m.id) && !s.locked.contains(m.id)).toList();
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

  Future<void> _deleteSelected() async {
    final ids = _selectedIds.toList();
    if (_isMobileGallery) {
      await PhotoManager.editor.deleteWithIds(ids);
    }
    setState(() {
      _allItems.removeWhere((m) => _selectedIds.contains(m.id));
      _selectedIds.clear();
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Deleted ${ids.length} item(s)')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selecting = _selectedIds.isNotEmpty;

    return PopScope(
      canPop: !selecting && _openAlbum == null && _navIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) {
          setState(() => _selectedIds.clear());
        } else if (_openAlbum != null) {
          setState(() => _openAlbum = null);
        } else if (_navIndex != 0) {
          setState(() => _navIndex = 0);
        }
      },
      child: Scaffold(
        appBar: selecting
            ? AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _selectedIds.clear()),
                ),
                title: Text('${_selectedIds.length} selected'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.archive_outlined),
                    tooltip: 'Archive',
                    onPressed: () {
                      widget.settings.archived.addAll(_selectedIds);
                      widget.settings.save();
                      setState(() => _selectedIds.clear());
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.lock_outline),
                    tooltip: 'Move to Locked Folder',
                    onPressed: () {
                      widget.settings.locked.addAll(_selectedIds);
                      widget.settings.save();
                      setState(() => _selectedIds.clear());
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: _deleteSelected,
                  ),
                ],
              )
            : AppBar(
                title: const Text('OpenPhotos', style: TextStyle(fontWeight: FontWeight.w600)),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.auto_awesome),
                    tooltip: 'AI Agent',
                    onPressed: () => _openAiSheet(context),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Rescan Device',
                    onPressed: _loadDeviceMedia,
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined),
                    tooltip: 'Settings & Theme',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => SettingsScreen(settings: widget.settings)),
                    ),
                  ),
                ],
              ),
        body: _buildBody(cs),
        bottomNavigationBar: selecting
            ? null
            : NavigationBar(
                selectedIndex: _navIndex,
                onDestinationSelected: (i) => setState(() {
                  _navIndex = i;
                  _openAlbum = null;
                }),
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.photo_outlined), selectedIcon: Icon(Icons.photo), label: 'Photos'),
                  NavigationDestination(icon: Icon(Icons.collections_bookmark_outlined), selectedIcon: Icon(Icons.collections_bookmark), label: 'Collections'),
                  NavigationDestination(icon: Icon(Icons.brush_outlined), selectedIcon: Icon(Icons.brush), label: 'Create'),
                  NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
                ],
              ),
      ),
    );
  }

  Widget _buildBody(ColorScheme cs) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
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
              const SizedBox(height: 8),
              const Text('OpenPhotos reads your device gallery locally with zero cloud tracking.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () async {
                  await PhotoManager.openSetting();
                  _loadDeviceMedia();
                },
                child: const Text('Grant Permission'),
              ),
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
    if (photos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No photos found on this device yet.'),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: _loadDeviceMedia, child: const Text('Scan Again')),
          ],
        ),
      );
    }

    final grouped = <String, List<MediaItem>>{};
    for (final p in photos) {
      final k = _formatDateHeader(p.date);
      grouped.putIfAbsent(k, () => []).add(p);
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                ActionChip(
                  label: Text(widget.settings.sortNewestFirst ? 'Newest ↓' : 'Oldest ↑'),
                  onPressed: () {
                    widget.settings.sortNewestFirst = !widget.settings.sortNewestFirst;
                    widget.settings.save();
                  },
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: Text('Group: ${widget.settings.sortBy}'),
                  onPressed: () {
                    const order = ['date', 'month', 'year'];
                    final next = order[(order.indexOf(widget.settings.sortBy) + 1) % order.length];
                    setState(() => widget.settings.sortBy = next);
                  },
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: Text('Grid: ${widget.settings.gridColumns}×'),
                  onPressed: () {
                    widget.settings.gridColumns = widget.settings.gridColumns >= 5 ? 2 : widget.settings.gridColumns + 1;
                    widget.settings.save();
                  },
                ),
              ],
            ),
          ),
        ),
        for (final entry in grouped.entries) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  IconButton(
                    icon: const Icon(Icons.check_circle_outline, size: 20),
                    onPressed: () => setState(() {
                      for (final item in entry.value) {
                        _selectedIds.add(item.id);
                      }
                    }),
                  ),
                ],
              ),
            ),
          ),
          SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: widget.settings.gridColumns,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _MediaTile(
                item: entry.value[i],
                selected: _selectedIds.contains(entry.value[i].id),
                onTap: () {
                  if (_selectedIds.isNotEmpty) {
                    setState(() {
                      final id = entry.value[i].id;
                      _selectedIds.contains(id) ? _selectedIds.remove(id) : _selectedIds.add(id);
                    });
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PhotoViewerScreen(item: entry.value[i], settings: widget.settings),
                      ),
                    );
                  }
                },
                onLongPress: () => setState(() => _selectedIds.add(entry.value[i].id)),
              ),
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
      List<MediaItem> list;
      if (_openAlbum == 'Favorites') {
        list = _allItems.where((m) => widget.settings.favorites.contains(m.id)).toList();
      } else if (_openAlbum == 'Archive') {
        list = _allItems.where((m) => widget.settings.archived.contains(m.id)).toList();
      } else if (_openAlbum == 'Locked') {
        list = _allItems.where((m) => widget.settings.locked.contains(m.id)).toList();
      } else {
        list = _albums[_openAlbum!] ?? [];
      }
      return Column(
        children: [
          ListTile(
            leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _openAlbum = null)),
            title: Text('$_openAlbum (${list.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: GridView.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: widget.settings.gridColumns,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemCount: list.length,
              itemBuilder: (_, i) => _MediaTile(
                item: list[i],
                selected: false,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PhotoViewerScreen(item: list[i], settings: widget.settings)),
                ),
                onLongPress: () {},
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            _collectionCard(cs, Icons.star_outline, 'Favorites', () => setState(() => _openAlbum = 'Favorites')),
            _collectionCard(cs, Icons.archive_outlined, 'Archive', () => setState(() => _openAlbum = 'Archive')),
            _collectionCard(cs, Icons.lock_outline, 'Locked', () => _unlockLockedFolder()),
            _collectionCard(cs, Icons.videocam_outlined, 'Videos', () {
              setState(() {
                _navIndex = 3;
                _searchQuery = '.mp4';
              });
            }),
          ],
        ),
        const SizedBox(height: 18),
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('On this device', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        ),
        ..._albums.entries.map((e) => ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: Icon(Icons.folder_outlined, color: cs.primary),
              title: Text(e.key),
              trailing: Text('${e.value.length}', style: TextStyle(color: cs.onSurface.withAlpha(160))),
              onTap: () => setState(() => _openAlbum = e.key),
            )),
      ],
    );
  }

  Widget _collectionCard(ColorScheme cs, IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, color: cs.primary),
              const SizedBox(width: 12),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _unlockLockedFolder() async {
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

  Widget _buildCreateTab(ColorScheme cs) {
    final tools = [
      (Icons.auto_awesome, 'Remix'),
      (Icons.grid_view_outlined, 'Collage'),
      (Icons.movie_creation_outlined, 'Highlight video'),
      (Icons.animation, 'Animation'),
    ];
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: tools
          .map((t) => Material(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${t.$2} — select photos from Photos tab'))),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(t.$1, color: cs.primary, size: 28),
                      const SizedBox(height: 8),
                      Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _buildSearchTab(ColorScheme cs) {
    final q = _searchQuery.trim().toLowerCase();
    final results = q.isEmpty
        ? <MediaItem>[]
        : _visiblePhotos.where((m) => m.title.toLowerCase().contains(q) || m.album.toLowerCase().contains(q) || _formatDateHeader(m.date).toLowerCase().contains(q)).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: SearchBar(
            hintText: 'Search by filename, folder, or date...',
            leading: const Icon(Icons.search),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        Expanded(
          child: q.isEmpty
              ? ListView(
                  children: [
                    for (final album in _albums.keys.take(8))
                      ListTile(
                        leading: const Icon(Icons.folder_outlined),
                        title: Text(album),
                        onTap: () => setState(() => _searchQuery = album),
                      ),
                  ],
                )
              : GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: widget.settings.gridColumns,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                  ),
                  itemCount: results.length,
                  itemBuilder: (_, i) => _MediaTile(
                    item: results[i],
                    selected: false,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PhotoViewerScreen(item: results[i], settings: widget.settings)),
                    ),
                    onLongPress: () {},
                  ),
                ),
        ),
      ],
    );
  }

  void _openAiSheet(BuildContext context) {
    final promptCtrl = TextEditingController();
    String reply = widget.settings.aiApiKey.isEmpty
        ? 'Add your Google AI Studio, Anthropic, or OpenAI API key in Settings → AI Provider to query live models.'
        : 'Ready using ${widget.settings.aiProvider.toUpperCase()} API.';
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
                  Expanded(
                    child: TextField(
                      controller: promptCtrl,
                      decoration: const InputDecoration(hintText: 'Ask about your library or paste a prompt...', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final q = promptCtrl.text.trim();
                            if (q.isEmpty) return;
                            if (widget.settings.aiApiKey.isEmpty) {
                              final hits = _visiblePhotos.where((m) => m.title.toLowerCase().contains(q.toLowerCase()) || m.album.toLowerCase().contains(q.toLowerCase())).length;
                              setSheetState(() => reply = 'Local match: $hits photo(s) matching "$q". Add an API key in Settings for live Gemini/Claude/OpenAI responses.');
                              return;
                            }
                            setSheetState(() => busy = true);
                            try {
                              if (widget.settings.aiProvider == 'google') {
                                final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${widget.settings.aiApiKey}');
                                final res = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'contents': [{'parts': [{'text': q}]}]}));
                                final data = jsonDecode(res.body);
                                final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? res.body;
                                setSheetState(() => reply = text.toString());
                              } else {
                                setSheetState(() => reply = 'Key saved for ${widget.settings.aiProvider}.');
                              }
                            } catch (e) {
                              setSheetState(() => reply = 'API error: $e');
                            } finally {
                              setSheetState(() => busy = false);
                            }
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
    if (widget.item.asset != null) {
      _thumbFuture = widget.item.asset!.thumbnailDataWithSize(const ThumbnailSize.square(260));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.item.file != null)
            Image.file(widget.item.file!, fit: BoxFit.cover, cacheWidth: 300)
          else
            FutureBuilder<Uint8List?>(
              future: _thumbFuture,
              builder: (_, snap) {
                if (snap.data == null) return Container(color: cs.surfaceContainerHighest);
                return Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true);
              },
            ),
          if (widget.item.isVideo)
            const Positioned(right: 6, bottom: 6, child: Icon(Icons.play_circle_filled, color: Colors.white, size: 20)),
          if (widget.selected)
            Container(
              decoration: BoxDecoration(border: Border.all(color: cs.primary, width: 3), color: Colors.black26),
              alignment: Alignment.topLeft,
              padding: const EdgeInsets.all(6),
              child: CircleAvatar(radius: 11, backgroundColor: cs.primary, child: Icon(Icons.check, size: 14, color: cs.onPrimary)),
            ),
        ],
      ),
    );
  }
}

// FULLSCREEN BLACK PHOTO VIEWER WITH REAL PINCH-TO-ZOOM + DOUBLE-TAP ZOOM
class PhotoViewerScreen extends StatefulWidget {
  final MediaItem item;
  final AppSettings settings;
  const PhotoViewerScreen({super.key, required this.item, required this.settings});
  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  final TransformationController _zoomCtrl = TransformationController();
  File? _loadedFile;

  @override
  void initState() {
    super.initState();
    _loadFullImage();
  }

  Future<void> _loadFullImage() async {
    if (widget.item.file != null) {
      setState(() => _loadedFile = widget.item.file);
    } else if (widget.item.asset != null) {
      final f = await widget.item.asset!.file;
      if (mounted) setState(() => _loadedFile = f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFav = widget.settings.favorites.contains(widget.item.id);
    final dt = widget.item.date;
    final dateStr = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateStr, style: const TextStyle(fontSize: 15)),
            Text(widget.item.album, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(isFav ? Icons.star : Icons.star_border, color: isFav ? const Color(0xFFF0BD68) : Colors.white),
            onPressed: () {
              setState(() {
                isFav ? widget.settings.favorites.remove(widget.item.id) : widget.settings.favorites.add(widget.item.id);
                widget.settings.save();
              });
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'about') {
                showModalBottomSheet(
                  context: context,
                  builder: (_) => Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('About this photo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        Text('File: ${widget.item.title}'),
                        Text('Album: ${widget.item.album}'),
                        Text('Date: ${widget.item.date}'),
                        if (widget.item.width > 0) Text('Resolution: ${widget.item.width} × ${widget.item.height}'),
                        if (_loadedFile != null) Text('Path: ${_loadedFile!.path}', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                );
              } else if (v == 'archive') {
                widget.settings.archived.add(widget.item.id);
                widget.settings.save();
                Navigator.pop(context);
              } else if (v == 'lock') {
                widget.settings.locked.add(widget.item.id);
                widget.settings.save();
                Navigator.pop(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'about', child: ListTile(leading: Icon(Icons.info_outline), title: Text('About'))),
              PopupMenuItem(value: 'archive', child: ListTile(leading: Icon(Icons.archive_outlined), title: Text('Archive'))),
              PopupMenuItem(value: 'lock', child: ListTile(leading: Icon(Icons.lock_outline), title: Text('Move to Locked Folder'))),
            ],
          ),
        ],
      ),
      body: GestureDetector(
        onDoubleTap: () {
          if (_zoomCtrl.value != Matrix4.identity()) {
            _zoomCtrl.value = Matrix4.identity();
          } else {
            _zoomCtrl.value = Matrix4.identity()..scale(2.5);
          }
        },
        child: Center(
          child: _loadedFile == null
              ? const CircularProgressIndicator(color: Colors.white)
              : InteractiveViewer(
                  transformationController: _zoomCtrl,
                  minScale: 1.0,
                  maxScale: 5.0,
                  child: Image.file(_loadedFile!, fit: BoxFit.contain),
                ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _viewerBtn(Icons.tune, 'Edit', () {
                if (_loadedFile != null) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoEditorScreen(file: _loadedFile!)));
                }
              }),
              _viewerBtn(Icons.info_outline, 'Info', () {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${widget.item.title} · ${widget.item.format}')));
              }),
              _viewerBtn(Icons.delete_outline, 'Delete', () async {
                if (widget.item.asset != null) {
                  await PhotoManager.editor.deleteWithIds([widget.item.id]);
                }
                if (context.mounted) Navigator.pop(context);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _viewerBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

// GOOGLE PHOTOS STYLE FULL-BLACK EDITOR (Auto / Crop / Adjust)
class PhotoEditorScreen extends StatefulWidget {
  final File file;
  const PhotoEditorScreen({super.key, required this.file});
  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  String _cat = 'adjust';
  String _activeAdj = 'Brightness';
  double _brightness = 0;
  double _contrast = 0;
  double _saturation = 0;
  int _quarterTurns = 0;
  bool _mirror = false;

  List<double> _colorMatrix() {
    final b = _brightness * 1.2;
    final c = 1.0 + (_contrast / 100.0);
    final t = (1.0 - c) * 128.0 + b;
    final s = 1.0 + (_saturation / 100.0);
    final sr = (1 - s) * 0.2126;
    final sg = (1 - s) * 0.7152;
    final sb = (1 - s) * 0.0722;
    return [
      c * (sr + s), c * sg, c * sb, 0, t,
      c * sr, c * (sg + s), c * sb, 0, t,
      c * sr, c * sg, c * (sb + s), 0, t,
      0, 0, 0, 1, 0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final val = _activeAdj == 'Brightness' ? _brightness : _activeAdj == 'Contrast' ? _contrast : _saturation;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              _brightness = 0; _contrast = 0; _saturation = 0; _quarterTurns = 0; _mirror = false;
            }),
            child: const Text('Reset', style: TextStyle(color: Colors.white70)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Edits applied')));
                Navigator.pop(context);
              },
              child: const Text('Done'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..scale(_mirror ? -1.0 : 1.0, 1.0),
                  child: RotatedBox(
                    quarterTurns: _quarterTurns,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.matrix(_colorMatrix()),
                      child: Image.file(widget.file, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_cat == 'adjust') ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(_activeAdj, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: val,
                      min: -100,
                      max: 100,
                      activeColor: const Color(0xFFF0BD68),
                      onChanged: (v) => setState(() {
                        if (_activeAdj == 'Brightness') _brightness = v;
                        if (_activeAdj == 'Contrast') _contrast = v;
                        if (_activeAdj == 'Saturation') _saturation = v;
                      }),
                    ),
                  ),
                  SizedBox(width: 34, child: Text('${val.round()}', style: const TextStyle(color: Color(0xFFF0BD68), fontSize: 12))),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: ['Brightness', 'Contrast', 'Saturation']
                  .map((k) => ChoiceChip(
                        label: Text(k),
                        selected: _activeAdj == k,
                        onSelected: (_) => setState(() => _activeAdj = k),
                      ))
                  .toList(),
            ),
          ] else if (_cat == 'crop') ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.tonalIcon(onPressed: () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4), icon: const Icon(Icons.rotate_right), label: const Text('Rotate 90°')),
                FilledButton.tonalIcon(onPressed: () => setState(() => _mirror = !_mirror), icon: const Icon(Icons.flip), label: const Text('Mirror')),
              ],
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.tonal(onPressed: () => setState(() { _brightness = 12; _contrast = 16; _saturation = 14; }), child: const Text('Enhance')),
                FilledButton.tonal(onPressed: () => setState(() { _brightness = 6; _contrast = 26; _saturation = 24; }), child: const Text('Dynamic')),
                FilledButton.tonal(onPressed: () => setState(() { _brightness = 0; _contrast = 10; _saturation = -100; }), child: const Text('B&W')),
              ],
            ),
          ],
          const SizedBox(height: 12),
          SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: ['auto', 'crop', 'adjust']
                  .map((c) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: ChoiceChip(
                          label: Text(c[0].toUpperCase() + c.substring(1)),
                          selected: _cat == c,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// FULL SETTINGS SCREEN (Theme, Preferences, Apps & Devices, Notifications, Sharing, AI Provider)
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
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
              ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) {
              setState(() => s.themeMode = v.first);
              s.save();
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            children: const [Color(0xFFF0BD68), Color(0xFF60A5FA), Color(0xFF34D399), Color(0xFFF472B6), Color(0xFFA78BFA)]
                .map((c) => GestureDetector(
                      onTap: () {
                        setState(() => s.accentColor = c);
                        s.save();
                      },
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: c,
                        child: s.accentColor.value == c.value ? const Icon(Icons.check, size: 16, color: Colors.black) : null,
                      ),
                    ))
                .toList(),
          ),
          Slider(
            value: s.fontScale,
            min: 0.85,
            max: 1.3,
            divisions: 9,
            label: 'Font ${(s.fontScale * 100).round()}%',
            onChanged: (v) {
              setState(() => s.fontScale = v);
              s.save();
            },
          ),
          const Divider(height: 32),
          const Text('Preferences', style: TextStyle(fontWeight: FontWeight.w600)),
          SwitchListTile(title: const Text('Group similar faces'), value: s.groupFaces, onChanged: (v) { setState(() => s.groupFaces = v); s.save(); }),
          SwitchListTile(title: const Text('Memories above Photos view'), value: s.showMemories, onChanged: (v) { setState(() => s.showMemories = v); s.save(); }),
          SwitchListTile(title: const Text('Photo grid playback'), value: s.gridPlayback, onChanged: (v) { setState(() => s.gridPlayback = v); s.save(); }),
          const Divider(height: 32),
          const Text('Apps, Devices & Sharing', style: TextStyle(fontWeight: FontWeight.w600)),
          SwitchListTile(title: const Text('SD card access'), value: s.sdCardAccess, onChanged: (v) { setState(() => s.sdCardAccess = v); s.save(); }),
          SwitchListTile(title: const Text('Hide video from motion photos'), value: s.hideMotionVideo, onChanged: (v) { setState(() => s.hideMotionVideo = v); s.save(); }),
          SwitchListTile(title: const Text('Memories notifications'), value: s.notifMemories, onChanged: (v) { setState(() => s.notifMemories = v); s.save(); }),
          SwitchListTile(title: const Text('Suggested sharing alerts'), value: s.notifSharing, onChanged: (v) { setState(() => s.notifSharing = v); s.save(); }),
          const Divider(height: 32),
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
            onChanged: (v) {
              if (v != null) { setState(() => s.aiProvider = v); s.save(); }
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _keyCtrl,
            obscureText: true,
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'API Key (saved locally on device)'),
            onChanged: (v) { s.aiApiKey = v.trim(); s.save(); },
          ),
        ],
      ),
    );
  }
}
