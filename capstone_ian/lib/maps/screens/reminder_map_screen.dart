import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../users/screens/login_screen.dart';

class ReminderMapScreen extends StatefulWidget {
  const ReminderMapScreen({
    super.key,
    required this.username,
    required this.address,
  });

  final String username;
  final String address;

  @override
  State<ReminderMapScreen> createState() => _ReminderMapScreenState();
}

class _ReminderMapScreenState extends State<ReminderMapScreen> {
  final _mapController = MapController();
  final _geocoder = geocoding.Geocoding();
  LatLng? _addressPin;
  LatLng? _devicePin;
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _findAddress() async {
    final address = widget.address.trim();
    if (_busy || address.isEmpty) return;

    setState(() {
      _busy = true;
      _status = 'Looking up address…';
    });

    try {
      final matches = await _geocoder.locationFromAddress(address);
      if (!mounted) return;

      if (matches.isEmpty) {
        setState(
          () => _status = 'Address not found. Try a full street address.',
        );
        return;
      }

      final match = matches.first;
      final point = LatLng(match.latitude, match.longitude);
      setState(() {
        _addressPin = point;
        _status = null;
      });
      _mapController.move(point, 16);
    } catch (error) {
      debugPrint('Address lookup failed: $error');
      if (mounted) {
        setState(() {
          _status =
              'Could not find this address. Check the address and network.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _findDevice() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _status = 'Getting device location…';
    });

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          setState(() => _status = 'Turn on Android Location and retry.');
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;

      if (permission == LocationPermission.deniedForever) {
        setState(
          () => _status = 'Allow location access in Android app settings.',
        );
        return;
      }

      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        setState(() => _status = 'Location access was declined.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;

      final point = LatLng(position.latitude, position.longitude);
      setState(() {
        _devicePin = point;
        _status = null;
      });
      _mapController.move(point, 16);
    } catch (error) {
      debugPrint('Device location failed: $error');
      if (mounted) {
        setState(
          () => _status = 'Could not get the device location. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addressPin = _addressPin;
    final devicePin = _devicePin;
    final status = _status;
    final hasAddress = widget.address.trim().isNotEmpty;
    const background = Color(0xFFEDEDED);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        centerTitle: true,
        title: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: LoginScreen.blue, width: 5),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.check_box_outlined, color: Colors.black),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: SizedBox(
              width: 100,
              child: Text(
                widget.username,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Map',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  if (hasAddress)
                    Text(
                      widget.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (hasAddress)
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _findAddress,
                          icon: const Icon(Icons.place_outlined),
                          label: const Text('Show address'),
                        ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _findDevice,
                        icon: const Icon(Icons.my_location),
                        label: const Text('My location'),
                      ),
                    ],
                  ),
                  if (status != null) Text(status),
                  if (devicePin != null)
                    Text(
                      'Latitude ${devicePin.latitude.toStringAsFixed(5)}  '
                      'Longitude ${devicePin.longitude.toStringAsFixed(5)}',
                    ),
                ],
              ),
            ),
            Expanded(
              child: FlutterMap(
                mapController: _mapController,
                options: const MapOptions(
                  initialCenter: LatLng(33.38, -84.80),
                  initialZoom: 10,
                  maxZoom: 19,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.capstone_ian',
                  ),
                  MarkerLayer(
                    markers: [
                      if (addressPin != null)
                        Marker(
                          point: addressPin,
                          width: 44,
                          height: 44,
                          child: const Icon(
                            Icons.location_pin,
                            color: Colors.red,
                            size: 40,
                          ),
                        ),
                      if (devicePin != null)
                        Marker(
                          point: devicePin,
                          width: 36,
                          height: 36,
                          child: const Icon(
                            Icons.my_location,
                            color: LoginScreen.blue,
                            size: 30,
                          ),
                        ),
                    ],
                  ),
                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution(
                        'OpenStreetMap contributors',
                        onTap: () async {
                          await launchUrl(
                            Uri.parse(
                              'https://www.openstreetmap.org/copyright',
                            ),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
