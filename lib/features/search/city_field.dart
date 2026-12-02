/// City / PLZ field: debounced Photon suggestions, an optional one-shot
/// "my location" button and chips for recently used cities.
library;

import 'dart:async';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/search/suggestion_panel.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// How the city reads in the field and on chips: "20095 Hamburg" or
/// "Hamburg".
String cityLabel(CityPoint c) => c.plz == null ? c.name : '${c.plz} ${c.name}';

String _cityId(CityPoint c) => '${c.name.toLowerCase()}|${c.plz ?? ''}';

enum LocateStatus { ok, unavailable, failed }

/// Outcome of one location request.
class LocateResult {
  const LocateResult.ok(double this.lat, double this.lon)
    : status = LocateStatus.ok;

  /// Location services off, permission refused, or no location support on
  /// this platform: the button is hidden for the rest of the session.
  const LocateResult.unavailable()
    : status = LocateStatus.unavailable,
      lat = null,
      lon = null;

  /// A fix could not be obtained this time (timeout, transient error).
  const LocateResult.failed()
    : status = LocateStatus.failed,
      lat = null,
      lon = null;

  final LocateStatus status;
  final double? lat;
  final double? lon;
}

/// One-shot device position, only ever requested by a tap.
abstract interface class DeviceLocator {
  Future<LocateResult> locate();
}

class GeolocatorLocator implements DeviceLocator {
  const GeolocatorLocator();

  @override
  Future<LocateResult> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocateResult.unavailable();
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return const LocateResult.unavailable();
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocateResult.ok(pos.latitude, pos.longitude);
    } on MissingPluginException {
      return const LocateResult.unavailable();
    } on UnimplementedError {
      return const LocateResult.unavailable();
    } on UnsupportedError {
      return const LocateResult.unavailable();
    } on PermissionDeniedException {
      return const LocateResult.unavailable();
    } on LocationServiceDisabledException {
      return const LocateResult.unavailable();
    } catch (_) {
      return const LocateResult.failed();
    }
  }
}

final deviceLocatorProvider = Provider<DeviceLocator>(
  (ref) => const GeolocatorLocator(),
);

class CityField extends ConsumerStatefulWidget {
  const CityField({super.key, this.initial, required this.onChanged});

  /// City shown on first build (the last used one).
  final CityPoint? initial;

  /// The chosen city, or null once the text no longer matches it.
  final ValueChanged<CityPoint?> onChanged;

  @override
  ConsumerState<CityField> createState() => _CityFieldState();
}

class _CityFieldState extends ConsumerState<CityField> {
  static const _debounce = Duration(milliseconds: 350);
  static const _minChars = 2;

  late final TextEditingController _controller;
  final _focus = FocusNode(debugLabel: 'city');

  CityPoint? _city;

  // Suggestion request state.
  int _request = 0;
  Timer? _timer;
  Completer<bool>? _waiting;
  bool _loading = false;
  bool _failed = false;
  bool _notFound = false;

  // Location button state.
  bool _gpsHidden = false;
  bool _locating = false;
  bool _gpsFailed = false;

  @override
  void initState() {
    super.initState();
    _city = widget.initial;
    _controller = TextEditingController(
      text: _city == null ? '' : cityLabel(_city!),
    )..addListener(_onText);
  }

  @override
  void dispose() {
    _cancelDebounce();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onText() {
    final c = _city;
    if (c != null && _controller.text != cityLabel(c)) _setCity(null);
  }

  void _setCity(CityPoint? c) {
    setState(() {
      _city = c;
      _gpsFailed = false;
      if (c != null) {
        _notFound = false;
        _failed = false;
      }
    });
    widget.onChanged(c);
  }

  /// Picks [c] and shows it in the field, without asking Photon again.
  void _choose(CityPoint c) {
    _cancelDebounce();
    _request++;
    _setCity(c);
    _controller.value = TextEditingValue(
      text: cityLabel(c),
      selection: TextSelection.collapsed(offset: cityLabel(c).length),
    );
    setState(() => _loading = false);
  }

  void _cancelDebounce() {
    _timer?.cancel();
    _timer = null;
    final w = _waiting;
    _waiting = null;
    if (w != null && !w.isCompleted) w.complete(false);
  }

  /// Completes with true after the input was quiet for 350 ms, with false
  /// when newer input (or dispose) superseded it.
  Future<bool> _quiet() {
    _cancelDebounce();
    final w = _waiting = Completer<bool>();
    _timer = Timer(_debounce, () {
      if (!w.isCompleted) w.complete(true);
    });
    return w.future;
  }

  void _status({bool loading = false, bool failed = false, bool none = false}) {
    if (!mounted) return;
    if (_loading == loading && _failed == failed && _notFound == none) return;
    setState(() {
      _loading = loading;
      _failed = failed;
      _notFound = none;
    });
  }

  Future<Iterable<CityPoint>> _options(TextEditingValue value) async {
    final id = ++_request;
    final q = value.text.trim();
    final c = _city;
    if (q.length < _minChars || (c != null && value.text == cityLabel(c))) {
      _cancelDebounce();
      _status();
      return const [];
    }
    if (!await _quiet() || id != _request || !mounted) return const [];
    _status(loading: true);
    try {
      final photon = await ref.read(photonClientProvider.future);
      final found = await photon.suggestCities(q);
      if (id == _request) _status(none: found.isEmpty);
      return found;
    } catch (_) {
      if (id == _request) _status(failed: true);
      return const [];
    }
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _gpsFailed = false;
    });
    final fix = await ref.read(deviceLocatorProvider).locate();
    if (!mounted) return;
    if (fix.status == LocateStatus.unavailable) {
      setState(() {
        _locating = false;
        _gpsHidden = true;
      });
      return;
    }
    CityPoint? found;
    if (fix.status == LocateStatus.ok) {
      try {
        final photon = await ref.read(photonClientProvider.future);
        found = await photon.reverse(fix.lat!, fix.lon!);
      } catch (_) {
        found = null;
      }
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (found == null) {
      setState(() => _gpsFailed = true);
      return;
    }
    // Search around the device itself, named after the nearest city.
    _choose(found.copyWith(lat: fix.lat, lon: fix.lon));
  }

  String? _helper(BuildContext context) {
    final l = context.l10n;
    if (_gpsFailed) return l.searchLocationFailed;
    if (_city != null || _loading) return null;
    if (_failed) return l.searchCityError;
    if (_notFound) return l.searchCityNotFound;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final recent = ref.watch(settingsProvider.select((s) => s.recentCities));
    final helper = _helper(context);
    final field = RawAutocomplete<CityPoint>(
      textEditingController: _controller,
      focusNode: _focus,
      displayStringForOption: cityLabel,
      optionsBuilder: _options,
      onSelected: _setCity,
      optionsViewBuilder: (context, onSelected, options) =>
          SuggestionPanel<CityPoint>(
            key: const Key('search.citySuggestions'),
            options: options,
            onSelected: onSelected,
            itemBuilder: (context, city) => SuggestionTile(
              icon: Icons.location_city_rounded,
              title: city.name,
              subtitle: [?city.plz, ?city.state].join(' · '),
            ),
          ),
      fieldViewBuilder: (context, controller, focus, onFieldSubmitted) =>
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => TextField(
              key: const Key('search.city'),
              controller: controller,
              focusNode: focus,
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => onFieldSubmitted(),
              decoration: InputDecoration(
                labelText: l.searchCityLabel,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintText: l.searchCityHint,
                helperText: helper,
                helperMaxLines: 2,
                prefixIcon: Icon(
                  _city == null ? Icons.place_outlined : Icons.place_rounded,
                  color: _city == null ? null : c.primary,
                ),
                suffixIcon: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(AppTokens.spaceMd + 2),
                        child: SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l.actionClear,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          controller.clear();
                          focus.requestFocus();
                        },
                      ),
              ),
            ),
          ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field,
        AnimatedSize(
          duration: motion(context, AppTokens.durMedium),
          curve: AppTokens.curveStandard,
          alignment: Alignment.topCenter,
          child: _gpsHidden
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: AppTokens.spaceSm),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _LocateButton(
                      locating: _locating,
                      onPressed: _locating ? null : _locate,
                    ),
                  ),
                ),
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            l.searchRecentCities,
            style: context.textStyles.labelMedium!.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceSm,
            children: [
              for (final city in recent)
                ChoiceChip(
                  avatar: Icon(
                    Icons.history_rounded,
                    size: 18,
                    color: c.onSurfaceVariant,
                  ),
                  label: Text(cityLabel(city)),
                  selected: _city != null && _cityId(_city!) == _cityId(city),
                  onSelected: (_) => _choose(city),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LocateButton extends StatelessWidget {
  const _LocateButton({required this.locating, required this.onPressed});

  final bool locating;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return TextButton.icon(
      key: const Key('search.gps'),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        backgroundColor: c.primaryContainer.withValues(alpha: 0.5),
        foregroundColor: c.onPrimaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
        minimumSize: const Size(48, 40),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: AnimatedSwitcher(
        duration: fade(context, AppTokens.durFast),
        child: locating
            ? const SizedBox.square(
                key: ValueKey('locating'),
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(
                Icons.my_location_rounded,
                key: ValueKey('idle'),
                size: 18,
              ),
      ),
      label: Text(locating ? l.searchLocating : l.searchMyLocation),
    );
  }
}
