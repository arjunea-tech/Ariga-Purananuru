import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

bool isYouTubeUrl(String url) => url.contains('youtube.com') || url.contains('youtu.be');

/// The video id of a watch, share, embed or shorts YouTube link.
String? youTubeId(String url) {
  String? after(String marker) {
    final i = url.indexOf(marker);
    if (i < 0) return null;
    return url.substring(i + marker.length).split('?').first.split('&').first;
  }

  if (url.contains('youtu.be/')) return after('youtu.be/');
  if (url.contains('youtube.com/watch')) return Uri.tryParse(url)?.queryParameters['v'];
  if (url.contains('youtube.com/embed/')) return after('youtube.com/embed/');
  if (url.contains('youtube.com/shorts/')) return after('youtube.com/shorts/');
  return null;
}

/// In-app video popup from `learn-modules.html`: a dark card in portrait,
/// full screen in landscape.
Future<void> showVideoDialog(BuildContext context, {required String url, required String title}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0xE0000000),
    pageBuilder: (_, _, _) => _VideoDialog(url: url, title: title),
  );
}

class _VideoDialog extends StatelessWidget {
  const _VideoDialog({required this.url, required this.title});

  final String url;
  final String title;

  @override
  Widget build(BuildContext context) {
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final player = isYouTubeUrl(url) && youTubeId(url) != null ? _YouTube(id: youTubeId(url)!) : _FileVideo(url: url);

    if (landscape) {
      return Material(
        color: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(child: Center(child: player)),
            Positioned(
              top: 14,
              right: 14,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: const Color(0x8C000000)),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.cancel_rounded, color: Colors.white, size: 30),
              ),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Container(
        width: MediaQuery.sizeOf(context).width * 0.95,
        constraints: const BoxConstraints(maxWidth: 640),
        decoration: BoxDecoration(
          color: const Color(0xFF111111),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0xB3000000), blurRadius: 60, offset: Offset(0, 24))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                color: const Color(0xFF1A1A2E),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.videocam_rounded, color: Color(0xFFFFC107), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(color: Color(0x1AFFFFFF), shape: BoxShape.circle),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              AspectRatio(aspectRatio: 16 / 9, child: ColoredBox(color: Colors.black, child: player)),
            ],
          ),
        ),
      ),
    );
  }
}

class _YouTube extends StatefulWidget {
  const _YouTube({required this.id});

  final String id;

  @override
  State<_YouTube> createState() => _YouTubeState();
}

class _YouTubeState extends State<_YouTube> {
  late final _controller = YoutubePlayerController.fromVideoId(
    videoId: widget.id,
    autoPlay: true,
    params: const YoutubePlayerParams(showFullscreenButton: true, strictRelatedVideos: true),
  );

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => YoutubePlayer(controller: _controller, aspectRatio: 16 / 9);
}

class _FileVideo extends StatefulWidget {
  const _FileVideo({required this.url});

  final String url;

  @override
  State<_FileVideo> createState() => _FileVideoState();
}

class _FileVideoState extends State<_FileVideo> {
  late final VideoPlayerController _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (mounted) {
        setState(() {});
        _c.play();
      }
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
    _c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c.dispose();
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Center(child: Icon(Icons.videocam_off_rounded, color: Colors.white54, size: 48));
    }
    if (!_c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    final v = _c.value;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Center(child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_c))),
        Container(
          color: const Color(0x66000000),
          child: Row(
            children: [
              IconButton(
                onPressed: () => v.isPlaying ? _c.pause() : _c.play(),
                icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
              ),
              Expanded(child: VideoProgressIndicator(_c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 8))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('${_fmt(v.position)} / ${_fmt(v.duration)}', style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
