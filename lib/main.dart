import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DonyaSetareApp());
}

class DonyaSetareApp extends StatelessWidget {
  const DonyaSetareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'دنیای ستاره',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'sans-serif',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7856C8),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFFFF9F0),
      ),
      home: const VideoHomePage(),
    );
  }
}

class LocalVideo {
  const LocalVideo({required this.path, required this.title});
  final String path;
  final String title;

  Map<String, String> toJson() => {'path': path, 'title': title};

  factory LocalVideo.fromJson(Map<String, dynamic> json) => LocalVideo(
        path: json['path'] as String,
        title: json['title'] as String? ?? 'ویدئوی من',
      );
}

class VideoHomePage extends StatefulWidget {
  const VideoHomePage({super.key});

  @override
  State<VideoHomePage> createState() => _VideoHomePageState();
}

class _VideoHomePageState extends State<VideoHomePage> {
  static const _storageKey = 'stare_local_videos_v1';
  final List<LocalVideo> _videos = [];
  int _currentIndex = 0;
  bool _loading = true;
  bool _parentMode = false;

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  Future<void> _loadVideos() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _videos.addAll(decoded.map((item) =>
            LocalVideo.fromJson(item as Map<String, dynamic>)));
      } catch (_) {
        // Ignore an invalid old library entry rather than crashing the app.
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveVideos() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_videos.map((video) => video.toJson()).toList()),
    );
  }

  Future<void> _addVideos() async {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.video,
      allowMultiple: true,
    );
    if (selection == null || selection.files.isEmpty) return;

    final appDir = await getApplicationDocumentsDirectory();
    final videoDir = Directory('${appDir.path}/videos');
    if (!await videoDir.exists()) await videoDir.create(recursive: true);

    for (final picked in selection.files) {
      final sourcePath = picked.path;
      if (sourcePath == null) continue;
      final extension = picked.extension ?? 'mp4';
      final safeName =
          '${DateTime.now().microsecondsSinceEpoch}_${_videos.length}.$extension';
      final destination = '${videoDir.path}/$safeName';
      await File(sourcePath).copy(destination);
      _videos.add(LocalVideo(path: destination, title: _titleFromName(picked.name)));
    }
    await _saveVideos();
    if (mounted) {
      setState(() {
        _currentIndex = _videos.isEmpty ? 0 : _videos.length - 1;
        _parentMode = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ویدئوها به کتابخانه آفلاین اضافه شدند.')),
      );
    }
  }

  String _titleFromName(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  Future<void> _removeVideo(int index) async {
    final video = _videos[index];
    try {
      final file = File(video.path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
    setState(() {
      _videos.removeAt(index);
      _currentIndex = _videos.isEmpty
          ? 0
          : (_currentIndex >= _videos.length ? _videos.length - 1 : _currentIndex);
    });
    await _saveVideos();
  }

  Future<void> _openParentPanel() async {
    final first = 2 + DateTime.now().day % 7;
    final second = 3 + DateTime.now().month % 5;
    final answer = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('بخش والدین'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('برای ورود، پاسخ این سؤال را وارد کنید:'),
              const SizedBox(height: 8),
              Text('$first + $second = ؟'),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'پاسخ'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('ورود'),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    if (answer == (first + second).toString()) {
      setState(() => _parentMode = true);
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('مدیریت محتوای ستاره',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('ویدئوها فقط از حافظه دستگاه خوانده می‌شوند و برای افزودن به اینترنت نیاز ندارند.'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _addVideos();
                  },
                  icon: const Icon(Icons.video_library_outlined),
                  label: const Text('افزودن ویدئو از دستگاه'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() => _parentMode = false);
                  },
                  child: const Text('بازگشت به حالت کودک'),
                ),
                if (_videos.isNotEmpty) ...[
                  const Divider(height: 24),
                  const Text('ویدئوهای موجود'),
                  ...List.generate(_videos.length, (index) {
                    return ListTile(
                      dense: true,
                      title: Text(_videos[index].title,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'حذف ویدئو',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          Navigator.pop(context);
                          _removeVideo(index);
                        },
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      );
    } else if (answer != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پاسخ درست نبود.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('دنیای رنگی ستاره ✨',
                            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                        Text('قصه‌ها، یادگیری و سرگرمی',
                            style: TextStyle(color: Colors.black54, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'بخش والدین',
                    onPressed: _openParentPanel,
                    icon: const Icon(Icons.family_restroom),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _videos.isEmpty
                      ? _EmptyLibrary(onParentTap: _openParentPanel)
                      : PageView.builder(
                          scrollDirection: Axis.vertical,
                          itemCount: _videos.length,
                          onPageChanged: (index) =>
                              setState(() => _currentIndex = index),
                          itemBuilder: (context, index) => VideoCard(
                            key: ValueKey(_videos[index].path),
                            video: _videos[index],
                            active: index == _currentIndex,
                          ),
                        ),
            ),
            if (_videos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  '${_currentIndex + 1} از ${_videos.length}',
                  style: const TextStyle(color: Colors.black54),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onParentTap});
  final VoidCallback onParentTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.video_library_rounded, size: 76, color: Color(0xFF7856C8)),
            const SizedBox(height: 18),
            const Text('هنوز ویدئویی اضافه نشده!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              'بزرگ‌ترها می‌توانند از بخش والدین، ویدئوهای مجاز و مناسب سن کودک را از دستگاه انتخاب کنند.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.6, color: Colors.black54),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onParentTap,
              icon: const Icon(Icons.lock_outline),
              label: const Text('ورود والدین برای افزودن ویدئو'),
            ),
          ],
        ),
      ),
    );
  }
}

class VideoCard extends StatefulWidget {
  const VideoCard({
    required super.key,
    required this.video,
    required this.active,
  });
  final LocalVideo video;
  final bool active;

  @override
  State<VideoCard> createState() => _VideoCardState();
}

class _VideoCardState extends State<VideoCard> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(covariant VideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      if (widget.active) {
        _controller?.play();
      } else {
        _controller?.pause();
      }
    }
  }

  Future<void> _initialize() async {
    final controller = VideoPlayerController.file(File(widget.video.path));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (!mounted) return;
      setState(() {});
      if (widget.active) await controller.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFEDE6F8),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_failed)
            const Center(child: Text('پخش این ویدئو ممکن نیست.'))
          else if (controller == null || !controller.value.isInitialized)
            const Center(child: CircularProgressIndicator())
          else
            GestureDetector(
              onTap: () {
                if (controller.value.isPlaying) {
                  controller.pause();
                } else {
                  controller.play();
                }
                setState(() {});
              },
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 18,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.48),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(
                  widget.video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
