import 'dart:convert';

import 'package:foss_warn/class/class_fpas_place.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'
    show StateNotifier, StateNotifierProvider;
import 'package:foss_warn/class/class_user_preferences.dart';

import '../class/class_warn_message.dart';

/// The places as they are stored on disk.
///
/// This resolves once and is not refreshed afterwards, so it is only good for
/// the initial load. The current places are in [myPlacesProvider].
final cachedPlacesProvider = FutureProvider<List<Place>>(
  (ref) async {
    final preferences = SharedPreferencesState.instance;

    if (preferences.containsKey("MyPlacesListAsJson")) {
      List<dynamic> data = jsonDecode(
        preferences.getString("MyPlacesListAsJson")!,
      );

      List<Place> newPlaces = [];
      for (int i = 0; i < data.length; i++) {
        newPlaces.add(Place.fromJson(data[i]));
      }

      return newPlaces;
    }

    return [];
  },
  // Reading the local list is not a transient operation. Retrying a broken
  // payload would only delay the error and keep the app in the loading state.
  retry: (_, _) => null,
);

final myPlacesProviderAsync =
    AsyncNotifierProvider<MyPlacesNotifier, List<Place>>(MyPlacesNotifier.new);

@Deprecated(
  "Should be replaces with 'myPlacesProviderAsync' as StateNotifierProvider is legacy and replaced by AsyncNotifier.",
)
final myPlacesProvider = StateNotifierProvider<MyPlacesService, List<Place>>((
  ref,
) {
  var placesSnapshot = ref.watch(cachedPlacesProvider);
  return MyPlacesService(
    placesSnapshot.when(
      data: (data) => data,
      error: (error, stackTrace) => [],
      loading: () => [],
    ),
  );
});

@Deprecated(
  "Should be replaces with myPlacesProviderNew as StateNotifierProvider is legacy and replaced by AsyncNotifier.",
)
// migrate to myPlacesProviderNew
class MyPlacesService extends StateNotifier<List<Place>> {
  MyPlacesService(super.state);

  Future<void> add(Place place) async {
    var places = List<Place>.from(state); // We need a copy
    places.add(place);

    await set(places);
  }

  Future<void> set(List<Place> places) async {
    // Assign the state before persisting: writing to disk contains an await,
    // and callers that read the list, change it and write it back must not
    // interleave with each other.
    state = places;

    await SharedPreferencesState.instance.setString(
      "MyPlacesListAsJson",
      jsonEncode(places),
    );
  }

  Future<void> remove(Place place) async {
    var places = List<Place>.from(state);
    places.remove(place);

    await set(places);
  }

  List<Place> get places => state;
}

class MyPlacesNotifier extends AsyncNotifier<List<Place>> {
  @override
  Future<List<Place>> build() async {
    final places = await ref.watch(cachedPlacesProvider.future);
    return places;
  }

  Future<void> add(Place place) async {
    final places = state.value ?? [];
    places.add(place);
    await set(places);
  }

  Future<void> set(List<Place> places) async {
    state = AsyncData(places);
    await SharedPreferencesState.instance.setString(
      "MyPlacesListAsJson",
      jsonEncode(places),
    );
  }

  Future<void> remove(Place place) async {
    final places = state.value ?? [];
    //var places = List<Place>.from(state);
    places.remove(place);

    await set(places);
  }

  List<Place> get places => state.value ?? [];
}

extension UpdateListEntry<T> on List<T> {
  /// Update a single element in a list
  /// [element] the element to update. Must be uniquely identifiable through the == operator
  List<T> updateEntry(T element) {
    int index = indexOf(element);

    // Catch element not found case. This should not happen, but just to be sure
    if (index == -1) return [...this, element];
    return [...sublist(0, index), element, ...sublist(index + 1)];
  }
}

// used if showAllWarnings is enabled to store all warnings
List<WarnMessage> mapWarningsList = [];
