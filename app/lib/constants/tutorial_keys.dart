import 'package:flutter/material.dart';

/// 🎯 [하곰이 가이드 인터랙티브 타겟 키 모음]
/// 각 화면의 실제 위젯 위치를 찾아 스포트라이트 구멍을 뚫고
/// 터치 이벤트를 연결하기 위한 전역 GlobalKey 레지스트리입니다.
class TutorialKeys {
  /// 1. 복약 탭: 첫 번째 약의 '지금 복용' 버튼
  static final GlobalKey medFirstTakeBtnKey = GlobalKey();

  /// 1-1. 복약 탭: 첫 번째 약 카드 자체 (탭하여 펼치기 / 길게 눌러 순서 변경)
  static final GlobalKey medFirstCardKey = GlobalKey();

  /// 1-2. 복약 탭: 두 번째 약 카드 (추가 체험 후 새로 등록된 약 강조)
  static final GlobalKey medSecondCardKey = GlobalKey();

  /// 1-3. 복약 탭: 오늘의 복약 카드 목록 전체 (순서 변경 체험)
  static final GlobalKey medListKey = GlobalKey();

  /// 2. 복약 탭: 목록 하단의 '새 복약 추가' 버튼
  static final GlobalKey medAddBtnKey = GlobalKey();

  /// 2-1. 복약 추가 모달: 시트 전체 컨테이너
  static final GlobalKey medModalSheetKey = GlobalKey();

  /// 2-2. 복약 추가 모달: 1단계 '복용 시간 설정 ➔' 버튼
  static final GlobalKey medNextStepBtnKey = GlobalKey();

  /// 3. 복약 추가 모달: '약 추가 완료' (저장) 버튼
  static final GlobalKey medSaveBtnKey = GlobalKey();

  /// 4. 습관 탭: 첫 번째 습관의 실천 상태 칩 버튼
  static final GlobalKey habitFirstActionKey = GlobalKey();

  /// 4-1. 습관 탭: 첫 번째 습관 카드 자체 (길게 눌러 순서 변경 / 결과 확인)
  static final GlobalKey habitFirstCardKey = GlobalKey();

  /// 5. 달력 탭: 상단 달력 표시 안내 ℹ️ 버튼
  static final GlobalKey calendarInfoBtnKey = GlobalKey();

  /// 5-1. 달력 탭: 6안 캘린더 카드 영역
  static final GlobalKey calendarCardKey = GlobalKey();

  /// 6. 메인 헤더: 우측 상단 미니 하곰이 아바타
  static final GlobalKey headerCompanionKey = GlobalKey();

  /// 6-1. 메인 헤더: 하곰이 터치 시 표시되는 말풍선
  static final GlobalKey headerBubbleKey = GlobalKey();

  /// 7. 메인 헤더: 우측 상단 설정 ⚙️ 아이콘
  static final GlobalKey headerSettingsKey = GlobalKey();

  /// 7-1. 하단 네비게이션 바 전체 (탭 전환 스포트라이트 위치 계산용)
  static final GlobalKey bottomNavBarKey = GlobalKey();

  /// 8. 하곰이의 방: 중앙 대형 하곰이 캐릭터
  static final GlobalKey roomCompanionKey = GlobalKey();

  /// 8-1. 하곰이의 방: 응원 대사 말풍선 카드
  static final GlobalKey roomQuoteCardKey = GlobalKey();

  /// 9. 하곰이의 방: 상단 뒤로가기 버튼
  static final GlobalKey roomBackButtonKey = GlobalKey();
}
