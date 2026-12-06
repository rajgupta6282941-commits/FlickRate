import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/movie_title.dart';
import '../theme.dart';
import '../widgets/glass.dart';

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.movie});

  final MovieTitle movie;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final WebViewController? _controller;
  int _season = 1;
  int _episode = 1;
  String _server = 'auto';
  double _speed = 1.0;
  bool _autoplay = true;
  bool _muted = false;

  String get _embedUrl {
    final id = widget.movie.identity?.providerId ?? widget.movie.id.toString();
    final isTv = widget.movie.mediaType == 'tv';
    final url = isTv
        ? 'https://framextv.fun/embed/$id/$_season/$_episode'
        : 'https://framextv.fun/embed/$id';

    final queryParams = <String, String>{
      'autoplay': _autoplay ? '1' : '0',
      'muted': _muted ? '1' : '0',
      'speed': _speed.toString(),
      if (_server != 'auto') 'server': _server,
    };

    final uri = Uri.parse(url).replace(queryParameters: queryParams);
    return uri.toString();
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (int progress) {},
            onPageStarted: (String url) {},
            onPageFinished: (String url) {},
            onHttpError: (HttpResponseError error) {},
            onWebResourceError: (WebResourceError error) {},
          ),
        )
        ..loadRequest(Uri.parse(_embedUrl));
    } else {
      _controller = null;
    }
  }

  void _reloadPlayer() {
    if (!kIsWeb && _controller != null) {
      _controller!.loadRequest(Uri.parse(_embedUrl));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isTv = widget.movie.mediaType == 'tv';
    return Scaffold(
      backgroundColor: FlickColors.background,
      appBar: AppBar(
        backgroundColor: FlickColors.background,
        elevation: 0,
        title: Text(
          widget.movie.title,
          style: const TextStyle(
            color: FlickColors.text,
            fontWeight: FontWeight.w900,
            fontSize: 15,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: FlickColors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                color: Colors.black,
                child: kIsWeb
                    ? Center(
                        child: Text(
                          'Web iframe player: $_embedUrl',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: FlickColors.muted, fontSize: 12),
                        ),
                      )
                    : WebViewWidget(controller: _controller!),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isTv) ...[
                      GlassPanel(
                        padding: const EdgeInsets.all(14),
                        radius: 16,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('SEASON',
                                      style: TextStyle(
                                          color: FlickColors.lavenderBright,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 6),
                                  DropdownButton<int>(
                                    value: _season,
                                    dropdownColor: FlickColors.surface,
                                    style: const TextStyle(
                                        color: FlickColors.text, fontSize: 13),
                                    isExpanded: true,
                                    items: List.generate(10, (i) => i + 1)
                                        .map((s) => DropdownMenuItem(
                                            value: s, child: Text('Season $s')))
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _season = val);
                                        _reloadPlayer();
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('EPISODE',
                                      style: TextStyle(
                                          color: FlickColors.lavenderBright,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 6),
                                  DropdownButton<int>(
                                    value: _episode,
                                    dropdownColor: FlickColors.surface,
                                    style: const TextStyle(
                                        color: FlickColors.text, fontSize: 13),
                                    isExpanded: true,
                                    items: List.generate(24, (i) => i + 1)
                                        .map((e) => DropdownMenuItem(
                                            value: e,
                                            child: Text('Episode $e')))
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _episode = val);
                                        _reloadPlayer();
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    GlassPanel(
                      padding: const EdgeInsets.all(14),
                      radius: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('EXTRACTION SERVER (frameXTV)',
                              style: TextStyle(
                                  color: FlickColors.lavenderBright,
                                  fontSize: 9,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w900)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _ServerChip(
                                label: 'Auto (Default)',
                                value: 'auto',
                                current: _server,
                                onSelected: (v) {
                                  setState(() => _server = v);
                                  _reloadPlayer();
                                },
                              ),
                              _ServerChip(
                                label: 'Barbarian I (HLS)',
                                value: 'barbarian',
                                current: _server,
                                onSelected: (v) {
                                  setState(() => _server = v);
                                  _reloadPlayer();
                                },
                              ),
                              _ServerChip(
                                label: 'Archer II (4K)',
                                value: 'archer',
                                current: _server,
                                onSelected: (v) {
                                  setState(() => _server = v);
                                  _reloadPlayer();
                                },
                              ),
                              _ServerChip(
                                label: 'Goblin III (Mirror)',
                                value: 'goblin',
                                current: _server,
                                onSelected: (v) {
                                  setState(() => _server = v);
                                  _reloadPlayer();
                                },
                              ),
                              _ServerChip(
                                label: 'P.E.K.K.A IV (1080p)',
                                value: 'pekka',
                                current: _server,
                                onSelected: (v) {
                                  setState(() => _server = v);
                                  _reloadPlayer();
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    GlassPanel(
                      padding: const EdgeInsets.all(14),
                      radius: 16,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('PLAYBACK SPEED',
                                    style: TextStyle(
                                        color: FlickColors.lavenderBright,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 6),
                                DropdownButton<double>(
                                  value: _speed,
                                  dropdownColor: FlickColors.surface,
                                  style: const TextStyle(
                                      color: FlickColors.text, fontSize: 13),
                                  isExpanded: true,
                                  items: [0.5, 1.0, 1.25, 1.5, 2.0]
                                      .map((s) => DropdownMenuItem(
                                          value: s, child: Text('${s}x')))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _speed = val);
                                      _reloadPlayer();
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('AUDIO',
                                    style: TextStyle(
                                        color: FlickColors.lavenderBright,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 6),
                                SwitchListTile.adaptive(
                                  title: Text(_muted ? 'Muted' : 'Unmuted',
                                      style: const TextStyle(
                                          color: FlickColors.text,
                                          fontSize: 12)),
                                  value: !_muted,
                                  activeColor: FlickColors.lavender,
                                  onChanged: (v) {
                                    setState(() => _muted = !v);
                                    _reloadPlayer();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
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
}

class _ServerChip extends StatelessWidget {
  const _ServerChip({
    required this.label,
    required this.value,
    required this.current,
    required this.onSelected,
  });

  final String label;
  final String value;
  final String current;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = current == value;
    return ChoiceChip(
      label: Text(label,
          style: TextStyle(
              fontSize: 11,
              color: selected ? FlickColors.background : FlickColors.text)),
      selected: selected,
      selectedColor: FlickColors.lavender,
      backgroundColor: FlickColors.surface,
      onSelected: (_) => onSelected(value),
    );
  }
}
