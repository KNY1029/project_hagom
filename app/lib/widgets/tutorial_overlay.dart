import 'dart:async';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/tutorial_keys.dart';
import '../state/app_state_manager.dart';
import '../screens/companion_room_screen.dart';

/// 🎯 [하곰이 인터랙티브 스포트라이트 가이드 오버레이]
/// - 스포트라이트 컷아웃(Dim & Cutout)으로 타겟 버튼만 환하게 강조
/// - 다른 영역 터치 차단 및 타겟 탭 시 실제 동작 연동
/// - [◀ 이전], [다음 ▶], [건너뛰기] 완벽 지원
/// - 예시 데이터가 채워진 복약 추가 모달 체험
/// - 달력 ℹ️ 범례 팝업 및 하곰이의 방 방문 체험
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
  bool _isTemporarilyHidden = false;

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

    // 화면 크기 변화 또는 렌더링 지연에 대비한 주기적 타겟 위치 보정 (안정성 확보)
    _rectUpdateTimer = Timer.periodic(const Duration(milliseconds: 350), (_) {
      if (mounted && !_isTemporarilyHidden) {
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

  // 📋 7단계 인터랙티브 스텝 데이터 정의
  List<Map<String, dynamic>> get _steps => [
    // Step 0: 복약 실천 (1/7)
    {
      'tabIndex': 0,
      'badge': '가이드 1/7 · 복약 실천',
      'title': '오늘의 복약 체크',
      'body': '오늘 복용할 약의 \'지금 복용\' 버튼을 눌러보세요.\n복용을 완료하면 상단 완수율이 올라갑니다.',
      'targetKey': TutorialKeys.medFirstTakeBtnKey,
      'isCircle': false,
      'radius': 8.0,
    },
    // Step 1: 복약 추가 안내 (2/7)
    {
      'tabIndex': 0,
      'badge': '가이드 2/7 · 복약 추가',
      'title': '새로운 복약 등록',
      'body': '새로운 약을 등록해 볼까요?\n하단 \'새 복약 추가\' 버튼을 눌러보세요.',
      'targetKey': TutorialKeys.medAddBtnKey,
      'isCircle': false,
      'radius': 10.0,
    },
    // Step 2: 예시가 채워진 복약 모달 체험 (3/7)
    {
      'tabIndex': 0,
      'badge': '가이드 3/7 · 약 정보 및 잔여량 추적',
      'title': '예시 내용으로 등록 체험',
      'body':
          '약 이름, 복용법, 처음 받은 알약 수, 복용 시간을 설정합니다.\n\n• 의사 처방 약물일 경우 \'처방약\'에 체크합니다.\n• 처음 받은 알약 수는 남은 약을 추적하는 데 사용됩니다.\n\n\'약 추가 완료\'를 누르면 새 카드가 등록됩니다.',
      'targetKey': TutorialKeys.medSaveBtnKey,
      'isCircle': false,
      'radius': 10.0,
    },
    // Step 3: 습관 실천 체험 (4/7)
    {
      'tabIndex': 1,
      'badge': '가이드 4/7 · 습관 실천',
      'title': '습관 목표 달성하기',
      'body':
          '실천할 때마다 버튼을 눌러 목표를 채워보세요. 하루치 복약과 습관을 모두 끝내면 하곰이가 축하해 줍니다.\n\nTip. 목록을 길게 누르면 순서를 변경할 수 있습니다.',
      'targetKey': TutorialKeys.habitFirstActionKey,
      'isCircle': false,
      'radius': 8.0,
    },
    // Step 4: 기록 달력 안내 (5/7)
    {
      'tabIndex': 2,
      'badge': '가이드 5/7 · 기록 달력 안내',
      'title': '달력 표시 및 소급 기록',
      'body':
          '상단의 ℹ️ 버튼을 눌러보세요. 복약(하단바), 습관(바탕색), 할 일(점)의 색상 의미를 언제든 확인할 수 있습니다.\n\n• 날짜가 지나도 언제든 이전 기록을 완료할 수 있고, 할 일에는 메모를 남길 수 있습니다.',
      'targetKey': TutorialKeys.calendarInfoBtnKey,
      'isCircle': true,
      'radius': 20.0,
    },
    // Step 5: 하곰이의 방 방문 (6/7)
    {
      'tabIndex': 0,
      'badge': '가이드 6/7 · 하곰이의 방',
      'title': '하곰이와 함께 쉬어가기',
      'body':
          '상단 하곰이 아바타를 눌러 \'하곰이의 방\'으로 이동해 보세요.\n지친 일상에서 언제든 찾아와 따뜻한 위로와 응원을 받을 수 있습니다.',
      'targetKey': TutorialKeys.headerCompanionKey,
      'isCircle': true,
      'radius': 22.0,
    },
    // Step 6: 맞춤 설정 안내 (7/7)
    {
      'tabIndex': 0,
      'badge': '가이드 7/7 · 맞춤 설정',
      'title': '개인화 맞춤 설정',
      'body': '우측 상단 설정에서 알림 반복 빈도, 엑셀 기록 다운로드, 색맹 보조 모드 등을 자유롭게 맞춤 설정할 수 있습니다.',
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

    // 스텝 2 진입 시: 복약 추가 모달이 아직 안 열려 있다면 예시 데이터 채워진 상태로 오픈!
    if (stepIndex == 2) {
      _openPrefilledMedModalIfNeeded();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTargetRect();
    });
  }

  void _openPrefilledMedModalIfNeeded() {
    _state.onOpenMedEditModal?.call(isTutorialDemoPrefill: true);
  }

  void _updateTargetRect() {
    if (!mounted || _isTemporarilyHidden || _currentStep >= _steps.length) {
      return;
    }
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

  // 🎯 강조된 타겟 버튼 터치 시 액션 실행
  Future<void> _handleTargetTap() async {
    switch (_currentStep) {
      case 0:
        // 복약 실천: 첫 번째 약 점심 슬롯 복용 처리
        final meds = _state.medications;
        if (meds.isNotEmpty) {
          _state.completeNextSlot(meds[0].id);
        }
        _goToNextStep();
        break;

      case 1:
        // 복약 추가: 예시가 채워진 모달 오픈
        _goToNextStep();
        break;

      case 2:
        // 복약 모달 저장: 예시 영양제 등록 후 모달 닫기
        _state.addTutorialSampleMedication();
        Navigator.of(context, rootNavigator: false).maybePop();
        _goToNextStep();
        break;

      case 3:
        // 습관 실천: 첫 번째 습관 실천 카운트 1회 증가
        final habits = _state.habits;
        if (habits.isNotEmpty) {
          _state.advanceHabitProgress(habits[0].id);
        }
        _goToNextStep();
        break;

      case 4:
        // 달력 안내: 상단 ℹ️ 범례 팝업 표시
        _state.onOpenCalendarLegend?.call();
        _goToNextStep();
        break;

      case 5:
        // 하곰이의 방 방문 체험
        _visitCompanionRoom();
        break;

      case 6:
        // 설정 안내 확인 ➔ 최종 완료
        _goToNextStep();
        break;
    }
  }

  // 🐻 하곰이의 방 방문 화면 열기
  void _visitCompanionRoom() {
    setState(() {
      _isTemporarilyHidden = true;
    });

    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const CompanionRoomScreen()),
    ).then((_) {
      if (mounted) {
        setState(() {
          _isTemporarilyHidden = false;
          _currentStep = 6; // 메인 화면 복귀 후 설정 안내 단계로 이동
        });
        _applyStepEnvironment(_currentStep);
      }
    });
  }

  void _goToNextStep() {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
      _applyStepEnvironment(_currentStep);
    } else {
      _showFinishDialog();
    }
  }

  void _goToPreviousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _applyStepEnvironment(_currentStep);
    }
  }

  void _confirmSkipTutorial() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          '가이드 건너뛰기',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          '가이드를 건너뛰고 바로 내 일과를 시작할까요?\n언제든 설정에서 가이드를 다시 볼 수 있습니다.',
          style: TextStyle(fontSize: 13.5, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('계속 보기', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _showFinishDialog();
            },
            child: const Text('건너뛰기', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showFinishDialog() {
    if (mounted) setState(() => _isTemporarilyHidden = true);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          '가이드 완료',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        content: Text(
          widget.preserveDataOnFinish
              ? '가이드가 끝났습니다.\n\n기존에 기록해 둔 복약, 습관, 할 일은 그대로 안전하게 유지됩니다.'
              : '모든 기능을 둘러보셨습니다!\n\n• 홈 화면에 위젯을 꺼내두면 앱을 켜지 않고도 바로 체크할 수 있습니다.\n\n이제 나만의 복약과 습관을 등록하고 하곰이와 함께 일과를 시작해 볼까요?',
          style: TextStyle(fontSize: 13.5, height: 1.55, color: AppColors.textPrimary),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              if (!widget.preserveDataOnFinish) {
                await _state.finishTutorialCleanSlate();
              }
              widget.onFinishTutorial();
            },
            child: const Text(
              '내 기록 시작하기',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isTemporarilyHidden || _currentStep >= _steps.length) {
      return const SizedBox.shrink();
    }

    final step = _steps[_currentStep];
    final screenSize = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    // 💡 툴팁 카드 위치 계산 (타겟 위치에 따라 상단/하단 자동 배치)
    final double targetCenterY = _targetRect != null
        ? _targetRect!.center.dy
        : screenSize.height / 2;
    final bool placeTooltipAbove = targetCenterY > (screenSize.height * 0.55);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // 1. 🌑 배경 스포트라이트 컷아웃 레이어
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
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {}, // 배경 터치 무시
            ),
          ),

          // 3. 🎯 강조된 타겟 영역 전용 터치 레이어 (타겟을 직접 누를 수 있음!)
          if (_targetRect != null)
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

          // 4. 💬 단정한 툴팁 안내 카드
          Positioned(
            left: 18,
            right: 18,
            top: placeTooltipAbove
                ? null
                : (_targetRect != null
                      ? (_targetRect!.bottom + 16).clamp(
                          topPadding + 50,
                          screenSize.height - 240,
                        )
                      : (topPadding + 100)),
            bottom: placeTooltipAbove
                ? (_targetRect != null
                      ? (screenSize.height - _targetRect!.top + 16).clamp(
                          bottomPadding + 60,
                          screenSize.height - 240,
                        )
                      : (bottomPadding + 80))
                : null,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.primaryPurple.withValues(alpha: 0.4),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 상단: 뱃지 + 건너뛰기 버튼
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
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryPurple,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _confirmSkipTutorial,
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
                  const SizedBox(height: 10),

                  // 제목
                  Text(
                    step['title'] as String,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // 본문 설명
                  Text(
                    step['body'] as String,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 하단 네비게이션: [◀ 이전] [단계] [다음 ▶]
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // 이전 버튼
                      OutlinedButton(
                        onPressed: _currentStep > 0 ? _goToPreviousStep : null,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          side: BorderSide(
                            color: _currentStep > 0
                                ? AppColors.divider
                                : AppColors.divider.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          '이전',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _currentStep > 0
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                      ),

                      // 단계 표시
                      Text(
                        '${_currentStep + 1} / ${_steps.length}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      // 다음 또는 완료 버튼
                      ElevatedButton(
                        onPressed: _handleTargetTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryPurple,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          _currentStep == _steps.length - 1 ? '완료' : '다음',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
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

    // 타겟 구멍 패스 생성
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

    // 어두운 배경에서 타겟 구멍을 오려냄 (Difference 연산)
    final cutoutPath = Path.combine(PathOperation.difference, fullScreenPath, holePath);
    canvas.drawPath(cutoutPath, Paint()..color = overlayColor);

    // 💡 부드럽게 반짝이는 펄스(Glow) 테두리 그리기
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
