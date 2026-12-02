import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_assets.dart';
import '../constants/tutorial_keys.dart';
import '../constants/hagom_dialogue.dart';
import '../state/app_state_manager.dart';

/// 상단 헤더의 하곰이 미니 아바타를 통해 열리는
/// [하곰이 동반자 인터랙션 룸 화면]
/// 
/// - 하곰이를 터치할 때마다 즉시 멘트 변경
/// - 실제 복약/습관 실천 시 올라가는 [소중한 발걸음 성과표] 실시간 연동
class CompanionRoomScreen extends StatefulWidget {
  const CompanionRoomScreen({super.key});

  @override
  State<CompanionRoomScreen> createState() => _CompanionRoomScreenState();
}

class _CompanionRoomScreenState extends State<CompanionRoomScreen> {
  final AppStateManager _state = AppStateManager();

  String _currentQuote = '';

  @override
  void initState() {
    super.initState();
    _currentQuote = HagomDialogue.getRandomRoomQuote(null, userName: _state.userNickname);
    _state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) {
      setState(() {
        _currentQuote = HagomDialogue.formatWithUserName(_currentQuote, userName: _state.userNickname);
      });
    }
  }

  void _nextQuote() {
    setState(() {
      _currentQuote = HagomDialogue.getRandomRoomQuote(_currentQuote, userName: _state.userNickname);
    });
    if (_state.isTutorialDemoMode) {
      _state.incrementTutorialRoomCompanionTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: TutorialKeys.roomBackButtonKey,
          icon: Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          '하곰이의 방',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            children: [
              const SizedBox(height: 10),
              // 캐릭터 컨디션 배지 (Figma 디자인 반영)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.lightLavender,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.primaryPurple.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Text('●', style: TextStyle(color: AppColors.successGreen, fontSize: 10)),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '오늘은 마음 편안한 날',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryPurple,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // 하곰이 캐릭터 (탭 인터랙션 지원)
              Semantics(
                button: true,
                label: '하곰이 응원 문구 바꾸기',
                child: GestureDetector(
                  key: TutorialKeys.roomCompanionKey,
                  onTap: _nextQuote,
                  child: Column(
                    children: [
                      SizedBox(
                        width: 190,
                        height: 190,
                        child: ExcludeSemantics(
                          child: Image.asset(
                            AppAssets.companionRoomMascot,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '하곰이를 톡톡 터치해 보세요',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // 응원 말풍선 카드 (가장 긴 '안녕! 오늘도 찾아와줘서...' 크기로 고정하여 들썩임 방지)
              Container(
                key: TutorialKeys.roomQuoteCardKey,
                height: 110,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: _currentQuote.split('\n').map((paragraph) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.0),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: paragraph.split(' ').map((word) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 1.5),
                            child: Text(
                              word,
                              style: TextStyle(
                                fontSize: _currentQuote.length > 45 ? 13.5 : 15.0,
                                color: AppColors.textPrimary,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 28),
              // 작은 성과 카드 (AppStateManager 실제 데이터 연동)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text(
                        '하곰이와 함께한 소중한 발걸음',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'D+${_state.accessDayCount}',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: AppColors.primaryPurple,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '\uC811\uC18D\uC77C\uC218',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : FontWeight.normal,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // 돌아가기 버튼
              OutlinedButton.icon(
                icon: ExcludeSemantics(
                  child: Icon(Icons.arrow_back, size: 16, color: AppColors.primaryPurple),
                ),
                label: Text(
                  '홈으로 돌아가기',
                  style: TextStyle(
                    color: AppColors.primaryPurple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppColors.primaryPurple),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
