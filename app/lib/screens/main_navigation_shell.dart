import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_assets.dart';
import '../constants/tutorial_keys.dart';
import '../constants/hagom_dialogue.dart';
import 'meds_tab_view.dart';
import 'habits_tab_view.dart';
import 'calendar_tab_view.dart';
import 'companion_room_screen.dart';
import 'settings_screen.dart';
import '../state/app_state_manager.dart';
import '../widgets/tutorial_overlay.dart';

/// 메인 화면 셸 (Shell):
/// - 상단 헤더: 타이틀 + 설정 버튼 + 하곰이 미니 아바타
/// - 하단 탭 바: 복약 / 습관 / 달력
/// - 하곰이 미니 아바타:
///   * 누르는 즉시(지연 0초) 바로 아래 콤팩트한 말풍선이 즉각 반응하며 뜸
///   * 길게 누르거나 말풍선을 누르면 '하곰이의 방'으로 이동
class MainNavigationShell extends StatefulWidget {
  final bool startWithTutorial;
  final bool preserveDataOnTutorialFinish;
  final int initialTabIndex;
  const MainNavigationShell({
    super.key,
    this.startWithTutorial = false,
    this.preserveDataOnTutorialFinish = false,
    this.initialTabIndex = 0,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;
  bool _isTutorialActive = false;
  OverlayEntry? _tutorialOverlayEntry;
  final TutorialWalkthroughController _tutorialController =
      TutorialWalkthroughController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTabIndex;
    if (widget.startWithTutorial) {
      _isTutorialActive = true;
      _currentIndex = 0;
      _tutorialController.reset(initialTabIndex: 0);
    }
    final state = AppStateManager();
    state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkWidgetDeepLinkRouting();
      if (_isTutorialActive) _showTutorialOverlay();
    });
  }

  void _showTutorialOverlay() {
    if (!mounted || !_isTutorialActive || _tutorialOverlayEntry != null) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    final entry = OverlayEntry(
      builder: (_) => TutorialOverlay(
        controller: _tutorialController,
        preserveDataOnFinish: widget.preserveDataOnTutorialFinish,
        onSwitchTab: (tabIdx) {
          if (mounted) {
            setState(() => _currentIndex = tabIdx);
            _tutorialController.currentTabIndex = tabIdx;
          }
        },
        onFinishTutorial: _finishTutorial,
      ),
    );
    _tutorialOverlayEntry = entry;
    overlay.insert(entry);
  }

  void _bringTutorialOverlayToTop() {
    if (!mounted || !_isTutorialActive || _tutorialOverlayEntry == null) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    _tutorialOverlayEntry!.remove();
    overlay.insert(_tutorialOverlayEntry!);
  }

  void _finishTutorial() {
    _bubbleTimer?.cancel();
    // 설정/방/위젯 쇼룸 위에서 종료해도 메인 첫 화면으로 한 번에 복귀한다.
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    _tutorialOverlayEntry?.remove();
    _tutorialOverlayEntry = null;
    if (mounted) {
      setState(() {
        _isTutorialActive = false;
        _isBubbleVisible = false;
      });
    }
  }

  void _onStateChanged() {
    _checkWidgetDeepLinkRouting();
    if (mounted) {
      setState(() {});
    }
  }

  void _checkWidgetDeepLinkRouting() {
    final state = AppStateManager();
    if (!mounted) return;
    final hasTabRequest = state.targetTabIndexRequested != null;
    final wantsRoom = state.shouldOpenCompanionRoom;
    if (!hasTabRequest && !wantsRoom) return;

    // 설정이나 하곰이 방 등 하위 페이지가 열려 있으면 먼저 메인 셸로 복귀
    Navigator.of(context).popUntil((route) => route.isFirst);

    if (hasTabRequest) {
      final targetIdx = state.targetTabIndexRequested!;
      setState(() {
        _currentIndex = targetIdx;
      });
      state.targetTabIndexRequested = null;
    }
    if (wantsRoom) {
      state.shouldOpenCompanionRoom = false;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const CompanionRoomScreen()));
    }
  }

  @override
  void dispose() {
    _tutorialOverlayEntry?.remove();
    _tutorialOverlayEntry = null;
    _tutorialController.dispose();
    AppStateManager().removeListener(_onStateChanged);
    _bubbleTimer?.cancel();
    super.dispose();
  }

  final List<Widget> _tabs = const [
    MedsTabView(),
    HabitsTabView(),
    CalendarTabView(),
  ];

  final List<String> _tabTitles = const ['복약 관리', '습관 관리', '기록 달력'];
  String _currentBubbleMessage = '한 가지만 실천해도 충분해요';
  // 논블로킹 말풍선 표시 여부 및 자동 숨김 타이머
  bool _isBubbleVisible = false;
  Timer? _bubbleTimer;

  // 하곰이 클릭 시 지연 시간 없이 '즉시' 반응하도록 처리 (랜덤 대사 출력!)
  void _triggerCompanionBubble() {
    setState(() {
      _currentBubbleMessage = HagomDialogue.getRandomHeaderQuote();
      _isBubbleVisible = true;
    });

    _bubbleTimer?.cancel();
    if (_isTutorialActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isTutorialActive) {
          _tutorialController.notifyBubbleShown();
        }
      });
      return;
    }

    _bubbleTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _isBubbleVisible = false;
        });
      }
    });
  }

  // 하곰이의 방으로 화면 이동
  void _goToCompanionRoom() {
    _bubbleTimer?.cancel();
    setState(() {
      _isBubbleVisible = false;
    });
    if (_isTutorialActive) {
      _tutorialController.notifyEnteredCompanionRoom();
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const CompanionRoomScreen()),
        )
        .then((_) {
          if (mounted && _isTutorialActive) {
            _tutorialController.notifyExitedCompanionRoom();
          }
        });
    if (_isTutorialActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _bringTutorialOverlayToTop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false, // 🚫 메인 셸에서는 뒤로가기 화살표 절대 미표시!
        backgroundColor: AppColors.cardSurface,
        elevation: 0,
        title: Text(
          _tabTitles[_currentIndex],
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          // 설정 버튼
          IconButton(
            key: TutorialKeys.headerSettingsKey,
            icon: Icon(Icons.settings_outlined, color: AppColors.textSecondary),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
            tooltip: '설정',
          ),
          const SizedBox(width: 4),
          // 🐻 상단 헤더 동반자 미니 아바타 (시각 크기 36x36dp, 터치 영역 44x44dp)
          // onTapDown(마우스를 누르는 찰나의 순간)을 사용하여 0.3초 대기 없이 즉각 반응하도록 개선!
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Semantics(
              button: true,
              label: '하곰이 응원 말풍선 보기, 길게 누르면 하곰이의 방 열기',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _triggerCompanionBubble(),
                onLongPress: _goToCompanionRoom,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        key: TutorialKeys.headerCompanionKey,
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.lightLavender,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primaryPurple.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: ExcludeSemantics(
                            child: Image.asset(
                              AppAssets.headerCompanionAvatar,
                              fit: BoxFit.contain,
                              alignment: Alignment.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // 각 탭마다 독립된 Navigator를 부여하여 모달이 탭 내부에서 열리고, 하단 탭 바는 가려지지 않고 항상 최상단에 고정!
          IndexedStack(
            index: _currentIndex,
            children: [
              Navigator(
                onGenerateRoute: (settings) => MaterialPageRoute(
                  builder: (context) => const MedsTabView(),
                ),
              ),
              Navigator(
                onGenerateRoute: (settings) => MaterialPageRoute(
                  builder: (context) => const HabitsTabView(),
                ),
              ),
              Navigator(
                onGenerateRoute: (settings) => MaterialPageRoute(
                  builder: (context) => const CalendarTabView(),
                ),
              ),
            ],
          ),

          // 💬 헤더 하곰이 바로 아래에 뜨는 미니 콤팩트 말풍선
          if (_isBubbleVisible)
            Positioned(
              top: 8,
              right: 16,
              child: Semantics(
                button: true,
                liveRegion: true,
                label: '$_currentBubbleMessage, 눌러서 하곰이의 방 열기',
                child: GestureDetector(
                  onTap: _goToCompanionRoom, // 말풍선 탭 시 방으로 이동
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: AnimatedOpacity(
                      opacity: _isBubbleVisible ? 1.0 : 0.0,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 150),
                      child: Container(
                        key: TutorialKeys.headerBubbleKey,
                        constraints: const BoxConstraints(
                          maxWidth: 340,
                          minHeight: 44,
                        ), // 넉넉하게 확장하여 두 줄 줄바꿈 방지!
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                _currentBubbleMessage,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ExcludeSemantics(
                              child: Icon(
                                Icons.chevron_right,
                                size: 16,
                                color: AppColors.primaryPurple,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(
          splashColor: Colors.transparent, // 터치 시 물결 번짐 제거
          highlightColor: Colors.transparent, // 터치 시 배경 하이라이트 번짐 제거
        ),
        child: BottomNavigationBar(
          key: TutorialKeys.bottomNavBarKey,
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
            if (_isTutorialActive) {
              _tutorialController.notifyTabChanged(index);
            }
          },
          type: BottomNavigationBarType.fixed,
          enableFeedback: false,
          selectedItemColor: AppColors.primaryPurple,
          unselectedItemColor: AppColors.textMuted,
          backgroundColor: AppColors.cardSurface,
          elevation: 8,
          selectedLabelStyle: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          unselectedLabelStyle: TextStyle(
            fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.medication_outlined),
              activeIcon: Icon(
                Icons.medication,
                color: AppColors.primaryPurple,
              ),
              label: '복약',
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.eco_outlined),
              activeIcon: Icon(Icons.eco, color: AppColors.primaryPurple),
              label: '습관',
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.calendar_month_outlined),
              activeIcon: Icon(
                Icons.calendar_month,
                color: AppColors.primaryPurple,
              ),
              label: '달력',
            ),
          ],
        ),
      ),
    );
  }
}
