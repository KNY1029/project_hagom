import 'dart:async';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/tutorial_keys.dart';
import '../state/app_state_manager.dart';
import '../screens/companion_room_screen.dart';

/// 🎯 [하곰이 실전 인터랙티브 스포트라이트 가이드]
/// - 실제 타겟 버튼 터치 최우선 유도 (보조 네비게이션은 슬림 텍스트로 축소)
/// - 오버레이 내장형 복약 등록 팝업 (가림 현상 완전 해결)
/// - 카드 펼치기 및 길게 눌러 순서 변경 체험
/// - 습관 2단계 연속 터치 ([대기] ➔ [조금 실천] ➔ [완료])
/// - 하곰이 짧게 눌러 말걸기(말풍선) + 하곰이 방 내부까지 가이드 유지
/// - 자체 내장형 건너뛰기 / 완료 모달로 레이어 뒤 가림 버그 원천 해결
class TutorialOverlay extends StatefulWidget {
  final VoidCallback onFinishTutorial;
  final Function(int) onSwitchTab;
  final bool preserveDataOnFinish;

  const TutorialOverlay({
    super.key,
    required this.onFinishTutorial,
    required this.onSwitchTab,
    this.preserveDataOnFinish = false,
  });

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with SingleTickerProviderStateMixin {
  int _currentStep = 0;
  Rect? _targetRect;
  bool _isShapeCircle = false;

  // 팝업 오버레이 내부 상태 관리 (showDialog 사용 안 함 -> 최상단 보장)
  bool _isMedModalOpen = false;
  bool _isSkipConfirmOpen = false;
  bool _isFinishDialogOpen = false;
  bool _isCalendarLegendOpen = false;

  // 세부 인터랙션 하위 상태
  int _habitSubStep = 0; // 0: 대기->조금실천, 1: 조금실천->완료
  int _companionSubStep = 0; // 0: 톡 눌러 말걸기, 1: 방 입장 안내
  int _roomSubStep = 0; // 0: 하곰이 터치 대사 변경, 1: 뒤로가기 복귀 안내

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Timer? _rectUpdateTimer;

  final AppStateManager _state = AppStateManager();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyStepEnvironment(_currentStep);
    });

    _rectUpdateTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted &&
          !_isFinishDialogOpen &&
          !_isSkipConfirmOpen &&
          !_isMedModalOpen &&
          !_isCalendarLegendOpen) {
        _updateTargetRect();
      }
    });
  }

  @override
  void dispose() {
    _rectUpdateTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  // 📋 9단계 정밀 인터랙티브 스텝 데이터
  List<Map<String, dynamic>> get _steps => [
    // Step 0: 복약 실천 (1/9)
    {
      'tabIndex': 0,
      'badge': '가이드 1/9 · 복약 실천',
      'title': '오늘의 복약 체크',
      'body': '오늘 복용할 약의 \'지금 복용\' 버튼을 눌러보세요.\n복용을 완료하면 상단 완수율이 올라갑니다.',
      'actionHint': '👆 위 \'지금 복용\' 버튼을 톡 눌러보세요',
      'targetKey': TutorialKeys.medFirstTakeBtnKey,
      'isCircle': false,
      'radius': 8.0,
    },
    // Step 1: 카드 상세 메뉴 펼치기 (2/9)
    {
      'tabIndex': 0,
      'badge': '가이드 2/9 · 카드 상세 메뉴',
      'title': '카드 눌러서 메뉴 펼치기',
      'body': '카드를 톡 누르면 복약 기록, 정보 수정, 안심 건너뛰기 메뉴가 펼쳐집니다.\n카드를 한 번 눌러보세요.',
      'actionHint': '👆 카드를 톡 눌러 메뉴를 펼쳐보세요',
      'targetKey': TutorialKeys.medFirstCardKey,
      'isCircle': false,
      'radius': 12.0,
    },
    // Step 2: 복약 추가 안내 (3/9)
    {
      'tabIndex': 0,
      'badge': '가이드 3/9 · 복약 추가',
      'title': '새로운 복약 등록',
      'body': '새로운 약을 등록해 볼까요?\n하단 \'새 복약 추가\' 버튼을 눌러보세요.',
      'actionHint': '👆 아래 \'새 복약 추가\' 버튼을 눌러보세요',
      'targetKey': TutorialKeys.medAddBtnKey,
      'isCircle': false,
      'radius': 10.0,
    },
    // Step 3: 길게 눌러 순서 변경 (4/9)
    {
      'tabIndex': 0,
      'badge': '가이드 4/9 · 순서 변경',
      'title': '길게 눌러 순서 변경',
      'body': '카드를 1초간 꾹 누르면 원하는 위치로 순서를 바꿀 수 있습니다.\n카드를 길게 눌러 위아래로 옮겨보세요.',
      'actionHint': '👆 카드를 꾹 눌러보세요 (또는 다음 터치)',
      'targetKey': TutorialKeys.medFirstCardKey,
      'isCircle': false,
      'radius': 12.0,
    },
    // Step 4: 습관 실천 (5/9) - 2단계 연속 터치
    {
      'tabIndex': 1,
      'badge': _habitSubStep == 0
          ? '가이드 5/9 · 습관 실천 (1/2)'
          : '가이드 5/9 · 습관 실천 (2/2)',
      'title': _habitSubStep == 0
          ? '대기 ➔ 조금 실천'
          : '조금 실천 ➔ 완료 달성',
      'body': _habitSubStep == 0
          ? '현재 [대기] 상태입니다. 우측 버튼을 톡 눌러 실천 횟수를 올려보세요.'
          : '실천 횟수가 [1/2회]로 올랐습니다!\n한 번 더 눌러 오늘 목표를 완전히 달성해 보세요.',
      'actionHint': _habitSubStep == 0
          ? '👆 우측 [대기] 버튼을 눌러보세요'
          : '👆 한 번 더 눌러 목표를 달성해 보세요',
      'targetKey': TutorialKeys.habitFirstActionKey,
      'isCircle': false,
      'radius': 8.0,
    },
    // Step 5: 기록 달력 안내 (6/9)
    {
      'tabIndex': 2,
      'badge': '가이드 6/9 · 기록 달력 안내',
      'title': '달력 표시 및 소급 기록',
      'body': '상단의 ℹ️ 버튼을 눌러보세요. 복약(하단바), 습관(바탕색), 할 일(점)의 색상 의미를 언제든 확인할 수 있습니다.\n\n• 날짜가 지나도 언제든 이전 기록을 완료할 수 있고, 할 일에는 메모를 남길 수 있습니다.',
      'actionHint': '👆 상단 ℹ️ 안내 버튼을 눌러보세요',
      'targetKey': TutorialKeys.calendarInfoBtnKey,
      'isCircle': true,
      'radius': 20.0,
    },
    // Step 6: 하곰이 미니 아바타 (7/9) - 말걸기 + 방 입장
    {
      'tabIndex': 0,
      'badge': _companionSubStep == 0
          ? '가이드 7/9 · 하곰이와 대화'
          : '가이드 7/9 · 하곰이의 방 입장',
      'title': _companionSubStep == 0
          ? '하곰이에게 말 걸기'
          : '하곰이의 방으로 이동',
      'body': _companionSubStep == 0
          ? '상단 하곰이를 짧게 톡 누르면 힘이 되는 한마디를 건네줍니다.\n하곰이를 한번 톡 눌러보세요!'
          : '하곰이가 힘이 되는 말을 건넸어요!\n이제 하곰이와 함께 쉬어갈 수 있는 \'하곰이의 방\'으로 이동해 볼까요?',
      'actionHint': _companionSubStep == 0
          ? '👆 상단 하곰이 아바타를 톡 눌러보세요'
          : '👉 아래 [하곰이의 방 입장하기]를 눌러보세요',
      'targetKey': TutorialKeys.headerCompanionKey,
      'isCircle': true,
      'radius': 22.0,
    },
    // Step 7: 하곰이의 방 내부 가이드 (8/9)
    {
      'tabIndex': 0,
      'badge': '가이드 8/9 · 하곰이의 방',
      'title': _roomSubStep == 0
          ? '마음 편히 쉬어가는 공간'
          : '방 둘러보기 완료',
      'body': _roomSubStep == 0
          ? '하곰이를 터치하면 따뜻한 위로와 응원의 말을 건네줍니다.\n화면 중앙의 하곰이를 톡톡 터치해 보세요.'
          : '하곰이와 함께 마음을 나누었어요!\n이제 좌측 상단 뒤로가기(←)를 눌러 메인 화면으로 돌아가 보세요.',
      'actionHint': _roomSubStep == 0
          ? '👆 하곰이 캐릭터를 톡 터치해 보세요'
          : '👆 좌측 상단 뒤로가기(←)를 눌러보세요',
      'targetKey': _roomSubStep == 0
          ? TutorialKeys.roomCompanionKey
          : TutorialKeys.roomBackButtonKey,
      'isCircle': _roomSubStep == 1,
      'radius': _roomSubStep == 0 ? 16.0 : 20.0,
    },
    // Step 8: 맞춤 설정 안내 및 완료 (9/9)
    {
      'tabIndex': 0,
      'badge': '가이드 9/9 · 맞춤 설정 & 위젯',
      'title': '개인화 설정 및 홈 위젯',
      'body': '우측 상단 설정에서 알림 반복 빈도, 엑셀 기록 다운로드, 색맹 보조 모드 등을 자유롭게 맞춤 설정할 수 있습니다.\n\n홈 화면에 위젯을 꺼내두면 앱을 열지 않고도 바로 체크할 수 있습니다.',
      'actionHint': '👉 아래 [가이드 완료]를 눌러 일과를 시작하세요',
      'targetKey': TutorialKeys.headerSettingsKey,
      'isCircle': true,
      'radius': 20.0,
    },
  ];

  void _applyStepEnvironment(int stepIndex) {
    if (!mounted || stepIndex >= _steps.length) return;
    final step = _steps[stepIndex];
    final targetTab = step['tabIndex'] as int;
    widget.onSwitchTab(targetTab);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTargetRect();
    });
  }

  void _updateTargetRect() {
    if (!mounted ||
        _isMedModalOpen ||
        _isFinishDialogOpen ||
        _isSkipConfirmOpen ||
        _isCalendarLegendOpen) {
      if (_targetRect != null &&
          (_isMedModalOpen ||
              _isFinishDialogOpen ||
              _isSkipConfirmOpen ||
              _isCalendarLegendOpen)) {
        setState(() => _targetRect = null);
      }
      return;
    }
    if (_currentStep >= _steps.length) return;

    final step = _steps[_currentStep];
    final GlobalKey? key = step['targetKey'] as GlobalKey?;
    if (key == null || key.currentContext == null) {
      if (_targetRect != null) {
        setState(() => _targetRect = null);
      }
      return;
    }

    try {
      final renderBox = key.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox != null && renderBox.hasSize) {
        final offset = renderBox.localToGlobal(Offset.zero);
        final size = renderBox.size;
        final newRect = Rect.fromLTWH(
          offset.dx,
          offset.dy,
          size.width,
          size.height,
        );

        if (_targetRect != newRect ||
            _isShapeCircle != (step['isCircle'] as bool)) {
          setState(() {
            _targetRect = newRect;
            _isShapeCircle = step['isCircle'] as bool;
          });
        }
      }
    } catch (_) {}
  }

  // 🎯 강조된 타겟 버튼 터치 시 실제 동작 연동
  Future<void> _handleTargetTap() async {
    switch (_currentStep) {
      case 0:
        // 복약 실천
        final meds = _state.medications;
        if (meds.isNotEmpty) {
          _state.completeNextSlot(meds[0].id);
        }
        _goToNextStep();
        break;

      case 1:
        // 카드 펼치기 체험
        final meds = _state.medications;
        if (meds.isNotEmpty) {
          _state.toggleMedExpanded(meds[0].id);
        }
        _goToNextStep();
        break;

      case 2:
        // 복약 추가 모달 열기 (가이드 내장 팝업으로 오픈!)
        setState(() {
          _isMedModalOpen = true;
          _targetRect = null;
        });
        break;

      case 3:
        // 순서 변경 안내 완료 ➔ 습관으로 이동
        _goToNextStep();
        break;

      case 4:
        // 습관 실천: 1회차(대기->조금실천) / 2회차(조금실천->완료)
        final habits = _state.habits;
        if (habits.isNotEmpty) {
          _state.advanceHabitProgress(habits[0].id);
        }
        if (_habitSubStep == 0) {
          setState(() {
            _habitSubStep = 1;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) => _updateTargetRect());
        } else {
          _goToNextStep();
        }
        break;

      case 5:
        // 달력 범례 팝업 표시 (오버레이 최상단 내장 팝업으로 오픈)
        setState(() {
          _isCalendarLegendOpen = true;
          _targetRect = null;
        });
        break;

      case 6:
        // 하곰이 미니 아바타: 톡 누르면 말풍선 ➔ 방 입장 유도
        if (_companionSubStep == 0) {
          // 말풍선 트리거 시뮬레이션
          setState(() {
            _companionSubStep = 1;
          });
        } else {
          _enterCompanionRoom();
        }
        break;

      case 7:
        // 하곰이 방 내부 인터랙션
        if (_roomSubStep == 0) {
          setState(() {
            _roomSubStep = 1;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) => _updateTargetRect());
        } else {
          Navigator.of(context).maybePop();
          _goToNextStep();
        }
        break;

      case 8:
        // 설정 안내 확인 ➔ 가이드 완료 화면 오픈
        setState(() {
          _isFinishDialogOpen = true;
          _targetRect = null;
        });
        break;
    }
  }

  // 🐻 하곰이의 방 방문 화면 열기 (가이드 오버레이 유지!)
  void _enterCompanionRoom() {
    setState(() {
      _currentStep = 7;
      _roomSubStep = 0;
    });

    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const CompanionRoomScreen()),
    ).then((_) {
      if (mounted) {
        // 방에서 뒤로가기로 나왔을 때
        setState(() {
          _currentStep = 8; // 마지막 설정 안내 단계로 이동
        });
        _applyStepEnvironment(_currentStep);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyStepEnvironment(_currentStep);
    });
  }

  void _goToNextStep() {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
        _habitSubStep = 0;
        _companionSubStep = 0;
        _roomSubStep = 0;
        _isCalendarLegendOpen = false;
      });
      _applyStepEnvironment(_currentStep);
    } else {
      setState(() {
        _isFinishDialogOpen = true;
        _targetRect = null;
        _isCalendarLegendOpen = false;
      });
    }
  }

  void _goToPreviousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
        _habitSubStep = 0;
        _companionSubStep = 0;
        _roomSubStep = 0;
        _isCalendarLegendOpen = false;
      });
      _applyStepEnvironment(_currentStep);
    }
  }

  void _onSavePrefilledMed() {
    _state.addTutorialSampleMedication();
    setState(() {
      _isMedModalOpen = false;
      _currentStep = 3; // 등록 완료 후 순서 변경 체험 단계로 자연스럽게 이동!
    });
    _applyStepEnvironment(_currentStep);
  }

  @override
  Widget build(BuildContext context) {
    if (_currentStep >= _steps.length) return const SizedBox.shrink();

    final step = _steps[_currentStep];
    final screenSize = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    final double targetCenterY = _targetRect != null
        ? _targetRect!.center.dy
        : screenSize.height / 2;
    final bool placeTooltipAbove = targetCenterY > (screenSize.height * 0.55);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // 1. 🌑 배경 스포트라이트 컷아웃 레이어
          if (!_isMedModalOpen &&
              !_isFinishDialogOpen &&
              !_isSkipConfirmOpen &&
              !_isCalendarLegendOpen)
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, _) {
                return CustomPaint(
                  size: screenSize,
                  painter: _SpotlightPainter(
                    targetRect: _targetRect,
                    isCircle: _isShapeCircle,
                    borderRadius: (step['radius'] as double?) ?? 8.0,
                    pulseValue: _pulseAnimation.value,
                    overlayColor: Colors.black.withValues(alpha: 0.65),
                  ),
                );
              },
            ),

          // 2. 🛡️ 전체 화면 터치 차단 레이어 (엉뚱한 곳 터치 방지)
          if (!_isMedModalOpen &&
              !_isFinishDialogOpen &&
              !_isSkipConfirmOpen &&
              !_isCalendarLegendOpen)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {}, // 배경 터치 무시
              ),
            ),

          // 3. 🎯 강조된 타겟 영역 전용 터치 레이어 (실제 버튼을 톡 누를 수 있음!)
          if (_targetRect != null &&
              !_isMedModalOpen &&
              !_isFinishDialogOpen &&
              !_isSkipConfirmOpen &&
              !_isCalendarLegendOpen)
            Positioned(
              left: _targetRect!.left - 6,
              top: _targetRect!.top - 6,
              width: _targetRect!.width + 12,
              height: _targetRect!.height + 12,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _handleTargetTap,
                child: Container(color: Colors.transparent),
              ),
            ),

          // 4. 💬 단정한 툴팁 안내 카드 (타겟 터치 유도 디자인)
          if (!_isMedModalOpen &&
              !_isFinishDialogOpen &&
              !_isSkipConfirmOpen &&
              !_isCalendarLegendOpen)
            Positioned(
              left: 18,
              right: 18,
              top: placeTooltipAbove
                  ? null
                  : (_targetRect != null
                        ? (_targetRect!.bottom + 16).clamp(
                            topPadding + 50,
                            screenSize.height - 250,
                          )
                        : (topPadding + 100)),
              bottom: placeTooltipAbove
                  ? (_targetRect != null
                        ? (screenSize.height - _targetRect!.top + 16).clamp(
                            bottomPadding + 60,
                            screenSize.height - 250,
                          )
                        : (bottomPadding + 80))
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.primaryPurple.withValues(alpha: 0.4),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 상단 뱃지 + 건너뛰기 텍스트
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.lightLavender,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            step['badge'] as String,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryPurple,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _isSkipConfirmOpen = true;
                              _targetRect = null;
                            });
                          },
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            '건너뛰기',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // 제목
                    Text(
                      step['title'] as String,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),

                    // 본문 설명
                    Text(
                      step['body'] as String,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 💡 실제 버튼 터치 유도 강조 배너
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.lightLavender.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: AppColors.primaryPurple.withValues(alpha: 0.25),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        step['actionHint'] as String,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryPurple,
                        ),
                      ),
                    ),

                    // 하곰이 방 입장 단계일 때만 특별 표시되는 큰 버튼
                    if (_currentStep == 6 && _companionSubStep == 1) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 38,
                        child: ElevatedButton(
                          onPressed: _enterCompanionRoom,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPurple,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text(
                            '하곰이의 방 입장하기 ➔',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),

                    // 하단 슬림 네비게이션: [◀ 이전] [단계 (3/9)] [다음 ▶]
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // 이전 버튼 (슬림 텍스트)
                        TextButton.icon(
                          onPressed: _currentStep > 0 ? _goToPreviousStep : null,
                          icon: Icon(
                            Icons.chevron_left,
                            size: 16,
                            color: _currentStep > 0 ? AppColors.textSecondary : AppColors.textMuted,
                          ),
                          label: Text(
                            '이전',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _currentStep > 0 ? AppColors.textSecondary : AppColors.textMuted,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            minimumSize: Size.zero,
                          ),
                        ),

                        // 단계 카운터
                        Text(
                          '${_currentStep + 1} / ${_steps.length}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        // 다음 버튼 (슬림 텍스트)
                        TextButton(
                          onPressed: _handleTargetTap,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            minimumSize: Size.zero,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _currentStep == _steps.length - 1 ? '완료' : '다음',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryPurple,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 16,
                                color: AppColors.primaryPurple,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // ========================================================
          // 💊 5. [오버레이 내장형 복약 추가 체험 팝업 창]
          // - 가림 현상 없이 최상단에서 완벽하게 예시 내용 확인 및 등록 체험!
          // ========================================================
          if (_isMedModalOpen)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.72),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.primaryPurple, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 뱃지 및 타이틀
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.lightLavender,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '체험 가이드 · 복약 등록',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryPurple,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _isMedModalOpen = false;
                                  _currentStep = 3;
                                });
                                _applyStepEnvironment(_currentStep);
                              },
                              icon: const Icon(Icons.close, size: 20),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '새로운 약 추가 체험',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '약 이름, 복용법, 처음 받은 알약 수, 복용 시간을 설정합니다.\n예시 데이터가 미리 입력되어 있어요.',
                          style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 14),

                        // 미리 채워진 폼 카드들
                        _buildPrefilledField('약 이름', '일반 영양제 (예시)'),
                        const SizedBox(height: 8),
                        _buildPrefilledField('복용법 / 용량', '1캡슐 · 저녁 식후'),
                        const SizedBox(height: 8),
                        _buildPrefilledField(
                          '처음 받은 알약 수',
                          '30정',
                          hint: '• 입력한 알약 수는 남은 알약을 자동으로 추적하는 데 사용됩니다.',
                        ),
                        const SizedBox(height: 8),
                        _buildPrefilledField(
                          '의사 처방 약물 여부',
                          '일반 의약품 / 영양제 (처방 체크 해제)',
                          hint: '• 처방약일 경우 체크해두면 알림이 상시 안전하게 작동합니다.',
                        ),
                        const SizedBox(height: 8),
                        _buildPrefilledField('복용 주기 및 시간', '매일 · 저녁 7:00'),
                        const SizedBox(height: 16),

                        // 등록 완료 버튼 (스포트라이트 효과)
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            onPressed: _onSavePrefilledMed,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPurple,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 2,
                            ),
                            child: const Text(
                              '약 추가 완료 (등록해보기)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // ========================================================
          // 📅 5-1. [달력 표시 안내(범례) 팝업 - 오버레이 자체 내장]
          // ========================================================
          if (_isCalendarLegendOpen)
            _buildCalendarLegendModal(context),

          // ========================================================
          // ⚠️ 6. [건너뛰기 확인 팝업 - 오버레이 자체 내장]
          // ========================================================
          if (_isSkipConfirmOpen)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.7),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '가이드 건너뛰기',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '가이드를 건너뛰고 바로 내 일과를 시작할까요?\n설정에서 언제든 가이드를 다시 볼 수 있습니다.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _isSkipConfirmOpen = false;
                              });
                              _updateTargetRect();
                            },
                            child: Text('계속 보기', style: TextStyle(color: AppColors.textSecondary)),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPurple,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () {
                              setState(() {
                                _isSkipConfirmOpen = false;
                                _isFinishDialogOpen = true;
                              });
                            },
                            child: const Text('건너뛰기', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ========================================================
          // 🎉 7. [가이드 완료 팝업 - 오버레이 자체 내장]
          // ========================================================
          if (_isFinishDialogOpen)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.72),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.primaryPurple, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_outline, color: AppColors.primaryPurple, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        '가이드 완료',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.preserveDataOnFinish
                            ? '가이드가 끝났습니다.\n\n기존에 기록해 둔 복약, 습관, 할 일은 그대로 안전하게 유지됩니다.'
                            : '모든 기능을 둘러보셨습니다!\n\n• 홈 화면에 위젯을 꺼내두면 앱을 켜지 않고도 바로 체크할 수 있습니다.\n\n이제 나만의 복약과 습관을 등록하고 하곰이와 함께 건강한 하루를 시작해 볼까요?',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPurple,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () async {
                            if (widget.preserveDataOnFinish) {
                              await _state.restoreAfterTutorialReplay();
                            } else {
                              await _state.finishTutorialCleanSlate();
                            }
                            if (mounted) {
                              widget.onFinishTutorial();
                            }
                          },
                          child: Text(
                            widget.preserveDataOnFinish
                                ? '내 기록으로 돌아가기'
                                : '내 기록 시작하기',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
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
    );
  }

  Widget _buildPrefilledField(String label, String value, {String? hint}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.inputSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          if (hint != null) ...[
            const SizedBox(height: 3),
            Text(hint, style: TextStyle(fontSize: 10.5, color: AppColors.primaryPurple, height: 1.3)),
          ],
        ],
      ),
    );
  }

  // 📅 달력 표시 기호 및 색상 안내(범례) 모달 뷰
  Widget _buildCalendarLegendModal(BuildContext context) {
    final bool isDarkLegend = AppColors.background == AppColors.darkTheme.background ||
        (AppColors.achromatopsiaModeEnabled &&
            (AppColors.background == const Color(0xFF121212) ||
                AppColors.background == const Color(0xFF181818)));
    final Color normalMedPartialColor = isDarkLegend ? const Color(0xFFB0B8C8) : const Color(0xFF9CA3AF);
    final Color normalTaskPartialColor = isDarkLegend ? const Color(0xFFAAAAAA) : const Color(0xFFD1D5DB);

    Widget legendRow({required Widget marker, required String label, String? sub}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(width: 36, child: Center(child: marker)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (sub != null)
                    Text(
                      sub,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget bar(Color color) => Container(
      width: 26,
      height: 4.5,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );

    Widget dot(Color color) => Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

    Widget cell(Color color) => Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.divider),
      ),
    );

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.primaryPurple, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 뱃지 및 닫기 버튼
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.lightLavender,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '기록 달력 안내',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryPurple,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _isCalendarLegendOpen = false;
                        });
                        _goToNextStep();
                      },
                      icon: const Icon(Icons.close, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '달력 표시 기호 및 색상 안내',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '달력 날짜 셀에 표시되는 기호와 색상의 의미입니다.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),

                // 1. 하단 바: 복약
                Text(
                  '💊 복약 (날짜 아래 가로 바)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primaryPurple),
                ),
                const SizedBox(height: 4),
                legendRow(
                  marker: bar(AppColors.missedRed),
                  label: '처방약 미복용 (붉은색)',
                  sub: '중요 처방약이 아직 복용되지 않은 상태입니다.',
                ),
                legendRow(
                  marker: bar(AppColors.successGreen),
                  label: '복약 완료 (녹색)',
                  sub: '오늘 복용해야 할 모든 약을 복용했습니다.',
                ),
                legendRow(
                  marker: bar(normalMedPartialColor),
                  label: '복약 미완료 (회색)',
                  sub: '일부 약이 아직 미복용 상태입니다.',
                ),
                const Divider(height: 16),

                // 2. 바탕색: 습관
                Text(
                  '🏃 습관 (날짜 셀 바탕색)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primaryPurple),
                ),
                const SizedBox(height: 4),
                legendRow(
                  marker: cell(AppColors.successBg),
                  label: '습관 완료 (녹색 바탕)',
                  sub: '그날의 일일 습관 목표를 모두 완료했습니다.',
                ),
                legendRow(
                  marker: cell(AppColors.cardSurface),
                  label: '습관 미완료 (흰색/기본 바탕)',
                  sub: '습관 실천이 남아있거나 진행 중입니다.',
                ),
                const Divider(height: 16),

                // 3. 점: 할 일
                Text(
                  '📝 할 일 (날짜 우측 상단 점)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primaryPurple),
                ),
                const SizedBox(height: 4),
                legendRow(
                  marker: dot(AppColors.successGreen),
                  label: '할 일 완료 (녹색 점)',
                  sub: '등록된 할 일을 모두 완료했습니다.',
                ),
                legendRow(
                  marker: dot(normalTaskPartialColor),
                  label: '할 일 미완료 (회색 점)',
                  sub: '아직 완료되지 않은 할 일이 있습니다.',
                ),
                const SizedBox(height: 12),

                // 4. 날짜 터치 & 소급 기록 & 메모 안내 팁 박스
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.lightLavender.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.primaryPurple.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lightbulb_outline, size: 15, color: AppColors.primaryPurple),
                          const SizedBox(width: 5),
                          Text(
                            '달력 활용 꿀팁',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryPurple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• 날짜를 누르면 그날의 복약, 습관, 할 일을 한눈에 조회할 수 있습니다.\n'
                        '• 날짜가 지나도 언제든 이전 날짜를 선택하여 실천을 완료(소급 기록)할 수 있습니다.\n'
                        '• 할 일 목록에는 중요한 사항을 남길 수 있는 상세 메모 기능이 있습니다.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 확인하고 다음으로 버튼
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _isCalendarLegendOpen = false;
                      });
                      _goToNextStep();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPurple,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 2,
                    ),
                    child: const Text(
                      '확인하고 다음으로 (하곰이 만나기 ➔)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 🎨 [스포트라이트 구멍 및 펄스 테두리 CustomPainter]
class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;
  final bool isCircle;
  final double borderRadius;
  final double pulseValue;
  final Color overlayColor;

  _SpotlightPainter({
    required this.targetRect,
    required this.isCircle,
    required this.borderRadius,
    required this.pulseValue,
    required this.overlayColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreenPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    if (targetRect == null) {
      canvas.drawPath(fullScreenPath, Paint()..color = overlayColor);
      return;
    }

    final holeRect = targetRect!.inflate(6);
    final Path holePath = Path();

    if (isCircle) {
      final double radius = holeRect.width > holeRect.height
          ? holeRect.width / 2
          : holeRect.height / 2;
      holePath.addOval(Rect.fromCircle(center: holeRect.center, radius: radius));
    } else {
      holePath.addRRect(
        RRect.fromRectAndRadius(holeRect, Radius.circular(borderRadius)),
      );
    }

    final cutoutPath = Path.combine(PathOperation.difference, fullScreenPath, holePath);
    canvas.drawPath(cutoutPath, Paint()..color = overlayColor);

    final borderPaint = Paint()
      ..color = AppColors.primaryPurple.withValues(alpha: 0.5 + (0.5 * pulseValue))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 + (0.8 * pulseValue);

    if (isCircle) {
      final double radius = (holeRect.width > holeRect.height
              ? holeRect.width / 2
              : holeRect.height / 2) +
          (1.5 * pulseValue);
      canvas.drawCircle(holeRect.center, radius, borderPaint);
    } else {
      final borderRRect = RRect.fromRectAndRadius(
        holeRect.inflate(1.2 * pulseValue),
        Radius.circular(borderRadius + (1.0 * pulseValue)),
      );
      canvas.drawRRect(borderRRect, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.isCircle != isCircle ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.borderRadius != borderRadius;
  }
}
