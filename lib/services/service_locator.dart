import 'package:get_it/get_it.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/access_time_estimator.dart';
import 'package:beepgo_customer/services/trip_fare_service.dart';

// Using GetIt is a convenient way to provide services and view models
// anywhere we need them in the app.
GetIt serviceLocator = GetIt.instance;

void setupServiceLocator() {
  // data base
  //serviceLocator.registerLazySingleton<DAO>(() => DAO());

  // API
  serviceLocator.registerLazySingleton<AllApis>(() => AllApis());

  // services
  serviceLocator.registerLazySingleton<AccessTimeEstimator>(() => AccessTimeEstimator());
  serviceLocator.registerLazySingleton<TripFareService>(() => TripFareService());

  // view models
  serviceLocator.registerLazySingleton<ThisApplicationViewModel>(() =>
      ThisApplicationViewModel());

  serviceLocator.registerLazySingleton<Auth>(() => Auth());

}
