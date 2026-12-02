/// The event's ambassador program as a visitor sees it (event_ambassador_info).
class AmbassadorInfo {
  const AmbassadorInfo({
    required this.applicationsOpen,
    required this.rewardType,
    required this.rewardValue,
    required this.myStatus,
  });

  final bool applicationsOpen;

  /// none, per_ticket (paisa per ticket) or percent.
  final String rewardType;
  final int rewardValue;

  /// null, pending, approved, rejected or ambassador.
  final String? myStatus;

  String? get rewardLine => switch (rewardType) {
    'per_ticket' => 'Earn Rs ${(rewardValue / 100).round()} per ticket you bring',
    'percent' => 'Earn $rewardValue% of the money you bring',
    _ => null,
  };

  factory AmbassadorInfo.fromJson(Map<String, dynamic> json) => AmbassadorInfo(
    applicationsOpen: json['applications_open'] == true,
    rewardType: json['reward_type'] as String? ?? 'none',
    rewardValue: (json['reward_value'] as num?)?.toInt() ?? 0,
    myStatus: json['my_status'] as String?,
  );
}
