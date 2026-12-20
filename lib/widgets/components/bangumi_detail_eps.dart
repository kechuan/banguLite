import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/models/providers/ep_model.dart';
import 'package:bangu_lite/widgets/components/ep_select.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

class const BuildEps({
  super.key,
  final int subjectID = 0,
  required final Map<String, dynamic> informationList,
  final bool? portialMode,
  final String? subjectName,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final epModel = context.read<EpModel>();
    final bangumiModel = context.read<BangumiModel>();

    final int totalEps = (informationList["eps"] as num?)?.toInt() ?? 0;
    if (totalEps == 0) return const SizedBox.shrink();

    final int airedEps = epModel.computeAiredEps();
    final String? alias = informationList["alias"]?.toString();

    return EpSelect(
      totalEps: totalEps,
      airedEps: airedEps,
      name: (alias == null || alias.isEmpty) ? subjectName : alias,
      portialMode: portialMode,
      bangumiThemeColor: bangumiModel.bangumiThemeColor,
    );
  }
}
