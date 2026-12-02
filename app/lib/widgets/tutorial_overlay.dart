import 'dart:async';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/tutorial_keys.dart';
import '../state/app_state_manager.dart';

/// 🎯 [실전 인터랙티브 스포트라이트 가이드 진행 컨트롤러]
/// - 하곰이의 방 이동 등으로 OverlayEntry 순서를 재정렬해도 현재 단계와 결과 확인 상태를 보존한다.
class TutorialWalkthroughController extends ChangeNotifier {
  int currentStep = 0;
  bool isResultPhase = false;
  int habitSubStep = 0; // 0: 대기->조금실천, 1: 조금실천->완료
  int companionSubStep = 0; // 0: 아바타 터치, 1: 말풍선 확인 및 방 입장
  int roomSubStep = 0; // 0: 방 하곰이 터치, 1: 뒤로가기 복귀
  int currentTabIndex = 0;
  bool isBubbleVisible = false;
  bool isInCompanionRoom = false;

  int reorderBaseline = 0;
  int roomTapBaseline = 0;
  bool wasMedModalOpen = false;
  bool isSkipConfirmOpen = false;
  bool isFinishDialogOpen = false;

  void reset({int initialTabIndex = 0}) {
    currentStep = 0;
    isResultPhase = false;
    habitSubStep = 0;
    companionSubStep = 0;
    roomSubStep = 0;
    currentTabIndex = initialTabIndex;
    isBubbleVisible = false;
    isInCompanionRoom = false;
    reorderBaseline = AppStateManager().tutorialReorderCount;
    roomTapBaseline = AppStateManager().tutorialRoomCompanionTapCount;
    wasMedModalOpen = false;
    isSkipConfirmOpen = false;
    isFinishDialogOpen = false;
    notifyListeners();
  }

  void notifyTabChanged(int index) {
    currentTabIndex = index;
    if (currentStep == 4 && index == 1) {
      currentStep = 5;
      habitSubStep = 0;
      isResultPhase = false;
    } else if (currentStep == 6 && index == 2) {
      currentStep = 7;
      isResultPhase = false;
    }
    notifyListeners();
  }

  void notifyBubbleShown() {
    isBubbleVisible = true;
    if (currentStep == 8 && companionSubStep == 0) {
      companionSubStep = 1;
    }
    notifyListeners();
  }

  void notifyEnteredCompanionRoom() {
    isInCompanionRoom = true;
    isBubbleVisible = false;
    if (currentStep == 8) {
      currentStep = 9;
      roomSubStep = 0;
      isResultPhase = false;
      roomTapBaseline = AppStateManager().tutorialRoomCompanionTapCount;
    }
    notifyListeners();
  }

  void notifyExitedCompanionRoom() {
    isInCompanionRoom = false;
    if (currentStep == 9) {
      currentStep = 10;
      roomSubStep = 0;
      isResultPhase = false;
    }
    notifyListeners();
  }

  void setSkipConfirm(bool open) {
    isSkipConfirmOpen = open;
    notifyListeners();
  }

  void confirmSkipToFinish() {
    isSkipConfirmOpen = false;
    isFinishDialogOpen = true;
    notifyListeners();
  }

  void openFinishDialog() {
    isFinishDialogOpen = true;
    notifyListeners();
  }

  void advanceFromResult(AppStateManager state) {
    switch (currentStep) {
      case 0:
        currentStep = 1;
        isResultPhase = false;
        break;

      case 1:
        if (state.medications.isNotEmpty && state.medications.first.isExpanded) {
          state.toggleMedExpanded(state.medications.first.id);
        }
        currentStep = 2;
        isResultPhase = false;
        wasMedModalOpen = false;
        break;

      case 2:
        currentStep = 3;
        isResultPhase = false;
        reorderBaseline = state.tutorialReorderCount;
        break;

      case 3:
        currentStep = 4;
        isResultPhase = false;
        break;

      case 5:
        if (habitSubStep == 0) {
          final firstHabitCount =
              state.habits.isNotEmpty ? state.habits.first.currentCount : 0;
          if (firstHabitCount >= 2) {
            currentStep = 6;
            habitSubStep = 0;
          } else {
            habitSubStep = 1;
          }
          isResultPhase = false;
        } else {
          currentStep = 6;
          habitSubStep = 0;
          isResultPhase = false;
        }
        break;

      case 7:
        currentStep = 8;
        companionSubStep = 0;
        isResultPhase = false;
        break;

      case 9:
        if (roomSubStep == 0) {
          roomSubStep = 1;
          isResultPhase = false;
        }
        break;

      case 10:
        isFinishDialogOpen = true;
        break;
    }
    notifyListeners();
  }

  void goBack(
    BuildContext context,
    AppStateManager state,
    void Function(int) onSwitchTab,
  ) {
    if (currentStep <= 0) return;

    if (isResultPhase) {
      isResultPhase = false;
      notifyListeners();
      return;
    }

    if (currentStep == 5 && habitSubStep == 1) {
      habitSubStep = 0;
      notifyListeners();
      return;
    }

    if (currentStep == 8 && companionSubStep == 1) {
      companionSubStep = 0;
      notifyListeners();
      return;
    }

    if (currentStep == 9 && roomSubStep == 1) {
      roomSubStep = 0;
      roomTapBaseline = state.tutorialRoomCompanionTapCount;
      notifyListeners();
      return;
    }

    if (currentStep == 9) {
      Navigator.of(context).maybePop();
      currentStep = 8;
      companionSubStep = 0;
      isResultPhase = false;
      notifyListeners();
      return;
    }

    final prevStep = currentStep - 1;
    currentStep = prevStep;
    isResultPhase = false;
    habitSubStep = 0;
    companionSubStep = 0;
    roomSubStep = 0;
    wasMedModalOpen = false;

    if (prevStep <= 4) {
      onSwitchTab(0);
      if (prevStep == 3) {
        reorderBaseline = state.tutorialReorderCount;
      }
    } else if (prevStep <= 6) {
      onSwitchTab(1);
    } else {
      onSwitchTab(2);
      if (prevStep == 7) {
        state.tutorialCalendarLegendViewed = false;
      }
    }
    notifyListeners();
  }

  /// 앱 상태 및 모달 마운트 상태를 관찰해 사용자의 실제 조작 결과를 감지한다.
  void syncWithAppState(AppStateManager state) {
    if (isSkipConfirmOpen || isFinishDialogOpen) return;

    switch (currentStep) {
      case 0:
        if (!isResultPhase && state.medications.isNotEmpty) {
          final firstMed = state.medications.first;
          if (firstMed.isAllCompleted) {
            isResultPhase = true;
            notifyListeners();
          }
        }
        break;

      case 1:
        if (!isResultPhase && state.medications.isNotEmpty) {
          if (state.medications.first.isExpanded) {
            isResultPhase = true;
            notifyListeners();
          }
        }
        break;

      case 2:
        if (!isResultPhase) {
          final isModalOpen =
              TutorialKeys.medModalSheetKey.currentContext != null;
          if (isModalOpen) {
            wasMedModalOpen = true;
          } else if (wasMedModalOpen) {
            wasMedModalOpen = false;
            if (state.medications.length >= 2) {
              isResultPhase = true;
            }
            notifyListeners();
          }
        }
        break;

      case 3:
        if (!isResultPhase && state.tutorialReorderCount > reorderBaseline) {
          isResultPhase = true;
          notifyListeners();
        }
        break;

      case 5:
        if (!isResultPhase && state.habits.isNotEmpty) {
          final habit = state.habits.first;
          if (habitSubStep == 0 && habit.currentCount >= 1) {
            isResultPhase = true;
            notifyListeners();
          } else if (habitSubStep == 1 && habit.currentCount >= 2) {
            isResultPhase = true;
            notifyListeners();
          }
        }
        break;

      case 7:
        if (!isResultPhase &&
            state.tutorialCalendarLegendViewed &&
            !state.isTutorialCalendarLegendDialogOpen) {
          isResultPhase = true;
          notifyListeners();
        }
        break;

      case 9:
        if (roomSubStep == 0 &&
            !isResultPhase &&
            state.tutorialRoomCompanionTapCount > roomTapBaseline) {
          isResultPhase = true;
          notifyListeners();
        }
        break;
    }
  }
}

/// 🎯 [하곰이 실전 인터랙티브 스포트라이트 가이드]
/// - 스포트라이트 구멍 안쪽 터치 이벤트를 실제 위젯으로 그대로 통과시켜
///   실제 버튼 탭, 실제 약 추가 2단계 모달, 실제 길게 눌러 순서 변경, 실제 탭 전환을 체험한다.
/// - 모든 조작 직후에는 즉시 다음으로 넘어가지 않고 결과 확인 단계를 거쳐 사용자가 [다음으로]를 눌러 진행한다.
class TutorialOverlay extends StatefulWidget {
  final VoidCallback onFinishTutorial;
  final Function(int) onSwitchTab;
  final TutorialWalkthroughController controller;
  final bool preserveDataOnFinish;

  const TutorialOverlay({
    super.key,
    required this.onFinishTutorial,
    required this.onSwitchTab,
    required this.controller,
    this.preserveDataOnFinish = false,
  });

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with SingleTickerProviderStateMixin {
  static const int _totalSteps = 11;

  Rect? _targetRect;
  Rect? _secondaryHighlightRect;
  bool _isShapeCircle = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Timer? _rectUpdateTimer;

  final AppStateManager _state = AppStateManager();

  TutorialWalkthroughController get _ctrl => widget.controller;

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

    _ctrl.addListener(_onControllerChanged);
    _state.addListener(_onAppStateChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTargetRect();
    });

    _rectUpdateTimer = Timer.periodic(const Duration(milliseconds: 60), (_) {
      if (!mounted) return;
      _ctrl.syncWithAppState(_state);
      _updateTargetRect();
    });
  }

  @override
  void dispose() {
    _rectUpdateTimer?.cancel();
    _ctrl.removeListener(_onControllerChanged);
    _state.removeListener(_onAppStateChanged);
    _pulseController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTargetRect();
    });
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    _ctrl.syncWithAppState(_state);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTargetRect();
    });
  }

  _StepDescriptor _describeCurrentStep() {
    switch (_ctrl.currentStep) {
      case 0:
        if (_ctrl.isResultPhase) {
          return _StepDescriptor(
            badge: '가이드 1/$_totalSteps · 복약 결과 확인',
            title: '복약이 기록되었어요',
            body: '버튼이 민트색 완료 상태로 바뀌고, 실제 복용 시각과 상단 오늘 완수율이 올라간 것을 확인해 보세요.',
            targetKey: TutorialKeys.medFirstCardKey,
            radius: 12.0,
            showNextButton: true,
            nextButtonLabel: '다음으로',
            blockHoleTouches: true,
          );
        }
        return _StepDescriptor(
          badge: '가이드 1/$_totalSteps · 복약 실천',
          title: '오늘의 복약 체크',
          body: '오늘 복용할 약의 \'지금 복용\' 버튼을 직접 눌러보세요.\n완료 상태를 바로 확인할 수 있습니다.',
          targetKey: TutorialKeys.medFirstTakeBtnKey,
          radius: 8.0,
        );

      case 1:
        if (_ctrl.isResultPhase) {
          return _StepDescriptor(
            badge: '가이드 2/$_totalSteps · 상세 메뉴 확인',
            title: '카드 상세 메뉴가 펼쳐졌어요',
            body: '이곳에서 회차별 복용 기록을 확인하거나 정보 수정, 부담 없는 안심 건너뛰기를 선택할 수 있습니다.',
            targetKey: TutorialKeys.medFirstCardKey,
            radius: 12.0,
            showNextButton: true,
            nextButtonLabel: '다음으로',
            blockHoleTouches: true,
          );
        }
        return _StepDescriptor(
          badge: '가이드 2/$_totalSteps · 카드 상세 메뉴',
          title: '카드 눌러서 메뉴 펼치기',
          body: '약 카드를 가볍게 톡 눌러보세요.\n복용 기록과 수정·건너뛰기 메뉴가 아래로 펼쳐집니다.',
          targetKey: TutorialKeys.medFirstCardKey,
          radius: 12.0,
        );

      case 2:
        if (_ctrl.isResultPhase) {
          return _StepDescriptor(
            badge: '가이드 3/$_totalSteps · 등록 결과 확인',
            title: '새로운 약이 추가되었어요',
            body: '방금 입력한 \'일반 영양제 (예시)\' 카드가 복약 목록에 바로 등록되었습니다.',
            targetKey: TutorialKeys.medSecondCardKey,
            radius: 12.0,
            showNextButton: true,
            nextButtonLabel: '다음으로',
            blockHoleTouches: true,
          );
        }
        final isModalOpen = TutorialKeys.medModalSheetKey.currentContext != null;
        if (isModalOpen) {
          final isStep2 = TutorialKeys.medSaveBtnKey.currentContext != null;
          return _StepDescriptor(
            badge: isStep2
                ? '가이드 3/$_totalSteps · 복약 추가 (2단계)'
                : '가이드 3/$_totalSteps · 복약 추가 (1단계)',
            title: isStep2 ? '복용 주기 및 시간 확인' : '실제 약 추가 화면 체험',
            body: isStep2
                ? '복용 주기와 저녁 7:00 시간이 예시로 설정되어 있습니다.\n\'약 추가 완료\' 버튼을 눌러 등록해 보세요.'
                : '평소에 사용하는 실제 약 추가 화면입니다.\n예시 정보가 채워져 있으니 확인 후 \'복용 시간 설정 ➔\'을 눌러보세요.',
            targetKey: TutorialKeys.medModalSheetKey,
            secondaryKey: isStep2
                ? TutorialKeys.medSaveBtnKey
                : TutorialKeys.medNextStepBtnKey,
            radius: 20.0,
            forceTooltipTop: true,
          );
        }
        return _StepDescriptor(
          badge: '가이드 3/$_totalSteps · 복약 추가',
          title: '새로운 복약 등록',
          body: '평소 약을 추가할 때 쓰는 실제 화면을 열어볼까요?\n예시 데이터가 미리 채워져 열립니다.',
          targetKey: TutorialKeys.medAddBtnKey,
          radius: 10.0,
        );

      case 3:
        if (_ctrl.isResultPhase) {
          return _StepDescriptor(
            badge: '가이드 4/$_totalSteps · 순서 변경 완료',
            title: '순서가 변경되었어요',
            body: '자주 확인하거나 먼저 챙겨야 하는 약을 위쪽으로 옮겨두면 한눈에 보기 편합니다.',
            targetKey: TutorialKeys.medListKey,
            radius: 12.0,
            showNextButton: true,
            nextButtonLabel: '다음으로',
            blockHoleTouches: true,
          );
        }
        return _StepDescriptor(
          badge: '가이드 4/$_totalSteps · 순서 변경',
          title: '꾹 눌러서 순서 바꾸기',
          body: '약 카드 하나를 1초간 꾹 누른 뒤, 위나 아래로 끌어 순서를 직접 옮겨보세요.',
          targetKey: TutorialKeys.medListKey,
          radius: 12.0,
        );

      case 4:
        return _StepDescriptor(
          badge: '가이드 5/$_totalSteps · 탭 이동',
          title: '작은 습관 탭으로 이동하기',
          body: '복약 관리를 둘러보았으니 아래 \'습관\' 탭을 눌러 습관 관리 화면으로 직접 이동해 볼까요?',
          navTabIndex: 1,
          radius: 10.0,
        );

      case 5:
        if (_ctrl.habitSubStep == 0) {
          if (_ctrl.isResultPhase) {
            return _StepDescriptor(
              badge: '가이드 6/$_totalSteps · 조금 실천 확인',
              title: '따뜻한 갈색 \'1/2\' 상태가 되었어요',
              body: '목표를 다 채우지 못해도 절반의 시도를 소중하게 기록합니다. 바뀐 색상과 횟수를 확인해 보세요.',
              targetKey: TutorialKeys.habitFirstCardKey,
              radius: 12.0,
              showNextButton: true,
              nextButtonLabel: '다음으로',
              blockHoleTouches: true,
            );
          }
          return _StepDescriptor(
            badge: '가이드 6/$_totalSteps · 습관 실천 (1/2)',
            title: '대기 ➔ 조금 실천',
            body: '현재 [대기] 상태입니다.\n오른쪽 \'대기\' 버튼을 눌러 1회 실천해 보세요.',
            targetKey: TutorialKeys.habitFirstActionKey,
            radius: 8.0,
          );
        } else {
          if (_ctrl.isResultPhase) {
            return _StepDescriptor(
              badge: '가이드 6/$_totalSteps · 습관 완료 확인',
              title: '오늘 목표를 달성했어요',
              body: '버튼이 민트색 완료 상태로 바뀌고 상단 오늘 달성 게이지도 채워진 것을 확인해 보세요.',
              targetKey: TutorialKeys.habitFirstCardKey,
              radius: 12.0,
              showNextButton: true,
              nextButtonLabel: '다음으로',
              blockHoleTouches: true,
            );
          }
          return _StepDescriptor(
            badge: '가이드 6/$_totalSteps · 습관 실천 (2/2)',
            title: '조금 실천 ➔ 완료 달성',
            body: '이제 버튼을 한 번 더 눌러 오늘 목표(2/2)를 완료해 보세요.',
            targetKey: TutorialKeys.habitFirstActionKey,
            radius: 8.0,
          );
        }

      case 6:
        return _StepDescriptor(
          badge: '가이드 7/$_totalSteps · 탭 이동',
          title: '기록 달력 탭으로 이동하기',
          body: '이번엔 아래 \'달력\' 탭을 눌러 한 달의 실천 흐름을 모아보는 기록 달력으로 이동해 볼까요?',
          navTabIndex: 2,
          radius: 10.0,
        );

      case 7:
        if (_ctrl.isResultPhase) {
          return _StepDescriptor(
            badge: '가이드 8/$_totalSteps · 기록 달력 안내',
            title: '달력 활용 팁',
            body: '달력에서 날짜를 누르면 지나간 날의 기록도 언제든 소급해서 완료할 수 있고, 할 일에는 메모를 남길 수 있습니다.',
            targetKey: TutorialKeys.calendarCardKey,
            radius: 12.0,
            showNextButton: true,
            nextButtonLabel: '다음으로',
            blockHoleTouches: true,
          );
        }
        return _StepDescriptor(
          badge: '가이드 8/$_totalSteps · 달력 표시 안내',
          title: '달력 기호와 색상 보기',
          body: '상단의 ℹ️ 버튼을 눌러 복약(하단 바), 습관(바탕색), 할 일(점)의 의미를 실제 안내 창으로 확인해 보세요.',
          targetKey: TutorialKeys.calendarInfoBtnKey,
          isCircle: true,
          radius: 20.0,
        );

      case 8:
        if (_ctrl.companionSubStep == 0) {
          return _StepDescriptor(
            badge: '가이드 9/$_totalSteps · 하곰이와 대화',
            title: '하곰이에게 말 걸기',
            body: '오른쪽 위 미니 하곰이를 짧게 톡 누르면 언제든 힘이 되는 한마디를 건네줍니다.',
            targetKey: TutorialKeys.headerCompanionKey,
            isCircle: true,
            radius: 22.0,
          );
        }
        return _StepDescriptor(
          badge: '가이드 9/$_totalSteps · 말풍선 확인 & 방 입장',
          title: '하곰이가 말을 건넸어요',
          body: '방금 뜬 말풍선을 확인해 보세요.\n말풍선을 톡 누르면(또는 하곰이를 길게 누르면) \'하곰이의 방\'으로 들어갑니다.',
          targetKey: TutorialKeys.headerBubbleKey,
          radius: 14.0,
        );

      case 9:
        if (_ctrl.roomSubStep == 0) {
          if (_ctrl.isResultPhase) {
            return _StepDescriptor(
              badge: '가이드 10/$_totalSteps · 응원 대사 확인',
              title: '하곰이가 새로운 말을 건넸어요',
              body: '하곰이를 터치할 때마다 따뜻한 위로와 응원이 바뀝니다. 아래에서는 누적 발걸음 기록도 볼 수 있어요.',
              targetKey: TutorialKeys.roomQuoteCardKey,
              radius: 16.0,
              showNextButton: true,
              nextButtonLabel: '다음으로',
              blockHoleTouches: true,
            );
          }
          return _StepDescriptor(
            badge: '가이드 10/$_totalSteps · 하곰이의 방',
            title: '마음 편히 쉬어가는 공간',
            body: '화면 중앙의 하곰이를 톡 터치하면 따뜻한 응원의 말을 들려줍니다.',
            targetKey: TutorialKeys.roomCompanionKey,
            radius: 16.0,
          );
        }
        return _StepDescriptor(
          badge: '가이드 10/$_totalSteps · 방 둘러보기 완료',
          title: '메인 화면으로 돌아가기',
          body: '이제 왼쪽 위 뒤로가기(←) 버튼을 눌러 메인 화면으로 돌아가 보세요.',
          targetKey: TutorialKeys.roomBackButtonKey,
          isCircle: true,
          radius: 20.0,
        );

      case 10:
      default:
        return _StepDescriptor(
          badge: '가이드 11/$_totalSteps · 맞춤 설정 & 위젯',
          title: '개인화 설정 및 홈 위젯',
          body: '오른쪽 위 설정(⚙️)에서 알림 반복 빈도, 엑셀 기록 내보내기, 색각이상 보조 모드를 자유롭게 바꿀 수 있습니다.\n\n홈 화면에 위젯을 꺼내두면 앱을 열지 않고도 바로 체크할 수 있어요.',
          targetKey: TutorialKeys.headerSettingsKey,
          isCircle: true,
          radius: 20.0,
          showNextButton: true,
          nextButtonLabel: '가이드 완료',
          blockHoleTouches: true,
          triggerFinishOnHoleTap: true,
        );
    }
  }

  Rect? _rectFromKey(GlobalKey? key) {
    if (key == null || key.currentContext == null) return null;
    try {
      final renderBox = key.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox != null && renderBox.hasSize) {
        final offset = renderBox.localToGlobal(Offset.zero);
        return Rect.fromLTWH(
          offset.dx,
          offset.dy,
          renderBox.size.width,
          renderBox.size.height,
        );
      }
    } catch (_) {}
    return null;
  }

  Rect? _rectForNavTab(int tabIndex) {
    final navRect = _rectFromKey(TutorialKeys.bottomNavBarKey);
    if (navRect == null) return null;
    final tabWidth = navRect.width / 3;
    return Rect.fromLTWH(
      navRect.left + tabWidth * tabIndex + 6,
      navRect.top + 2,
      tabWidth - 12,
      navRect.height - 4,
    );
  }

  void _updateTargetRect() {
    if (!mounted) return;
    if (_ctrl.isSkipConfirmOpen ||
        _ctrl.isFinishDialogOpen ||
        _state.isTutorialCalendarLegendDialogOpen) {
      if (_targetRect != null || _secondaryHighlightRect != null) {
        setState(() {
          _targetRect = null;
          _secondaryHighlightRect = null;
        });
      }
      return;
    }

    final desc = _describeCurrentStep();
    Rect? newRect;
    if (desc.navTabIndex != null) {
      newRect = _rectForNavTab(desc.navTabIndex!);
    } else {
      newRect = _rectFromKey(desc.targetKey);
    }
    final newSecondary = _rectFromKey(desc.secondaryKey);

    if (_targetRect != newRect ||
        _secondaryHighlightRect != newSecondary ||
        _isShapeCircle != desc.isCircle) {
      setState(() {
        _targetRect = newRect;
        _secondaryHighlightRect = newSecondary;
        _isShapeCircle = desc.isCircle;
      });
    }
  }

  void _handleNextPressed() {
    _ctrl.advanceFromResult(_state);
  }

  void _handlePreviousPressed() {
    _ctrl.goBack(context, _state, widget.onSwitchTab);
  }

  @override
  Widget build(BuildContext context) {
    // 실제 달력 표시 안내 다이얼로그나 축하 오버레이가 열린 동안에는 온전히 보이도록 잠시 숨긴다.
    if (_state.isTutorialCalendarLegendDialogOpen ||
        _state.isTutorialCelebrationOverlayOpen) {
      return const SizedBox.shrink();
    }

    final desc = _describeCurrentStep();
    final screenSize = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bool boldText = MediaQuery.boldTextOf(context);
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

    final bool showModalOverlay =
        _ctrl.isSkipConfirmOpen || _ctrl.isFinishDialogOpen;

    final double spaceAbove =
        _targetRect != null ? (_targetRect!.top - topPadding) : 0.0;
    final double spaceBelow = _targetRect != null
        ? ((screenSize.height - bottomPadding) - _targetRect!.bottom)
        : 0.0;
    final bool placeTooltipAbove =
        !desc.forceTooltipTop && _targetRect != null && spaceAbove > spaceBelow;

    return Stack(
      children: [
          // 1. 🌑 배경 스포트라이트 컷아웃 레이어 (포인터 통과)
          if (!showModalOverlay)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, _) {
                    return CustomPaint(
                      size: screenSize,
                      painter: _SpotlightPainter(
                        targetRect: _targetRect,
                        secondaryRect: _secondaryHighlightRect,
                        isCircle: _isShapeCircle,
                        borderRadius: desc.radius,
                        pulseValue: reduceMotion ? 1.0 : _pulseAnimation.value,
                        overlayColor: Colors.black.withValues(alpha: 0.62),
                      ),
                    );
                  },
                ),
              ),
            ),

          // 2. 🛡️ 구멍 바깥 영역 터치 차단 레이어
          // - 구멍 안쪽은 비워 두어 실제 위젯의 탭/길게 누르기/드래그가 그대로 전달된다!
          if (!showModalOverlay)
            ..._buildTouchBlockers(screenSize, desc),

          // 3. 🎯 설정 안내 마지막 단계처럼 구멍 탭도 완료 팝업으로 이어지게 할 때만 연결
          if (!showModalOverlay &&
              _targetRect != null &&
              desc.triggerFinishOnHoleTap)
            Positioned(
              left: _targetRect!.left - 6,
              top: _targetRect!.top - 6,
              width: _targetRect!.width + 12,
              height: _targetRect!.height + 12,
              child: Semantics(
                button: true,
                label: '가이드 완료 열기',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _ctrl.openFinishDialog,
                  child: const SizedBox.expand(),
                ),
              ),
            ),

          // 4. 💬 단정한 툴팁 안내 카드
          if (!showModalOverlay)
            _buildTooltipCard(
              desc: desc,
              screenSize: screenSize,
              topPadding: topPadding,
              bottomPadding: bottomPadding,
              placeTooltipAbove: placeTooltipAbove,
              boldText: boldText,
            ),

          // 5. ⚠️ 건너뛰기 확인 팝업 (자체 내장)
          if (_ctrl.isSkipConfirmOpen)
            _buildSkipConfirmDialog(boldText: boldText),

          // 6. 🎉 가이드 완료 팝업 (자체 내장)
          if (_ctrl.isFinishDialogOpen)
            _buildFinishDialog(boldText: boldText),
      ],
    );
  }

  List<Widget> _buildTouchBlockers(Size screenSize, _StepDescriptor desc) {
    Widget blocker() => ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
      ),
    );

    if (_targetRect == null || desc.blockHoleTouches) {
      return [
        Positioned.fill(
          child: blocker(),
        ),
      ];
    }

    final hole = _targetRect!.inflate(6);
    final double left = hole.left.clamp(0.0, screenSize.width);
    final double top = hole.top.clamp(0.0, screenSize.height);
    final double right = hole.right.clamp(0.0, screenSize.width);
    final double bottom = hole.bottom.clamp(0.0, screenSize.height);

    final blockers = <Widget>[];
    if (top > 0) {
      blockers.add(
        Positioned(
          left: 0,
          top: 0,
          width: screenSize.width,
          height: top,
          child: blocker(),
        ),
      );
    }
    if (screenSize.height - bottom > 0) {
      blockers.add(
        Positioned(
          left: 0,
          top: bottom,
          width: screenSize.width,
          height: screenSize.height - bottom,
          child: blocker(),
        ),
      );
    }
    if (left > 0 && bottom > top) {
      blockers.add(
        Positioned(
          left: 0,
          top: top,
          width: left,
          height: bottom - top,
          child: blocker(),
        ),
      );
    }
    if (screenSize.width - right > 0 && bottom > top) {
      blockers.add(
        Positioned(
          left: right,
          top: top,
          width: screenSize.width - right,
          height: bottom - top,
          child: blocker(),
        ),
      );
    }
    return blockers;
  }

  Widget _buildTooltipCard({
    required _StepDescriptor desc,
    required Size screenSize,
    required double topPadding,
    required double bottomPadding,
    required bool placeTooltipAbove,
    required bool boldText,
  }) {
    double? topPos;
    double? bottomPos;

    if (desc.forceTooltipTop || _targetRect == null) {
      topPos = topPadding + 8;
    } else if (placeTooltipAbove) {
      final spaceAbove = _targetRect!.top - topPadding;
      if (spaceAbove < 190) {
        topPos = topPadding + 8;
      } else {
        bottomPos = (screenSize.height - _targetRect!.top + 14).clamp(
          bottomPadding + 68,
          screenSize.height - topPadding - 160,
        );
      }
    } else {
      topPos = (_targetRect!.bottom + 14).clamp(
        topPadding + 56,
        (screenSize.height - bottomPadding - 210).clamp(
          topPadding + 56,
          screenSize.height,
        ),
      );
    }

    final double maxCardHeight =
        (screenSize.height - topPadding - bottomPadding - 48).clamp(200.0, 420.0);

    return Positioned(
      left: 18,
      right: 18,
      top: topPos,
      bottom: bottomPos,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          container: true,
          liveRegion: true,
          label: '${desc.title}. ${desc.body}',
          child: Container(
            constraints: BoxConstraints(maxHeight: maxCardHeight),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(12),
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
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.lightLavender,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            desc.badge,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryPurple,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _ctrl.setSkipConfirm(true),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            minimumSize: const Size(44, 36),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          child: Text(
                            '건너뛰기',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: boldText ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    desc.title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    desc.body,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      fontWeight: boldText ? FontWeight.w600 : FontWeight.normal,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (desc.showNextButton) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 42),
                        child: ElevatedButton(
                          onPressed: _handleNextPressed,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPurple,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            desc.nextButtonLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: _ctrl.currentStep > 0 ? _handlePreviousPressed : null,
                          icon: ExcludeSemantics(
                            child: Icon(
                              Icons.chevron_left,
                              size: 16,
                              color: _ctrl.currentStep > 0
                                  ? AppColors.textSecondary
                                  : AppColors.textMuted,
                            ),
                          ),
                          label: Text(
                            '이전',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: boldText ? FontWeight.bold : FontWeight.normal,
                              color: _ctrl.currentStep > 0
                                  ? AppColors.textSecondary
                                  : AppColors.textMuted,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            minimumSize: const Size(44, 36),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                        ),
                        Text(
                          '${_ctrl.currentStep + 1} / $_totalSteps',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 44),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSkipConfirmDialog({required bool boldText}) {
    return Positioned.fill(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          color: Colors.black.withValues(alpha: 0.7),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(12),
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
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: boldText ? FontWeight.w600 : FontWeight.normal,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => _ctrl.setSkipConfirm(false),
                        child: Text(
                          '계속 보기',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: boldText ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryPurple,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _ctrl.confirmSkipToFinish,
                        child: const Text(
                          '건너뛰기',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFinishDialog({required bool boldText}) {
    return Positioned.fill(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          color: Colors.black.withValues(alpha: 0.72),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(12),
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
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: boldText ? FontWeight.w600 : FontWeight.normal,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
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
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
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

class _StepDescriptor {
  final String badge;
  final String title;
  final String body;
  final GlobalKey? targetKey;
  final GlobalKey? secondaryKey;
  final int? navTabIndex;
  final bool isCircle;
  final double radius;
  final bool showNextButton;
  final String nextButtonLabel;
  final bool blockHoleTouches;
  final bool forceTooltipTop;
  final bool triggerFinishOnHoleTap;

  const _StepDescriptor({
    required this.badge,
    required this.title,
    required this.body,
    this.targetKey,
    this.secondaryKey,
    this.navTabIndex,
    this.isCircle = false,
    this.radius = 8.0,
    this.showNextButton = false,
    this.nextButtonLabel = '다음으로',
    this.blockHoleTouches = false,
    this.forceTooltipTop = false,
    this.triggerFinishOnHoleTap = false,
  });
}

/// 🎨 [스포트라이트 구멍 및 펄스 테두리 CustomPainter]
class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;
  final Rect? secondaryRect;
  final bool isCircle;
  final double borderRadius;
  final double pulseValue;
  final Color overlayColor;

  _SpotlightPainter({
    required this.targetRect,
    this.secondaryRect,
    required this.isCircle,
    required this.borderRadius,
    required this.pulseValue,
    required this.overlayColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreenPath =
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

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

    final cutoutPath = Path.combine(
      PathOperation.difference,
      fullScreenPath,
      holePath,
    );
    canvas.drawPath(cutoutPath, Paint()..color = overlayColor);

    final borderPaint = Paint()
      ..color = AppColors.primaryPurple.withValues(alpha: 0.55 + (0.45 * pulseValue))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 + (0.8 * pulseValue);

    if (secondaryRect != null) {
      final secondaryRRect = RRect.fromRectAndRadius(
        secondaryRect!.inflate(4 + 1.5 * pulseValue),
        const Radius.circular(12),
      );
      canvas.drawRRect(secondaryRRect, borderPaint);
      return;
    }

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
        oldDelegate.secondaryRect != secondaryRect ||
        oldDelegate.isCircle != isCircle ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.borderRadius != borderRadius;
  }
}
