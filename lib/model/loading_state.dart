
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'constant.dart';

class LoadingState{

    int? loadError;
    ScreenState? loadState = ScreenState.FINISH;
    FailState? failState;
    String? error;

    void setError(int? page) {
        loadError = page;
    }
    void setLoadingStatus(ScreenState state, ChangeNotifier changeNotifier)
    {
        loadState = state;
        // the view model passes itself in; notifying from here is intended
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        changeNotifier.notifyListeners();
    }
    bool inLoading()
    {
        return loadState == ScreenState.LOADING;
    }
    bool loadingFinished()
    {
        return loadState == ScreenState.FINISH;
    }
}
