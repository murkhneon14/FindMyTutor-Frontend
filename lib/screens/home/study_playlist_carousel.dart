import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class StudyPlaylistCarousel extends StatefulWidget {
  const StudyPlaylistCarousel({super.key});

  @override
  State<StudyPlaylistCarousel> createState() => _StudyPlaylistCarouselState();
}

class _StudyPlaylistCarouselState extends State<StudyPlaylistCarousel> {
  static const _playlists = <_PlaylistData>[
    _PlaylistData(
      title: 'Founder OS',
      badge: '9.1',
      details: '2026  ·  4 Chapters  ·  8 Videos',
      colors: [Color(0xFFECEBE5), Color(0xFFD7E4DD)],
      accent: Color(0xFF65BBDD),
      icon: Icons.person_rounded,
      artIcon: Icons.dashboard_rounded,
      imageAssetPath: 'assets/images/playlist_cover_founder_os.jpg',
      detailImageAssetPath: 'assets/images/playlist_cover_founder_os.jpg',
      imageIsArtwork: true,
      episodes: const [
        _PlaylistEpisode(
          'How to Start a Startup',
          'Altman + Moskovitz',
          '44m',
          'assets/images/playlist_founder_episode_1.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Before the Startup',
          'Paul Graham',
          '48m',
          'assets/images/playlist_founder_episode_2.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Competition is for Losers',
          'Peter Thiel',
          '50m',
          'assets/images/playlist_founder_episode_3.jpg',
          null,
        ),
        _PlaylistEpisode(
          'How to Succeed with a Startup',
          'Sam Altman',
          '16m',
          'assets/images/playlist_founder_episode_4.jpg',
          null,
        ),
        _PlaylistEpisode(
          'How to Plan an MVP',
          'Michael Seibel',
          '14m',
          'assets/images/playlist_founder_episode_5.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Team & Execution',
          'Sam Altman',
          '52m',
          'assets/images/playlist_founder_episode_6.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Building Product',
          'Adora Cheung',
          '52m',
          'assets/images/playlist_founder_episode_7.jpg',
          null,
        ),
      ],
    ),
    _PlaylistData(
      title: 'Solo to SaaS',
      badge: '9.3',
      details: '2026  ·  2 Seasons  ·  6 Videos',
      colors: [Color(0xFFF0EEE8), Color(0xFFD9DDE0)],
      accent: Color(0xFF3AAE9B),
      icon: Icons.computer_rounded,
      artIcon: Icons.auto_graph_rounded,
      imageAssetPath: 'assets/images/playlist_cover_solo_to_saas.jpg',
      detailImageAssetPath: 'assets/images/playlist_cover_solo_to_saas.jpg',
      imageIsArtwork: true,
      episodes: const [
        _PlaylistEpisode(
          'Pieter Levels: Programming, Viral AI Startups, and Digital Nomad Life',
          'Lex Fridman Podcast #440',
          '3h50m',
          'assets/images/playlist_saas_video_1.jpg',
          'https://youtu.be/oFtjKbXKqbg',
        ),
        _PlaylistEpisode(
          r'The Underdog: From $10/hr to $1.5M/Year',
          'Solo to SaaS',
          '20m',
          'assets/images/playlist_saas_video_2.jpg',
          'https://youtu.be/WGVxAmmJUmY',
        ),
        _PlaylistEpisode(
          'Tony Dinh — Ups and Downs of an Indie Hacker Journey',
          'Solo to SaaS',
          '38m',
          'assets/images/playlist_saas_video_3.jpg',
          'https://youtu.be/i99OHAacxbk',
        ),
        _PlaylistEpisode(
          'Danny Postma — An Indie Hacker’s Business Evolution',
          'Solo to SaaS',
          '44m',
          'assets/images/playlist_saas_video_4.jpg',
          'https://youtu.be/X36_7wRC_WI',
        ),
        _PlaylistEpisode(
          'Daniel Vassallo — No More Huge Bets. Do This Instead',
          'Solo to SaaS',
          '1h2m',
          'assets/images/playlist_saas_video_5.jpg',
          'https://youtu.be/H1R_Wn9RZzA',
        ),
        _PlaylistEpisode(
          'Justin Jackson — Bootstrapping Transistor.fm on Open Standards',
          'Solo to SaaS',
          '1h6m',
          'assets/images/playlist_saas_video_6.jpg',
          'https://youtu.be/y0yIZ-O8nNQ',
        ),
      ],
    ),
    _PlaylistData(
      title: 'Growth Engines',
      badge: '8.9',
      details: '2026  ·  3 Chapters  ·  6 Videos',
      colors: [Color(0xFFF3E8E7), Color(0xFFE9DFE3)],
      accent: Color(0xFFE6AF59),
      icon: Icons.handshake_rounded,
      artIcon: Icons.trending_up_rounded,
      imageAssetPath: 'assets/images/playlist_cover_growth_engines.jpg',
      detailImageAssetPath: 'assets/images/playlist_cover_growth_engines.jpg',
      imageIsArtwork: true,
      episodes: const [
        _PlaylistEpisode(
          'A step-by-step guide to crafting a sales pitch that wins',
          'April Dunford',
          '',
          'assets/images/playlist_growth_video_1.jpg',
          'https://youtu.be/-VqmFI9vY7w',
        ),
        _PlaylistEpisode(
          'Why product-led growth is the future',
          'Elena Verna',
          '',
          'assets/images/playlist_growth_video_2.jpg',
          'https://youtu.be/UTmFuSZfJ9U',
        ),
        _PlaylistEpisode(
          r'10 lessons on bootstrapping a $200m business',
          'Patrick Campbell',
          '',
          'assets/images/playlist_growth_video_3.jpg',
          'https://youtu.be/FjLSCrSg5QY',
        ),
        _PlaylistEpisode(
          '10 lessons on career, growth, and life',
          'Brian Balfour',
          '',
          'assets/images/playlist_growth_video_4.jpg',
          'https://youtu.be/ZG3iNH4vvMA',
        ),
        _PlaylistEpisode(
          'Rethinking SEO in the age of AI',
          'Eli Schwartz',
          '',
          'assets/images/playlist_growth_video_5.jpg',
          'https://youtu.be/Z71yGshPTwk',
        ),
        _PlaylistEpisode(
          'The ultimate guide to SEO',
          'Ethan Smith',
          '',
          'assets/images/playlist_growth_video_6.jpg',
          'https://youtu.be/mOY159TlYXM',
        ),
      ],
    ),
    _PlaylistData(
      title: 'Deep Work',
      badge: '9.5',
      details: '2026  ·  2 Seasons  ·  6 Videos',
      colors: [Color(0xFFECEBE5), Color(0xFFD5DCE5)],
      accent: Color(0xFF75A6D9),
      icon: Icons.laptop_mac_rounded,
      artIcon: Icons.timer_rounded,
      imageAssetPath: 'assets/images/playlist_cover_concentration_station.jpg',
      detailImageAssetPath: 'assets/images/playlist_deep_work_detail.jpg',
      imageIsArtwork: true,
      episodes: const [
        _PlaylistEpisode(
          'Cal Newport · Quit Social Media (TEDx)',
          'TEDxTysons',
          '17m',
          'assets/images/playlist_deep_work_episode_1.jpg',
          'https://youtu.be/3E7hkPZ-HTk',
        ),
        _PlaylistEpisode(
          'Naval Ravikant on JRE #1309',
          'The Joe Rogan Experience',
          '2h11m',
          'assets/images/playlist_deep_work_episode_2.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Huberman · Focus Toolkit',
          'Andrew Huberman',
          '2h10m',
          'assets/images/playlist_deep_work_episode_3.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Rory Sutherland · Perspective Is Everything',
          'TEDxAthens',
          '7m',
          'assets/images/playlist_deep_work_episode_4.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Rick Rubin on JRE #1881',
          'The Joe Rogan Experience',
          '3h',
          'assets/images/playlist_deep_work_episode_5.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Josh Kaufman · The First 20 Hours',
          'TEDxCSU',
          '19m',
          'assets/images/playlist_deep_work_episode_6.jpg',
          null,
        ),
      ],
    ),
    _PlaylistData(
      title: 'Ship with AI',
      badge: '9.4',
      details: '2026  ·  3 Chapters  ·  7 Videos',
      colors: [Color(0xFFECEBE5), Color(0xFFE5D8CE)],
      accent: Color(0xFF8E6DFF),
      icon: Icons.smart_toy_rounded,
      artIcon: Icons.auto_awesome_rounded,
      imageAssetPath: 'assets/images/playlist_cover_ship_with_ai.jpg',
      detailImageAssetPath: 'assets/images/playlist_cover_ship_with_ai.jpg',
      imageIsArtwork: true,
      episodes: const [
        _PlaylistEpisode(
          'Karpathy · Software Is Changing (Again)',
          'Andrej Karpathy',
          '40m',
          'assets/images/playlist_ship_episode_1.jpg',
          'https://youtu.be/LCEmiRjPEtQ',
        ),
        _PlaylistEpisode(
          'The Rise of Cursor · Michael Truell',
          'Michael Truell',
          '1h11m',
          'assets/images/playlist_ship_episode_2.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Boris Cherny · Head of Claude Code',
          'Anthropic',
          '1h28m',
          'assets/images/playlist_ship_episode_3.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Claude’s MCP · Fireship Primer',
          'Fireship',
          '4m',
          'assets/images/playlist_ship_episode_4.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Claude Code · Best Practices',
          'Anthropic',
          '38m',
          'assets/images/playlist_ship_episode_5.jpg',
          'https://youtu.be/gv0WHhKelSE',
        ),
        _PlaylistEpisode(
          'Real Engineering with Claude Code',
          'Real Engineering',
          '24m',
          'assets/images/playlist_ship_episode_6.jpg',
          null,
        ),
        _PlaylistEpisode(
          'Claude Code Hooks · Advanced Agents',
          'Claude Code',
          '27m',
          'assets/images/playlist_ship_episode_7.jpg',
          null,
        ),
      ],
    ),
  ];

  static const int _itemCount = 30000;
  static const int _initialPage = 15000;
  late final PageController _pageController;
  Timer? _autoAdvanceTimer;
  DateTime _lastInteraction = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: _initialPage,
      viewportFraction: .58,
    );
    _autoAdvanceTimer = Timer.periodic(const Duration(milliseconds: 3800), (_) {
      if (!mounted || !_pageController.hasClients) return;
      if (DateTime.now().difference(_lastInteraction).inSeconds < 5) return;
      final nextPage = (_pageController.page ?? _initialPage).round() + 1;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 780),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _onPlaylistTap(int index) {
    _lastInteraction = DateTime.now();
    if (!_pageController.hasClients) return;
    final page = _pageController.page ?? _initialPage.toDouble();
    if ((page - index).abs() > .45) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openPlaylist(_PlaylistData data) {
    _lastInteraction = DateTime.now();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        pageBuilder: (_, __, ___) => _PlaylistDetailScreen(data: data),
        transitionDuration: const Duration(milliseconds: 560),
        reverseTransitionDuration: const Duration(milliseconds: 380),
        transitionsBuilder: (_, animation, secondary, child) {
          final eased = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return AnimatedBuilder(
            animation: eased,
            child: child,
            builder: (context, child) {
              final value = (1 - eased.value) * 1.05;
              return Opacity(
                opacity: eased.value,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0012)
                    ..rotateY(value),
                  child: child,
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF080808),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Queue up.\nLevel up.',
              textAlign: TextAlign.center,
              style: GoogleFonts.caveatBrush(
                color: Colors.white,
                fontSize: 52,
                height: .81,
                letterSpacing: .2,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 278,
            child: Listener(
              onPointerDown: (_) => _lastInteraction = DateTime.now(),
              child: PageView.builder(
                controller: _pageController,
                itemCount: _itemCount,
                physics: const BouncingScrollPhysics(),
                itemBuilder: (context, index) {
                  final data = _playlists[index % _playlists.length];
                  return AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, child) {
                      final page = _pageController.hasClients
                          ? _pageController.page ?? _initialPage.toDouble()
                          : _initialPage.toDouble();
                      final difference = index - page;
                      final distance = difference.abs().clamp(0.0, 2.0);
                      final arcDrop = 38 * distance + 8 * distance * distance;
                      final scale = (1 - distance * .12).clamp(.72, 1.0);
                      final opacity = (1 - distance * .34).clamp(.28, 1.0);
                      final rotation = (difference * .17).clamp(-.34, .34);
                      return Align(
                        alignment: Alignment.topCenter,
                        child: Transform.translate(
                          offset: Offset(0, arcDrop),
                          child: Transform.rotate(
                            angle: rotation,
                            child: Transform.scale(
                              scale: scale,
                              child: Opacity(
                                opacity: opacity,
                                child: ColorFiltered(
                                  colorFilter: distance < .08
                                      ? const ColorFilter.mode(
                                          Colors.transparent,
                                          BlendMode.dst,
                                        )
                                      : const ColorFilter.matrix([
                                          .213,
                                          .715,
                                          .072,
                                          0,
                                          0,
                                          .213,
                                          .715,
                                          .072,
                                          0,
                                          0,
                                          .213,
                                          .715,
                                          .072,
                                          0,
                                          0,
                                          0,
                                          0,
                                          0,
                                          1,
                                          0,
                                        ]),
                                  child: GestureDetector(
                                    onTap: () {
                                      if (difference.abs() > .45) {
                                        _onPlaylistTap(index);
                                      } else {
                                        _openPlaylist(data);
                                      }
                                    },
                                    child: child,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: _PlaylistCard(data: data),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _PlaylistData {
  const _PlaylistData({
    required this.title,
    required this.badge,
    required this.details,
    required this.colors,
    required this.accent,
    required this.icon,
    required this.artIcon,
    this.imageAssetPath,
    this.detailImageAssetPath,
    this.episodes = const [],
    this.imageIsArtwork = false,
  });

  final String title;
  final String badge;
  final String details;
  final List<Color> colors;
  final Color accent;
  final IconData icon;
  final IconData artIcon;
  final String? imageAssetPath;
  final String? detailImageAssetPath;
  final List<_PlaylistEpisode> episodes;
  final bool imageIsArtwork;
}

class _PlaylistEpisode {
  const _PlaylistEpisode(
    this.title,
    this.subtitle,
    this.duration,
    this.imageAssetPath,
    this.youtubeUrl,
  );
  final String title;
  final String subtitle;
  final String duration;
  final String imageAssetPath;
  final String? youtubeUrl;
}

class _PlaylistDetailScreen extends StatelessWidget {
  const _PlaylistDetailScreen({required this.data});
  final _PlaylistData data;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final heroHeight = MediaQuery.sizeOf(context).height * .66;
    final poster = data.detailImageAssetPath ?? data.imageAssetPath;
    return Scaffold(
      backgroundColor: const Color(0xFF090909),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: heroHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (poster != null)
                      Image.asset(poster, fit: BoxFit.cover)
                    else
                      _PlaylistCard(data: data),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [.28, .62, 1],
                          colors: [
                            Colors.transparent,
                            Color(0x33000000),
                            Color(0xEE000000),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: safeTop + 12,
                      right: 16,
                      child: _RoundControl(
                        icon: Icons.close_rounded,
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: 22,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _Pill(label: 'Top Rated'),
                              const SizedBox(width: 8),
                              _Pill(
                                label: data.title == 'Solo to SaaS'
                                    ? 'Solo'
                                    : data.title == 'Founder OS'
                                    ? 'Founders'
                                    : data.badge,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            data.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 17,
                                color: Color(0xFFFFD43B),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                data.badge,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '  / 10   ·   ${data.details.replaceAll('  ·  ', '   ·   ')}',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(.74),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 12),
                child: Row(
                  children: [
                    const Text(
                      'Episodes',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      data.title == 'Solo to SaaS' || data.title == 'Deep Work'
                          ? '2 Seasons'
                          : data.title == 'Founder OS'
                          ? '4 Chapters'
                          : data.title == 'Ship with AI' ||
                                data.title == 'Growth Engines'
                          ? '3 Chapters'
                          : 'Playlist',
                      style: TextStyle(
                        color: Colors.white.withOpacity(.48),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (data.episodes.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 36),
                  child: Text(
                    'Playlist preview',
                    style: TextStyle(
                      color: Colors.white.withOpacity(.5),
                      fontSize: 13,
                    ),
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 162,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: data.episodes.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) =>
                        _EpisodeCard(episode: data.episodes[index]),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 30)),
          ],
        ),
      ),
    );
  }
}

class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({required this.episode});
  final _PlaylistEpisode episode;

  Future<void> _openVideo() async {
    final target = episode.youtubeUrl == null
        ? Uri.https('www.youtube.com', '/results', {
            'search_query': episode.title,
          })
        : Uri.parse(episode.youtubeUrl!);
    await launchUrl(target, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: _openVideo,
    child: SizedBox(
      width: 164,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Stack(
              children: [
                Image.asset(
                  episode.imageAssetPath,
                  width: 164,
                  height: 92,
                  fit: BoxFit.cover,
                ),
                if (episode.duration.isNotEmpty)
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.78),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        episode.duration,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Text(
            episode.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            episode.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withOpacity(.55),
              fontSize: 10,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(.2),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withOpacity(.48),
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 42,
        height: 42,
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    ),
  );
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({required this.data});

  final _PlaylistData data;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 188,
      height: 252,
      child: Material(
        elevation: 15,
        shadowColor: Colors.black.withOpacity(.5),
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: data.colors,
                ),
              ),
            ),
            if (data.imageIsArtwork && data.imageAssetPath != null)
              Positioned.fill(
                child: Image.asset(data.imageAssetPath!, fit: BoxFit.cover),
              ),
            if (!data.imageIsArtwork && data.imageAssetPath == null) ...[
              Positioned(
                top: 45,
                right: -25,
                child: Container(
                  width: 116,
                  height: 116,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: data.accent.withOpacity(.17),
                  ),
                ),
              ),
              Positioned(
                top: 51,
                right: 12,
                child: Container(
                  width: 67,
                  height: 75,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [data.accent, data.accent.withOpacity(.74)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [
                      BoxShadow(
                        color: data.accent.withOpacity(.24),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(data.artIcon, color: Colors.white, size: 34),
                ),
              ),
              Positioned(
                left: 14,
                bottom: 38,
                child: Icon(
                  data.icon,
                  color: const Color(0xFF342F2B),
                  size: 132,
                ),
              ),
            ],
            if (!data.imageIsArtwork && data.imageAssetPath == null)
              Positioned(
                left: 12,
                top: 12,
                child: _CardPill(
                  icon: data.badge == 'AI' ? Icons.auto_awesome : Icons.star,
                  label: data.badge,
                  color: const Color(0xFF4B4B4B).withOpacity(.72),
                  foreground: const Color(0xFFFFD34F),
                ),
              ),
            Positioned(
              top: 12,
              right: 10,
              child: _CardPill(
                icon: Icons.playlist_play_rounded,
                label: 'Playlist',
                color: const Color(0xFF262626).withOpacity(.68),
                foreground: Colors.white,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 83,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withOpacity(.95)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 13,
              right: 10,
              bottom: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    data.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    data.details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(.72),
                      fontSize: 8,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (data.imageAssetPath != null && !data.imageIsArtwork)
              Positioned.fill(
                child: Image.asset(
                  data.imageAssetPath!,
                  fit: BoxFit.fill,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardPill extends StatelessWidget {
  const _CardPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: foreground),
          const SizedBox(width: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
