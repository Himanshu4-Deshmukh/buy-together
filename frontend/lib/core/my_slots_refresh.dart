import 'package:flutter/foundation.dart';

final ValueNotifier<int> mySlotsRefreshSignal = ValueNotifier<int>(0);

void notifyMySlotsChanged() {
  mySlotsRefreshSignal.value++;
}
